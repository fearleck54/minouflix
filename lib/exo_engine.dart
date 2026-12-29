import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'journal.dart';
import 'store.dart';
import 'package:media_kit/media_kit.dart' show AudioTrack, Media, PlayerLog, SubtitleTrack, Track, Tracks, VideoParams, VideoTrack;

/// Moteur de lecture Android (ExoPlayer) pour la télé (09/12) : il offre au lecteur MinouFlix la même surface que media_kit (état, flux, pistes),
/// pour que l'interface soit LA MÊME que sur iPhone. Le décodage et l'image restent côté Android (MinouEngine.kt).
class ExoState {
  Duration position = Duration.zero, duration = Duration.zero, buffer = Duration.zero;
  bool playing = false, buffering = true;
  int bps = 0;      // débit mesuré par le lecteur (bits par seconde)
  bool firstFrame = false;      // la première image est affichée
  int? width, height;
  Track track = const Track();
  Tracks tracks = const Tracks();
  double volume = 100;      // volume du lecteur (0-100), utilisé par AvEngine (gestes du téléphone)
}

class ExoStream {
  final positionC = StreamController<Duration>.broadcast();
  Stream<Duration> get position => positionC.stream;
  final durationC = StreamController<Duration>.broadcast();
  Stream<Duration> get duration => durationC.stream;
  final bufferC = StreamController<Duration>.broadcast();
  Stream<Duration> get buffer => bufferC.stream;
  final playingC = StreamController<bool>.broadcast();
  Stream<bool> get playing => playingC.stream;
  final bufferingC = StreamController<bool>.broadcast();
  Stream<bool> get buffering => bufferingC.stream;
  final completedC = StreamController<bool>.broadcast();
  Stream<bool> get completed => completedC.stream;
  final errorC = StreamController<String>.broadcast();
  Stream<String> get error => errorC.stream;
  final firstC = StreamController<bool>.broadcast();
  Stream<bool> get first => firstC.stream;
  final tracksC = StreamController<Tracks>.broadcast();
  Stream<Tracks> get tracks => tracksC.stream;
  final logC = StreamController<PlayerLog>.broadcast();
  Stream<PlayerLog> get log => logC.stream;
  final videoParamsC = StreamController<VideoParams>.broadcast();
  Stream<VideoParams> get videoParams => videoParamsC.stream;
}

/// remplace `player.platform` (propriétés mpv) : les réglages sans équivalent sont ignorés, les lectures répondent par des valeurs neutres
class ExoPlatform {
  ExoPlatform(this._e);
  final ExoEngine _e;

  Future<void> setProperty(String name, String value) async {
    switch (name) {
      case 'start':
        _e._start = value == 'none' ? 0 : ((double.tryParse(value) ?? 0) * 1000).round();
      case 'alang':
        _e._alang = value.split(',').where((x) => x.isNotEmpty).toList();
      case 'cache-secs':
        _e._buf = int.tryParse(value) ?? _e._buf;
      case 'audio-delay':
        _e._delay = double.tryParse(value) ?? 0;
        await _e._send('delay', {'ms': (_e._delay * 1000).round()});
      case 'af':
        _e._af = value;
        // « lavfi=[equalizer=f=45:t=q:w=0.7:g=-10,…] » : fréquences et gains repris par l'égaliseur Android
        final bands = [
          for (final m in RegExp(r'f=(\d+(?:\.\d+)?):t=q:w=[\d.]+:g=(-?[\d.]+)').allMatches(value)) [double.parse(m.group(1)!), double.parse(m.group(2)!)],
        ];
        await _e._send('eq', {'bands': bands});
    }
  }

