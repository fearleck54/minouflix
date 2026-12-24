import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/ui.dart';

/// navigation à la télécommande : rangées d'affiches dans une liste verticale (comme l'accueil)
Widget _app(List<int> counts, Map<String, FocusNode> nodes) => MaterialApp(
      home: Scaffold(
        body: ListView(cacheExtent: 1800, children: [
          for (var r = 0; r < counts.length; r++)
            SizedBox(
              height: 200,
              child: ListView(
                scrollDirection: Axis.horizontal,
                cacheExtent: 1200,
                children: [
                  for (var c = 0; c < counts[r]; c++)
                    SizedBox(
                      width: 150,
                      child: FocusCard(
                        focusNode: nodes['r$r-c$c'] = FocusNode(),
                        autofocus: r == 0 && c == 0,
                        onTap: () {},
                        child: const SizedBox(width: 140, height: 190),
                      ),
                    ),
                ],
              ),
            ),
        ]),
      ),
    );

String? _focused(Map<String, FocusNode> n) => n.entries.where((e) => e.value.hasFocus).map((e) => e.key).firstOrNull;

Future<void> _press(WidgetTester t, LogicalKeyboardKey k, [int n = 1]) async {
  for (var i = 0; i < n; i++) {
    await t.sendKeyEvent(k);
    await t.pumpAndSettle();
  }
}

void main() {
  setUp(() => Device.tv = true);
  tearDown(() => Device.tv = false);

  testWidgets('droite : jamais de saut à la ligne suivante, bloqué au bout', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    final nodes = <String, FocusNode>{};
    await t.pumpWidget(_app([4, 3, 5], nodes));
    await t.pumpAndSettle();
    expect(_focused(nodes), 'r0-c0');
    await _press(t, LogicalKeyboardKey.arrowRight, 3);
    expect(_focused(nodes), 'r0-c3');
    await _press(t, LogicalKeyboardKey.arrowRight, 3);
    expect(_focused(nodes), 'r0-c3');
  });

  testWidgets('bas : toujours la rangée voisine, même depuis la droite', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    final nodes = <String, FocusNode>{};
    await t.pumpWidget(_app([12, 2, 6], nodes));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowRight, 9);
    expect(_focused(nodes), 'r0-c9');
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focused(nodes)?.startsWith('r1-'), isTrue, reason: 'doit descendre sur la 2e rangée, pas sauter à la 3e : ${_focused(nodes)}');
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focused(nodes)?.startsWith('r2-'), isTrue, reason: _focused(nodes));
  });

  testWidgets('haut : on remonte rangée par rangée jusqu\'à la première', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    final nodes = <String, FocusNode>{};
    await t.pumpWidget(_app([6, 6, 6, 6, 6, 6, 6, 6], nodes));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowDown, 7);
    expect(_focused(nodes)?.startsWith('r7-'), isTrue, reason: _focused(nodes));
    await _press(t, LogicalKeyboardKey.arrowUp, 7);
    expect(_focused(nodes)?.startsWith('r0-'), isTrue, reason: 'doit remonter tout en haut : ${_focused(nodes)}');
  });

  testWidgets('depuis un bouton au milieu du menu, on arrive sur la première affiche', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    final nodes = <String, FocusNode>{};
    final pill = FocusNode();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(
            top: 120,
            child: ListView(children: [
              SizedBox(
                height: 200,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (var c = 0; c < 8; c++) SizedBox(width: 150, child: FocusCard(focusNode: nodes['r0-c$c'] = FocusNode(), onTap: () {}, child: const SizedBox(width: 140, height: 190))),
                ]),
              ),
            ]),
          ),
          Positioned(top: 0, left: 600, child: SizedBox(width: 200, height: 100, child: FocusCard(focusNode: pill, autofocus: true, onTap: () {}, child: const SizedBox(width: 190, height: 90)))),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focused(nodes), 'r0-c0');
  });

  testWidgets('grille fixe (clavier) : bas reste dans la même colonne', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    final nodes = <String, FocusNode>{};
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          for (var r = 0; r < 3; r++)
            Row(children: [
              for (var c = 0; c < 6; c++) SizedBox(width: 100, height: 80, child: FocusCard(focusNode: nodes['r$r-c$c'] = FocusNode(), autofocus: r == 0 && c == 4, onTap: () {}, child: const SizedBox(width: 90, height: 70))),
            ]),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowDown, 2);
    expect(_focused(nodes), 'r2-c4');
  });

  testWidgets('barre au-dessus : on y monte puis on redescend sur la PREMIÈRE rangée, même liste défilée', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    final nodes = <String, FocusNode>{};
    final pill = FocusNode();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(
            top: 120,
            child: ListView(cacheExtent: 1800, children: [
              for (var r = 0; r < 8; r++)
                SizedBox(
                  height: 200,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (var c = 0; c < 6; c++) SizedBox(width: 150, child: FocusCard(focusNode: nodes['r$r-c$c'] = FocusNode(), onTap: () {}, child: const SizedBox(width: 140, height: 190))),
                  ]),
                ),
            ]),
          ),
          Positioned(top: 0, left: 0, child: SizedBox(width: 300, height: 100, child: FocusCard(focusNode: pill, preferred: true, autofocus: true, onTap: () {}, child: const SizedBox(width: 280, height: 90)))),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focused(nodes), 'r0-c0');
    await _press(t, LogicalKeyboardKey.arrowDown, 6);
    expect(_focused(nodes)?.startsWith('r6-'), isTrue, reason: _focused(nodes));
    await _press(t, LogicalKeyboardKey.arrowUp, 6);
    expect(_focused(nodes)?.startsWith('r0-'), isTrue, reason: 'doit repasser par la 1re rangée : ${_focused(nodes)}');
    await _press(t, LogicalKeyboardKey.arrowUp);
    expect(pill.hasFocus, isTrue);
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focused(nodes)?.startsWith('r0-'), isTrue, reason: _focused(nodes));
  });

  testWidgets('colonne fixe à gauche + liste à droite : → mène au contenu, ← revient à la colonne, jamais à la barre du haut', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final n = <String, FocusNode>{};
    Widget card(String k, {bool af = false}) => SizedBox(width: 200, height: 100, child: FocusCard(focusNode: n[k] = FocusNode(), autofocus: af, onTap: () {}, child: const SizedBox(width: 190, height: 90)));
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          SizedBox(height: 90, child: Row(children: [card('top0'), card('top1')])),      // barre du haut
          Expanded(
            child: Row(children: [
              SizedBox(width: 260, child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [card('a', af: true), card('b'), card('c')])),      // colonne fixe, pas dans une liste
              Expanded(
                child: ListView(children: [
                  Row(children: [card('r0c0'), card('r0c1')]),
                  Row(children: [card('r1c0'), card('r1c1')]),
                  Row(children: [card('r2c0'), card('r2c1')]),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    expect(_focused(n), 'a');
    await _press(t, LogicalKeyboardKey.arrowRight);
    expect(_focused(n), isNotNull);
    expect(_focused(n)!.startsWith('r'), isTrue, reason: '→ depuis la colonne fixe mène au contenu');
    await _press(t, LogicalKeyboardKey.arrowLeft);
    expect(_focused(n), anyOf('a', 'b', 'c'), reason: '← depuis le contenu revient à la colonne, pas à la barre du haut');
  });
}
