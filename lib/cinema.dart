/// Accueil télé « cinéma » : l'image du titre sélectionné en haut, les rangées dessous.
/// Coût volontairement faible (télés modestes) : une seule image en taille réduite, chargée à l'arrêt ; ni flou ni animation permanente.
library;

import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'effects.dart';
import 'l10n.dart' show L;
import 'perf.dart';
import 'tmdb.dart';
import 'ui.dart' show FocusCard, T, kAccent, kBg, kMut, isDarkLogo, knownDarkLogo, netImage;
import 'xtream.dart';

class TvCinema extends InheritedWidget {
  /// titre sélectionné (affiche ou carte « Continuer à regarder »)
  final ValueNotifier<Item?> spot;
  /// Premium : fond de la page, teinté à la couleur de l'image affichée
  final ValueNotifier<Color> bg;
  const TvCinema({super.key, required this.spot, required this.bg, required super.child});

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
  final bg = ValueNotifier<Color>(kBg);

  @override
  void dispose() {
    spot.dispose();
    bg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TvCinema(
        spot: spot,
        bg: bg,
        child: LayoutBuilder(builder: (_, box) {
          final pw = ((box.maxHeight * 0.62 - kCinemaHead - 54) / 1.5).clamp(90.0, 170.0);
          final rows = pw * 1.5 + 54 + kCinemaHead + 8;
          final panel = (box.maxHeight - rows).clamp(130.0, box.maxHeight);
          // fond uni : l'image se fond dedans sans bord visible
          final page = Stack(children: [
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
                  if (n.metrics.axis == Axis.vertical) WidgetsBinding.instance.addPostFrameCallback((_) => FocusCard.reanchor());
                  return false;
                },
                child: widget.builder(pw),
              ),
            ),
          ]);
          return _Tint(builder: (c) => ColoredBox(color: c, child: page));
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
    final bg = TvCinema.of(context)?.bg;
    if (it == null || bg == null || !Perf.rich) return;
    fiche!.then((f) => posterColor(f != null && f.bg.isNotEmpty ? tmImg(f.bg, 'w780') : it.icon)).then((c) {
      if (mounted && identical(shown, it)) bg.value = c == null ? kBg : Color.lerp(kBg, c, 0.17)!;
    });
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
    final rich = Perf.rich && !MediaQuery.of(context).disableAnimations;
    final body = _body(it, rich);
    if (!rich) return body;
    // Premium : fondu enchaîné d'un titre à l'autre, et lueur à la couleur de l'image (elle glisse d'une couleur à l'autre)
    return Stack(fit: StackFit.expand, children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 700),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, if (cur != null) cur]),
        child: KeyedSubtree(key: ValueKey('${it.kind.name}:${it.id}'), child: body),
      ),
      FutureBuilder<Fiche?>(
        future: fiche,
        builder: (_, s) {
          final f = s.connectionState == ConnectionState.done ? s.data : null;
          return AmbientWash(url: f != null && f.bg.isNotEmpty ? tmImg(f.bg, 'w780') : it.icon, strength: 0.32);
        },
      ),
    ]);
  }

  /// Premium : le texte du nouveau titre monte doucement en apparaissant
  Widget _rise(bool rich, Widget w) => rich ? Appear(step: 0, child: w) : w;

  Widget _body(Item it, bool rich) {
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
        final title = Text(f != null && f.title.isNotEmpty ? f.title : it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(30, w: 850, ls: -0.03, h: 1.05));
        return Stack(fit: StackFit.expand, children: [
          if (Perf.lite)
            Positioned(
              right: 48,
              top: 20,
              height: widget.textH - 20,
              child: AspectRatio(aspectRatio: 2 / 3, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: netImage(it.icon, it.title, item: it))),
            )
          else if (bg.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: Perf.rich ? 0.84 : 0.68,
                heightFactor: 1,
                child: Stack(fit: StackFit.expand, children: [
                  ClipRect(child: KenBurns(child: CachedNetworkImage(imageUrl: bg, fit: BoxFit.cover, alignment: Alignment.topCenter, memCacheWidth: Perf.lite ? 600 : (Perf.rich ? 1280 : 720), fadeInDuration: Duration(milliseconds: Perf.lite ? 0 : (Perf.rich ? 600 : 250)), fadeOutDuration: Duration.zero, errorWidget: (_, __, ___) => const SizedBox.shrink()))),
                  _Tint(builder: (c) => DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, stops: const [0, .55], colors: [c, c.withValues(alpha: 0)])))),
                  _Tint(builder: (c) => DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .2, .6, 1], colors: [c, c.withValues(alpha: 0), c.withValues(alpha: 0), c])))),
                ]),
              ),
            ),
          Positioned(
            left: 40,
            top: 0,
            height: widget.textH,
            width: MediaQuery.sizeOf(context).width * 0.46,
            child: ClipRect(
              child: _rise(rich, Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (rich && it.isNew) ...[
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(6)), child: Text(L.tr(it.kind == Kind.series ? 'Nouvel épisode' : 'Nouveau'), style: T(11.5, w: 750, ls: 0.02))),
                  const SizedBox(height: 8),
                ],
                Flexible(child: rich && f != null && f.logo.isNotEmpty ? _Logo(url: tmImg(f.logo, 'w500'), h: widget.textH < 170 ? 52 : 68, fallback: title) : title),
                if (meta.isNotEmpty) ...[const SizedBox(height: 6), Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 550, color: kMut))],
                if (f != null && f.plot.isNotEmpty) ...[const SizedBox(height: 6), Text(f.plot, maxLines: widget.textH < 170 ? 2 : 3, overflow: TextOverflow.ellipsis, style: T(14.5, w: 400, color: const Color(0xFFDFE5F0), h: 1.35))],
                const SizedBox(height: 4),
              ])),
            ),
          ),
        ]);
      },
    );
  }
}

/// couleur de fond de la page (accueil télé), en fondu quand elle change ; hors télé : le fond habituel
class _Tint extends StatelessWidget {
  final Widget Function(Color) builder;
  const _Tint({required this.builder});

  @override
  Widget build(BuildContext context) {
    final n = TvCinema.of(context)?.bg;
    if (n == null) return builder(kBg);
    return ValueListenableBuilder<Color>(
      valueListenable: n,
      builder: (_, v, __) => TweenAnimationBuilder<Color?>(tween: ColorTween(end: v), duration: const Duration(milliseconds: 600), builder: (_, c, __) => builder(c ?? v)),
    );
  }
}

/// Premium : logo du titre (TMDB) à la place du texte, comme sur les grands services ; logo sombre passé en blanc, texte si l'image manque
class _Logo extends StatelessWidget {
  final String url;
  final double h;
  final Widget fallback;
  const _Logo({required this.url, required this.h, required this.fallback});

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: isDarkLogo(url),
        initialData: knownDarkLogo(url),      // déjà mesuré : affiché tout de suite, sans image vide d'une trame
        builder: (_, d) {
          if (!d.hasData) return SizedBox(height: h);
          Widget im = CachedNetworkImage(imageUrl: url, height: h, memCacheHeight: (h * MediaQuery.devicePixelRatioOf(context)).round(), fit: BoxFit.contain, alignment: Alignment.centerLeft, fadeInDuration: const Duration(milliseconds: 250), errorWidget: (_, __, ___) => fallback);
          if (d.data == true) im = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: im);
          return Align(alignment: Alignment.bottomLeft, child: im);
        },
      );
}
