/// Télé : rangée horizontale d'épisodes de la fiche, et liste des épisodes du lecteur.
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Text;
import 'ui.dart';

class EpCard {
  final int id, number;
  final String name, sub, still, overview;
  final bool seen;
  const EpCard({required this.id, required this.number, required this.name, this.sub = '', this.still = '', this.overview = '', this.seen = false});
}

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
          height: 176,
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
                    onFocus: () => _over.value = e.overview,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: _w,
                          height: 112,
                          child: Stack(fit: StackFit.expand, children: [
                            if (e.still.isNotEmpty) netImage(e.still, '') else ColoredBox(color: const Color(0x1FFFFFFF), child: Center(child: Text('${e.number}', style: T(34, w: 750, color: kMut)))),
                            if (e.seen) const Positioned(right: 8, top: 8, child: Icon(CupertinoIcons.checkmark_circle_fill, size: 22, color: kAccent)),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('${e.number} · ${e.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T(15, w: 650)),
                      Text(e.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12.5, w: 500, color: kMut)),
                    ]),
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

/// panneau à droite par-dessus la vidéo ; renvoie la position choisie, Retour = null
Future<int?> episodePanel(BuildContext context, List<(String, bool)> eps, int current) => showGeneralDialog<int>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Épisodes',
      barrierColor: const Color(0x33000000),
      transitionDuration: const Duration(milliseconds: 160),
      transitionBuilder: (_, a, __, child) => SlideTransition(position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
      pageBuilder: (c, _, __) => Align(alignment: Alignment.centerRight, child: _EpisodeList(eps: eps, current: current)),
    );

class _EpisodeList extends StatefulWidget {
  final List<(String, bool)> eps;      // (nom, déjà vu)
  final int current;
  const _EpisodeList({required this.eps, required this.current});
  @override
  State<_EpisodeList> createState() => _EpisodeListState();
}

class _EpisodeListState extends State<_EpisodeList> {
  static const _h = 52.0;
  late final _c = ScrollController(initialScrollOffset: (widget.current - 3).clamp(0, widget.eps.length) * _h);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xF20A0A0C),
        child: SizedBox(
          width: 380,
          height: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(24, 24, 24, 12), child: Text('Épisodes', style: T(22, w: 750))),
            Expanded(
              child: ListView.builder(
                controller: _c,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                itemExtent: _h,
                cacheExtent: 600,
                itemCount: widget.eps.length,
                itemBuilder: (_, i) => FocusCard(
                  autofocus: i == widget.current,
                  radius: 10,
                  focusScale: 1.0,
                  onTap: () => Navigator.pop(context, i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    color: i == widget.current ? const Color(0x24FFFFFF) : null,
                    child: Row(children: [
                      Expanded(child: Text(widget.eps[i].$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(16, w: i == widget.current ? 750 : 500))),
                      if (i == widget.current) const Icon(CupertinoIcons.play_fill, size: 16, color: Colors.white) else if (widget.eps[i].$2) const Icon(CupertinoIcons.checkmark_circle_fill, size: 18, color: kAccent),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}
