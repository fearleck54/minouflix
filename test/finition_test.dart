import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/screens.dart' show GridScreen, LoginScreen;
import 'package:minouflix/store.dart';
import 'package:minouflix/ui.dart';
import 'package:minouflix/xtream.dart' show Cat, Creds, Kind, smallSourcePick;
import 'package:shared_preferences/shared_preferences.dart';

/// passe de finition (24/12) : sélection visible sur les boutons blancs, cases de chargement
void main() {
  setUp(() => L.lang = 'fr');
  tearDown(() {
    Perf.ramMb = 0;
    Perf.choice = '';
    Perf.android = false;
    Device.tv = false;
  });

  BoxDecoration? deco(WidgetTester t, Finder card) => t.widget<AnimatedContainer>(find.descendant(of: card, matching: find.byType(AnimatedContainer)).first).decoration as BoxDecoration?;

  testWidgets('télé : un bouton blanc sélectionné est entouré d\'un anneau blanc (l\'anneau noir seul se perdait sur le fond sombre)', (t) async {
    Device.tv = true;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          PillButton(primary: true, autofocus: true, label: 'Principal', onTap: () {}),
          PillButton(label: 'Second', onTap: () {}),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    final first = find.ancestor(of: find.text('Principal'), matching: find.byType(FocusCard));
    final second = find.ancestor(of: find.text('Second'), matching: find.byType(FocusCard));
    final b = deco(t, first)?.border as Border?;
    expect(b, isNotNull, reason: 'anneau extérieur attendu sur le bouton blanc sélectionné');
    expect(b!.top.color, Colors.white);
    expect(b.top.strokeAlign, BorderSide.strokeAlignOutside);
    expect(deco(t, second)?.border, isNull, reason: 'bouton non sélectionné : pas d\'anneau');
  });

  testWidgets('cases de chargement : reflet qui glisse en Premium, simple fondu sinon', (t) async {
    Perf.android = true;
    Device.tv = true;
    Perf.ramMb = 1900;
    Perf.choice = 'premium';
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SkeletonBlock())));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(ShaderMask), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    Perf.choice = 'standard';
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SkeletonBlock())));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.descendant(of: find.byType(SkelPaint), matching: find.byType(FadeTransition)), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('télé : barre d\'onglets sans flou d\'arrière-plan, à tous les niveaux (le zoom lent du Premium le faisait recalculer à chaque image)', (t) async {
    Device.tv = true;
    Perf.android = true;
    Perf.ramMb = 1900;
    for (final q in ['light', 'standard', 'premium']) {
      Perf.choice = q;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: NavPill.glass(child: const SizedBox(width: 120, height: 40))))));
      expect(find.byType(BackdropFilter), findsNothing, reason: q);
    }
    Device.tv = false;
    Perf.choice = 'premium';
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: NavPill.glass(child: const SizedBox(width: 120, height: 40))))));
    expect(find.byType(BackdropFilter), findsOneWidget, reason: 'téléphone : verre dépoli inchangé');
  });

  testWidgets('grille vide (genre, plateforme) : message adapté, plus d\'invitation hors sujet à « Collection »', (t) async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    await t.pumpWidget(MaterialApp(home: GridScreen(title: 'Genre', items: const [], onOpen: (_) {})));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Cette sélection est vide chez ton fournisseur.'), findsOneWidget);
    expect(find.textContaining('Collection'), findsNothing);
  });

  test('petite playlist (groupes sans langue) : les catégories du type voulu sont cochées, jamais les adultes', () {
    const cats = [Cat('1', 'Films libres de droits'), Cat('2', 'Films du domaine public'), Cat('3', 'XXX adultes')];
    expect(smallSourcePick(Kind.vod, cats, ['films', 'live']), {'1', '2'});
    expect(smallSourcePick(Kind.vod, cats, ['live']), isEmpty, reason: 'films non demandés');
    expect(smallSourcePick(Kind.vod, cats, const []), {'1', '2'}, reason: 'sans goûts : tout ce qui est permis');
    expect(smallSourcePick(Kind.vod, [for (var i = 0; i < 13; i++) Cat('$i', 'Groupe $i')], ['films']), isEmpty, reason: 'grande source : la règle habituelle décide');
  });

  testWidgets('retour sur l\'écran de la source (depuis les questions de configuration) : la playlist déjà validée est reprise, rien à retaper', (t) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Store.init();
    await Store.saveCreds(const Creds.m3u('http://exemple.test/liste.m3u'));
    await t.pumpWidget(MaterialApp(home: LoginScreen(onDone: (_) {})));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('http://exemple.test/liste.m3u'), findsOneWidget);
    expect(find.text('Adresse de la playlist (http://….m3u)'), findsOneWidget, reason: 'le choix « Playlist M3U » est repris');
    await t.pumpWidget(const SizedBox());
  });
}
