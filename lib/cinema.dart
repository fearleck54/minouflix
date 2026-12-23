/// Accueil télé « cinéma » : l'image du titre sélectionné en haut, les rangées dessous.
/// Coût volontairement faible (télés modestes) : une seule image en taille réduite, chargée à l'arrêt ; ni flou ni animation permanente.
library;

import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'tmdb.dart';
import 'ui.dart' show FocusCard, T, kBg, kMut;
import 'xtream.dart';

class TvCinema extends InheritedWidget {
  /// titre sélectionné (affiche ou carte « Continuer à regarder »)
  final ValueNotifier<Item?> spot;
  const TvCinema({super.key, required this.spot, required super.child});

  /// null hors de l'accueil télé : les autres écrans gardent leur comportement
  static TvCinema? of(BuildContext c) => c.getInheritedWidgetOfExactType<TvCinema>();

  @override
  bool updateShouldNotify(TvCinema old) => false;
}

/// hauteur d'un titre de rangée en mode cinéma : la rangée sélectionnée se cale toujours juste dessous
const kCinemaHead = 50.0;

class TvCinemaHome extends StatefulWidget {
  final Item? initial;
  /// reçoit la largeur des affiches adaptée à l'écran
  final Widget Function(double posterW) builder;
  const TvCinemaHome({super.key, this.initial, required this.builder});
  @override
  State<TvCinemaHome> createState() => _TvCinemaHomeState();
}

class _TvCinemaHomeState extends State<TvCinemaHome> {
  final spot = ValueNotifier<Item?>(null);

  @override
  void dispose() {
    spot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TvCinema(
        spot: spot,
        child: LayoutBuilder(builder: (_, box) {
          final pw = ((box.maxHeight * 0.62 - kCinemaHead - 54) / 1.5).clamp(90.0, 170.0);
          final rows = pw * 1.5 + 54 + kCinemaHead + 8;
          final panel = (box.maxHeight - rows).clamp(130.0, box.maxHeight);
          // fond uni : l'image se fond dedans sans bord visible
          return ColoredBox(color: kBg, child: Stack(children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: panel + 70,
              child: ValueListenableBuilder<Item?>(valueListenable: spot, builder: (_, it, __) => _Panel(item: it ?? widget.initial, textH: panel)),
            ),
            Positioned(
              top: panel,
              left: 0,
              right: 0,
              bottom: 0,
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (n) {
                  if (n.metrics.axis == Axis.vertical) {
                    WidgetsBinding.instance.addPostFrameCallback((_) => FocusCard.reanchor());
                    WidgetsBinding.instance.ensureVisualUpdate();      // sans image demandée, le recalage attendrait la touche suivante
                  }
                  return false;
                },
                child: widget.builder(pw),
              ),
            ),
          ]));
        }),
      );
}

/// iPad et paysage : même visuel, sans télécommande — les titres défilent seuls, un toucher ouvre la fiche
class CinemaTouchHome extends StatefulWidget {
  final List<Item> items;
  final void Function(Item) onOpen;
  final Widget child;
  const CinemaTouchHome({super.key, required this.items, required this.onOpen, required this.child});
  @override
  State<CinemaTouchHome> createState() => _CinemaTouchHomeState();
}

class _CinemaTouchHomeState extends State<CinemaTouchHome> {
  int i = 0;
  late final Timer turn = Timer.periodic(const Duration(seconds: 8), (_) {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) setState(() => i++);
  });

  @override
  void initState() {
    super.initState();
    turn;
  }

  @override
  void dispose() {
    turn.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final it = widget.items[i % widget.items.length];
        final h = (box.maxHeight * 0.44).clamp(150.0, 480.0);
        return ColoredBox(color: kBg, child: Column(children: [
          GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => widget.onOpen(it), child: SizedBox(height: h, width: double.infinity, child: _Panel(item: it, textH: h - 12))),
          Expanded(child: widget.child),
        ]));
      });
}

class _Panel extends StatefulWidget {
  final Item? item;
  final double textH;
  const _Panel({required this.item, required this.textH});
  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  Item? shown;
  Future<Fiche?>? fiche;
  Timer? wait;

  void _show(Item? it) {
    shown = it;
    fiche = it == null ? null : Tmdb.fiche(it).catchError((_) => null);
  }

  @override
  void initState() {
    super.initState();
    _show(widget.item);
  }

  @override
  void didUpdateWidget(_Panel old) {
    super.didUpdateWidget(old);
    if (widget.item?.id == shown?.id && widget.item?.kind == shown?.kind) {
      wait?.cancel();
      return;
    }
    // on attend que le curseur s'arrête : en défilant vite, aucune image n'est chargée
    wait?.cancel();
    wait = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _show(widget.item));
    });
  }

  @override
  void dispose() {
    wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = shown;
    if (it == null) return const SizedBox.shrink();
    return FutureBuilder<Fiche?>(
      future: fiche,
      builder: (_, s) {
        final f = s.connectionState == ConnectionState.done ? s.data : null;
        final bg = f == null || f.bg.isEmpty ? '' : tmImg(f.bg, 'w780');
        final meta = [
          if (it.year.isNotEmpty) it.year,
          if (it.rating >= 1 && it.rating < 9.5) '★ ${it.rating.toStringAsFixed(1)}',
          if (f != null && f.genres.isNotEmpty) f.genres.take(2).join(', '),
        ].join('  ·  ');
        return Stack(fit: StackFit.expand, children: [
          if (bg.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.68,
                heightFactor: 1,
                child: Stack(fit: StackFit.expand, children: [
                  CachedNetworkImage(imageUrl: bg, fit: BoxFit.cover, alignment: Alignment.topCenter, memCacheWidth: 720, fadeInDuration: const Duration(milliseconds: 250), fadeOutDuration: Duration.zero, errorWidget: (_, __, ___) => const SizedBox.shrink()),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, stops: [0, .55], colors: [kBg, Color(0x000A0A0C)]))),
                ]),
              ),
            ),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .2, .6, 1], colors: [kBg, Color(0x000A0A0C), Color(0x000A0A0C), kBg]))),
          Positioned(
            left: 40,
            top: 0,
            height: widget.textH,
            width: MediaQuery.sizeOf(context).width * 0.46,
            child: ClipRect(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Flexible(child: Text(f != null && f.title.isNotEmpty ? f.title : it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(30, w: 850, ls: -0.03, h: 1.05))),
                if (meta.isNotEmpty) ...[const SizedBox(height: 6), Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 550, color: kMut))],
                if (f != null && f.plot.isNotEmpty) ...[const SizedBox(height: 6), Text(f.plot, maxLines: widget.textH < 170 ? 2 : 3, overflow: TextOverflow.ellipsis, style: T(14.5, w: 400, color: const Color(0xFFDFE5F0), h: 1.35))],
                const SizedBox(height: 4),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}
