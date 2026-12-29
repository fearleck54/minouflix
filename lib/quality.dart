import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Text;

import 'l10n.dart';
import 'onboarding.dart' show Aurora;
import 'store.dart';
import 'ui.dart';

/// noms des niveaux, dans l'ordre de [Quality]
const kQualityNames = ['Léger', 'Standard', 'Premium'];

/// (accroche, ce que ça fait, fiche technique) ; la télé et le tactile n'ont pas les mêmes effets
List<(String, List<String>, String)> qualityLevels(bool tv) => [
      (
        'L\'essentiel : appli fluide, sans fioriture',
        [
          if (tv) 'Rien ne bouge' else 'Changement de page instantané',
          'Sélection encadrée, sans zoom',
          if (tv) 'Accueil : petite affiche, fond uni' else 'Visuels fixes, fonds simples',
        ],
        'Images à 60 % · cache 24 Mo · conseillé sous 1,6 Go de mémoire',
      ),
      (
        'Agréable et animé',
        [
          'Images nettes',
          'Transitions en fondu',
          if (tv) 'Zoom sur la sélection' else 'L\'affiche grandit jusqu\'à la fiche',
          if (tv) 'Rangées et épisodes qui glissent',
        ],
        tv ? 'Images à 100 % · cache 56 Mo · conseillé à partir de 2 Go de mémoire' : 'Images à 100 % · cache 100 Mo · conseillé à partir de 2 Go de mémoire',
      ),
      (
        'Le grand spectacle : tout est animé',
        [
          // télé : lignes aussi courtes que celles du Standard, pour que les 3 cartes gardent la même taille de texte
          if (tv) ...[
            'Zoom fort, halo et reflet',
            'Affiches voisines assombries',
            'Grand visuel animé en HD',
            'Écran de pause, cascades',
          ] else ...[
            'Tout le Standard, avec des images HD',
            'Zoom lent sur les grands visuels',
            'Effet verre dépoli sur les menus et les barres',
            'Image du haut en profondeur au défilement',
            'Écran de pause avec le titre et le résumé',
          ],
        ],
        'Images à 125 % · cache 80 à 128 Mo · conseillé à partir de 3 Go de mémoire',
      ),
    ];

/// phrase sous le titre
String qualityIntro(bool tv) {
  if (Perf.ramMb <= 0) return 'Modifiable plus tard dans Réglages';
  final go = (Perf.ramMb / 1024).toStringAsFixed(1);
  return tv ? 'Ta télé a $go Go de mémoire · modifiable plus tard dans Réglages' : 'Ton appareil a $go Go de mémoire · modifiable plus tard dans Réglages';
}

/// premier lancement : la même page, juste après la langue
class QualityFirstScreen extends StatelessWidget {
  final VoidCallback onDone, onBack;
  const QualityFirstScreen({super.key, required this.onDone, required this.onBack});

  Future<void> _done() async {
    await Store.setFlag('fx_asked', true);
    onDone();
  }

