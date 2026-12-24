import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/names.dart';
import 'package:minouflix/screens.dart' show dedupCont, hideCont;
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('épisode suivant : proposé dans « Continuer à regarder » sans avoir été commencé, puis remplacé par la vraie reprise', () async {
    final e2 = Prog(kind: 'ep', id: 2, sid: 9, ext: 'mkv', name: 'S1 · É2', icon: '', sname: 'Série', nextUp: true);
    await Store.saveProg(e2);
    expect(Store.progress().map((p) => p.key), ['ep:2'], reason: 'l\'épisode suivant apparaît sans position');
    expect(Store.progress().first.nextUp, true);
    // il est regardé plus de 20 s : c'est une reprise normale
    final e2b = Prog(kind: 'ep', id: 2, sid: 9, ext: 'mkv', name: 'S1 · É2', icon: '', sname: 'Série', pos: 60000, dur: 1500000);
    await Store.saveProg(e2b);
    expect(Store.progress().single.nextUp, false);
    // épisode fini (retiré) : il ne reste pas
    final e1 = Prog(kind: 'ep', id: 1, sid: 9, ext: 'mkv', name: 'S1 · É1', icon: '', sname: 'Série', pos: 1400000, dur: 1500000, hidden: true);
    await Store.saveProg(e1);
    expect(Store.progress().map((p) => p.key), ['ep:2']);
  });

  test('une série = une seule carte, et « Retirer » ne fait pas revenir un ancien épisode', () async {
    for (final (id, t) in [(4, 100), (6, 200), (13, 300)]) {
      await Store.saveProg(Prog(kind: 'ep', id: id, sid: 9, ext: 'mkv', name: 'S1 · É$id', icon: '', sname: 'Série', t: t, nextUp: true));
    }
    expect(dedupCont(Store.progress()).map((p) => p.key), ['ep:13']);
    expect((await hideCont(dedupCont(Store.progress()).first)).length, 3);
    expect(Store.progress(), isEmpty);
  });

  test('plateformes : les noms de fournisseurs TMDB sont reconnus', () {
    expect(platOf('Netflix'), 'netflix');
    expect(platOf('Disney Plus'), 'disney');
    expect(platOf('Amazon Prime Video'), 'prime');
    expect(platOf('Apple TV Plus'), 'apple');
    expect(platOf('Canal+'), 'canal');
    expect(platOf('Max'), 'max');
    expect(platOf('SkyShowtime'), 'skyshowtime');
    expect(platOf('Un autre service'), isNull);
  });
}
