/// Télé : rangée horizontale d'épisodes de la fiche, et la même en bas du lecteur.
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' hide Text;
import 'effects.dart';
import 'perf.dart';
import 'ui.dart';

class EpCard {
  final int id, number, season;
  final String name, sub, still, overview;
  final bool seen, named;      // named : faux quand personne ne connaît le titre de l'épisode
  const EpCard({required this.id, required this.number, this.season = 0, required this.name, this.sub = '', this.still = '', this.overview = '', this.seen = false, this.named = true});
  String get label => named ? '$number · $name' : name;
}

/// titre réel de l'épisode, '' si le fournisseur ne donne qu'un code (« S02E01 », « Série - S02E01 », « Épisode 1 »)
String epName(String s) => RegExp(r'(^|[\s._-])S\d{1,2}\s*[._-]?\s*E\d{1,4}$|^(É|E)pisode\s*\d+$', caseSensitive: false).hasMatch(s.trim()) ? '' : s.trim();

String epFallback(int season, int number) => season > 0 ? 'Saison $season - Épisode $number' : 'Épisode $number';

/// l'épisode à reprendre est visible d'emblée et choisi en premier quand on descend sur la rangée
class EpisodeRow extends StatefulWidget {
  final List<EpCard> items;
  final int resume;      // position de l'épisode à reprendre (-1 : aucun)
  final void Function(int) onPlay, onLong;
  const EpisodeRow({super.key, required this.items, this.resume = -1, required this.onPlay, required this.onLong});
  @override
  State<EpisodeRow> createState() => _EpisodeRowState();
}

class _EpisodeRowState extends State<EpisodeRow> {
  static const _w = 200.0, _gap = 12.0;
  final _nodes = <int, FocusNode>{};
  final _over = ValueNotifier<String>('');

  FocusNode _node(int id) => _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'épisode $id'));

  @override
  void didUpdateWidget(EpisodeRow old) {
    super.didUpdateWidget(old);
    // retour du lecteur : si le curseur était dans la rangée, il passe à l'épisode à reprendre
    final changed = widget.resume != old.resume || widget.items.firstOrNull?.id != old.items.firstOrNull?.id;      // autre épisode ou autre saison
    if (changed && widget.items.isNotEmpty && _nodes.values.any((n) => n.hasFocus)) {
      final id = widget.items[widget.resume < 0 ? 0 : widget.resume].id;
      WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _nodes[id]?.context != null) _nodes[id]!.requestFocus();
          }));
    }
  }

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    _over.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 196,
          child: HRail(
            key: ValueKey(widget.items.firstOrNull?.id),      // nouvelle saison : la rangée repart de son épisode
            gap: _gap,
            offset: widget.resume < 0 ? 0 : (widget.resume * (_w + _gap) - 40).clamp(0.0, double.infinity).toDouble(),
            cacheExtent: 1200,
            itemCount: widget.items.length,
            itemBuilder: (_, i) {
              final e = widget.items[i];
              return SizedBox(
                width: _w,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: FocusCard(
                    focusNode: _node(e.id),
                    preferred: i == widget.resume,
                    radius: 12,
                    onTap: () => widget.onPlay(i),
                    onLong: () => widget.onLong(i),
                    onFocus: () {
                      _over.value = e.overview;
                      // la page remonte assez pour que la rangée et son résumé soient entiers
                      if (Device.tv) Scrollable.ensureVisible(this.context, alignment: 0.7, duration: Duration(milliseconds: Perf.lite ? 0 : 130), curve: Curves.easeOut);
                    },
                    child: _EpTile(e, width: _w),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: SizedBox(
            height: 42,
            width: 760,
            child: ValueListenableBuilder<String>(valueListenable: _over, builder: (_, s, __) => Text(s, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(14, w: 400, color: const Color(0xFFB9C2D3), h: 1.35))),
          ),
        ),
      ]);
}

