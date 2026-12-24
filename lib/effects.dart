import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;

import 'perf.dart';
import 'tmdb.dart' show Fiche, tmImg;
import 'ui.dart' show Text, T, kMut, isDarkLogo, knownDarkLogo;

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
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Perf.rich || MediaQuery.of(context).disableAnimations) {
      _c?.stop();
      return widget.child;
    }
    final c = _c ??= AnimationController(vsync: this, duration: const Duration(seconds: 22));
    if (!c.isAnimating) c.repeat(reverse: true);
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

/// Premium : apparition en glissant qui part quand [on] devient vrai (contenu chargé après coup) ; [step] = rang dans la cascade.
/// La structure ne change pas pendant l'animation : rien n'est recréé, la sélection reste où elle est.
class Rise extends StatelessWidget {
  final bool on;
  final int step;
  final Widget child;
  const Rise({super.key, required this.on, this.step = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final wait = step * 70, total = 320 + wait;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: on ? 1.0 : 0.0),
      duration: Duration(milliseconds: on ? total : 0),
      curve: Interval(wait / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: c)),      // toujours la même structure : un bouton sélectionné n'est jamais recréé
    );
  }
}

/// Premium : lueur à la couleur de l'image affichée (comme les grands services qui reprennent les couleurs de l'affiche) ;
/// un simple dégradé du haut vers le bas, qui change de couleur en fondu
class AmbientWash extends StatefulWidget {
  final String url;
  final double strength;
  const AmbientWash({super.key, required this.url, this.strength = 0.3});
  @override
  State<AmbientWash> createState() => _AmbientWashState();
}

class _AmbientWashState extends State<AmbientWash> {
  Color? c;

  void _load() {
    final u = widget.url;
    posterColor(u).then((v) {
      if (mounted && v != null && u == widget.url && v != c) setState(() => c = v);
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AmbientWash old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _load();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: c ?? const Color(0x00000000)),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOut,
            builder: (_, col, __) => col == null || col.a <= 0.01
                ? const SizedBox.expand()
                : DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .45, .85], colors: [col.withValues(alpha: widget.strength * col.a), col.withValues(alpha: widget.strength * col.a * 0.35), col.withValues(alpha: 0)]),
                    ),
                    child: const SizedBox.expand(),
                  ),
          ),
        ),
      );
}

/// Premium (téléphone) : l'image d'en-tête défile moins vite que la page (effet de profondeur) ; sans liste verticale : rien ne change
class ScrollParallax extends StatelessWidget {
  final Widget child;
  final double factor;
  const ScrollParallax({super.key, required this.child, this.factor = 0.4});

  @override
  Widget build(BuildContext context) {
    final sc = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (sc == null || MediaQuery.of(context).disableAnimations) return child;
    return Flow(clipBehavior: Clip.hardEdge, delegate: _ParallaxDelegate(sc, context, factor), children: [RepaintBoundary(child: child)]);
  }
}

class _ParallaxDelegate extends FlowDelegate {
  final ScrollableState sc;
  final BuildContext item;
  final double factor;
  _ParallaxDelegate(this.sc, this.item, this.factor) : super(repaint: sc.position);

  @override
  void paintChildren(FlowPaintingContext context) {
    var dy = 0.0;
    final vp = sc.context.findRenderObject(), me = item.findRenderObject();
    if (vp is RenderBox && me is RenderBox && vp.attached && me.attached) {
      // l'en-tête est passé au-dessus du haut de la liste : l'image redescend d'une partie du chemin
      final top = me.localToGlobal(Offset.zero, ancestor: vp).dy;
      if (top < 0) dy = (-top * factor).clamp(0.0, context.size.height);
    }
    context.paintChild(0, transform: Matrix4.translationValues(0, dy, 0));
  }

  @override
  bool shouldRepaint(_ParallaxDelegate old) => old.sc != sc || old.factor != factor || old.item != item;
}

/// Premium : écran de pause des grands services — quelques secondes après une pause, commandes masquées, l'image s'assombrit à gauche
/// et le titre (logo), puis le résumé, apparaissent. Purement décoratif : ni focus ni toucher, la première touche le fait disparaître.
class PauseScreen extends StatefulWidget {
  final Stream<bool> playing;
  final bool initial;
  /// vrai quand rien d'autre n'est affiché (commandes masquées, aucun message)
  final bool idle;
  /// lu au moment d'apparaître (ex. : la lecture a vraiment commencé, pas de chargement en cours)
  final bool Function() ready;
  final String title;
  final Future<Fiche?>? fiche;
  final Duration delay;
  const PauseScreen({super.key, required this.playing, required this.initial, required this.idle, required this.ready, required this.title, this.fiche, this.delay = const Duration(seconds: 6)});
  @override
  State<PauseScreen> createState() => _PauseScreenState();
}

