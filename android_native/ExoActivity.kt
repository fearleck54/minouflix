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
    private val topSync = object : Runnable {
        override fun run() {
            val on = (!live && view.isControllerFullyVisible) || System.currentTimeMillis() < flashUntil
            topBar.visibility = if (on) View.VISIBLE else View.GONE
            h.postDelayed(this, 250)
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
            useController = !live
            controllerShowTimeoutMs = 4000
            setShowBuffering(PlayerView.SHOW_BUFFERING_WHEN_PLAYING)
            setBackgroundColor(Color.BLACK)
            setShowRewindButton(false); setShowFastForwardButton(false); setShowNextButton(false); setShowPreviousButton(false)
        }
        for (id in intArrayOf(androidx.media3.ui.R.id.exo_settings, androidx.media3.ui.R.id.exo_subtitle)) view.findViewById<View>(id)?.visibility = View.GONE
        view.findViewById<DefaultTimeBar>(androidx.media3.ui.R.id.exo_progress)?.apply {
            setPlayedColor(Color.WHITE); setScrubberColor(Color.WHITE); setBufferedColor(Color.parseColor("#66FFFFFF")); setUnplayedColor(Color.parseColor("#2EFFFFFF"))
        }
        label = TextView(this).apply {
            setTextColor(Color.WHITE); textSize = 22f; setPadding(36, 18, 36, 18)
            setBackgroundColor(Color.parseColor("#AA000000"))
        }
        nextLabel = TextView(this).apply {
            setTextColor(Color.WHITE); textSize = 20f; setPadding(40, 22, 40, 22); visibility = View.GONE
            setBackgroundColor(Color.parseColor("#D9101420"))
        }
        titleTv = TextView(this).apply { setTextColor(Color.WHITE); textSize = 24f; typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL); maxLines = 1 }
        subTv = TextView(this).apply { setTextColor(Color.parseColor("#B8C0CF")); textSize = 16f; maxLines = 1 }
        trackBtn = TextView(this).apply {
            text = "Audio · Sous-titres"; setTextColor(Color.WHITE); textSize = 16f; setPadding(px(20), px(11), px(20), px(11))
            isFocusable = true; isClickable = true
            background = pill(Color.parseColor("#33FFFFFF"))
            setOnFocusChangeListener { _, f -> background = pill(if (f) Color.WHITE else Color.parseColor("#33FFFFFF")); setTextColor(if (f) Color.parseColor("#06080D") else Color.WHITE) }
            setOnClickListener { openTracks() }
            visibility = if (live) View.GONE else View.VISIBLE
        }
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; addView(titleTv); addView(subTv) }
        topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(px(44), px(28), px(44), px(46))
            background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.parseColor("#B3000000"), Color.TRANSPARENT))
            addView(col, LinearLayout.LayoutParams(0, -2, 1f)); addView(trackBtn)
            visibility = View.GONE
        }
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
            addView(view, FrameLayout.LayoutParams(-1, -1))
            addView(topBar, FrameLayout.LayoutParams(-1, -2, Gravity.TOP))
            addView(label, FrameLayout.LayoutParams(-2, -2, Gravity.BOTTOM or Gravity.START).apply { setMargins(48, 0, 0, 48) })
            addView(nextLabel, FrameLayout.LayoutParams(-2, -2, Gravity.BOTTOM or Gravity.END).apply { setMargins(0, 0, 48, 120) })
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
        flashUntil = System.currentTimeMillis() + 3500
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
            orientation = LinearLayout.VERTICAL; setPadding(px(26), px(20), px(26), px(26))
            background = GradientDrawable().apply { cornerRadius = px(26).toFloat(); setColor(Color.parseColor("#F2101420")) }
        }
        var first: View? = null
        fun head(t: String) { box.addView(TextView(this).apply { text = t.uppercase(); setTextColor(Color.parseColor("#8E98AB")); textSize = 13f; letterSpacing = 0.08f; setPadding(px(8), px(16), 0, px(8)) }) }
        fun note(t: String) { box.addView(TextView(this).apply { text = t; setTextColor(Color.parseColor("#8E98AB")); textSize = 15f; setPadding(px(8), px(4), 0, px(8)) }) }
        fun row(t: String, on: Boolean, pick: () -> Unit) {
            val r = TextView(this).apply {
                text = (if (on) "✓   " else "      ") + t; textSize = 18f; setTextColor(Color.WHITE); setPadding(px(18), px(13), px(18), px(13))
                isFocusable = true; isClickable = true; background = pill(if (on) Color.parseColor("#26FFFFFF") else Color.TRANSPARENT)
                setOnFocusChangeListener { _, f -> background = pill(if (f) Color.WHITE else if (on) Color.parseColor("#26FFFFFF") else Color.TRANSPARENT); setTextColor(if (f) Color.parseColor("#06080D") else Color.WHITE) }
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
