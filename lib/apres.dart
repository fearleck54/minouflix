/// Autour d'un film : mode cinéma au lancement, heure de fin, titres proposés quand il est terminé.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;

import 'ui.dart' show FocusCard, Poster, Text, T, kMut;
import 'xtream.dart';

/// « Se termine à 22:45 » : [left] = durée restant à voir, [rate] = vitesse de lecture ; vide si rien à annoncer
String endsAt(Duration left, {double rate = 1, DateTime? now}) {
  if (left <= Duration.zero || rate <= 0) return '';
  final t = (now ?? DateTime.now()).add(Duration(milliseconds: (left.inMilliseconds / rate).round()));
  String two(int v) => v.toString().padLeft(2, '0');
  return 'Se termine à ${two(t.hour)}:${two(t.minute)}';
}

/// Premium : l'image du film grandit puis passe au noir pendant que le lecteur charge déjà dessous (aucune attente ajoutée) ; Retour annule.
/// La structure ne change pas à la fin de l'effet : le lecteur n'est jamais recréé.
Route<T> cinemaRoute<T>(String image, WidgetBuilder builder) => PageRouteBuilder<T>(
      pageBuilder: (c, _, __) => builder(c),
      transitionDuration: const Duration(milliseconds: 900),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      transitionsBuilder: (_, a, __, child) => AnimatedBuilder(
        animation: a,
        child: child,
        builder: (_, c) {
          final v = a.value;
          final back = a.status == AnimationStatus.reverse;
          return Stack(fit: StackFit.expand, children: [
            Opacity(opacity: back ? v : 1, child: c),
            if (!back && v < 1)
              IgnorePointer(
                child: Opacity(
                  opacity: (v < 0.15 ? v / 0.15 : (v > 0.75 ? (1 - v) / 0.25 : 1.0)).clamp(0.0, 1.0),
                  child: ColoredBox(
                    color: Colors.black,
                    child: image.isEmpty
                        ? null
                        : Opacity(
                            opacity: (1 - Curves.easeIn.transform((v / 0.75).clamp(0.0, 1.0))).clamp(0.0, 1.0),
                            child: Transform.scale(scale: 1 + 0.18 * Curves.easeInOut.transform(v), child: CachedNetworkImage(imageUrl: image, fit: BoxFit.cover, memCacheWidth: 1280, errorWidget: (_, __, ___) => const SizedBox.shrink())),
                          ),
                  ),
                ),
              ),
          ]);
        },
      ),
    );

/// Premium : fin d'un film, titres proches sur l'image assombrie. Rien ne se lance tout seul.
class AfterWatch extends StatelessWidget {
  final List<Item> items;
  /// un nœud par affiche, puis celui du bouton « Fermer »
  final List<FocusNode> nodes;
  final void Function(Item) onPick;
  final VoidCallback onClose;
  const AfterWatch({super.key, required this.items, required this.nodes, required this.onPick, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = (size.height * 0.26).clamp(96.0, 190.0);
    // portée propre : les flèches ne sortent jamais de cet écran (sinon la sélection partait sur le lecteur, invisible)
    return FocusScope(child: ColoredBox(
      color: const Color(0xD9000000),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('À voir ensuite', style: T(28, w: 800)),
              const SizedBox(height: 20),
              Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = 0; i < items.length; i++)
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: SizedBox(width: w, height: w * 1.5 + 54, child: Poster(item: items[i], width: w, focusNode: nodes[i], onTap: () => onPick(items[i])))),
              ]),
              const SizedBox(height: 20),
              FocusCard(focusNode: nodes[items.length], radius: 99, onTap: onClose, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12), child: Text('Fermer', style: T(15, w: 700, color: kMut)))),
            ]),
          ),
        ),
      ),
    ));
  }
}
