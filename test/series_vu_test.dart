import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('la série passe « Déjà vu » quand tous ses épisodes sont cochés', () async {
    await Store.setSeen('ep:1', true);
    await Store.checkSeries(9, [1, 2]);
    expect(Store.isSeen('series:9'), false);
    await Store.setSeen('ep:2', true);
    await Store.checkSeries(9, [1, 2]);
    expect(Store.isSeen('series:9'), true);
    expect(Store.epSeen(1, 9), true);
  });

  test('les titres terminés ne chassent pas ceux en cours', () {
    Prog p(int i, bool hidden) => Prog(kind: 'ep', id: i, ext: 'mp4', name: '', icon: '', hidden: hidden);
    final l = Store.trimProg([for (var i = 0; i < 100; i++) p(i, true), p(100, false)]);
    expect(l.length, 61);
    expect(l.last.id, 100);
  });
}
