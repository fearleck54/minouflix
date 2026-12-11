import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Text;

import 'names.dart';
import 'store.dart';
import 'ui.dart';
import 'xtream.dart';

/// filtres des listes de films et de séries (iPhone, iPad, Android, télé) : note, année, qualité, langue, nouveautés, vus
class ItemFilter {
  int minNote = 0;      // 0, 6, 7, 8
  int decade = 0;       // 0 = toutes, 2020, 2010, 2000, 1 = avant 2000
  bool k4 = false;
  bool fresh = false;      // ajoutés depuis moins de 7 jours
  String lang = '';      // '', 'VF', 'VOSTFR', 'MULTI'
  int seen = 0;      // 0 = tout, 1 = pas encore vus, 2 = déjà vus

  int get count => [minNote > 0, decade != 0, k4, fresh, lang.isNotEmpty, seen != 0].where((e) => e).length;
  bool get active => count > 0;

  void reset() {
    minNote = 0;
    decade = 0;
    k4 = false;
    fresh = false;
    lang = '';
    seen = 0;
  }

  bool ok(Item i) {
    if (minNote > 0 && i.rating < minNote) return false;
    if (decade != 0) {
      final y = int.tryParse(i.year) ?? 0;
      if (y == 0) return false;
      if (decade == 1 ? y >= 2000 : (y < decade || y >= decade + 10)) return false;
    }
    if (k4 && i.p.q != '4K') return false;
    if (fresh && !i.isNew) return false;
    if (lang.isNotEmpty) {
      final t = langTag(i.name);
      final g = t == 'VFF' || t == 'VFQ' || t == 'FRENCH' || t == 'TRUEFRENCH' ? 'VF' : (t == 'VOST' ? 'VOSTFR' : t);
      if (g != lang) return false;
    }
    if (seen != 0) {
      final s = Store.isSeen('${i.kind.name}:${i.id}');
      if (seen == 1 ? s : !s) return false;
    }
    return true;
  }

  List<Item> apply(List<Item> l) => active ? [for (final i in l) if (ok(i)) i] : l;
}

/// rangée « Filtres · 2 » sous le tri (touche pour ouvrir la feuille, 2e puce pour tout effacer)
class FilterBar extends StatelessWidget {
  final ItemFilter filter;
  final List<Item> base;
  final VoidCallback onChanged;
  const FilterBar({super.key, required this.filter, required this.base, required this.onChanged});

  @override
  Widget build(BuildContext context) => Chips(
        labels: [filter.active ? 'Filtres · ${filter.count}' : 'Filtres', if (filter.active) 'Réinitialiser'],
        selected: filter.active ? 0 : -1,
        leading: const [Icon(CupertinoIcons.slider_horizontal_3, size: 16, color: kText)],
        onSelect: (i) {
          if (i == 0) {
            showFilterSheet(context, filter, base, onChanged);
          } else {
            filter.reset();
            onChanged();
          }
        },
      );
}

Future<void> showFilterSheet(BuildContext context, ItemFilter f, List<Item> base, VoidCallback onChanged) => appSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        void change(void Function() fn) {
          fn();
          set(() {});
          onChanged();
        }

        Widget sec(String t, Widget w) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.fromLTRB(22, 10, 20, 0), child: Text(t.toUpperCase(), style: T(12, w: 650, color: kMut, ls: 0.06))),
                w,
              ]),
            );
        final n = f.apply(base).length;
        return SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(0, 14, 0, 14), children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(children: [
                Expanded(child: SheetHead(title: 'Filtres', onBack: () => Navigator.pop(ctx))),
                if (f.active) TextButton(onPressed: () => change(f.reset), child: Text('Réinitialiser', style: T(15, w: 650, color: kAccent))),
              ]),
            ),
            sec('Note minimale', Chips(labels: const ['Tout', '6+', '7+', '8+'], selected: const [0, 6, 7, 8].indexOf(f.minNote), onSelect: (i) => change(() => f.minNote = const [0, 6, 7, 8][i]))),
            sec('Année', Chips(labels: const ['Toutes', '2020s', '2010s', '2000s', 'Avant'], selected: const [0, 2020, 2010, 2000, 1].indexOf(f.decade), onSelect: (i) => change(() => f.decade = const [0, 2020, 2010, 2000, 1][i]))),
            sec('Langue', Chips(labels: const ['Toutes', 'VF', 'VOSTFR', 'MULTI'], selected: const ['', 'VF', 'VOSTFR', 'MULTI'].indexOf(f.lang), onSelect: (i) => change(() => f.lang = const ['', 'VF', 'VOSTFR', 'MULTI'][i]))),
            sec('Qualité', Chips(labels: const ['Toutes', '4K seulement'], selected: f.k4 ? 1 : 0, onSelect: (i) => change(() => f.k4 = i == 1))),
            sec('Ajouts', Chips(labels: const ['Tous', 'Nouveautés (7 jours)'], selected: f.fresh ? 1 : 0, onSelect: (i) => change(() => f.fresh = i == 1))),
            sec('Vus', Chips(labels: const ['Tous', 'Pas encore vus', 'Déjà vus'], selected: f.seen, onSelect: (i) => change(() => f.seen = i))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: PillButton(label: 'Afficher $n ${n > 1 ? 'titres' : 'titre'}', primary: true, height: 54, onTap: () => Navigator.pop(ctx)),
            ),
          ]),
        );
      }),
    );
