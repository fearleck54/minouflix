import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/ui.dart';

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
}
