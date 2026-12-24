import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Text;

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
          'Changement de page instantané',
          'Sélection encadrée, sans zoom',
          'Visuels fixes, fonds simples',
        ],
        'Images à 60 % · cache 36 Mo · conseillé sous 1,6 Go de mémoire',
      ),
      (
        'Agréable et animé',
        [
          'Images nettes',
          'Transitions en fondu',
          if (tv) 'Zoom léger sur la sélection' else 'L\'affiche grandit jusqu\'à la fiche',
          if (tv) 'Les épisodes arrivent en glissant',
        ],
        tv ? 'Images à 100 % · cache 56 Mo · conseillé à partir de 2 Go de mémoire' : 'Images à 100 % · cache 100 Mo · conseillé à partir de 2 Go de mémoire',
      ),
      (
        'Le grand spectacle : tout est animé',
        [
          'Tout le Standard, avec des images HD',
          'Zoom lent sur les grands visuels',
          if (tv) 'Halo à la couleur de l\'affiche sélectionnée',
          if (tv) 'Transitions cinéma, épisodes en cascade, fond animé' else 'Effet verre dépoli sur les menus et les barres',
          if (!tv) 'Bande-annonce lancée sans le son sur la fiche',
        ],
        'Images à 125 % · cache 128 Mo · conseillé à partir de 3 Go de mémoire',
      ),
    ];

class QualityScreen extends StatefulWidget {
  const QualityScreen({super.key});
  @override
  State<QualityScreen> createState() => _QualityScreenState();
}

class _QualityScreenState extends State<QualityScreen> {
  final _nodes = [for (final q in Quality.values) FocusNode(debugLabel: q.name)];

  @override
  void initState() {
    super.initState();
    // télécommande : la sélection arrive sur le niveau actuel (après le focus automatique de la page, qui prend la 1re ligne)
    if (Device.tv) {
      WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _nodes[Perf.level.index].requestFocus();
          }));
    }
  }

  @override
  void dispose() {
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(Quality q) async {
    final v = q == Perf.recommended && q != Quality.premium ? '' : q.name;      // Premium choisi à la main active aussi la bande-annonce
    await Store.setStr('fx', v);
    Perf.choice = v;
    Perf.tuneImageCache();
    Aurora.tick.value++;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tv = Device.tv, levels = qualityLevels(tv), reco = Perf.recommended, cur = Perf.level;
    return Scaffold(
      body: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: LargeTitle(title: 'Qualité d\'affichage', onBack: () => Navigator.pop(context), children: [
          if (Perf.ramMb > 0)
            Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text('Mémoire de cet appareil : ${(Perf.ramMb / 1024).toStringAsFixed(1)} Go', style: T(tv ? 16 : 14, color: kMut))),
          for (final q in Quality.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FocusCard(
                focusNode: _nodes[q.index],
                radius: 18,
                focusScale: 1,
                onTap: () => _pick(q),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: q == cur ? const Color(0xFF1D2540) : const Color(0xFF17191F), borderRadius: BorderRadius.circular(18), border: Border.all(color: q == cur ? kAccent : const Color(0x22FFFFFF), width: q == cur ? 2 : 1)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(kQualityNames[q.index], style: T(tv ? 22 : 20, w: 750)),
                      if (q == reco) ...[
                        const SizedBox(width: 10),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(8)), child: Text('Recommandé', style: T(12, w: 700, color: Colors.white))),
                      ],
                      const Spacer(),
                      if (q == cur) const Icon(CupertinoIcons.checkmark_circle_fill, color: Colors.white, size: 22),
                    ]),
                    const SizedBox(height: 4),
                    Text(levels[q.index].$1, style: T(tv ? 16 : 15, w: 600, color: const Color(0xFFDFE5F0))),
                    const SizedBox(height: 8),
                    for (final line in levels[q.index].$2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('•  ', style: T(tv ? 15 : 14, color: kMut)),
                          Expanded(child: Text(line, style: T(tv ? 15 : 14, color: kMut, h: 1.3))),
                        ]),
                      ),
                    const SizedBox(height: 6),
                    Text(levels[q.index].$3, style: T(12.5, w: 500, color: const Color(0xFF8E96A8))),
                    if (q == cur && q.index > reco.index) ...[
                      const SizedBox(height: 8),
                      Text('Au-dessus du niveau recommandé : l\'appli peut saccader sur cet appareil.', style: T(tv ? 14 : 13, w: 600, color: const Color(0xFFFFB45C))),
                    ],
                  ]),
                ),
              ),
            ),
          Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 20), child: Text('Les fonctions et la qualité vidéo sont les mêmes dans les 3 modes. Certains effets s\'appliquent en revenant à l\'accueil.', style: T(13, color: kMut, h: 1.35))),
        ]),
      ),
    );
  }
}
