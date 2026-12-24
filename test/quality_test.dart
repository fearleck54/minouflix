import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/quality.dart';
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() {
    Perf.ramMb = 0;
    Perf.choice = '';
    Perf.android = false;
    Device.tv = false;
  });

  test('Niveau recommandé selon la mémoire ; limites mémoire indépendantes du choix', () {
    Perf.android = true;
    Device.tv = true;
    Perf.ramMb = 1000;
    expect(Perf.recommended, Quality.light);
    Perf.ramMb = 1900;
    expect(Perf.recommended, Quality.standard);
    Perf.ramMb = 2850;
    expect(Perf.recommended, Quality.standard);      // télé : Premium au choix seulement
    Device.tv = false;
    expect(Perf.recommended, Quality.premium);
    Device.tv = true;
    Perf.ramMb = 1900;
    Perf.choice = 'premium';
    expect(Perf.level, Quality.premium);
    expect(Perf.small, isTrue);
    expect(Perf.imageCacheMb, 56);
    Perf.ramMb = 1000;      // 1 Go : le cache reste petit quel que soit le choix
    expect(Perf.imageCacheMb, 20);
    expect(Perf.img(100), 100);
    Perf.android = false;      // iPhone : le choix ne s'applique pas
    Device.tv = false;
    Perf.ramMb = 0;
    expect(Perf.level, Quality.standard);
    expect(Perf.blur, isTrue);
    expect(Perf.img(100), 100);
  });

  testWidgets('Télé : les 3 niveaux, le recommandé, et le choix à la télécommande', (t) async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    L.lang = 'fr';
    Device.tv = true;
    Perf.android = true;
    Perf.ramMb = 1900;
    t.view.physicalSize = const Size(960, 540);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: QualityScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'standard');
    for (final name in ['Léger', 'Standard', 'Premium', 'Recommandé']) {
      expect(find.text(name), findsOneWidget);
    }
    // côte à côte, entièrement visibles ; ← → passent d'un niveau à l'autre
    for (final name in ['Léger', 'Premium']) {
      expect(t.getRect(find.text(name)).top, closeTo(t.getRect(find.text('Standard')).top, 1));
    }
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pump(const Duration(seconds: 1));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'premium');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pump(const Duration(seconds: 1));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'light');
    await t.tap(find.text('Premium'));
    await t.pump(const Duration(seconds: 1));
    expect(Perf.level, Quality.premium);
    expect(Store.str('fx'), 'premium');
    expect(find.textContaining('saccader'), findsOneWidget);
    await t.tap(find.text('Standard'));
    await t.pump(const Duration(seconds: 1));
    expect(Store.str('fx'), '');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
