import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/about.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/l10n_de.dart';
import 'package:minouflix/l10n_en.dart';
import 'package:minouflix/l10n_es.dart';
import 'package:minouflix/l10n_pt.dart';
import 'package:minouflix/nouveautes.dart';
import 'package:minouflix/onboarding.dart' show Aurora;
import 'package:minouflix/screens.dart' show trackName;
import 'package:minouflix/tmdb.dart' show certLabel;

/// textes restés en français dans les autres langues (relevés le 24/12) : page Nouveautés d'Android, confidentialité, fonds de l'appli, textes à valeur variable
void main() {
  tearDown(() => L.lang = 'fr');

  test('Nouveautés (Android), confidentialité et fonds : présents dans les 4 dictionnaires', () {
    final keys = <String>[
      for (final n in kAndroidV1) ...[n.$1, ...n.$2],
      for (final p in kPrivacy) ...[if (p.$1 != 'TMDB') p.$1, p.$2],      // « TMDB » : nom propre
      for (final s in Aurora.styles) s.$2,
      ...Aurora.notes.values,
    ];
    final maps = {'en': kEn, 'es': kEs, 'de': kDe, 'pt': kPt};
    for (final m in maps.entries) {
      for (final k in keys) {
        expect(m.value.containsKey(k), isTrue, reason: '${m.key} : « $k »');
      }
    }
  });

  test('les bandes-annonces (retirées) ne sont plus annoncées', () {
    for (final n in kAndroidV1) {
      for (final l in n.$2) {
        expect(l.toLowerCase().contains('bande'), isFalse, reason: l);
      }
    }
  });

  test('textes à valeur variable et pistes traduits en anglais', () {
    L.lang = 'en';
    expect(L.tr('Afficher 3 titres'), 'Show 3 titles');
    expect(L.tr('Afficher 1 titre'), 'Show 1 title');
    expect(L.tr('Avec Tom Hanks'), 'With Tom Hanks');
    expect(L.tr('Qualité FHD'), 'Quality FHD');
    expect(L.tr('Cette source ne répond pas · version 2 sur 3'), "This source isn't responding · version 2 of 3");
    expect(L.tr('Version 1.0 · Fonctionnalités'), 'Version 1.0 · Features');
    expect(L.tr('Son : synchronisation audio, mode nuit, dialogues renforcés ; sous-titres en ligne.'), 'Sound: audio sync, night mode, enhanced dialogue; online subtitles.');
    // le gabarit le plus précis l'emporte sur les plus généraux (« {} jours », « Saison {} », « Épisode {} »)
    expect(L.tr('il y a 3 jours'), '3 days ago');
    expect(L.tr('Saison 2 - Épisode 5'), 'Season 2 - Episode 5');
    expect(L.tr('Épisode suivant dans 8 s'), 'Next episode in 8 s');
    // erreurs du fournisseur et test de la source
    expect(L.tr('Identifiants refusés par le fournisseur (code 401).'), 'Credentials rejected by the provider (code 401).');
    expect(L.tr('Le fournisseur répond en 230 ms.'), 'The provider responds in 230 ms.');
    expect(L.tr('Movies : 3/3 catégories chargées.'), 'Movies: 3/3 categories loaded.');
    // le bouton qui lance la lecture dit « Play », la rubrique des réglages reste « Playback »
    expect(L.tr(kPlay), 'Play');
    expect(L.tr('Lecture'), 'Playback');
    expect(kPlay.replaceAll('\u2060', ''), 'Lecture', reason: 'en français, le bouton affiche toujours « Lecture »');
    // classification : « Tout public » au lieu de « -TP »
    expect(certLabel('TP'), 'Tout public');
    expect(certLabel('12'), '-12');
    expect(certLabel('NR'), '');
    expect(L.tr(certLabel('U')), 'All audiences');
    expect(trackName('kor', null, 0), 'Korean');
    expect(trackName('fre', 'VFF', 0), 'French · France (VFF)');
  });
}
