import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/choice.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/store.dart';
import 'package:minouflix/ui.dart';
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
    L.lang = 'fr';
  });
  tearDown(() => Device.tv = false);

  testWidgets('Réglages › Langue : le curseur est sur la langue en cours, flèches et OK choisissent', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var sel = 'fr';
    final picked = <String>[];
    await t.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, set) => Scaffold(
          body: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: LargeTitle(
              title: 'Langue de l\'appli',
              onBack: () {},
              children: [
                ChoiceGrid(
                  flags: true,
                  options: [for (final c in L.supported) (c, L.names[c]!)],
                  selected: sel,
                  onPick: (v) async {
                    picked.add(v);
                    set(() => sel = v);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    expect(_focusOn(t, 'Français'), isTrue, reason: 'curseur sur la langue en cours');
    await _press(t, LogicalKeyboardKey.arrowRight);
    expect(_focusOn(t, 'English'), isTrue, reason: '→ passe à la carte suivante');
    await _press(t, LogicalKeyboardKey.select);
    expect(picked, ['en'], reason: 'OK choisit la langue');
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focusOn(t, 'Deutsch') || _focusOn(t, 'Português') || _focusOn(t, 'Español'), isTrue, reason: '↓ descend à la ligne suivante');
    await _press(t, LogicalKeyboardKey.select);
    expect(picked.length, 2);
    await t.pump(const Duration(seconds: 1));
  });
}
