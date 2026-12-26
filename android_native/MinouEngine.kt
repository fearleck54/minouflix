package fr.app.minouflix

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.VideoSize
import androidx.media3.common.text.CueGroup
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.Renderer
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.exoplayer.video.MediaCodecVideoRenderer
import androidx.media3.exoplayer.video.VideoRendererEventListener
import android.os.Handler as AndroidHandler
import androidx.media3.exoplayer.audio.DefaultAudioSink
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.Util
import java.nio.ByteBuffer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.AspectRatioFrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.plugin.platform.PlatformViewRegistry

/** calage du son : > 0 retarde le son (silence ajouté), < 0 l'avance (début supprimé) ; recalé à chaque vidage (changement de position) */
class DelayProcessor : BaseAudioProcessor() {
    @Volatile var delayMs = 0
    private var frameBytes = 1
    private var pad = 0L
    private var skip = 0L
    override fun onConfigure(f: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat = f
    override fun onFlush() {
        val f = inputAudioFormat
        frameBytes = maxOf(1, Util.getPcmFrameSize(f.encoding, f.channelCount))
        val b = Math.abs(delayMs).toLong() * f.sampleRate / 1000L * frameBytes
        pad = if (delayMs > 0) b else 0L
        skip = if (delayMs < 0) b else 0L
    }
    override fun queueInput(input: ByteBuffer) {
        if (skip > 0) { val d = minOf(skip, input.remaining().toLong()).toInt(); input.position(input.position() + d); skip -= d }
        val n = input.remaining()
        if (n == 0 && pad == 0L) return
        val out = replaceOutputBuffer(n + pad.toInt())
        if (pad > 0) { out.put(ByteArray(pad.toInt())); pad = 0 }
        out.put(input); out.flip()
    }
}

/**
 * Moteur de lecture Android (ExoPlayer) pour le lecteur MinouFlix de la télé (09/12) : c'est l'interface Flutter (la même que sur iPhone)
 * qui s'affiche par-dessus ; ici seulement le décodage matériel, l'image (SurfaceView : HDR et cadence d'origine) et les pistes.
 * Dart -> ici : canal « minou/exo2 » (open, play, pause, seek, rate, audio, sub, dispose, stats). Ici -> Dart : appel « ev » (position, pistes, taille, sous-titres, fin, erreur).
 */
class MinouEngine(private val ctx: Context, messenger: BinaryMessenger, registry: PlatformViewRegistry) {
    companion object {
        /** options d'essai passées au lancement (adb : --es dbg "exact,nowarm,noasync") : bancs de diagnostic, vide en usage normal */
        @JvmStatic var dbg = ""
    }
    private val ch = MethodChannel(messenger, "minou/exo2")
    private val h = Handler(Looper.getMainLooper())
    private var p: ExoPlayer? = null
    private var frame: FrameLayout? = null
    private var aspect: AspectRatioFrameLayout? = null
    private var sv: SurfaceView? = null
    private var url = ""
    private var ua = "MinouFlix"
    private var bufS = 60
    private var langs: List<String> = listOf("fr", "fra")
    private var tries = 0
    private var lastPos = 0L
    private var vfps = 0f
    private var sentTracks = ""
    private var warmKey = ""
    private val warmExpire = Runnable {
        if (warmKey.isNotEmpty()) { p?.release(); p = null; warmKey = ""; h.removeCallbacks(tick); h.removeCallbacks(heart) }
    }
    private var match = false      // réglage « Adapter la fréquence de l'écran » : sinon l'écran reste à 60 Hz et l'interface garde sa fluidité
    private val delayProc = DelayProcessor()
    private var eq: android.media.audiofx.Equalizer? = null
    private var eqBands: List<Pair<Double, Double>> = emptyList()

    init {
        registry.registerViewFactory("minou/exoview", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView = Host(context)
        })
        ch.setMethodCallHandler { call, result -> try { onCall(call, result) } catch (e: Exception) { result.error("exo", e.toString(), null) } }
    }