  Future<String> getProperty(String name) async {
    switch (name) {
      case 'container-fps':
      case 'estimated-vf-fps':
        return _e._fps > 0 ? '${_e._fps}' : '24';
      case 'audio-delay':
        return '${_e._delay}';
      case 'aid':
        return _e.state.track.audio.id;
      case 'audio-out-params/channels':
        return 'stereo';
      case 'af':
        return _e._af;
      case 'video-bitrate':
        return '${(await ExoEngine._stats())['vbr'] ?? -1}'.replaceFirst('-1', '');
      case 'audio-bitrate':
        return '${(await ExoEngine._stats())['abr'] ?? -1}'.replaceFirst('-1', '');
      case 'cache-speed':
        return '${((await ExoEngine._stats())['net'] as num? ?? 0) ~/ 8}';      // débit reçu estimé (octets / s)
      case 'decoder-frame-drop-count':
        return '${(await ExoEngine._stats())['dec'] ?? 0}';
      case 'frame-drop-count':
        return '${(await ExoEngine._stats())['drop'] ?? 0}';
      case 'hwdec-current':
        final m = '${(await ExoEngine._stats())['mime'] ?? ''}';
        return m.isEmpty ? '' : '${m.replaceFirst('video/', '')} (matériel)';
      default:
        return '';
    }
  }

  Future<void> command(List<String> args) async {}
}

