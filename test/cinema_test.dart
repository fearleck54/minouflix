import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/cinema.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/ui.dart';

/// accueil télé « cinéma » : la rangée et l'élément sélectionnés restent à la même place
void main() {
  setUp(() => Device.tv = true);
  tearDown(() => Device.tv = false);

  testWidgets('droite et bas : le curseur reste en haut à gauche, aucune erreur d\'affichage', (t) async {
    t.view.physicalSize = const Size(960, 462);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final nodes = <String, FocusNode>{};
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TvCinemaHome(
          builder: (pw) => ListView(cacheExtent: 1100, padding: const EdgeInsets.only(bottom: 400), children: [
            for (var r = 0; r < 4; r++)
              Rail(
                title: 'Rangée $r',
                height: pw * 1.5,
                count: 8,
                builder: (_, c) => SizedBox(width: pw, child: FocusCard(focusNode: nodes['r$r-c$c'] ??= FocusNode(), autofocus: r == 0 && c == 0, onTap: () {}, child: const SizedBox.expand())),
              ),
          ]),
        ),
      ),
    ));
    await t.pumpAndSettle();
    Future<void> press(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await t.pumpAndSettle();
    }

    final start = nodes['r0-c0']!.rect.topLeft;
    for (var i = 0; i < 7; i++) {
      await press(LogicalKeyboardKey.arrowRight);
    }
    expect(nodes['r0-c7']!.hasFocus, isTrue);
    expect((nodes['r0-c7']!.rect.left - start.dx).abs(), lessThan(2));
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.arrowDown);
    final last = nodes.entries.firstWhere((e) => e.value.hasFocus);
    expect(last.key.startsWith('r3'), isTrue);
    expect((last.value.rect.top - start.dy).abs(), lessThan(2));
    await press(LogicalKeyboardKey.arrowUp);
    expect(nodes.entries.firstWhere((e) => e.value.hasFocus).key.startsWith('r2'), isTrue);
    expect(t.takeException(), isNull);
  });
}
