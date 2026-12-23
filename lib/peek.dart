/// bande-annonce muette qui s'anime sur l'image de la fiche (réglage, désactivé par défaut)
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'journal.dart';
import 'trailer.dart';

/// 23/12 (revue) :
/// - aucune sortie son : la piste audio est coupée avant l'ouverture, libmpv n'ouvre pas la session audio
///   (sur iPhone, la musique en cours n'est plus interrompue par une vidéo pourtant muette) ;
/// - la vidéo est posée, invisible, dès que le lecteur existe, et n'apparaît en fondu qu'à la première image décodée
///   (avant : elle n'était posée qu'à la première position reçue, sans fondu, parfois sur une image noire) ;
/// - une seule lecture, puis retour en fondu à l'image fixe et lecteur libéré (avant : en boucle, sans fin) ;
/// - pause quand l'appli passe en arrière-plan ou qu'un autre écran passe devant, reprise au retour ;
/// - rien si l'utilisateur a demandé de réduire les animations ; flux 720p sans son (démarrage plus rapide, moins de données).
class TrailerPeek extends StatefulWidget {
  final String id;
  /// fondu vers le bas dessiné ici (faux quand l'écran qui l'accueille estompe déjà toute l'image)
  final bool fade;
  const TrailerPeek({super.key, required this.id, this.fade = true});
  @override
  State<TrailerPeek> createState() => _TrailerPeekState();
}

class _TrailerPeekState extends State<TrailerPeek> with WidgetsBindingObserver {
  Player? p;
  VideoController? c;
  Timer? wait, _out;
  StreamSubscription<bool>? _end;
  bool shown = false, front = true, fg = true, done = false, _reduce = false;

  /// la bande-annonce peut tourner : fiche au premier plan, appli visible, pas encore finie
  bool get _go => front && fg && !done;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    wait = Timer(const Duration(seconds: 2), _start);      // on laisse d'abord lire la fiche
  }

  Future<void> _start() async {
    if (!mounted || _reduce || done) return;
    try {
      final r = await Trailer.resolve(widget.id, maxH: 720, muted: true);
      if (r == null || !mounted || done) return;
      final pl = Player();
      p = pl;
      try {
        // pas de sortie son ni de piste audio : libmpv ne touche pas à la session audio de l'appareil
        await (pl.platform as dynamic).setProperty('ao', 'null');
        await (pl.platform as dynamic).setProperty('aid', 'no');
      } catch (e) {
        Journal.add('Bande-annonce sur la fiche : son', e);
      }
      await pl.setVolume(0);
      if (!mounted || done) return;
      final vc = VideoController(pl);
      _end = pl.stream.completed.listen((e) {
        if (e) _finish();
      });
      setState(() => c = vc);
      await pl.open(Media(r.$1, httpHeaders: r.$3.isEmpty ? null : {'User-Agent': r.$3}), play: _go);
      for (var i = 0; i < 6 && mounted && !done; i++) {
        try {
          await vc.waitUntilFirstFrameRendered.timeout(const Duration(seconds: 20));
          if (mounted && !done) setState(() => shown = true);
          return;
        } on TimeoutException {
          if (_go) break;      // l'image ne vient pas alors que rien ne la retient (pas en pause) : on abandonne
        }
      }
      _finish();
    } catch (e) {
      Journal.add('Bande-annonce sur la fiche', e);
    }
  }

  /// lecteur ou autre fiche par-dessus : pause ; retour : reprise
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    final now = ModalRoute.of(context)?.isCurrent ?? true;
    if (now == front) return;
    front = now;
    _apply();
  }

  /// appli en arrière-plan (écran verrouillé, autre appli, centre de contrôle) : pause ; retour : reprise
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final v = s == AppLifecycleState.resumed;
    if (v == fg) return;
    fg = v;
    _apply();
  }

  void _apply() {
    final pl = p;
    if (pl == null || done) return;
    _go ? pl.play() : pl.pause();
  }

  /// fin de la bande-annonce : fondu vers l'image fixe, puis la vidéo est retirée et le lecteur libéré
  void _finish() {
    if (done || !mounted) return;
    done = true;
    setState(() => shown = false);
    _out = Timer(const Duration(milliseconds: 750), () {
      if (!mounted) return;
      setState(() => c = null);
      WidgetsBinding.instance.addPostFrameCallback((_) => _release());
    });
  }

  void _release() {
    _end?.cancel();
    _end = null;
    final pl = p;
    p = null;
    pl?.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    wait?.cancel();
    _out?.cancel();
    _end?.cancel();
    p?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vc = c;
    if (vc == null) return const SizedBox.shrink();
    final Widget video = Video(controller: vc, fit: BoxFit.cover, controls: NoVideoControls, fill: Colors.transparent, wakelock: false, pauseUponEnteringBackgroundMode: false, resumeUponEnteringForegroundMode: false);
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: Duration(milliseconds: shown ? 700 : 600),
        curve: Curves.easeInOut,
        child: widget.fade
            ? ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.55, 1], colors: [Colors.black, Colors.transparent]).createShader(r),
                child: video,
              )
            : video,
      ),
    );
  }
}
