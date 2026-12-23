import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'ios_ui.dart' show iosLook, IosSpring;
import 'perf.dart';
import 'perf_log.dart';
import 'ui.dart' show kBg;

/// fenêtre flottante (09/12, iPhone et iPad) : la fiche s'ouvre PAR-DESSUS l'écran d'avant, qui reste visible, assombri et flou.
/// iPad : carte centrée aux grands coins ; iPhone : feuille qui monte du bas, qu'on ferme en la tirant vers le bas.
class SheetRoute<T> extends PageRoute<T> {      // PageRoute : l'affiche peut « voler » jusqu'à la fiche
  SheetRoute({required this.builder});
  final WidgetBuilder builder;

  @override
  bool get opaque => false;
  @override
  bool get maintainState => true;
  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;
  @override
  Duration get transitionDuration => Duration(milliseconds: iosLook ? 480 : 360);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  /// iPhone : l'écran d'en dessous recule un peu (plus petit, coins arrondis, légèrement plus bas) pendant que la fiche monte,
  /// comme sous une feuille d'iOS ; iPad et autres appareils : rien ne change
  @override
  Widget? Function(BuildContext, Animation<double>, Animation<double>, bool, Widget?)? get delegatedTransition => iosLook ? _recede : null;

  static Widget? _recede(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, bool allowSnapshotting, Widget? child) {
    // iPad, ou fiche ouverte depuis une autre fiche (son voile est déjà là) : rien ne bouge
    if (child == null || MediaQuery.sizeOf(context).width >= 700 || ModalRoute.of(context) is SheetRoute) return child;
    final top = MediaQuery.paddingOf(context).top;
    return AnimatedBuilder(
      animation: secondaryAnimation,
      child: child,
      builder: (_, c) {
        final t = Curves.easeOutCubic.transform(secondaryAnimation.value.clamp(0.0, 1.0));
        return Transform.translate(
          offset: Offset(0, top * 0.22 * t),
          child: Transform.scale(
            scale: 1 - 0.07 * t,
            child: ClipRRect(borderRadius: BorderRadius.circular(t <= 0 ? 0.0 : 12 + 26 * t), child: c),
          ),
        );
      },
    );
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final ios = iosLook;
    // iPhone / iPad : montée en ressort, à peine amorti (pas de rebond visible), voile plus léger puisque l'écran d'en dessous recule
    final curve = CurvedAnimation(parent: animation, curve: ios ? const IosSpring(0.9) : Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final tablet = MediaQuery.sizeOf(context).width >= 700;
    final dim = ios && !tablet ? 0.46 : 0.64;
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: AnimatedBuilder(
            animation: curve,
            builder: (_, __) => ColoredBox(color: Color.fromRGBO(0, 0, 0, (dim * curve.value).clamp(0.0, 1.0))),
          ),
        ),
      ),
      if (tablet)
        FadeTransition(opacity: curve, child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(curve), child: child))
      else
        SlideTransition(position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(curve), child: child),
    ]);
  }
}

/// la carte elle-même : taille, coins arrondis. On la ferme avec la croix, en touchant à côté, ou en tirant sa partie haute (poignée invisible de 56 px) vers le bas : elle suit le doigt, puis part ou revient en douceur.
class PopupCard extends StatefulWidget {
  final Widget child;
  const PopupCard({super.key, required this.child});
  @override
  State<PopupCard> createState() => _PopupCardState();
}

class _PopupCardState extends State<PopupCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  double _dy = 0;      // décalage vers le bas pendant le geste
  double _from = 0, _to = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    PerfLog.screen = 'fenêtre';
    _c.addListener(() => setState(() => _dy = _from + (_to - _from) * Curves.easeOutCubic.transform(_c.value)));
  }

  @override
  void dispose() {
    PerfLog.screen = 'accueil';
    _c.dispose();
    super.dispose();
  }

  void _end(double velocity, double height) {
    if (_closing) return;
    final close = _dy > 130 || velocity > 900;
    _from = _dy;
    _to = close ? height : 0;
    _closing = close;
    _c.forward(from: 0).whenComplete(() {
      if (close && mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final tablet = mq.size.width >= 700;
    final w = tablet ? math.min(mq.size.width * 0.66, 940.0) : mq.size.width;
    final h = tablet ? mq.size.height * 0.93 : mq.size.height - mq.padding.top - 10;
    final r = BorderRadius.vertical(top: const Radius.circular(30), bottom: Radius.circular(tablet ? 30 : 0));
    return Align(
      alignment: tablet ? Alignment.center : Alignment.bottomCenter,
      child: Transform.translate(
        offset: Offset(0, _dy),
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: ClipRRect(
                  borderRadius: r,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: kBg, border: Border.all(color: const Color(0x1AFFFFFF), width: 0.6), borderRadius: r),
                    child: MediaQuery(
                      data: mq.copyWith(size: Size(w, h), padding: mq.padding.copyWith(top: 0, bottom: tablet ? 0 : mq.padding.bottom)),
                      child: Material(color: Colors.transparent, child: widget.child),
                    ),
                  ),
                ),
              ),
            ),
            // poignée invisible : tirer la partie haute de la carte vers le bas pour la fermer (le reste de la carte défile normalement)
            Positioned(
              top: 0,
              left: 0,
              right: 76,      // laisse la croix de fermeture libre
              height: 56,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: (d) {
                  if (_closing) return;
                  _c.stop();
                  setState(() => _dy = math.max(0, _dy + d.delta.dy));
                },
                onVerticalDragEnd: (d) => _end(d.velocity.pixelsPerSecond.dy, h + 80),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// l'image du film, floutée et assombrie, fixe derrière le contenu qui défile (le même fond que la fiche Apple TV) ; flou calculé une seule fois
class BlurredBackdrop extends StatelessWidget {
  final String url;
  const BlurredBackdrop({super.key, required this.url});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: ClipRect(
          child: Stack(fit: StackFit.expand, children: [
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34, tileMode: TileMode.decal),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                memCacheWidth: Perf.img(480),
                fadeInDuration: Duration(milliseconds: Perf.lite ? 0 : 500),
                placeholder: (_, __) => const SizedBox.shrink(),
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x59080810), Color(0xB3080810)]))),
          ]),
        ),
      );
}
