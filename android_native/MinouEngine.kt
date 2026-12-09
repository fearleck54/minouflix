package fr.maison.minouflix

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
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.AspectRatioFrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.plugin.platform.PlatformViewRegistry

/**
 * Moteur de lecture Android (ExoPlayer) pour le lecteur MinouFlix de la télé (09/12) : c'est l'interface Flutter (la même que sur iPhone)
 * qui s'affiche par-dessus ; ici seulement le décodage matériel, l'image (SurfaceView : HDR et cadence d'origine) et les pistes.
 * Dart -> ici : canal « minou/exo2 » (open, play, pause, seek, rate, audio, sub, dispose, stats). Ici -> Dart : appel « ev » (position, pistes, taille, sous-titres, fin, erreur).
 */
class MinouEngine(private val ctx: Context, messenger: BinaryMessenger, registry: PlatformViewRegistry) {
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

    init {
        registry.registerViewFactory("minou/exoview", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView = Host(context)
        })
        ch.setMethodCallHandler { call, result -> try { onCall(call, result) } catch (e: Exception) { result.error("exo", e.toString(), null) } }
    }

    /** la surface vidéo : fond noir, image centrée au bon format (les bandes noires restent noires) */
    private inner class Host(c: Context) : PlatformView {
        init {
            val s = SurfaceView(c); s.isFocusable = false; s.isFocusableInTouchMode = false
            val a = AspectRatioFrameLayout(c).apply { resizeMode = AspectRatioFrameLayout.RESIZE_MODE_FIT; addView(s, ViewGroup.LayoutParams(-1, -1)) }
            val f = FrameLayout(c).apply { setBackgroundColor(0xFF000000.toInt()); isFocusable = false; addView(a, FrameLayout.LayoutParams(-1, -1, android.view.Gravity.CENTER)) }
            sv = s; aspect = a; frame = f
            p?.setVideoSurfaceView(s)
        }
        override fun getView(): View = frame!!
        override fun dispose() { p?.clearVideoSurfaceView(sv); frame = null; aspect = null; sv = null }
    }

    private fun ev(m: Map<String, Any?>) { if (m["t"] != "p") android.util.Log.i("MinouEngine", m.toString().take(300)); h.post { ch.invokeMethod("ev", m) } }

    private fun build() {
        p?.release()
        val bytes = 96 * 1024 * 1024
        val lc = DefaultLoadControl.Builder()
            .setBufferDurationsMs(maxOf(30000, bufS * 500), bufS * 1000, 3000, 10000)
            .setTargetBufferBytes(bytes).setPrioritizeTimeOverSizeThresholds(false).build()
        val src = DefaultMediaSourceFactory(ctx).setDataSourceFactory(
            DefaultHttpDataSource.Factory().setUserAgent(ua).setConnectTimeoutMs(15000).setReadTimeoutMs(20000).setAllowCrossProtocolRedirects(true))
        val rf = DefaultRenderersFactory(ctx).setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON).setEnableDecoderFallback(true)
        val pl = ExoPlayer.Builder(ctx, rf).setMediaSourceFactory(src).setLoadControl(lc).build()
        pl.trackSelectionParameters = pl.trackSelectionParameters.buildUpon()
            .setPreferredAudioLanguages(*langs.toTypedArray()).setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true).build()
        pl.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(s: Int) { push(); if (s == Player.STATE_ENDED) ev(mapOf("t" to "done")) }
            override fun onPlayWhenReadyChanged(w: Boolean, r: Int) { push() }
            override fun onTracksChanged(t: Tracks) { sendTracks(t) }
            override fun onVideoSizeChanged(v: VideoSize) {
                if (v.width > 0 && v.height > 0) {
                    aspect?.setAspectRatio(v.width * v.pixelWidthHeightRatio / v.height)
                    ev(mapOf("t" to "size", "w" to v.width, "h" to v.height, "fps" to vfps.toDouble()))
                }
            }
            override fun onCues(c: CueGroup) { ev(mapOf("t" to "sub", "text" to c.cues.mapNotNull { it.text?.toString() }.joinToString("\n"))) }
            override fun onPlayerError(e: PlaybackException) { recover(e) }
        })
        sv?.let { pl.setVideoSurfaceView(it) }
        p = pl
    }

    private fun recover(e: PlaybackException) {
        android.util.Log.e("MinouEngine", "erreur lecture " + e.errorCodeName + " " + e.message, e)
        val pl = p ?: return
        if (pl.currentPosition > 0) lastPos = pl.currentPosition
        if (tries >= 3) { ev(mapOf("t" to "err", "msg" to "Failed to open: ${e.errorCodeName}")); return }
        tries++
        h.postDelayed({ p?.let { it.setMediaItem(MediaItem.fromUri(url), lastPos); it.prepare(); it.playWhenReady = true } }, 1000L * tries)
    }

    private fun push() {
        val pl = p ?: return
        val d = pl.duration
        if (pl.currentPosition > 0 && pl.playbackState == Player.STATE_READY) lastPos = pl.currentPosition
        if (pl.playbackState == Player.STATE_READY) tries = 0
        ev(mapOf("t" to "p", "pos" to pl.currentPosition, "dur" to (if (d == C.TIME_UNSET) 0L else d), "buf" to pl.bufferedPosition,
            "play" to pl.playWhenReady, "wait" to (pl.playbackState == Player.STATE_BUFFERING || pl.playbackState == Player.STATE_IDLE)))
    }

    private val tick = object : Runnable { override fun run() { if (p != null) { push(); h.postDelayed(this, 500) } } }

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
            "open" -> {
                android.util.Log.i("MinouEngine", "open start=${call.argument<Any>("start")} buf=${call.argument<Any>("buf")}")
                url = call.argument<String>("url") ?: ""
                ua = call.argument<String>("ua") ?: ua
                bufS = (call.argument<Int>("buf") ?: bufS).coerceIn(20, 150)
                call.argument<List<String>>("alang")?.takeIf { it.isNotEmpty() }?.let { langs = it }
                val start = (call.argument<Number>("start") ?: 0).toLong()
                tries = 0; lastPos = start; sentTracks = ""; vfps = 0f
                build()
                p!!.setMediaItem(MediaItem.fromUri(url), start)
                p!!.prepare(); p!!.playWhenReady = true
                h.removeCallbacks(tick); h.post(tick)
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
