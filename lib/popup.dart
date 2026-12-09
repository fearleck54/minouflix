import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'perf.dart';
import 'ui.dart' show kBg;

/// fenêtre flottante (09/12, iPhone et iPad) : la fiche s'ouvre PAR-DESSUS l'écran d'avant, qui reste visible, assombri et flou.
/// iPad : carte centrée aux grands coins ; iPhone : feuille qui monte du bas, qu'on ferme en la tirant vers le bas.
class SheetRoute<T> extends PopupRoute<T> {
  SheetRoute({required this.builder});
  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 360);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final tablet = MediaQuery.sizeOf(context).width >= 700;
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: AnimatedBuilder(
            animation: curve,
            builder: (_, __) {
              final v = curve.value;
              final veil = ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.52 * v));
              return Perf.lite ? veil : BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14 * v, sigmaY: 14 * v), child: veil);
            },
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

/// la carte elle-même : taille, coins arrondis, fermeture en tirant vers le bas
class PopupCard extends StatelessWidget {
  final Widget child;
  const PopupCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final tablet = mq.size.width >= 700;
    final w = tablet ? math.min(mq.size.width * 0.66, 940.0) : mq.size.width;
    final h = tablet ? mq.size.height * 0.93 : mq.size.height - mq.padding.top - 10;
    final r = BorderRadius.vertical(top: const Radius.circular(30), bottom: Radius.circular(tablet ? 30 : 0));
    return Align(
      alignment: tablet ? Alignment.center : Alignment.bottomCenter,
      child: DragDismiss(
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(borderRadius: r, boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 50, spreadRadius: -12)]),
          child: ClipRRect(
            borderRadius: r,
            child: MediaQuery(
              data: mq.copyWith(size: Size(w, h), padding: mq.padding.copyWith(top: 0, bottom: tablet ? 0 : mq.padding.bottom)),
              child: Material(color: kBg, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// tirer la liste vers le bas quand elle est tout en haut : la carte suit le doigt, puis se ferme si on a tiré assez loin
class DragDismiss extends StatefulWidget {
  final Widget child;
  const DragDismiss({super.key, required this.child});
  @override
  State<DragDismiss> createState() => _DragDismissState();
}

class _DragDismissState extends State<DragDismiss> {
  double _dy = 0, _max = 0;

  bool _note(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _max = 0;
    } else if (n is ScrollUpdateNotification || n is OverscrollNotification) {
      final over = n.metrics.pixels < 0 ? -n.metrics.pixels : 0.0;
      if (over > _max) _max = over;
      if ((over - _dy).abs() > 1) setState(() => _dy = over);
    } else if (n is ScrollEndNotification) {
      if (_max > 110) {
        Navigator.of(context).maybePop();
      } else if (_dy != 0) {
        setState(() => _dy = 0);
      }
      _max = 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
        onNotification: _note,
        child: Transform.translate(offset: Offset(0, _dy * 0.9), child: widget.child),
      );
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