    /** la surface vidéo : fond noir, image centrée au bon format (les bandes noires restent noires) */
    private inner class Host(c: Context) : PlatformView {
        // chaque écran garde SA vue : au changement d'épisode, l'ancien se ferme après la création du nouveau et ne doit pas l'effacer
        private val own: FrameLayout
        private val surface: SurfaceView
        init {
            val s = SurfaceView(c); s.isFocusable = false; s.isFocusableInTouchMode = false
            val a = AspectRatioFrameLayout(c).apply { resizeMode = AspectRatioFrameLayout.RESIZE_MODE_FIT; addView(s, ViewGroup.LayoutParams(-1, -1)) }
            val f = FrameLayout(c).apply { setBackgroundColor(0xFF000000.toInt()); isFocusable = false; addView(a, FrameLayout.LayoutParams(-1, -1, android.view.Gravity.CENTER)) }
            own = f; surface = s
            sv = s; aspect = a; frame = f
            f.keepScreenOn = true
            android.util.Log.i("MinouEngine", "vue vidéo créée (${android.os.SystemClock.uptimeMillis() % 100000} ms)")
            p?.setVideoSurfaceView(s)
        }
        override fun getView(): View = own
        override fun dispose() { p?.clearVideoSurfaceView(surface); if (sv === surface) { frame = null; aspect = null; sv = null } }
    }

    private fun ev(m: Map<String, Any?>) { if (m["t"] != "p") android.util.Log.i("MinouEngine", m.toString().take(300)); h.post { ch.invokeMethod("ev", m) } }

