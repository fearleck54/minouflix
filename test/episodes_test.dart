import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/episodes.dart';
import 'package:minouflix/perf.dart';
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
