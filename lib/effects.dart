import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'perf.dart';

/// Premium : zoom très lent sur les grands visuels (la structure ne change pas quand l'effet est absent)
class KenBurns extends StatefulWidget {
  final Widget child;
  const KenBurns({super.key, required this.child});
  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    if (Perf.rich) _c = AnimationController(vsync: this, duration: const Duration(seconds: 22))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || MediaQuery.of(context).disableAnimations) return widget.child;
    return ScaleTransition(scale: Tween<double>(begin: 1.0, end: 1.09).animate(c), child: RepaintBoundary(child: widget.child));
  }
}

/// apparition en glissant ; [step] = rang dans la cascade (-1 = aucune animation)
class Appear extends StatelessWidget {
  final int step;
  final Widget child;
  const Appear({super.key, required this.step, required this.child});

  @override
  Widget build(BuildContext context) {
    final wait = step < 0 ? 0 : step * 55, total = 220 + wait;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: step < 0 ? 1.0 : 0.0, end: 1.0),
      duration: Duration(milliseconds: total),
      curve: Interval(wait / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: c)),
    );
  }
}

/// Premium : couleur dominante d'une affiche, pour le halo autour de la sélection
final Map<String, Color> _glows = {};

Future<Color?> posterColor(String url) async {
  if (url.isEmpty) return null;
  final known = _glows[url];
  if (known != null) return known;
  try {
    final stream = ResizeImage(CachedNetworkImageProvider(url), width: 12).resolve(ImageConfiguration.empty);
    final got = Completer<ImageInfo?>();
    final l = ImageStreamListener((i, _) {
      if (!got.isCompleted) got.complete(i);
    }, onError: (_, __) {
      if (!got.isCompleted) got.complete(null);
    });
    stream.addListener(l);
    final info = await got.future.timeout(const Duration(seconds: 4), onTimeout: () => null);
    stream.removeListener(l);
    final data = await info?.image.toByteData();
    info?.dispose();
    if (data == null) return null;
    var r = 0.0, g = 0.0, b = 0.0, sum = 0.0;
    for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
      final cr = data.getUint8(i), cg = data.getUint8(i + 1), cb = data.getUint8(i + 2);
      final hi = [cr, cg, cb].reduce((a, b) => a > b ? a : b), lo = [cr, cg, cb].reduce((a, b) => a < b ? a : b);
      final w = 1.0 + (hi - lo);      // les pixels colorés comptent plus que les gris
      r += cr * w;
      g += cg * w;
      b += cb * w;
      sum += w;
    }
    if (sum == 0) return null;
    final c = HSLColor.fromColor(Color.fromARGB(255, (r / sum).round(), (g / sum).round(), (b / sum).round()));
    final out = c.withLightness(c.lightness.clamp(0.45, 0.65)).withSaturation((c.saturation * 1.4).clamp(0.0, 1.0)).toColor();
    if (_glows.length > 300) _glows.clear();
    return _glows[url] = out;
  } catch (_) {
    return null;
  }
}
