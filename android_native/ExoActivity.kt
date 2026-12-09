package fr.maison.minouflix

import android.app.Activity
import android.content.Intent
import android.app.Dialog
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.PlayerView
import androidx.media3.ui.DefaultTimeBar
import org.json.JSONObject
import java.util.Locale

/** Lecteur plein écran : direct (haut/bas = chaîne suivante/précédente) ou film/épisode (barre de lecture, ±10 s). */
class ExoActivity : Activity() {
    private lateinit var player: ExoPlayer
    private lateinit var view: PlayerView
    private lateinit var label: TextView
    private val names = ArrayList<String>()
    private val urls = ArrayList<String>()
    private var idx = 0
    private lateinit var nextLabel: TextView
    private lateinit var topBar: LinearLayout
    private lateinit var titleTv: TextView
    private lateinit var subTv: TextView
    private lateinit var trackBtn: TextView
    private val subs = ArrayList<String>()
    private var flashUntil = 0L
    private lateinit var ctl: LinearLayout
    private lateinit var bar: DefaultTimeBar
    private lateinit var posTv: TextView
    private lateinit var durTv: TextView
    private lateinit var playBtn: Ico
    private var ctlUntil = 0L
    private var scrubbing = false
    private fun wake() { ctlUntil = System.currentTimeMillis() + 4500 }
    private fun fmt(ms: Long): String { val s = maxOf(ms, 0L) / 1000; return if (s >= 3600) String.format(Locale.US, "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) else String.format(Locale.US, "%d:%02d", s / 60, s % 60) }
    private fun toggle() { if (player.playWhenReady) player.pause() else player.play() }
    private fun jump(d: Long) { val du = player.duration; player.seekTo((player.currentPosition + d).coerceIn(0L, if (du > 0) du else Long.MAX_VALUE)) }
    private val topSync = object : Runnable {
        override fun run() {
            val now = System.currentTimeMillis()
            val on = !live && (now < ctlUntil || !player.playWhenReady)
            ctl.visibility = if (on) View.VISIBLE else View.GONE
            topBar.visibility = if (on || now < flashUntil) View.VISIBLE else View.GONE
            if (on) {
                playBtn.playing = player.playWhenReady; playBtn.invalidate()
                val d = player.duration
                if (!scrubbing) {
                    bar.setDuration(if (d > 0) d else C.TIME_UNSET); bar.setPosition(player.currentPosition); bar.setBufferedPosition(player.bufferedPosition)
                    posTv.text = fmt(player.currentPosition); durTv.text = if (d > 0) "-" + fmt(d - player.currentPosition) else ""
                }
            }
            h.postDelayed(this, 250)
        }
    }
    /** bouton rond de la télécommande : lecture/pause, ±10 s, ±30 s (dessinés, pas de police d'icônes) */
    private inner class Ico(val kind: Int, val big: Boolean) : View(this@ExoActivity) {
        var playing = true
        private val pt = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
        init { isFocusable = true; isClickable = true }
        override fun onMeasure(w: Int, hh: Int) { val s = px(if (big) 76 else 56); setMeasuredDimension(s, s) }
        override fun onFocusChanged(g: Boolean, d: Int, r: android.graphics.Rect?) {
            super.onFocusChanged(g, d, r)
            animate().scaleX(if (g) 1.1f else 1f).scaleY(if (g) 1.1f else 1f).setDuration(120).start(); invalidate()
        }
        override fun onDraw(c: android.graphics.Canvas) {
            val u = width / 100f; val f = isFocused
            pt.style = android.graphics.Paint.Style.FILL
            pt.color = if (f) Color.parseColor("#F2F2F7") else Color.parseColor(if (big) "#33FFFFFF" else "#1FFFFFFF")
            c.drawCircle(50 * u, 50 * u, 48 * u, pt)
            val ink = if (f) Color.parseColor("#0A0A0C") else Color.parseColor("#F2F2F7")
            pt.color = ink
            when (kind) {
                0 -> if (playing) { c.drawRoundRect(34 * u, 30 * u, 45 * u, 70 * u, 3 * u, 3 * u, pt); c.drawRoundRect(55 * u, 30 * u, 66 * u, 70 * u, 3 * u, 3 * u, pt) }
                     else { val pa = android.graphics.Path(); pa.moveTo(38 * u, 28 * u); pa.lineTo(38 * u, 72 * u); pa.lineTo(74 * u, 50 * u); pa.close(); c.drawPath(pa, pt) }
                else -> {
                    val back = kind < 0; val n = if (kotlin.math.abs(kind) >= 30) 30 else 10
                    pt.style = android.graphics.Paint.Style.STROKE; pt.strokeWidth = 5 * u; pt.strokeCap = android.graphics.Paint.Cap.ROUND; pt.strokeJoin = android.graphics.Paint.Join.ROUND
                    val s = if (back) -1 else 1; val pa = android.graphics.Path()
                    pa.moveTo(50 * u - s * 6 * u, 24 * u); pa.lineTo(50 * u + s * 6 * u, 33 * u); pa.lineTo(50 * u - s * 6 * u, 42 * u)
                    c.drawPath(pa, pt)
                    pt.style = android.graphics.Paint.Style.FILL; pt.textAlign = android.graphics.Paint.Align.CENTER; pt.textSize = 26 * u; pt.typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
                    c.drawText("$n", 50 * u, 72 * u, pt)
                }
            }
        }
    }
    private val log = LinkedHashMap<Int, LongArray>()   // épisodes lus pendant cette séance : index -> (position, durée) en ms, rendus à l'interface pour la reprise
    private val tick = object : Runnable {
        override fun run() {
            val d = player.duration
            val rem = if (d > 0) (d - player.currentPosition) / 1000 else Long.MAX_VALUE
            if (!live && idx < urls.size - 1 && d > 120000 && rem <= 20) {
                nextLabel.text = "Épisode suivant  ·  ${names[idx + 1]}\n" + (if (auto) "OK : tout de suite  ·  sinon dans ${maxOf(rem, 0)} s" else "OK : lancer")
                nextLabel.visibility = View.VISIBLE
            } else nextLabel.visibility = View.GONE
            h.postDelayed(this, 1000)
        }
    }
    private var live = false
    private var auto = true      // réglage « Épisode suivant » : enchaîner tout seul
    private var wantFr = false      // langue audio préférée = français : on choisit la VFF avant la VFQ et les autres versions
    private var voiceDone = false

    /** classement des pistes audio françaises : VFF (France) devant tout, VFQ (Québec) en dernier */
    private fun frScore(f: Format): Int {
        val t = ((f.label ?: "") + " " + (f.language ?: "") + " " + (f.id ?: "")).lowercase()
        return when {
            Regex("vfq|vfc|qu[eé]b|canad|fr[-_ ]?ca").containsMatchIn(t) -> -50
            Regex("vff|vf1|true ?french|france|fr[-_ ]?fr").containsMatchIn(t) -> 50
            Regex("vfi|vf2|belg|suisse|swiss|fr[-_ ]?(be|ch)").containsMatchIn(t) -> -10
            else -> 0
        }
    }

    private fun pickFrench(ts: Tracks) {
        if (voiceDone || !wantFr) return
        var best: Triple<Tracks.Group, Int, Int>? = null
        var cur = Int.MIN_VALUE
        var n = 0
        var audio = 0
        for (g in ts.groups) if (g.type == C.TRACK_TYPE_AUDIO) for (i in 0 until g.length) {
            audio++
            val f = g.getTrackFormat(i)
            if (!(f.language ?: "").lowercase().startsWith("fr")) continue
            n++
            val sc = frScore(f)
            if (g.isTrackSelected(i)) cur = sc
            val b0 = best
            if (g.isTrackSupported(i) && (b0 == null || sc > b0.third)) best = Triple(g, i, sc)
        }
        if (audio == 0) return
        voiceDone = true
        val b = best
        if (n >= 2 && b != null && b.third > cur) {
            player.trackSelectionParameters = player.trackSelectionParameters.buildUpon().setOverrideForType(TrackSelectionOverride(b.first.mediaTrackGroup, b.second)).build()
        }
    }
    private val h = Handler(Looper.getMainLooper())
    private val hide = Runnable { label.visibility = View.GONE }
    /* buffering : réserve plus large, et relance automatique si la lecture reste bloquée ou tombe en erreur */
    private var tries = 0
    private val stuck = Runnable { if (player.playbackState == Player.STATE_BUFFERING && player.playWhenReady) recover(null) }
    private val calm = Runnable { tries = 0 }
    private val again = Runnable { player.stop(); if (live) player.seekToDefaultPosition(); player.prepare(); player.playWhenReady = true }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val o = JSONObject(intent.getStringExtra("p") ?: "{}")
        live = o.optString("kind") == "live"
        auto = o.optBoolean("auto", true)
        val a = o.getJSONArray("items")
        for (i in 0 until a.length()) {
            val it = a.getJSONObject(i); val n = it.optString("n"); val sn = it.optInt("s", 0); val ep = it.optInt("e", 0); val t = it.optString("t")
            names.add(if (sn > 0) n.substringBeforeLast(" · S") else n); urls.add(it.getString("u"))
            subs.add(if (sn > 0) "Saison $sn  ·  Épisode $ep" + (if (t.isNotBlank()) "  ·  $t" else "") else "")
        }
        idx = o.optInt("i", 0).coerceIn(0, urls.size - 1)
        val start = o.optLong("pos", 0) * 1000
        val bufS = o.optInt("buf", 60).coerceIn(20, 150)      // réglage « Tampon de lecture » de l'appli (secondes d'avance)
        val ua = o.optString("ua", "MinouFlix")
        val langs = ArrayList<String>(); o.optJSONArray("alang")?.let { for (i in 0 until it.length()) langs.add(it.getString(i)) }
        if (langs.isEmpty()) { langs.add("fr"); langs.add("fra") }
        wantFr = langs[0].lowercase().startsWith("fr")

        player = ExoPlayer.Builder(this)
            .setMediaSourceFactory(DefaultMediaSourceFactory(this).setDataSourceFactory(
                DefaultHttpDataSource.Factory().setUserAgent(ua).setConnectTimeoutMs(15000).setReadTimeoutMs(20000).setAllowCrossProtocolRedirects(true)))
            .setLoadControl(DefaultLoadControl.Builder().setBufferDurationsMs(if (live) 12000 else maxOf(30000, bufS * 500), if (live) 40000 else bufS * 1000, if (live) 1500 else 3000, if (live) 4000 else 10000).setPrioritizeTimeOverSizeThresholds(true).build())
            .build()
        player.trackSelectionParameters = player.trackSelectionParameters.buildUpon().setPreferredAudioLanguages(*langs.toTypedArray()).build()
        view = PlayerView(this).apply {
            player = this@ExoActivity.player
            useController = false
            setShowBuffering(PlayerView.SHOW_BUFFERING_WHEN_PLAYING)
            setBackgroundColor(Color.BLACK)
        }
        fun card(c: Int) = GradientDrawable().apply { cornerRadius = px(16).toFloat(); setColor(c); setStroke(1, Color.parseColor("#1FFFFFFF")) }
        label = TextView(this).apply {
            setTextColor(Color.parseColor("#F2F2F7")); textSize = 20f; setPadding(px(20), px(12), px(20), px(12)); background = card(Color.parseColor("#E6141418"))
        }
        nextLabel = TextView(this).apply {
            setTextColor(Color.parseColor("#F2F2F7")); textSize = 19f; setPadding(px(24), px(16), px(24), px(16)); visibility = View.GONE
            background = card(Color.parseColor("#F0141418"))
        }
        titleTv = TextView(this).apply { setTextColor(Color.parseColor("#F2F2F7")); textSize = 26f; typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL); maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.END }
        subTv = TextView(this).apply { setTextColor(Color.parseColor("#A1A1AA")); textSize = 16f; maxLines = 1 }
        trackBtn = TextView(this).apply {
            text = "Audio et sous-titres"; textSize = 16f; setPadding(px(22), px(12), px(22), px(12)); setTextColor(Color.parseColor("#F2F2F7"))
            isFocusable = true; isClickable = true
            fun st(f: Boolean) { background = GradientDrawable().apply { cornerRadius = px(40).toFloat(); setColor(if (f) Color.parseColor("#F2F2F7") else Color.parseColor("#80141418")); setStroke(1, Color.parseColor("#33FFFFFF")) }; setTextColor(if (f) Color.parseColor("#0A0A0C") else Color.parseColor("#F2F2F7")) }
            st(false)
            setOnFocusChangeListener { _, f -> st(f) }
            setOnClickListener { openTracks() }
            visibility = if (live) View.GONE else View.VISIBLE
        }
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; addView(titleTv); addView(subTv) }
        topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(px(56), px(30), px(56), px(60))
            background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.parseColor("#CC000000"), Color.TRANSPARENT))
            addView(col, LinearLayout.LayoutParams(0, -2, 1f)); addView(trackBtn)
            visibility = View.GONE
        }
        playBtn = Ico(0, true).apply { setOnClickListener { toggle(); wake() } }
        val b30 = Ico(-30, false).apply { setOnClickListener { jump(-30000); wake() } }
        val b10 = Ico(-10, false).apply { setOnClickListener { jump(-10000); wake() } }
        val f10 = Ico(10, false).apply { setOnClickListener { jump(10000); wake() } }
        val f30 = Ico(30, false).apply { setOnClickListener { jump(30000); wake() } }
        val transport = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER
            for (v in listOf(b30, b10, playBtn, f10, f30)) addView(v, LinearLayout.LayoutParams(-2, -2).apply { setMargins(px(12), 0, px(12), 0) })
        }
        bar = DefaultTimeBar(this).apply {
            setPlayedColor(Color.parseColor("#F2F2F7")); setScrubberColor(Color.parseColor("#F2F2F7")); setBufferedColor(Color.parseColor("#55FFFFFF")); setUnplayedColor(Color.parseColor("#2EFFFFFF"))
            setKeyTimeIncrement(10000)
            addListener(object : androidx.media3.ui.TimeBar.OnScrubListener {
                override fun onScrubStart(timeBar: androidx.media3.ui.TimeBar, position: Long) { scrubbing = true }
                override fun onScrubMove(timeBar: androidx.media3.ui.TimeBar, position: Long) { posTv.text = fmt(position) }
                override fun onScrubStop(timeBar: androidx.media3.ui.TimeBar, position: Long, canceled: Boolean) { scrubbing = false; if (!canceled) player.seekTo(position) }
            })
        }
        posTv = TextView(this).apply { setTextColor(Color.parseColor("#D4D4DC")); textSize = 16f; gravity = Gravity.END; minWidth = px(78) }
        durTv = TextView(this).apply { setTextColor(Color.parseColor("#A1A1AA")); textSize = 16f; minWidth = px(78) }
        val timeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            addView(posTv); addView(bar, LinearLayout.LayoutParams(0, px(40), 1f).apply { setMargins(px(14), 0, px(14), 0) }); addView(durTv)
        }
        ctl = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(px(56), px(70), px(56), px(30))
            background = GradientDrawable(GradientDrawable.Orientation.BOTTOM_TOP, intArrayOf(Color.parseColor("#E6000000"), Color.TRANSPARENT))
            addView(transport, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = px(10) }); addView(timeRow, LinearLayout.LayoutParams(-1, -2))
            visibility = View.GONE
        }
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
            addView(view, FrameLayout.LayoutParams(-1, -1))
            addView(topBar, FrameLayout.LayoutParams(-1, -2, Gravity.TOP))
            addView(ctl, FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM))
            addView(label, FrameLayout.LayoutParams(-2, -2, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply { setMargins(0, px(110), 0, 0) })
            addView(nextLabel, FrameLayout.LayoutParams(-2, -2, Gravity.BOTTOM or Gravity.END).apply { setMargins(0, 0, px(56), px(190)) })
        }
        setContentView(root)
        player.addListener(object : Player.Listener {
            override fun onPlayerError(e: PlaybackException) { recover(e.errorCodeName) }
            override fun onTracksChanged(tracks: Tracks) { pickFrench(tracks) }
            override fun onPlaybackStateChanged(s: Int) {
                h.removeCallbacks(stuck); h.removeCallbacks(calm)
                if (s == Player.STATE_BUFFERING) h.postDelayed(stuck, 15000)
                if (s == Player.STATE_READY) h.postDelayed(calm, 30000)
                if (s == Player.STATE_ENDED && !live) { if (idx < urls.size - 1 && auto) advance() else { finishWithPosition(); finish() } }
            }
        })
        play(start)
        h.postDelayed(tick, 1000); h.post(topSync)
    }

    /** épisode suivant : l'actuel est compté comme terminé */
    private fun advance() {
        val d = player.duration
        log[idx] = longArrayOf(if (d > 0) d else player.currentPosition, maxOf(d, 0L))
        idx++; nextLabel.visibility = View.GONE
        play(0)
    }

    private fun recover(code: String?) {
        h.removeCallbacks(stuck); h.removeCallbacks(calm); h.removeCallbacks(again)
        if (tries >= 4) { finishWithPosition(true); finish(); return }
        tries++; show("Reconnexion…")
        h.postDelayed(again, 1000L * tries)
    }

    private fun play(start: Long = 0) {
        tries = 0; h.removeCallbacks(again); voiceDone = false
        player.setMediaItem(MediaItem.fromUri(urls[idx]), if (start > 0) start else 0L)
        player.prepare(); player.playWhenReady = true
        titleTv.text = names[idx]; subTv.text = subs[idx]; subTv.visibility = if (subs[idx].isBlank()) View.GONE else View.VISIBLE
        flashUntil = System.currentTimeMillis() + 3500; wake()
    }

    private fun show(t: String) {
        label.text = t; label.visibility = View.VISIBLE
        h.removeCallbacks(hide); h.postDelayed(hide, 3500)
    }

    override fun dispatchKeyEvent(e: KeyEvent): Boolean {
        if (e.action == KeyEvent.ACTION_DOWN) {
            if (live && urls.size > 1) {
                when (e.keyCode) {
                    KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_CHANNEL_UP -> { idx = (idx + 1) % urls.size; play(); return true }
                    KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_CHANNEL_DOWN -> { idx = (idx - 1 + urls.size) % urls.size; play(); return true }
                }
            }
            if (!live && nextLabel.visibility == View.VISIBLE && (e.keyCode == KeyEvent.KEYCODE_DPAD_CENTER || e.keyCode == KeyEvent.KEYCODE_ENTER)) { advance(); return true }
            if (live && (e.keyCode == KeyEvent.KEYCODE_DPAD_CENTER || e.keyCode == KeyEvent.KEYCODE_ENTER)) { flashUntil = System.currentTimeMillis() + 3500; return true }
            if (!live) {
                val shown = ctl.visibility == View.VISIBLE
                when (e.keyCode) {
                    KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE -> { toggle(); wake(); return true }
                    KeyEvent.KEYCODE_MEDIA_PLAY -> { player.play(); wake(); return true }
                    KeyEvent.KEYCODE_MEDIA_PAUSE -> { player.pause(); wake(); return true }
                    KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_DPAD_RIGHT -> if (!shown) { jump(if (e.keyCode == KeyEvent.KEYCODE_DPAD_LEFT) -10000 else 10000); wake(); return true }
                    KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_DPAD_CENTER, KeyEvent.KEYCODE_ENTER -> if (!shown) { wake(); ctl.visibility = View.VISIBLE; playBtn.requestFocus(); return true }
                }
                if (shown) wake()
            }
            if (!live && (e.keyCode == KeyEvent.KEYCODE_MENU || e.keyCode == KeyEvent.KEYCODE_CAPTIONS)) { openTracks(); return true }
            if (!live) when (e.keyCode) {
                KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> { player.seekTo(player.currentPosition + 30000); return true }
                KeyEvent.KEYCODE_MEDIA_REWIND -> { player.seekTo(maxOf(0, player.currentPosition - 30000)); return true }
            }
        }
        return super.dispatchKeyEvent(e)
    }

    private fun px(v: Int) = (v * resources.displayMetrics.density).toInt()
    private fun pill(c: Int) = GradientDrawable().apply { cornerRadius = px(40).toFloat(); setColor(c) }

    /** nom lisible d'une piste : langue, détail, canaux, codec */
    private fun trackName(f: Format, n: Int): String {
        val lang = f.language?.takeIf { it != "und" }?.let { Locale.forLanguageTag(it).getDisplayLanguage(Locale.FRENCH).replaceFirstChar { c -> c.uppercase() } }
        val parts = ArrayList<String>()
        parts.add(lang ?: f.label ?: "Piste $n")
        val lb = f.label
        if (lb != null && lang != null && !lb.equals(lang, true)) parts.add(lb)
        if (f.channelCount > 0) parts.add(when { f.channelCount >= 8 -> "7.1"; f.channelCount >= 6 -> "5.1"; f.channelCount == 2 -> "Stéréo"; else -> "${f.channelCount} canaux" })
        when (f.sampleMimeType) { "audio/eac3" -> "E-AC3"; "audio/ac3" -> "AC3"; "audio/mp4a-latm" -> "AAC"; "audio/true-hd" -> "TrueHD"; "audio/vnd.dts", "audio/vnd.dts.hd" -> "DTS"; else -> null }?.let { parts.add(it) }
        if (f.selectionFlags and C.SELECTION_FLAG_FORCED != 0) parts.add("forcés")
        return parts.joinToString("  ·  ")
    }

    /** menu « Audio et sous-titres » : une colonne propre, sélection à la télécommande */
    private fun openTracks() {
        val ts = player.currentTracks
        val dlg = Dialog(this)
        dlg.requestWindowFeature(Window.FEATURE_NO_TITLE)
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(px(28), px(24), px(28), px(26))
            background = GradientDrawable().apply { cornerRadius = px(26).toFloat(); setColor(Color.parseColor("#F5141418")); setStroke(1, Color.parseColor("#1FFFFFFF")) }
        }
        box.addView(TextView(this).apply { text = "Audio et sous-titres"; setTextColor(Color.parseColor("#F2F2F7")); textSize = 22f; typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL); setPadding(px(8), 0, 0, px(6)) })
        var first: View? = null
        fun head(t: String) { box.addView(TextView(this).apply { text = t.uppercase(); setTextColor(Color.parseColor("#71717A")); textSize = 13f; letterSpacing = 0.1f; setPadding(px(8), px(18), 0, px(8)) }) }
        fun note(t: String) { box.addView(TextView(this).apply { text = t; setTextColor(Color.parseColor("#A1A1AA")); textSize = 15f; setPadding(px(8), px(4), 0, px(8)) }) }
        fun row(t: String, on: Boolean, pick: () -> Unit) {
            val ck = TextView(this).apply { text = if (on) "✓" else ""; textSize = 18f; setTextColor(Color.parseColor("#E5484D")); minWidth = px(30) }
            val tv = TextView(this).apply { text = t; textSize = 18f; setTextColor(Color.parseColor("#F2F2F7")) }
            val r = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(px(16), px(13), px(18), px(13))
                isFocusable = true; isClickable = true; background = pill(if (on) Color.parseColor("#1AFFFFFF") else Color.TRANSPARENT)
                addView(ck); addView(tv)
                setOnFocusChangeListener { _, f ->
                    background = pill(if (f) Color.parseColor("#F2F2F7") else if (on) Color.parseColor("#1AFFFFFF") else Color.TRANSPARENT)
                    tv.setTextColor(if (f) Color.parseColor("#0A0A0C") else Color.parseColor("#F2F2F7"))
                }
                setOnClickListener { pick(); dlg.dismiss() }
            }
            box.addView(r, LinearLayout.LayoutParams(-1, -2).apply { setMargins(0, px(3), 0, px(3)) })
            if (first == null || on) first = r
        }
        head("Audio")
        var n = 0
        for (g in ts.groups) if (g.type == C.TRACK_TYPE_AUDIO) for (i in 0 until g.length) {
            n++; val gi = g; val ii = i
            row(trackName(g.getTrackFormat(i), n), g.isTrackSelected(i)) {
                player.trackSelectionParameters = player.trackSelectionParameters.buildUpon().setOverrideForType(TrackSelectionOverride(gi.mediaTrackGroup, ii)).build()
            }
        }
        if (n == 0) note("Une seule piste audio.")
        head("Sous-titres")
        val txt = ts.groups.filter { it.type == C.TRACK_TYPE_TEXT }
        if (txt.isEmpty()) note("Aucun sous-titre dans ce fichier.")
        else {
            row("Désactivés", !txt.any { it.isSelected }) {
                player.trackSelectionParameters = player.trackSelectionParameters.buildUpon().setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true).build()
            }
            var m = 0
            for (g in txt) for (i in 0 until g.length) {
                m++; val gi = g; val ii = i
                row(trackName(g.getTrackFormat(i), m), g.isTrackSelected(i)) {
                    player.trackSelectionParameters = player.trackSelectionParameters.buildUpon().setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false).setOverrideForType(TrackSelectionOverride(gi.mediaTrackGroup, ii)).build()
                }
            }
        }
        dlg.setContentView(ScrollView(this).apply { addView(box) })
        dlg.window?.apply { setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT)); setLayout(px(620), ViewGroup.LayoutParams.WRAP_CONTENT); setGravity(Gravity.CENTER) }
        dlg.show(); first?.requestFocus()
    }

    private fun finishWithPosition(fallback: Boolean = false) {
        val pos = if (live) 0L else player.currentPosition
        val dur = if (live || player.duration < 0) 0L else player.duration
        if (!live) log[idx] = longArrayOf(pos, dur)
        val arr = org.json.JSONArray()
        for ((i, v) in log) arr.put(JSONObject().put("i", i).put("pos", v[0] / 1000).put("dur", v[1] / 1000))
        setResult(RESULT_OK, Intent().putExtra("pos", pos).putExtra("dur", dur).putExtra("log", arr.toString()).putExtra("fallback", fallback))
    }

    override fun onBackPressed() { finishWithPosition(); super.onBackPressed() }
    override fun onStop() { if (!isFinishing) player.pause(); super.onStop() }
    override fun onDestroy() { h.removeCallbacksAndMessages(null); player.release(); super.onDestroy() }
}
