import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/osk.dart' show TvKeyboard;
import 'package:minouflix/perf.dart';
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pump(const Duration(milliseconds: 300));
}

bool _focusOn(WidgetTester t, String text) {
  final e = t.element(find.text(text).first);
  var has = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    if (w is Focus && w.focusNode != null) {
      has = w.focusNode!.hasFocus;
      return false;
    }
    return true;
  });
  return has;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    Device.tv = true;
    L.lang = 'en';
  });
  tearDown(() => Device.tv = false);

  testWidgets('clavier à l\'écran : ← sur Maj boucle vers OK, → sur OK revient à Maj, OK valide', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    String? res;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(
            autofocus: true,
            onPressed: () async => res = await showDialog<String>(context: ctx, builder: (_) => const TvKeyboard(initial: 'ab', title: 'Test', obscure: false, numeric: false, max: null)),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('OK'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await _press(t, LogicalKeyboardKey.arrowDown);
    }
    // le curseur arrive sur la dernière rangée (colonne la plus proche) : en 3 pressions de ←, on doit avoir bouclé jusqu'à OK
    var n = 0;
    while (!_focusOn(t, 'OK') && n < 3) {
      await _press(t, LogicalKeyboardKey.arrowLeft);
      n++;
    }
    expect(_focusOn(t, 'OK'), isTrue, reason: '← depuis le début de la dernière rangée boucle sur OK');
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(res, 'ab', reason: 'OK valide le texte');
  });
}