    private fun build() {
        p?.release()
        val bytes = 96 * 1024 * 1024
        val lc = DefaultLoadControl.Builder()
            .setBufferDurationsMs(minOf(maxOf(30000, bufS * 500), bufS * 1000), bufS * 1000, 3000, 10000)      // le minimum ne dépasse jamais le maximum (Media3 refuse sinon)
            .setTargetBufferBytes(bytes).setPrioritizeTimeOverSizeThresholds(false).build()
        val src = DefaultMediaSourceFactory(ctx).setDataSourceFactory(
            DefaultHttpDataSource.Factory().setUserAgent(ua).setConnectTimeoutMs(15000).setReadTimeoutMs(10000).setAllowCrossProtocolRedirects(true)).setLoadErrorHandlingPolicy(androidx.media3.exoplayer.upstream.DefaultLoadErrorHandlingPolicy(8))
        val rf = object : DefaultRenderersFactory(ctx) {
            /** certains décodeurs (Amlogic de la Chromecast) mélangent l'image quand la surface est changée en cours de route : avec « surfwa » le décodeur est recréé proprement sur la vraie surface */
            override fun buildVideoRenderers(context: Context, extensionRendererMode: Int, mediaCodecSelector: MediaCodecSelector, enableDecoderFallback: Boolean, eventHandler: AndroidHandler, eventListener: VideoRendererEventListener, allowedVideoJoiningTimeMs: Long, out: java.util.ArrayList<Renderer>) {
                val caf = codecAdapterFactory
                out.add(object : MediaCodecVideoRenderer(context, caf, mediaCodecSelector, allowedVideoJoiningTimeMs, enableDecoderFallback, eventHandler, eventListener, 50) {
                    override fun codecNeedsSetOutputSurfaceWorkaround(name: String): Boolean = !dbg.contains("nosurfwa") || super.codecNeedsSetOutputSurfaceWorkaround(name)
                })
            }
            override fun buildAudioSink(context: Context, enableFloatOutput: Boolean, enableAudioTrackPlaybackParams: Boolean): AudioSink =
                DefaultAudioSink.Builder(context).setEnableFloatOutput(enableFloatOutput).setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
                    .setAudioProcessors(arrayOf<AudioProcessor>(delayProc)).build()
        }
        if (dbg.contains("noasync")) rf.forceDisableMediaCodecAsynchronousQueueing()
        rf.setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON); rf.setEnableDecoderFallback(true)
        val pl = ExoPlayer.Builder(ctx, rf).setMediaSourceFactory(src).setLoadControl(lc).build()
        pl.trackSelectionParameters = pl.trackSelectionParameters.buildUpon()
            .setPreferredAudioLanguages(*langs.toTypedArray()).setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true).build()
        pl.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(s: Int) {
                push()
                if (s == Player.STATE_READY) pl.setSeekParameters(androidx.media3.exoplayer.SeekParameters.EXACT)
                if (s == Player.STATE_ENDED) ev(mapOf("t" to "done"))
            }
            override fun onPlayWhenReadyChanged(w: Boolean, r: Int) { push() }
            override fun onTracksChanged(t: Tracks) { sendTracks(t) }
            override fun onAudioSessionIdChanged(id: Int) { applyEq() }
            override fun onVideoSizeChanged(v: VideoSize) {
                if (v.width > 0 && v.height > 0) {
                    aspect?.setAspectRatio(v.width * v.pixelWidthHeightRatio / v.height)
                    ev(mapOf("t" to "size", "w" to v.width, "h" to v.height, "fps" to vfps.toDouble()))
                }
            }
            override fun onCues(c: CueGroup) { ev(mapOf("t" to "sub", "text" to c.cues.mapNotNull { it.text?.toString() }.joinToString("\n"))) }
            override fun onPlayerError(e: PlaybackException) { recover(e) }
            override fun onRenderedFirstFrame() { android.util.Log.i("MinouEngine", "première image affichée (${android.os.SystemClock.uptimeMillis() % 100000} ms)") ; ev(mapOf("t" to "first")) }
        })
        pl.addAnalyticsListener(object : androidx.media3.exoplayer.analytics.AnalyticsListener {
            override fun onVideoDecoderInitialized(t: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, name: String, ms: Long, initMs: Long) { android.util.Log.i("MinouEngine", "décodeur vidéo : $name (init $initMs ms)") }
            override fun onAudioDecoderInitialized(t: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, name: String, ms: Long, initMs: Long) { android.util.Log.i("MinouEngine", "décodeur audio : $name") }
            override fun onDroppedVideoFrames(t: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, n: Int, ms: Long) { android.util.Log.w("MinouEngine", "images perdues : $n en $ms ms") }
            override fun onVideoInputFormatChanged(t: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, f: androidx.media3.common.Format, d: androidx.media3.exoplayer.DecoderReuseEvaluation?) { android.util.Log.i("MinouEngine", "vidéo : ${f.sampleMimeType} ${f.width}x${f.height} ${f.frameRate} i/s ${f.bitrate / 1000} kb/s codecs=${f.codecs} couleur=${f.colorInfo}") }
            override fun onBandwidthEstimate(t: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, totalLoadTimeMs: Int, totalBytesLoaded: Long, bitrateEstimate: Long) { ev(mapOf("t" to "bw", "bps" to bitrateEstimate)) }
            override fun onPlaybackStateChanged(t: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, st: Int) { android.util.Log.i("MinouEngine", "état lecture $st") }
        })
        if (dbg.contains("sync")) pl.setSeekParameters(androidx.media3.exoplayer.SeekParameters.CLOSEST_SYNC)      // reprise : on démarre sur l'image-clé la plus proche (sans décoder tout ce qui précède), puis les déplacements redeviennent exacts
        pl.videoChangeFrameRateStrategy = if (match) C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_ONLY_IF_SEAMLESS else C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_OFF
        sv?.let { pl.setVideoSurfaceView(it) }
        p = pl
    }

    private fun recover(e: PlaybackException) {
        android.util.Log.e("MinouEngine", "erreur lecture " + e.errorCodeName + " " + e.message, e)
        val pl = p ?: return
        if (pl.currentPosition > 0) lastPos = pl.currentPosition
        // coupure réseau (Wi-Fi qui saute, serveur qui coupe) : on réessaie plus longtemps, avec un délai qui grandit jusqu'à 5 s (environ 30 s de coupure supportés) ; autre erreur : 3 essais
        val net = e.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED || e.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT ||
            e.errorCode == PlaybackException.ERROR_CODE_IO_UNSPECIFIED || e.errorCode == PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS || e.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW
        if (tries >= (if (net) 8 else 3)) { ev(mapOf("t" to "err", "msg" to "Failed to open: ${e.errorCodeName}")); return }
        tries++
        h.postDelayed({ p?.let { it.setMediaItem(MediaItem.fromUri(url), lastPos); it.prepare(); it.playWhenReady = true } }, if (net) minOf(1000L * tries, 5000L) else 1000L * tries)
    }

    private fun push() {
        val pl = p ?: return
        // lecture en cours : l'écran ne passe pas en veille (économiseur d'écran, extinction du projecteur) ; en pause ou à la fin, la veille normale reprend
        frame?.keepScreenOn = (pl.playWhenReady && pl.playbackState != Player.STATE_ENDED) || pl.playbackState == Player.STATE_BUFFERING
        val d = pl.duration
        if (pl.currentPosition > 0 && pl.playbackState == Player.STATE_READY) lastPos = pl.currentPosition
        if (pl.playbackState == Player.STATE_READY) tries = 0
        ev(mapOf("t" to "p", "pos" to pl.currentPosition, "dur" to (if (d == C.TIME_UNSET) 0L else d), "buf" to pl.bufferedPosition,
            "play" to pl.playWhenReady, "wait" to (pl.playbackState == Player.STATE_BUFFERING || pl.playbackState == Player.STATE_IDLE)))
    }

    private var beat = 0L
    private val heart = object : Runnable {
        override fun run() {
            val now = android.os.SystemClock.uptimeMillis()
            if (beat != 0L && now - beat > 700) android.util.Log.w("MinouEngine", "fil principal bloqué ${now - beat - 100} ms (à ${now % 100000})")
            beat = now
            if (p != null) h.postDelayed(this, 100) else beat = 0L
        }
    }
    private var tickN = 0
    private val tick = object : Runnable {
        override fun run() {
            val pl = p ?: return
            push()
            if (++tickN % 40 == 0) android.util.Log.i("MinouEngine", "point : pos ${pl.currentPosition / 1000}s, tampon +${(pl.bufferedPosition - pl.currentPosition) / 1000}s, perdues ${pl.videoDecoderCounters?.droppedBufferCount ?: -1}, rendues ${pl.videoDecoderCounters?.renderedOutputBufferCount ?: -1}, débit ${pl.videoFormat?.bitrate ?: -1}")
            h.postDelayed(this, 250)
        }
    }

    /** mode son : bandes de l'égaliseur Android les plus proches des fréquences demandées (hertz, décibels) */
    private fun applyEq() {
        try { eq?.release() } catch (_: Exception) {}
        eq = null
        val id = p?.audioSessionId ?: return
        if (eqBands.isEmpty() || id == C.AUDIO_SESSION_ID_UNSET) return
        try {
            val e = android.media.audiofx.Equalizer(0, id)
            val rng = e.bandLevelRange
            val g = DoubleArray(e.numberOfBands.toInt())
            for ((f, db) in eqBands) {
                var best = 0; var bd = Double.MAX_VALUE
                for (b in g.indices) { val c = e.getCenterFreq(b.toShort()) / 1000.0; val d = Math.abs(Math.log(f / c)); if (d < bd) { bd = d; best = b } }
                g[best] += db
            }
            for (b in g.indices) e.setBandLevel(b.toShort(), (g[b] * 100).toInt().coerceIn(rng[0].toInt(), rng[1].toInt()).toShort())
            e.enabled = true; eq = e
        } catch (_: Exception) {}
    }

    private val badSub = setOf("application/pgs", "application/dvbsubs", "application/vobsub", "application/x-quicktime-tx3g-unsupported")

    /** pistes audio / sous-titres : identifiant « groupe_piste », la piste choisie par le lecteur est signalée */
    private fun sendTracks(t: Tracks) {
        val a = ArrayList<Map<String, Any?>>(); val s = ArrayList<Map<String, Any?>>()
        var aSel = ""; var sSel = "no"
        for ((gi, g) in t.groups.withIndex()) {
            for (i in 0 until g.length) {
                val f = g.getTrackFormat(i); val id = "${gi}_$i"
                if (g.type == C.TRACK_TYPE_VIDEO && g.isTrackSelected(i)) vfps = f.frameRate.takeIf { it > 0 } ?: vfps
                if (g.type == C.TRACK_TYPE_AUDIO) {
                    val mime = (f.sampleMimeType ?: "").lowercase()
                    var codec = when { mime.contains("true-hd") -> "truehd"; mime.contains("eac3-joc") -> "eac3"; mime.contains("eac3") -> "eac3"; mime.contains("ac3") -> "ac3"; mime.contains("dts") -> "dts"; mime.contains("mp4a") -> "aac"; mime.contains("opus") -> "opus"; else -> mime.substringAfter('/') }
                    if (!g.isTrackSupported(i)) codec = "unsupported-$codec"
                    a.add(mapOf("id" to id, "title" to f.label, "lang" to f.language, "codec" to codec, "ch" to f.channelCount))
                    if (g.isTrackSelected(i)) aSel = id
                } else if (g.type == C.TRACK_TYPE_TEXT) {
                    if ((f.sampleMimeType ?: "") in badSub) continue
                    s.add(mapOf("id" to id, "title" to f.label, "lang" to f.language, "forced" to (f.selectionFlags and C.SELECTION_FLAG_FORCED != 0)))
                    if (g.isTrackSelected(i)) sSel = id
                }
            }
        }
        val sig = "$a|$s|$aSel|$sSel"
        if (sig == sentTracks) return
        sentTracks = sig
        ev(mapOf("t" to "tracks", "a" to a, "s" to s, "aSel" to aSel, "sSel" to sSel, "fps" to vfps.toDouble()))
    }

    private fun pick(id: String): Pair<Tracks.Group, Int>? {
        val gs = p?.currentTracks?.groups ?: return null
        val (g, i) = id.split("_").let { (it.getOrNull(0)?.toIntOrNull() ?: return null) to (it.getOrNull(1)?.toIntOrNull() ?: return null) }
        return gs.getOrNull(g)?.let { it to i }
    }

    private fun onCall(call: MethodCall, r: MethodChannel.Result) {
        when (call.method) {
            "display" -> {
                // plus grande définition que l'écran sait afficher (un projecteur 1080p n'a aucun intérêt à recevoir de la 4K)
                try {
                    val dm = ctx.getSystemService(Context.DISPLAY_SERVICE) as android.hardware.display.DisplayManager
                    val m = dm.getDisplay(android.view.Display.DEFAULT_DISPLAY).supportedModes.maxByOrNull { it.physicalWidth }
                    r.success(mapOf("w" to (m?.physicalWidth ?: 0), "h" to (m?.physicalHeight ?: 0)))
                } catch (e: Exception) { r.success(mapOf("w" to 0, "h" to 0)) }
            }
            "stats" -> {
                val pl = p
                val dc = pl?.videoDecoderCounters
                try { dc?.ensureUpdated() } catch (e: Exception) {}
                r.success(mapOf(
                    "vbr" to (pl?.videoFormat?.bitrate ?: -1),
                    "abr" to (pl?.audioFormat?.bitrate ?: -1),
                    "net" to androidx.media3.exoplayer.upstream.DefaultBandwidthMeter.getSingletonInstance(ctx).bitrateEstimate,
                    "dec" to (dc?.skippedOutputBufferCount ?: 0),
                    "drop" to (dc?.droppedBufferCount ?: 0),
                    "mime" to (pl?.videoFormat?.sampleMimeType ?: "")))
            }
            "prewarm" -> {
                if (dbg.contains("nowarm")) { r.success(null); return }
                // fiche du film affichée : on prépare déjà le flux (connexion, en-tête, début du tampon) pendant que tu regardes la fiche
                val u = call.argument<String>("url") ?: ""
                val st = (call.argument<Number>("start") ?: 0).toLong()
                val key = "$u|$st"
                h.removeCallbacks(warmExpire)
                if (warmKey == key && p != null) { h.postDelayed(warmExpire, 45000); r.success(null); return }
                url = u
                ua = call.argument<String>("ua") ?: ua
                bufS = (call.argument<Int>("buf") ?: bufS).coerceIn(20, 150)
                call.argument<List<String>>("alang")?.takeIf { it.isNotEmpty() }?.let { langs = it }
                match = call.argument<Boolean>("match") ?: false
                tries = 0; lastPos = st; sentTracks = ""; vfps = 0f
                build()
                p!!.setMediaItem(MediaItem.fromUri(url), st)
                p!!.prepare(); p!!.playWhenReady = false
                warmKey = key
                h.postDelayed(warmExpire, 45000)
                android.util.Log.i("MinouEngine", "préchauffage $st")
                r.success(null)
            }
            "cancelWarm" -> { warmExpire.run(); r.success(null) }
            "open" -> {
                val key0 = (call.argument<String>("url") ?: "") + "|" + (call.argument<Number>("start") ?: 0).toLong()
                if (warmKey == key0 && p != null) {
                    // lecteur déjà prêt : on s'y rattache, l'image arrive dès que la surface est là
                    android.util.Log.i("MinouEngine", "ouverture sur lecteur préchauffé")
                    warmKey = ""; h.removeCallbacks(warmExpire)
                    tries = 0; sentTracks = ""
                    val pl = p!!
                    pl.playWhenReady = true
                    h.removeCallbacks(tick); h.post(tick); h.removeCallbacks(heart); beat = 0L; h.post(heart)
                    sendTracks(pl.currentTracks)
                    val v = pl.videoSize
                    if (v.width > 0 && v.height > 0) { aspect?.setAspectRatio(v.width * v.pixelWidthHeightRatio / v.height); ev(mapOf("t" to "size", "w" to v.width, "h" to v.height, "fps" to vfps.toDouble())) }
                    push()
                    r.success(null)
                    return
                }
                android.util.Log.i("MinouEngine", "open (${android.os.SystemClock.uptimeMillis() % 100000} ms) start=${call.argument<Any>("start")} buf=${call.argument<Any>("buf")}")
                url = call.argument<String>("url") ?: ""
                ua = call.argument<String>("ua") ?: ua
                bufS = (call.argument<Int>("buf") ?: bufS).coerceIn(20, 150)
                call.argument<List<String>>("alang")?.takeIf { it.isNotEmpty() }?.let { langs = it }
                val start = (call.argument<Number>("start") ?: 0).toLong()
                tries = 0; lastPos = start; sentTracks = ""; vfps = 0f
                match = call.argument<Boolean>("match") ?: false
                build()
                p!!.setMediaItem(MediaItem.fromUri(url), start)
                p!!.prepare(); p!!.playWhenReady = true
                h.removeCallbacks(tick); h.post(tick); h.removeCallbacks(heart); beat = 0L; h.post(heart)
                r.success(null)
            }
            "play" -> { p?.play(); r.success(null) }
            "pause" -> { p?.pause(); r.success(null) }
            "seek" -> { p?.seekTo(((call.argument<Number>("ms") ?: 0).toLong()).coerceAtLeast(0)); r.success(null) }
            "rate" -> { p?.setPlaybackSpeed((call.argument<Number>("v") ?: 1).toFloat()); r.success(null) }
            "audio" -> {
                val x = pick(call.argument<String>("id") ?: "")
                val pl = p
                if (x != null && pl != null) pl.trackSelectionParameters = pl.trackSelectionParameters.buildUpon().setOverrideForType(TrackSelectionOverride(x.first.mediaTrackGroup, x.second)).build()
                r.success(null)
            }
            "sub" -> {
                val pl = p; val id = call.argument<String>("id") ?: "no"
                if (pl != null) {
                    if (id == "no") pl.trackSelectionParameters = pl.trackSelectionParameters.buildUpon().setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true).build()
                    else pick(id)?.let { x -> pl.trackSelectionParameters = pl.trackSelectionParameters.buildUpon().setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false).setOverrideForType(TrackSelectionOverride(x.first.mediaTrackGroup, x.second)).build() }
                }
                r.success(null)
            }
            "delay" -> {
                delayProc.delayMs = (call.argument<Number>("ms") ?: 0).toInt()
                p?.let { it.seekTo(it.currentPosition) }
                r.success(null)
            }
            "eq" -> {
                eqBands = (call.argument<List<List<Double>>>("bands") ?: emptyList()).filter { it.size == 2 }.map { it[0] to it[1] }
                applyEq(); r.success(null)
            }
            "stats" -> {
                val pl = p; val vf = pl?.videoFormat; val af = pl?.audioFormat
                r.success(mapOf("w" to (vf?.width ?: 0), "h" to (vf?.height ?: 0), "vcodec" to (vf?.sampleMimeType ?: ""), "vbit" to (vf?.bitrate ?: -1), "abit" to (af?.bitrate ?: -1),
                    "fps" to (vf?.frameRate ?: -1f).toDouble(), "dropped" to (pl?.videoDecoderCounters?.droppedBufferCount ?: 0)))
            }
            "dispose" -> { h.removeCallbacks(tick); p?.release(); p = null; r.success(null) }
            else -> r.notImplemented()
        }
    }
}
