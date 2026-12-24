import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/onboarding.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// parcours de configuration à la télécommande (flèches + OK seulement), de bout en bout : langue → version → goûts → fin
Future<void> _press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pump(const Duration(milliseconds: 350));
}

/// le widget qui porte ce texte (ou l'un de ses parents) a-t-il le focus clavier ?
bool _focusOn(WidgetTester t, String text) {
  final e = t.element(find.text(text).first);
  var has = false;
  e.visitAncestorElements((a) {
    if (a.widget is Focus) {
      final f = a.widget as Focus;
      final n = f.focusNode;
      if (n != null && n.hasFocus) has = true;
      if (n != null) return false;
    }
    return true;
  });
  return has || (Focus.maybeOf(e)?.hasFocus ?? false);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    Device.tv = true;
    L.lang = 'fr';
  });
  tearDown(() => Device.tv = false);

  testWidgets('configuration télé : tout se fait aux flèches et à OK', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var done = false;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: OnboardingFlow(onDone: () => done = true))));
    await t.pump(const Duration(seconds: 1));

    // 1. langue : le curseur est sur la langue en cours
    expect(find.text('Quelle langue préfères-tu ?'), findsOneWidget);
    expect(_focusOn(t, 'Français'), isTrue, reason: 'curseur sur la langue choisie');
    await _press(t, LogicalKeyboardKey.arrowLeft);
    expect(_focusOn(t, 'Continuer'), isTrue, reason: '← mène à Continuer');
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));

    // 2. version : le curseur doit déjà être sur un choix, et → depuis Continuer doit y mener
    expect(find.text('Quelle version préfères-tu ?'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(_focusOn(t, 'VF'), isTrue, reason: 'curseur sur le premier choix (pas sur Continuer)');
    await _press(t, LogicalKeyboardKey.arrowLeft);
    expect(_focusOn(t, 'Continuer'), isTrue);
    await _press(t, LogicalKeyboardKey.arrowRight);
    expect(_focusOn(t, 'VF') || _focusOn(t, 'VOSTFR') || _focusOn(t, 'VO'), isTrue, reason: '→ depuis Continuer mène aux choix');
    // cocher VF (ou le choix où l'on est), puis Continuer devient utilisable
    await _press(t, LogicalKeyboardKey.select);
    await _press(t, LogicalKeyboardKey.arrowLeft);
    expect(_focusOn(t, 'Continuer'), isTrue);
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));

    // 3. goûts : cocher « Films », puis terminer (« Terminer » : pas de sport, donc plus d'autre étape)
    expect(find.text('Que regardez-vous ?'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(_focusOn(t, 'Films'), isTrue, reason: 'curseur sur le premier goût');
    await _press(t, LogicalKeyboardKey.select);
    expect(find.text('Terminer'), findsOneWidget);
    await _press(t, LogicalKeyboardKey.arrowLeft);
    expect(_focusOn(t, 'Terminer'), isTrue);
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(done, isTrue, reason: 'le parcours se termine');
    await t.pump(const Duration(seconds: 4));      // laisse partir l'enregistrement différé des réglages
  });

  testWidgets('configuration télé : Retour revient en arrière à chaque étape, puis à l\'écran d\'avant', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var back = false;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: OnboardingFlow(onDone: () {}, onBack: () => back = true))));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Quelle langue préfères-tu ?'), findsOneWidget);
    // langue → version → goûts
    await _press(t, LogicalKeyboardKey.arrowLeft);
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Quelle version préfères-tu ?'), findsOneWidget);
    await _press(t, LogicalKeyboardKey.select);      // coche le choix sous le curseur
    await _press(t, LogicalKeyboardKey.arrowLeft);
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Que regardez-vous ?'), findsOneWidget);
    // Retour (touche de la télécommande) : goûts → version → langue → écran d'avant
    await t.binding.handlePopRoute();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Quelle version préfères-tu ?'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Quelle langue préfères-tu ?'), findsOneWidget);
    expect(back, isFalse);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(seconds: 1));
    expect(back, isTrue, reason: 'Retour depuis la 1re question rend la main à l\'écran d\'avant');
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('premier lancement Android télé : la qualité d\'affichage se choisit après la langue', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Perf.android = true;
    Perf.ramMb = 1900;
    addTearDown(() {
      Perf.android = false;
      Perf.ramMb = 0;
      Perf.choice = '';
    });
    await t.pumpWidget(MaterialApp(home: Scaffold(body: OnboardingFlow(onDone: () {}))));
    await t.pump(const Duration(seconds: 1));
    await _press(t, LogicalKeyboardKey.arrowLeft);
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Qualité d\'affichage'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'standard', reason: 'niveau recommandé présélectionné');
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Quelle version préfères-tu ?'), findsOneWidget);
    // Retour : on revient à la qualité
    await t.binding.handlePopRoute();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Qualité d\'affichage'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