class _PauseScreenState extends State<PauseScreen> {
  StreamSubscription<bool>? _sub;
  late bool _playing = widget.initial;
  Timer? _t;
  bool _on = false, _ever = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.playing.listen((p) {
      _playing = p;
      _arm(true);
    });
    _arm(false);
  }

  @override
  void didUpdateWidget(PauseScreen old) {
    super.didUpdateWidget(old);
    _arm(false);      // la construction suit : pas de setState ici
  }

  void _arm(bool notify) {
    if (_playing || !widget.idle) {
      _t?.cancel();
      _t = null;
      if (_on) {
        _on = false;
        if (notify && mounted) setState(() {});
      }
      return;
    }
    if (_on || _t != null) return;
    _t = Timer(widget.delay, () {
      _t = null;
      if (!mounted || _playing || !widget.idle) return;
      if (!widget.ready()) {
        _arm(true);      // pas encore prêt (chargement) : on réessaie plus tard
        return;
      }
      if (_ever) {
        setState(() => _on = true);
        return;
      }
      // première fois : construit à opacité nulle, puis fondu à l'image suivante
      setState(() => _ever = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_playing && widget.idle) setState(() => _on = true);
      });
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ever) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width;
    final tv = Device.tv;
    return IgnorePointer(
        child: AnimatedOpacity(
          opacity: _on ? 1 : 0,
          duration: Duration(milliseconds: _on ? 900 : 180),
          curve: Curves.easeOut,
          child: Stack(fit: StackFit.expand, children: [
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, stops: [0, .45, .8], colors: [Color(0xE6000000), Color(0x99000000), Color(0x33000000)]))),
            Positioned(
              left: tv ? 64 : 28,
              top: 0,
              bottom: 0,
              width: w * (tv ? 0.46 : 0.62),
              child: FutureBuilder<Fiche?>(
                future: widget.fiche,
                builder: (_, s) {
                  final f = s.data;
                  final name = f != null && f.title.isNotEmpty ? f.title : widget.title;
                  final logo = f != null && f.logo.isNotEmpty ? tmImg(f.logo, 'w500') : '';
                  final big = Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(tv ? 40 : 30, w: 850, ls: -0.03, h: 1.05));
                  return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Tu regardes', style: T(tv ? 17 : 14, w: 600, color: kMut)),
                    const SizedBox(height: 10),
                    if (logo.isEmpty)
                      big
                    else
                      FutureBuilder<bool>(
                        future: isDarkLogo(logo),
                        initialData: knownDarkLogo(logo),
                        builder: (_, d) {
                          if (!d.hasData) return SizedBox(height: tv ? 90 : 64);
                          Widget im = CachedNetworkImage(imageUrl: logo, height: tv ? 90 : 64, memCacheHeight: ((tv ? 90 : 64) * MediaQuery.devicePixelRatioOf(context)).round(), fit: BoxFit.contain, alignment: Alignment.centerLeft, errorWidget: (_, __, ___) => big);
                          if (d.data == true) im = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: im);
                          return im;
                        },
                      ),
                    if (name != widget.title) ...[const SizedBox(height: 10), Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(tv ? 19 : 15, w: 650, color: const Color(0xE6FFFFFF)))],
                    if (f != null && f.plot.isNotEmpty) ...[const SizedBox(height: 12), Text(f.plot, maxLines: tv ? 4 : 3, overflow: TextOverflow.ellipsis, style: T(tv ? 17 : 14, color: const Color(0xFFDFE5F0), h: 1.4))],
                    const SizedBox(height: 16),
                    Text('En pause', style: T(tv ? 15 : 13, w: 700, color: kMut)),
                  ]);
                },
              ),
            ),
          ]),
        ),
    );
  }
}

/// reflet de lumière qui traverse une fois l'affiche sélectionnée (éclairage des affiches façon Apple TV), puis disparaît
class Sheen extends StatelessWidget {
  const Sheen({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 950),
        curve: const Interval(0.15, 1, curve: Curves.easeInOutCubic),
        builder: (_, v, __) {
          if (v >= 1) return const SizedBox.shrink();
          final m = -1.7 + 3.4 * v;      // milieu du reflet, du coin haut gauche au coin bas droit
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment(m - 1, m - 1), end: Alignment(m + 1, m + 1), stops: const [0.38, 0.5, 0.62], colors: const [Color(0x00FFFFFF), Color(0x40FFFFFF), Color(0x00FFFFFF)]),
            ),
            child: const SizedBox.expand(),
          );
        },
      );
}
