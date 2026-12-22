/// bande-annonce muette qui s'anime sur l'image de la fiche (réglage, désactivé par défaut)
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'journal.dart';
import 'trailer.dart';

class TrailerPeek extends StatefulWidget {
  final String id;
  const TrailerPeek({super.key, required this.id});
  @override
  State<TrailerPeek> createState() => _TrailerPeekState();
}

class _TrailerPeekState extends State<TrailerPeek> {
  Player? p;
  VideoController? c;
  Timer? wait;
  StreamSubscription<Duration>? sub;
  bool shown = false, front = true;

  @override
  void initState() {
    super.initState();
    // on laisse d'abord lire la fiche
    wait = Timer(const Duration(seconds: 2), _start);
  }

  Future<void> _start() async {
    try {
      final r = await Trailer.resolve(widget.id);
      if (r == null || !mounted) return;
      final pl = Player();
      p = pl;
      c = VideoController(pl);
      await pl.setVolume(0);
      await pl.setPlaylistMode(PlaylistMode.single);
      if (!mounted) return;
      sub = pl.stream.position.listen((d) {
        if (!shown && d > Duration.zero && mounted) setState(() => shown = true);
      });
      await pl.open(Media(r.$1, httpHeaders: r.$3.isEmpty ? null : {'User-Agent': r.$3}), play: front);
    } catch (e) {
      Journal.add('Bande-annonce sur la fiche', e);
    }
  }

  /// lecteur ou autre fiche par-dessus : pause
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = ModalRoute.of(context)?.isCurrent ?? true;
    if (now == front) return;
    front = now;
    now ? p?.play() : p?.pause();
  }

  @override
  void dispose() {
    wait?.cancel();
    sub?.cancel();
    p?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => c == null
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: const Duration(milliseconds: 600),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.55, 1], colors: [Colors.black, Colors.transparent]).createShader(r),
              child: Video(controller: c!, fit: BoxFit.cover, controls: NoVideoControls, fill: Colors.transparent),
            ),
          ),
        );
}