class ExoEngine {
  static const _ch = MethodChannel('minou/exo2');
  static Map<String, dynamic> _st = {};
  static int _stT = 0;
  /// statistiques de lecture (débits, images perdues, codec), relues au plus toutes les 0,7 s
  static Future<Map<String, dynamic>> _stats() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _stT < 700) return _st;
    try {
      _st = Map<String, dynamic>.from(await _ch.invokeMethod('stats') as Map);
    } catch (_) {
      _st = {};
    }
    _stT = now;
    return _st;
  }

  /// largeur maximale que l'écran sait afficher (0 = inconnue)
  static Future<int> displayW() async {
    if (!usable) return 0;
    try {
      final m = await _ch.invokeMethod('display') as Map;
      return (m['w'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// ExoPlayer existe sur cet appareil (Android). Un échec sur un fichier ne coupe plus ExoPlayer pour les autres : voir `prefersMpv`.
  static bool get usable => !kIsWeb && Platform.isAndroid;

  // ---- choix automatique du lecteur selon le fichier ----
  /// formats anciens qu'ExoPlayer lit mal (index à la fin du fichier, plusieurs connexions) : lus directement par mpv
  // 25/12 : l'AVI passe par ExoPlayer (image calée sur le son ; mpv la laissait prendre de l'avance), repli sur mpv s'il échoue
  static const legacyExt = {'wmv', 'mpg', 'mpeg', 'flv', 'asf', 'divx', 'vob', 'rm', 'rmvb', 'ogm', 'xvid'};

  /// extension d'une adresse de flux (sans paramètres ni ancre), en minuscules ; vide si absente
  static String extOf(String url) {
    final u = Uri.tryParse(url);
    final seg = (u != null && u.pathSegments.isNotEmpty) ? u.pathSegments.last : url.split('?').first.split('/').last;
    final i = seg.lastIndexOf('.');
    return i < 0 || i == seg.length - 1 ? '' : seg.substring(i + 1).toLowerCase();
  }

  /// clé d'un fichier SANS identifiants : « series/366028.avi » (les adresses IPTV contiennent l'identifiant et le mot de passe de l'abonnement)
  static String fileKey(String url) {
    final u = Uri.tryParse(url);
    final seg = u?.pathSegments ?? const <String>[];
    if (seg.length >= 2 && const {'movie', 'series', 'live'}.contains(seg.first)) return '${seg.first}/${seg.last}';
    var h = 0x811c9dc5;
    for (final c in (u == null ? url : '${u.host}${u.path}').codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7fffffff;
    }
    return 'u$h';
  }

  /// fichiers sur lesquels ExoPlayer a échoué : « clé@jour », réessayé après 7 jours (une panne passagère ne condamne pas le fichier)
  static Map<String, int>? _bad;
  static Map<String, int> get _badMap {
    final m = <String, int>{};
    final today = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
    for (final e in Store.str('exo_bad').split(',')) {
      final i = e.lastIndexOf('@');
      if (i <= 0) continue;
      final d = int.tryParse(e.substring(i + 1)) ?? 0;
      if (today - d < 7) m[e.substring(0, i)] = d;
    }
    return _bad ??= m;
  }

  static void markBad(String url) {
    final m = _badMap;
    m[fileKey(url)] = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
    while (m.length > 200) {
      m.remove(m.keys.first);
    }
    Store.setStr('exo_bad', [for (final e in m.entries) '${e.key}@${e.value}'].join(','));
  }

  /// ce fichier doit-il être lu par mpv ? (format ancien, ou ExoPlayer a déjà échoué dessus récemment)
  static bool prefersMpv(String url) => legacyExt.contains(extOf(url)) || _badMap.containsKey(fileKey(url));

  /// flux déjà préparé en coulisse pendant que la fiche est affichée (le lecteur le reprend tel quel)
  static String? warmUrl;
  static Future<void> prewarm(String url, int startMs, {required String ua, required int buf, required List<String> alang, bool match = false}) async {
    if (!usable) return;
    warmUrl = url;
    try {
      await _ch.invokeMethod('prewarm', {'url': url, 'ua': ua, 'buf': buf, 'start': startMs, 'alang': alang, 'match': match});
    } catch (_) {
      warmUrl = null;
    }
  }

  static Future<void> cancelWarm() async {
    if (warmUrl == null) return;
    warmUrl = null;
    try {
      await _ch.invokeMethod('cancelWarm');
    } catch (_) {}
  }

  final ExoState state = ExoState();
  final ExoStream stream = ExoStream();
  final ValueNotifier<String> subtitle = ValueNotifier('');
  /// voile noir tant que la 1re image n'est pas à l'écran : au clic sur Lecture on voit tout de suite un écran noir (et le titre), jamais la fiche du film
  final ValueNotifier<bool> covered = ValueNotifier(true);
  int _from = 0;
  late final ExoPlatform platform = ExoPlatform(this);
  final String ua;
  final bool match;      // réglage « Adapter la fréquence de l'écran »
  int _buf, _start = 0;
  List<String> _alang = const ['fre', 'fra', 'fr'];
  double _delay = 0, _fps = 0;
  String _af = '';
  bool _gone = false;
  List<(int, int, String)> _ext = const [];      // sous-titres téléchargés : début, fin (ms), texte
  bool _extOn = false;
  int _extI = 0;
  double aspect = 16 / 9;
  final ValueNotifier<double> aspectN = ValueNotifier(16 / 9);

  /// canal du moteur natif : ExoPlayer (Android) par défaut, AVPlayer pour `AvEngine` (iPhone)
  final MethodChannel _c;

  ExoEngine({required int buf, required this.ua, this.match = false, MethodChannel? channel})
      : _buf = buf,
        _c = channel ?? _ch {
    _c.setMethodCallHandler(_on);
  }

  Future<void> open(Media m) async {
    state.position = Duration.zero;
    state.duration = Duration.zero;
    state.buffer = Duration.zero;
    state.buffering = true;
    state.firstFrame = false;
    state.tracks = const Tracks();
    state.track = const Track();
    subtitle.value = '';
    var u = m.uri;
    final w = warmUrl;
    if (w != null && w != u && Media(w).uri == u) u = w;      // media_kit réécrit l'adresse ; on garde celle du préchauffage pour que le lecteur déjà prêt soit reconnu
    await _c.invokeMethod('open', {'url': u, 'ua': ua, 'buf': _buf, 'start': _start, 'alang': _alang, 'match': match});
  }

  Future<void> _send(String m, Map<String, Object?> a) async {
    try {
      await _c.invokeMethod(m, a);
    } catch (_) {}
  }

  Future<void> play() => _c.invokeMethod('play');
  Future<void> pause() => _c.invokeMethod('pause');
  Future<void> playOrPause() => state.playing ? pause() : play();
  Future<void> seek(Duration d) {
    state.position = d;
    stream.positionC.add(d);
    return _c.invokeMethod('seek', {'ms': d.inMilliseconds});
  }

  Future<void> setRate(double v) => _c.invokeMethod('rate', {'v': v});

  Future<void> setAudioTrack(AudioTrack t) async {
    if (t.id == 'auto' || t.id == 'no') return;
    state.track = Track(audio: t, subtitle: state.track.subtitle);
    await _c.invokeMethod('audio', {'id': t.id});
  }

  Future<void> setSubtitleTrack(SubtitleTrack t) async {
    if (t.data) {      // sous-titre téléchargé (SRT / WebVTT) : lu ici et dessiné par Flutter, les pistes du fichier sont coupées
      _ext = _parseSubs(t.id);
      _extOn = _ext.isNotEmpty;
      _extI = 0;
      subtitle.value = '';
      state.track = Track(audio: state.track.audio, subtitle: t);
      await _c.invokeMethod('sub', {'id': 'no'});
      return;
    }
    _extOn = false;
    state.track = Track(audio: state.track.audio, subtitle: t.id == 'auto' ? SubtitleTrack.no() : t);
    if (t.id == 'no' || t.id == 'auto') subtitle.value = '';
    await _c.invokeMethod('sub', {'id': t.id == 'auto' ? 'no' : t.id});
  }

  Future<Map?> stats() async {
    try {
      return await _c.invokeMethod<Map>('stats');
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() async {
    if (_gone) return;
    _gone = true;
    _c.setMethodCallHandler(null);
    try {
      await _c.invokeMethod('dispose');
    } catch (_) {}
    for (final c in [stream.firstC, stream.positionC, stream.durationC, stream.bufferC, stream.playingC, stream.bufferingC, stream.completedC, stream.errorC, stream.tracksC, stream.logC, stream.videoParamsC]) {
      c.close();
    }
  }

  void _showExt(int ms) {
    if (_extI >= _ext.length || ms < _ext[_extI].$1) _extI = 0;      // retour en arrière : on repart du début
    while (_extI < _ext.length - 1 && ms >= _ext[_extI].$2 && ms >= _ext[_extI + 1].$1) {
      _extI++;
    }
    final c = _ext[_extI];
    final t = ms >= c.$1 && ms < c.$2 ? c.$3 : '';
    if (subtitle.value != t) subtitle.value = t;
  }

  /// SRT ou WebVTT -> liste (début, fin, texte) ; balises et codes de position retirés
  static List<(int, int, String)> _parseSubs(String raw) {
    final out = <(int, int, String)>[];
    final re = RegExp(r'(?:(\d+):)?(\d{1,2}):(\d{2})[,.](\d{1,3})\s*-->\s*(?:(\d+):)?(\d{1,2}):(\d{2})[,.](\d{1,3})[^\n]*\n((?:.+\n?)*)');
    int ms(String? h, String m, String s, String f) => ((int.tryParse(h ?? '0') ?? 0) * 3600 + int.parse(m) * 60 + int.parse(s)) * 1000 + int.parse(f.padRight(3, '0'));
    for (final m in re.allMatches(raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n'))) {
      final txt = m.group(9)!.replaceAll(RegExp(r'<[^>]*>|\{\\[^}]*\}'), '').trim();
      if (txt.isEmpty) continue;
      out.add((ms(m.group(1), m.group(2)!, m.group(3)!, m.group(4)!), ms(m.group(5), m.group(6)!, m.group(7)!, m.group(8)!), txt));
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out;
  }

  Future<dynamic> _on(MethodCall c) async {
    if (_gone || c.method != 'ev' || c.arguments is! Map) return;
    final m = c.arguments as Map;
    switch (m['t']) {
      case 'bw':
        state.bps = (m['bps'] as num?)?.toInt() ?? 0;
        break;
      case 'p':
        final pos = Duration(milliseconds: (m['pos'] as num).toInt());
        final dur = Duration(milliseconds: (m['dur'] as num).toInt());
        final buf = Duration(milliseconds: (m['buf'] as num).toInt());
        final play = m['play'] == true, wait = m['wait'] == true;
        if (pos != state.position) {
          state.position = pos;
          stream.positionC.add(pos);
          if (_extOn) _showExt(pos.inMilliseconds);
        }
        if (dur != state.duration) {
          state.duration = dur;
          stream.durationC.add(dur);
        }
        if (buf != state.buffer) {
          state.buffer = buf;
          stream.bufferC.add(buf);
        }
        if (covered.value && play && !wait && pos.inMilliseconds - _from > 500) covered.value = false;      // la lecture avance : l'image est là
        if (play != state.playing) {
          state.playing = play;
          stream.playingC.add(play);
        }
        if (wait != state.buffering) {
          state.buffering = wait;
          stream.bufferingC.add(wait);
        }
      case 'first':
        state.firstFrame = true;
        if (!stream.firstC.isClosed) stream.firstC.add(true);
        Timer(const Duration(milliseconds: 150), () => covered.value = false);
      case 'done':
        stream.completedC.add(true);
      case 'err':
        stream.errorC.add('${m['msg']}');
      case 'size':
        final w = (m['w'] as num).toInt(), h = (m['h'] as num).toInt();
        state.width = w;
        state.height = h;
        _fps = (m['fps'] as num?)?.toDouble() ?? _fps;
        stream.videoParamsC.add(VideoParams(w: w, h: h));
      case 'sub':
        subtitle.value = '${m['text']}';
      case 'tracks':
        _fps = (m['fps'] as num?)?.toDouble() ?? _fps;
        final a = <AudioTrack>[AudioTrack.auto(), AudioTrack.no()];
        for (final x in (m['a'] as List)) {
          x as Map;
          a.add(AudioTrack('${x['id']}', x['title'] as String?, x['lang'] as String?, codec: x['codec'] as String?, audiochannels: (x['ch'] as num?)?.toInt()));
        }
        final s = <SubtitleTrack>[SubtitleTrack.auto(), SubtitleTrack.no()];
        for (final x in (m['s'] as List)) {
          x as Map;
          s.add(SubtitleTrack('${x['id']}', x['title'] as String?, x['lang'] as String?));
        }
        final aSel = a.where((x) => x.id == m['aSel']).firstOrNull ?? AudioTrack.auto();
        final sSel = s.where((x) => x.id == m['sSel']).firstOrNull ?? SubtitleTrack.no();
        state.tracks = Tracks(video: const [VideoTrack('auto', null, null), VideoTrack('no', null, null)], audio: a, subtitle: s);
        state.track = Track(audio: aSel, subtitle: sSel);
        stream.tracksC.add(state.tracks);
    }
  }
}

/// l'image (SurfaceView Android : HDR et cadence d'origine, bandes noires incluses) et les sous-titres texte, dessinés par Flutter
class ExoVideo extends StatelessWidget {
  final ExoEngine engine;
  const ExoVideo({super.key, required this.engine});

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Colors.black),
        PlatformViewLink(
          viewType: 'minou/exoview',
          surfaceFactory: (ctx, controller) => AndroidViewSurface(
            controller: controller as AndroidViewController,
            gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
            hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          ),
          onCreatePlatformView: (params) => PlatformViewsService.initExpensiveAndroidView(
            id: params.id,
            viewType: 'minou/exoview',
            layoutDirection: TextDirection.ltr,
            creationParamsCodec: const StandardMessageCodec(),
            onFocus: () => params.onFocusChanged(true),
          )
            ..addOnPlatformViewCreatedListener((id) {
              Journal.add('Lecteur : vue vidéo prête');
              params.onPlatformViewCreated(id);
            })
            ..create(),
        ),
        IgnorePointer(
          child: ValueListenableBuilder<bool>(
            valueListenable: engine.covered,
            builder: (_, c, __) => AnimatedOpacity(opacity: c ? 1 : 0, duration: Duration(milliseconds: c ? 0 : 250), child: const SizedBox.expand(child: ColoredBox(color: Colors.black))),
          ),
        ),
        IgnorePointer(
          child: ValueListenableBuilder<String>(
            valueListenable: engine.subtitle,
            builder: (_, t, __) => t.trim().isEmpty
                ? const SizedBox.shrink()
                : Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(80, 0, 80, MediaQuery.sizeOf(context).height * 0.09),
                      child: Text(
                        t.trim(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: MediaQuery.sizeOf(context).height * 0.052,
                          height: 1.22,
                          fontWeight: FontWeight.w600,
                          shadows: const [Shadow(color: Colors.black, blurRadius: 5), Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 1.5)), Shadow(color: Colors.black, blurRadius: 9)],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ]);
}

/// Lecteur d'Apple (AVPlayer) sur iPhone, pour les directs HLS (.m3u8) seulement (29/12) : iOS interdit à mpv de dessiner en arrière-plan,
/// seul AVPlayer a droit à la mini-fenêtre (Picture in Picture). Même surface qu'ExoEngine : l'interface du lecteur ne change pas.
/// Code natif : packages/minou_av (iOS). Tout autre cas (film, format non HLS, échec) reste sur mpv.
class AvEngine extends ExoEngine {
  static const _av = MethodChannel('minou/av');
  static int _seq = 0;
  static AvEngine? _owner;      // dernier moteur créé : lui seul reçoit les événements du lecteur natif
  /// AVPlayer existe sur cet appareil (iPhone / iPad)
  static bool get usable => !kIsWeb && Platform.isIOS;
  /// format que l'on confie à AVPlayer : HLS uniquement (MKV, AVI, TS brut… restent sur mpv)
  static bool supports(String url) => url.startsWith('http') && ExoEngine.extOf(url) == 'm3u8';

  final int id = ++_seq;
  final bool bg;      // réglage « écoute écran verrouillé » (bg_audio)
  /// mini-fenêtre fermée pendant que l'appli est quittée : le flux a été libéré (abonnements à un écran), à rouvrir au retour
  bool released = false;
  final ValueNotifier<bool> pip = ValueNotifier(false);

  AvEngine({required super.buf, required super.ua, required this.bg}) : super(channel: _av) {
    _owner = this;
  }

  @override
  Future<void> open(Media m) async {
    released = false;
    state.position = Duration.zero;
    state.duration = Duration.zero;
    state.buffer = Duration.zero;
    state.buffering = true;
    state.firstFrame = false;
    covered.value = true;
    _owner = this;
    _c.setMethodCallHandler(_on);
    await _c.invokeMethod('open', {'url': m.uri, 'ua': ua, 'buf': _buf, 'start': _start, 'bg': bg, 'id': id});
  }

  /// ferme le flux (une seule connexion à la fois)
  Future<void> stop() => _send('stop', {'id': id});

  Future<void> setVolume(double v) async {
    state.volume = v;
    await _send('volume', {'v': (v / 100).clamp(0.0, 1.0)});
  }

  Future<void> setFill(bool on) => _send('fill', {'on': on});

  /// ouvre la mini-fenêtre ; false si iOS la refuse pour le moment (image pas encore prête, réglage désactivé…)
  Future<bool> startPip() async {
    try {
      return (await _c.invokeMethod<bool>('pip')) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    if (_gone) return;
    _gone = true;
    final mine = identical(_owner, this);
    if (mine) {
      _owner = null;
      _c.setMethodCallHandler(null);
    }
    try {
      await _c.invokeMethod('dispose', {'id': id});      // le natif ne ferme que le flux ouvert par CE moteur
    } catch (_) {}
    for (final c in [stream.firstC, stream.positionC, stream.durationC, stream.bufferC, stream.playingC, stream.bufferingC, stream.completedC, stream.errorC, stream.tracksC, stream.logC, stream.videoParamsC]) {
      c.close();
    }
  }

  @override
  Future<dynamic> _on(MethodCall c) async {
    if (_gone || c.method != 'ev' || c.arguments is! Map) return;
    final m = c.arguments as Map;
    if (m['id'] != null && m['id'] != id) return;      // événement d'un flux précédent
    switch (m['t']) {
      case 'pip':
        pip.value = m['on'] == true;
        return;
      case 'released':
        released = true;
        if (state.playing) {
          state.playing = false;
          stream.playingC.add(false);
        }
        return;
    }
    return super._on(c);
  }
}

/// image d'AVPlayer (vue iOS native) ; mêmes voile noir de démarrage que l'image ExoPlayer
class AvVideo extends StatefulWidget {
  final AvEngine engine;
  final bool fill;      // pincer pour remplir l'écran
  const AvVideo({super.key, required this.engine, this.fill = false});

  @override
  State<AvVideo> createState() => _AvVideoState();
}

class _AvVideoState extends State<AvVideo> {
  @override
  void didUpdateWidget(AvVideo old) {
    super.didUpdateWidget(old);
    if (old.fill != widget.fill) widget.engine.setFill(widget.fill);
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Colors.black),
        UiKitView(
          viewType: 'minou/avview',
          creationParams: {'fill': widget.fill},
          creationParamsCodec: const StandardMessageCodec(),
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        ),
        IgnorePointer(
          child: ValueListenableBuilder<bool>(
            valueListenable: widget.engine.covered,
            builder: (_, c, __) => AnimatedOpacity(opacity: c ? 1 : 0, duration: Duration(milliseconds: c ? 0 : 250), child: const SizedBox.expand(child: ColoredBox(color: Colors.black))),
          ),
        ),
      ]);
}
