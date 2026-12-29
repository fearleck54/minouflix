import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/names.dart';
import 'package:minouflix/xtream.dart';

/// noms des fournisseurs : chaînes (qualité, secours) et titres (année, 4K, préfixe de langue)
void main() {
  group('splitChannel', () {
    test('préfixe de pays et qualité retirés', () {
      final r = splitChannel('FR| TF1 HD');
      expect(r.$1, 'TF1');
      expect(r.$2, 'tf1');
      expect(r.$3, 2);
      expect(r.$4, 'HD');
    });
    test('4K et le + de Canal+', () {
      final r = splitChannel('FR| CANAL+ 4K');
      expect(r.$1, 'CANAL+');
      expect(r.$2, 'canalplus');
      expect(r.$3, 4);
      expect(r.$4, '4K');
    });
    test('FHD', () {
      final r = splitChannel('|FR| FRANCE 2 FHD');
      expect(r.$1, 'FRANCE 2');
      expect(r.$4, 'FHD');
    });
    test('flux de secours (« B » final)', () {
      final r = splitChannel('TF1 B');
      expect(r.$1, 'TF1');
      expect(r.$4, 'HD · secours');
    });
  });

  group('parseTitle', () {
    test('préfixe de langue et année', () {
      final p = parseTitle('FR - Inception (2010)', Kind.vod);
      expect(p.title, 'Inception');
      expect(p.year, '2010');
      expect(p.q, '');
      expect(p.key, 'inception');
    });
    test('qualité 4K en tête', () {
      final p = parseTitle('4K - Dune (2021)', Kind.vod);
      expect(p.title, 'Dune');
      expect(p.year, '2021');
      expect(p.q, '4K');
    });
    test('« 4KL » en tête : même film, en 4K', () {
      final p = parseTitle('4KL Thor : Le Monde des ténèbres', Kind.vod);
      expect(p.title, 'Thor : Le Monde des ténèbres');
      expect(p.q, '4K');
      expect(p.key, parseTitle('Thor Le Monde des tenebres', Kind.vod).key);
    });
    test('année et étiquette de langue en fin', () {
      final p = parseTitle('Le Parrain - 1972 MULTI', Kind.vod);
      expect(p.title, 'Le Parrain');
      expect(p.year, '1972');
    });
  });

  group('dédoublonnage', () {
    test('même titre, même catégorie : la version avec affiche gagne', () {
      final l = dedupeItems([
        Item(1, 'Inception (2010)', '', 'mp4', 'c1', Kind.vod, added: 10),
        Item(2, 'FR - Inception (2010)', 'http://exemple.org/i.jpg', 'mkv', 'c1', Kind.vod, added: 5),
        Item(3, 'Dune (2021)', '', 'mp4', 'c1', Kind.vod, added: 20),
      ]);
      expect(l.length, 2);
      expect(l.first.id, 3);     // plus récent d'abord
      expect(l.last.id, 2);
    });
    test('un seul exemplaire par titre, toutes catégories', () {
      final l = uniqueTitles([
        Item(1, 'Inception (2010)', '', 'mp4', 'c1', Kind.vod),
        Item(2, 'Inception (2010)', '', 'mp4', 'c2', Kind.vod),
      ]);
      expect(l.length, 1);
    });
    test('« Wonka » et « Wonka 4K » ne font qu\'un seul titre', () {
      final l = uniqueTitles([
        Item(1, 'Wonka (2023)', '', 'mkv', 'c1', Kind.vod),
        Item(2, 'Wonka 4K', 'http://exemple.org/w.jpg', 'mkv', 'c2', Kind.vod),
      ]);
      expect(l.length, 1);
      expect(l.first.id, 2);     // la version avec affiche
      expect(parseTitle('Wonka 4K (2023)', Kind.vod).q, '4K');
      expect(parseTitle('Wonka (2023) 4K', Kind.vod).title, 'Wonka');
    });
    test('même affiche et même année : un seul film sous deux noms', () {
      final l = uniqueTitles([
        Item(1, 'Matchbox – Le film (2026)', 'http://exemple.org/m.jpg', 'mkv', 'c1', Kind.vod),
        Item(2, 'Matchbox the Movie 4K (2026)', 'http://exemple.org/m.jpg', 'mkv', 'c2', Kind.vod),
      ]);
      expect(l.length, 1);
    });
    test('langue annoncée', () {
      expect(langTag('Wonka (2023) MULTI'), 'MULTI');
      expect(langTag('FR - Wonka VOSTFR'), 'VOSTFR');
      expect(langTag('Wonka'), '');
    });
  });

  test('Lib.recent : une playlist sans visuels montre quand même ses titres', () {
    final items = [Item(1, 'Film A', '', 'x', '10', Kind.vod), Item(2, 'Film B', '', 'x', '10', Kind.vod)];
    final lb = Lib(Kind.vod, items, {'10': 'Films libres de droits'});
    expect(lb.recent.length, 2);
  });

  test('titre de film : « (année, studio, licence) » ne garde que l\'année', () {
    final a = parseTitle('Big Buck Bunny (2008, Blender Foundation, CC-BY)', Kind.vod);
    expect(a.title, 'Big Buck Bunny');
    expect(a.year, '2008');
    final b = parseTitle('The General (1926, Buster Keaton, domaine public)', Kind.vod);
    expect(b.title, 'The General');
    expect(b.year, '1926');
  });
}