/// image, nom sur 2 lignes, durée ; la marge évite que le cadre de sélection rogne le texte
class _EpTile extends StatelessWidget {
  final EpCard e;
  final double width;
  final bool current;
  const _EpTile(this.e, {required this.width, this.current = false});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: width,
            height: width * 0.56,
            child: Stack(fit: StackFit.expand, children: [
              if (e.still.isNotEmpty) netImage(e.still, '') else ColoredBox(color: const Color(0xFF23232A), child: Center(child: Text('${e.number}', style: T(34, w: 750, color: kMut)))),
              if (e.seen && !current) const Positioned(right: 8, top: 8, child: Icon(CupertinoIcons.checkmark_circle_fill, size: 22, color: kAccent)),
              if (current)
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xE6000000), borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(CupertinoIcons.play_fill, size: 11, color: Colors.white), const SizedBox(width: 5), Text('En cours', style: T(12, w: 700, color: Colors.white))]),
                  ),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(e.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(15, w: 650, h: 1.2)),
            if (e.sub.isNotEmpty) Text(e.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12.5, w: 500, color: kMut)),
          ]),
        ),
      ]);
}

/// le haut des vignettes, estompé, sous les commandes du lecteur : on voit qu'on peut descendre
class EpisodePeek extends StatelessWidget {
  final List<EpCard> items;      // à partir de l'épisode en cours
  const EpisodePeek({super.key, required this.items});

  @override
  Widget build(BuildContext context) => ExcludeFocus(
        child: IgnorePointer(
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80000000), Color(0x10000000)]).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SizedBox(
              height: 44,
              width: double.infinity,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  maxHeight: _EpisodeStripState._w * 0.56,
                  maxWidth: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 20),
                    child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final e in items)
                        Padding(
                          padding: const EdgeInsets.only(right: _EpisodeStripState._gap),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: _EpisodeStripState._w,
                              height: _EpisodeStripState._w * 0.56,
                              child: e.still.isNotEmpty ? netImage(e.still, '') : const ColoredBox(color: Color(0xFF3A3A44)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// rangée de vignettes en bas, par-dessus la vidéo ; renvoie la position choisie, Retour = null
Future<int?> episodeStrip(BuildContext context, ValueListenable<List<EpCard>> eps, int current, {void Function(int season)? onSeason}) => showGeneralDialog<int>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Épisodes',
      barrierColor: const Color(0x22000000),
      transitionDuration: Duration(milliseconds: Perf.lite ? 0 : 160),
      transitionBuilder: (_, a, __, child) => SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
      pageBuilder: (c, _, __) => Align(alignment: Alignment.bottomCenter, child: _EpisodeStrip(eps: eps, current: current, onSeason: onSeason)),
    );

class _EpisodeStrip extends StatefulWidget {
  final ValueListenable<List<EpCard>> eps;      // complétée au fil du chargement (images, noms)
  final int current;
  final void Function(int)? onSeason;
  const _EpisodeStrip({required this.eps, required this.current, this.onSeason});
  @override
  State<_EpisodeStrip> createState() => _EpisodeStripState();
}

class _EpisodeStripState extends State<_EpisodeStrip> {
  static const _w = 172.0, _gap = 12.0;
  late int _at = widget.current;
  bool _opening = true;      // apparition jouée à l'ouverture seulement, pas au défilement

  @override
  void initState() {
    super.initState();
    _season(_at);
    WidgetsBinding.instance.addPostFrameCallback((_) => _opening = false);
  }

  void _season(int i) {
    if (i >= 0 && i < widget.eps.value.length) widget.onSeason?.call(widget.eps.value[i].season);
  }

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.only(top: 48, bottom: 14),
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .35, 1], colors: [Color(0x000A0A0C), Color(0xD90A0A0C), Color(0xF50A0A0C)])),
          child: ValueListenableBuilder<List<EpCard>>(
            valueListenable: widget.eps,
            builder: (_, l, __) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: Text(_at < l.length && l[_at].season > 0 ? 'Saison ${l[_at].season}' : 'Épisodes', style: T(20, w: 750, color: Colors.white))),
              SizedBox(
                height: 178,
                child: HRail(
                  gap: _gap,
                  offset: (widget.current * (_w + _gap) - 40).clamp(0.0, double.infinity).toDouble(),
                  cacheExtent: 600,
                  itemCount: l.length,
                  itemBuilder: (_, i) => SizedBox(
                    width: _w,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Appear(
                        step: !_opening || Perf.lite ? -1 : (Perf.rich ? (i - widget.current + 1).clamp(0, 6) : 0),
                        child: FocusCard(
                          autofocus: i == widget.current,
                          radius: 12,
                          onTap: () => Navigator.pop(context, i),
                          onFocus: () {
                            setState(() => _at = i);
                            _season(i);
                          },
                          child: _EpTile(l[i], width: _w, current: i == widget.current),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
