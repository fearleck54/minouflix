import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/screens.dart';
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Téléphone : un interrupteur d\'une sous-page de réglages change à l\'écran', (t) async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    Device.tv = false;
    L.lang = 'fr';
    t.view.physicalSize = const Size(440, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: SettingsScreen(progress: ValueNotifier((0, 0)), onKid: () {}, onRefresh: () {}, onSelection: () {}, onLogout: () {}, onSport: (_) async {})));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Lecture'));
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(seconds: 1));      // la sous-page s'ouvre
    }
    expect(find.text('Épisode suivant'), findsOneWidget);
    bool value() => t.widget<Switch>(find.descendant(of: find.ancestor(of: find.text('Épisode suivant'), matching: find.byType(Row)).first, matching: find.byType(Switch))).value;
    expect(value(), isTrue);
    await t.tap(find.text('Épisode suivant'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(value(), isFalse);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 5));      // laisse finir les minuteries des réglages
  });
}
