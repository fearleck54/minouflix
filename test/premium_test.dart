import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/effects.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/perf.dart';
import 'package:minouflix/quality.dart';

void main() {
  setUp(() => L.lang = 'fr');
  tearDown(() {
    Perf.ramMb = 0;
    Perf.choice = '';
    Perf.android = false;
    Device.tv = false;
  });

  test('Chaque niveau décrit ses effets', () {
    for (final tv in [true, false]) {
      final l = qualityLevels(tv);
      expect(l[0].$2, [if (tv) 'Rien ne bouge' else 'Changement de page instantané', 'Sélection encadrée, sans zoom', if (tv) 'Accueil : petite affiche, fond uni' else 'Visuels fixes, fonds simples']);
      expect(l[1].$2.first, 'Images nettes');
    }
    expect(qualityLevels(true)[2].$2, contains('Écran de pause, cascades'));
    expect(qualityLevels(false)[2].$2, contains('Écran de pause avec le titre et le résumé'));
    expect(qualityLevels(false)[2].$2, contains('Image du haut en profondeur au défilement'));
    // télé : les lignes du Premium ne sont pas plus longues que celles du Standard, dans chaque langue (même taille de texte sur les 3 cartes)
    for (final lang in ['fr', 'en', 'es', 'de', 'pt']) {
      L.lang = lang;
      final tv = qualityLevels(true);
      int longest(List<String> l) => l.map((e) => L.tr(e).length).reduce((a, b) => a > b ? a : b);
      expect(longest(tv[2].$2), lessThanOrEqualTo(longest(tv[1].$2)), reason: lang);
      expect(tv[2].$2.length, tv[1].$2.length, reason: lang);
    }
    L.lang = 'fr';
    // Premium n'existe que sur Android, au choix
    Perf.android = true;
    Device.tv = true;
    Perf.ramMb = 1900;
    expect(Perf.rich, isFalse);
    Perf.choice = 'premium';
    expect(Perf.rich, isTrue);
    expect(Perf.hd, isFalse);      // 1,9 Go : pas d'images agrandies, même en Premium
  });

  testWidgets('Cascade : le contenu reste caché tant qu\'il n\'est pas prêt, puis apparaît entièrement', (t) async {
    Widget app(bool on) => MaterialApp(home: Rise(on: on, step: 2, child: const SizedBox(width: 50, height: 50, key: ValueKey('c'))));
    await t.pumpWidget(app(false));
    final op = find.descendant(of: find.byType(Rise), matching: find.byType(Opacity));
    expect(t.widget<Opacity>(op).opacity, 0);
    await t.pumpWidget(app(true));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<Opacity>(op).opacity, 1);
    expect(find.byKey(const ValueKey('c')), findsOneWidget);
  });

  testWidgets('Reflet : il traverse l\'affiche une fois puis disparaît', (t) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: SizedBox(width: 120, height: 180, child: Sheen()))));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.descendant(of: find.byType(Sheen), matching: find.byType(DecoratedBox)), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(find.descendant(of: find.byType(Sheen), matching: find.byType(DecoratedBox)), findsNothing);
  });

  testWidgets('Écran de pause : seulement après quelques secondes de pause, commandes masquées ; la reprise le retire', (t) async {
    final playing = StreamController<bool>.broadcast();
    addTearDown(playing.close);
    var idle = true;
    late StateSetter set;
    await t.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (_, s) {
        set = s;
        return Stack(children: [
          Positioned.fill(child: PauseScreen(playing: playing.stream, initial: true, idle: idle, ready: () => true, title: 'Mon film')),
        ]);
      }),
    ));
    playing.add(false);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Tu regardes'), findsNothing);      // pause trop récente
    await t.pump(const Duration(seconds: 4));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Tu regardes'), findsOneWidget);
    expect(find.text('Mon film'), findsOneWidget);
    expect(t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);
    // décoratif : aucun élément sélectionnable, les touchers passent à travers
    expect(find.descendant(of: find.byType(PauseScreen), matching: find.byType(Focus)), findsNothing);
    expect(find.ancestor(of: find.text('Tu regardes'), matching: find.byType(IgnorePointer)), findsWidgets);
    // une touche affiche les commandes : il disparaît aussitôt
    set(() => idle = false);
    await t.pump();
    expect(t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);
    set(() => idle = true);
    await t.pump();
    await t.pump(const Duration(seconds: 7));
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);
    // reprise de la lecture
    playing.add(true);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);
    await t.pump(const Duration(seconds: 10));
    expect(t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);
  });

  testWidgets('Écran de pause : jamais pendant un chargement', (t) async {
    final playing = StreamController<bool>.broadcast();
    addTearDown(playing.close);
    await t.pumpWidget(MaterialApp(home: Stack(children: [Positioned.fill(child: PauseScreen(playing: playing.stream, initial: false, idle: true, ready: () => false, title: 'Mon film'))])));
    await t.pump(const Duration(seconds: 20));
    expect(find.text('Tu regardes'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Profondeur : l\'image d\'en-tête descend moins vite que la liste', (t) async {
    final c = ScrollController();
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(
      home: ListView(controller: c, children: [
        const SizedBox(height: 300, child: ScrollParallax(factor: 0.4, child: ColoredBox(key: ValueKey('img'), color: Colors.red))),
        for (var i = 0; i < 20; i++) const SizedBox(height: 100),
      ]),
    ));
    expect(t.getTopLeft(find.byKey(const ValueKey('img'))).dy, closeTo(0, 0.5));
    c.jumpTo(100);
    await t.pump();
    expect(t.getTopLeft(find.byKey(const ValueKey('img'))).dy, closeTo(-60, 0.5));      // -100 + 40
  });
}
