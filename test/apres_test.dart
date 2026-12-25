import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/apres.dart';
import 'package:minouflix/l10n.dart';
import 'package:minouflix/ui.dart';
import 'package:minouflix/xtream.dart';

void main() {
  setUp(() => L.lang = 'fr');
  tearDown(() => Device.tv = false);

  test('heure de fin : reste à voir et vitesse de lecture ; rien si la durée est inconnue', () {
    final now = DateTime(2026, 12, 25, 21, 0);
    expect(endsAt(const Duration(hours: 1, minutes: 45), now: now), 'Se termine à 22:45');
    expect(endsAt(const Duration(hours: 3), rate: 1.5, now: now), 'Se termine à 23:00');
    expect(endsAt(const Duration(hours: 3, minutes: 5), now: now), 'Se termine à 00:05');
    expect(endsAt(Duration.zero, now: now), '');
    expect(endsAt(const Duration(seconds: -4), now: now), '');
    L.lang = 'en';
    expect(L.tr('Se termine à 22:45'), 'Ends at 22:45');
  });

  testWidgets('mode cinéma : le lecteur est monté tout de suite et une seule fois ; l\'effet disparaît en moins d\'une seconde', (t) async {
    var mounts = 0;
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
    nav.currentState!.push(cinemaRoute<void>('', (_) => _Probe(() => mounts++)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(mounts, 1);
    await t.pump(const Duration(milliseconds: 900));
    await t.pumpAndSettle();
    expect(mounts, 1);
    expect(find.byType(_Probe), findsOneWidget);
  });

  testWidgets('fin de film, télécommande : de « Fermer », la flèche haut revient sur une affiche, jamais sur le lecteur', (t) async {
    Device.tv = true;
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final items = [for (var i = 1; i <= 3; i++) Item(i, 'Film $i', '', 'mp4', '1', Kind.vod)];
    final nodes = List.generate(4, (_) => FocusNode());
    final player = FocusNode();
    Item? picked;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Focus(focusNode: player, autofocus: true, child: SizedBox.expand(child: AfterWatch(items: items, nodes: nodes, onPick: (i) => picked = i, onClose: () {}))))));
    nodes[3].requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pump(const Duration(seconds: 1));
    expect(player.hasPrimaryFocus, isFalse);
    expect(nodes.take(3).any((f) => f.hasPrimaryFocus), isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pump(const Duration(seconds: 1));
    expect(picked, isNotNull);
  });

  testWidgets('fin de film : trois titres et « Fermer », rien ne se lance seul', (t) async {
    Device.tv = true;
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final items = [for (var i = 1; i <= 3; i++) Item(i, 'Film $i', '', 'mp4', '1', Kind.vod)];
    final nodes = List.generate(4, (_) => FocusNode());
    Item? picked;
    var closed = false;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AfterWatch(items: items, nodes: nodes, onPick: (i) => picked = i, onClose: () => closed = true))));
    nodes.first.requestFocus();
    await t.pump(const Duration(seconds: 30));
    expect(picked, isNull);
    expect(find.byType(Poster), findsNWidgets(3));
    await t.tap(find.byType(Poster).at(1));
    await t.pump(const Duration(seconds: 1));
    expect(picked?.id, 2);
    await t.tap(find.text('Fermer'));
    await t.pump(const Duration(seconds: 1));
    expect(closed, isTrue);
  });
}

class _Probe extends StatefulWidget {
  final VoidCallback onMount;
  const _Probe(this.onMount);
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
