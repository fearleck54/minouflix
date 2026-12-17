import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/names.dart';
import 'package:minouflix/xtream.dart';

void main() {
  test('tntSort : noms du fournisseur reconnus (HDR, CH2, C8…)', () {
    Chan c(String n) => Chan(n, n, '', 'tnt', '', const []);
    final l = tntSort([c('M6 FHD'), c('C8'), c('FRANCE CH2 HDR'), c('TF1 HD'), c('FRANCE 3'), c('CANAL+'), c('FRANCE 5'), c('ARTE')]);
    expect([for (final x in l) x.name], ['TF1 HD', 'FRANCE CH2 HDR', 'FRANCE 3', 'FRANCE 5', 'M6 FHD', 'ARTE', 'CANAL+', 'C8']);
  });

  test('groupChannels : TF1, TF1 HD et TF1 4K rangées dans des catégories différentes forment une seule chaîne', () {
    final items = [
      Item(1, 'FR | TF1', '', 'ts', '1', Kind.live),
      Item(2, 'FR | TF1 HD', '', 'ts', '2', Kind.live),
      Item(3, 'FR | TF1 4K', '', 'ts', '3', Kind.live),
      Item(4, 'FR | FRANCE 2 HD', '', 'ts', '2', Kind.live),
    ];
    final g = groupChannels(items, {'1': 'FR | TNT', '2': 'FR | HD', '3': 'FR | 4K UHD'});
    expect(g.length, 2);
    final tf1 = g.firstWhere((c) => c.key == 'tf1');
    expect(tf1.v.length, 3);
    expect(tf1.theme, 'tnt');
  });
}
