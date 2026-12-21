import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show EnginePhase;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/screens.dart';
import 'package:minouflix/sources.dart';
import 'package:minouflix/store.dart';
import 'package:minouflix/xtream.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _press(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pump(const Duration(milliseconds: 350));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    Device.tv = true;
    L.lang = 'fr';
  });
  tearDown(() => Device.tv = false);

  testWidgets('Modifier la source à la télécommande : le curseur atteint le sélecteur, les champs et le clavier', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: SourceEditScreen(id: '', name: 'Ma source', creds: Creds('http://h.exemple:80', 'moi', 'secret'))));
    await t.pump(const Duration(seconds: 1));
    // ↑ : le sélecteur Xtream / M3U ; → puis OK : bascule sur playlist
    await _press(t, LogicalKeyboardKey.arrowUp);
    await _press(t, LogicalKeyboardKey.arrowRight);
    await _press(t, LogicalKeyboardKey.select);
    expect(find.text('Adresse de la playlist (http://…)'), findsOneWidget, reason: 'le sélecteur répond à la télécommande');
    // ↓ jusqu'aux champs : OK sur l'adresse ouvre le clavier à l'écran
    await _press(t, LogicalKeyboardKey.arrowLeft);
    await _press(t, LogicalKeyboardKey.select);
    expect(find.text('Adresse du serveur (http://…)'), findsOneWidget);
    await _press(t, LogicalKeyboardKey.arrowDown);
    await _press(t, LogicalKeyboardKey.arrowDown);
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('OK'), findsOneWidget, reason: 'OK sur un champ ouvre le clavier : on peut donc modifier les informations');
  });

  testWidgets('Recherche à la télécommande : le curseur est sur la barre, OK ouvre le clavier, Retour ramène sur la barre', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await Store.addRecentSearch('petit ours');
    await t.pumpWidget(MaterialApp(home: SearchScreen(items: [Item(1, 'Un film', '', 'mp4', '1', Kind.vod)], onOpen: (_) {})));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('OK'), findsNothing, reason: 'le clavier ne s\'ouvre plus tout seul');
    expect(find.text('petit ours'), findsOneWidget, reason: 'l\'historique est visible');
    await _press(t, LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('OK'), findsOneWidget, reason: 'OK sur la barre ouvre le clavier');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(find.text('OK'), findsNothing, reason: 'Retour ferme le clavier');
    // le curseur est revenu : ↓ va sur l'historique, pas dans le vide
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(FocusManager.instance.primaryFocus, isNotNull);
  });
}
