import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/episodes.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/store.dart';
import 'package:minouflix/ui.dart';

List<EpCard> _eps(int n) => [for (var i = 1; i <= n; i++) EpCard(id: i, number: i, name: 'Titre $i', overview: 'Résumé $i')];

String? _focus() => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pumpAndSettle();
}

void _tvScreen(WidgetTester t) {
  t.view.physicalSize = const Size(1920, 1080);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() => Device.tv = true);
  tearDown(() => Device.tv = false);

  testWidgets('fiche : ↓ arrive sur l’épisode à reprendre, puis le curseur suit au retour du lecteur', (t) async {
    _tvScreen(t);
    var resume = 11;
    late StateSetter set;
    final played = <int>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          Align(alignment: Alignment.centerLeft, child: FocusCard(autofocus: true, focusNode: FocusNode(debugLabel: 'lecture'), onTap: () {}, child: const SizedBox(width: 160, height: 50))),
          StatefulBuilder(builder: (_, s) {
            set = s;
            return EpisodeRow(items: _eps(20), resume: resume, onPlay: played.add, onLong: (_) {});
          }),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focus(), 'épisode 12');
    expect(find.text('Résumé 12'), findsOneWidget);
    await _press(t, LogicalKeyboardKey.select);
    expect(played, [11]);
    set(() => resume = 12);
    await t.pumpAndSettle();
    expect(_focus(), 'épisode 13');
  });

  testWidgets('fiche : le curseur reste dans la rangée quand la saison change au retour', (t) async {
    _tvScreen(t);
    var first = 1, resume = 4;
    late StateSetter set;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          Align(alignment: Alignment.centerLeft, child: FocusCard(autofocus: true, focusNode: FocusNode(debugLabel: 'lecture'), onTap: () {}, child: const SizedBox(width: 160, height: 50))),
          StatefulBuilder(builder: (_, s) {
            set = s;
            return EpisodeRow(items: [for (var i = first; i < first + 5; i++) EpCard(id: i, number: i, name: 'Titre $i')], resume: resume, onPlay: (_) {}, onLong: (_) {});
          }),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focus(), 'épisode 5');
    set(() {
      first = 101;
      resume = 0;
    });
    await t.pumpAndSettle();
    expect(_focus(), 'épisode 101');
  });

  test('liste du lecteur : un épisode fini repart du début, un épisode commencé reprend', () {
    Prog p(int pos, [int dur = 100000]) => Prog(kind: 'ep', id: 7, sid: 1, ext: 'mp4', name: 'É7', icon: '', pos: pos, dur: dur);
    expect(startProg(p(95000), [p(95000)]).pos, 0);
    expect(startProg(p(95000), const []).pos, 0);
    expect(startProg(p(0), [p(40000)]).pos, 40000);
  });

  testWidgets('lecteur remplacé : l’écran d’origine n’est prévenu qu’à la fermeture du dernier', (t) async {
    late BuildContext home, player;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      home = c;
      return const Scaffold();
    })));
    var closed = false;
    Widget page() => Builder(builder: (c) {
          player = c;
          return const Scaffold();
        });
    Navigator.push(home, softRoute((_) => page())).then((_) => closed = true);
    await t.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      replaceRoute(player, softRoute((_) => page()));
      await t.pumpAndSettle();
      expect(closed, false);
    }
    Navigator.pop(player);
    await t.pumpAndSettle();
    expect(closed, true);
  });

  testWidgets('lecteur : la liste s’ouvre sur l’épisode en cours, ↓ puis OK choisit le suivant, Retour ferme', (t) async {
    _tvScreen(t);
    int? picked = -1;
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const Scaffold();
    })));
    final eps = [for (var i = 1; i <= 30; i++) ('S1 · É$i', i < 15)];
    episodePanel(ctx, eps, 14).then((v) => picked = v);
    await t.pumpAndSettle();
    expect(find.text('S1 · É15'), findsOneWidget);
    await _press(t, LogicalKeyboardKey.arrowDown);
    await _press(t, LogicalKeyboardKey.select);
    expect(picked, 15);
    picked = -1;
    episodePanel(ctx, eps, 14).then((v) => picked = v);
    await t.pumpAndSettle();
    Navigator.of(ctx).pop();
    await t.pumpAndSettle();
    expect(picked, null);
  });
}