  @override
  Widget build(BuildContext context) {
    final tv = Device.tv;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: DsBg(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: SafeArea(
              child: tv
                  ? Center(child: Padding(padding: const EdgeInsets.fromLTRB(48, 27, 48, 27), child: QualityCards(header: true, onPick: (_) => _done())))
                  : ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: [
                      Text('Animations', style: T(28, w: 800, ls: -0.02)),
                      const SizedBox(height: 6),
                      Text(qualityIntro(false), style: T(14, color: kMut)),
                      const SizedBox(height: 16),
                      const QualityCards(),
                      const SizedBox(height: 16),
                      PillButton(primary: true, height: 56, label: L.tr('Continuer'), onTap: _done),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

class QualityScreen extends StatelessWidget {
  const QualityScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final tv = Device.tv;
    return Scaffold(
      body: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: tv
            ? SafeArea(child: Center(child: Padding(padding: const EdgeInsets.fromLTRB(48, 27, 48, 27), child: const QualityCards(header: true))))
            : LargeTitle(title: 'Animations', onBack: () => Navigator.pop(context), children: [
                Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text(qualityIntro(false), style: T(14, color: kMut))),
                const QualityCards(),
                const SizedBox(height: 20),
              ]),
      ),
    );
  }
}

/// les 3 niveaux : côte à côte à la télé (tout tient à l'écran), l'un sous l'autre au téléphone
class QualityCards extends StatefulWidget {
  final bool header;      // télé : titre au-dessus des cartes
  final void Function(Quality)? onPick;
  const QualityCards({super.key, this.header = false, this.onPick});
  @override
  State<QualityCards> createState() => _QualityCardsState();
}

class _QualityCardsState extends State<QualityCards> {
  final _nodes = [for (final q in Quality.values) FocusNode(debugLabel: q.name)];

  @override
  void initState() {
    super.initState();
    for (final n in _nodes) {
      n.addListener(_refresh);
    }
    // télécommande : la sélection arrive sur le niveau actuel (après le focus automatique de la page)
    if (Device.tv) {
      WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _nodes[Perf.level.index].requestFocus();
          }));
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final n in _nodes) {
      n.removeListener(_refresh);
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(Quality q) async {
    final v = q == Perf.recommended && q != Quality.premium ? '' : q.name;
    await Store.setStr('fx', v);
    Perf.choice = v;
    Perf.tuneImageCache();
    Aurora.tick.value++;
    if (!mounted) return;
    setState(() {});
    widget.onPick?.call(q);
  }

  Widget _card(Quality q, bool tv) {
    final level = qualityLevels(tv)[q.index], reco = Perf.recommended, cur = Perf.level;
    final lit = tv && _nodes[q.index].hasFocus;      // télé : la carte sous la télécommande devient blanche
    final ink = lit ? const Color(0xFF0B0D12) : Colors.white;
    final mut = lit ? const Color(0xFF4A5060) : kMut;
    final body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(kQualityNames[q.index], style: T(tv ? 24 : 20, w: 750, color: ink)),
        const Spacer(),
        if (q == cur) Icon(CupertinoIcons.checkmark_circle_fill, color: ink, size: 22),
      ]),
      const SizedBox(height: 4),
      SizedBox(
        height: tv ? 26 : null,
        child: q != reco
            ? null
            : Align(alignment: Alignment.topLeft, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(8)), child: Text('Recommandé', style: T(12, w: 700, color: Colors.white)))),
      ),
      const SizedBox(height: 6),
      Text(level.$1, style: T(tv ? 16 : 15, w: 600, color: lit ? ink : const Color(0xFFDFE5F0))),
      const SizedBox(height: 8),
      for (final line in level.$2)
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('•  ', style: T(tv ? 15 : 14, color: mut)),
            Expanded(child: Text(line, style: T(tv ? 15 : 14, color: mut, h: 1.3))),
          ]),
        ),
      const SizedBox(height: 6),
      Text(level.$3, style: T(12.5, w: 500, color: lit ? mut : const Color(0xFF8E96A8))),
      if (q == cur && q.index > reco.index) ...[
        const SizedBox(height: 8),
        Text('Au-dessus du niveau recommandé : l\'appli peut saccader sur cet appareil.', style: T(tv ? 14 : 13, w: 600, color: lit ? const Color(0xFFA85400) : const Color(0xFFFFB45C))),
      ],
    ]);
    return FocusCard(
      focusNode: _nodes[q.index],
      radius: 18,
      focusScale: 1,
      onTap: () => _pick(q),
      child: Container(
        width: double.infinity,
        height: tv ? 340 : null,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: lit ? Colors.white : q == cur ? const Color(0xFF1D2540) : const Color(0xFF17191F), borderRadius: BorderRadius.circular(18), border: Border.all(color: q == cur ? kAccent : const Color(0x22FFFFFF), width: q == cur ? 2 : 1)),
        // télé : une traduction plus longue rétrécit au lieu d'être coupée
        child: tv ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: SizedBox(width: 236, child: body)) : body,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tv = Device.tv;
    const note = 'Les fonctions et la qualité vidéo sont les mêmes dans les 3 modes. Certains effets s\'appliquent en revenant à l\'accueil.';
    if (!tv) {
      return Column(children: [
        for (final q in Quality.values) Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(q, false)),
        Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: Text(note, style: T(13, color: kMut, h: 1.35))),
      ]);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 864,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.header) ...[
            Text('Animations', textAlign: TextAlign.center, style: T(32, w: 800, ls: -0.02)),
            const SizedBox(height: 6),
            Text(qualityIntro(true), textAlign: TextAlign.center, style: T(16, color: kMut)),
            const SizedBox(height: 18),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final q in Quality.values) ...[
              if (q.index > 0) const SizedBox(width: 16),
              Expanded(child: _card(q, true)),
            ],
          ]),
          const SizedBox(height: 14),
          Text('OK pour choisir', textAlign: TextAlign.center, style: T(14, w: 700)),
          const SizedBox(height: 4),
          Text(note, textAlign: TextAlign.center, style: T(12.5, color: kMut)),
        ]),
      ),
    );
  }
}
