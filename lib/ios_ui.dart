/// habillage iPhone / iPad façon iOS 26 : ressort, appui qui s'enfonce, verre pour les commandes qui flottent,
/// boutons pleins pour le contenu, bord de défilement flou.
/// Tout ce qui est ici ne s'affiche que si [iosLook] est vrai : la télé, Android, le web et le PC gardent exactement leur rendu.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' show GlassContainer, LiquidGlassSettings, LiquidOval, LiquidRoundedSuperellipse, ProgressiveBlur;
import 'ui.dart';

/// iPhone et iPad (jamais la télé, Android, le web ni le PC)
bool get iosLook => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && !Device.tv;

/// courbe « ressort » amorti : léger dépassement puis retour au repos, comme les animations d'iOS.
/// Calée pour être au repos (à 0,1 % près) à la fin de l'animation, quelle que soit sa durée.
class IosSpring extends Curve {
  /// amortissement : 1 = sans rebond, 0,6 = rebond bien visible
  final double damping;
  const IosSpring([this.damping = 0.82]);

  @override
  double transformInternal(double t) {
    final z = math.max(0.4, math.min(0.98, damping));
    final w = 6.9 / z;
    final wd = w * math.sqrt(1 - z * z);
    return 1 - math.exp(-z * w * t) * (math.cos(wd * t) + z * w / wd * math.sin(wd * t));
  }
}

/// appui façon iOS : l'élément s'enfonce sous le doigt puis revient avec un petit ressort, retour haptique léger
class IosPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap, onLong;
  final double scale;
  /// lu par VoiceOver (texte français, traduit à la lecture) ; à laisser vide si l'enfant contient déjà le texte
  final String? label;
  const IosPress({super.key, required this.child, this.onTap, this.onLong, this.scale = 0.96, this.label});
  @override
  State<IosPress> createState() => _IosPressState();
}

class _IosPressState extends State<IosPress> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null || widget.onLong != null;
    return Semantics(
      button: on,
      label: widget.label == null ? null : L.tr(widget.label!),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: on ? (_) => _set(true) : null,
        onTapUp: on ? (_) => _set(false) : null,
        onTapCancel: on ? () => _set(false) : null,
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLong == null
            ? null
            : () {
                _set(false);
                HapticFeedback.mediumImpact();
                widget.onLong!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1.0,
          duration: Duration(milliseconds: _down ? 110 : 420),
          curve: _down ? Curves.easeOutCubic : const IosSpring(0.62),
          child: widget.child,
        ),
      ),
    );
  }
}

/// surface de verre pour ce qui flotte au-dessus du contenu (fermer, commandes du lecteur, barre du haut) :
/// verre liquide si le réglage est actif, sinon verre dépoli ; coins continus (superellipse).
/// Le contenu qui défile n'en a pas (boutons pleins) : moins de calcul, et c'est la règle d'iOS 26.
class IosGlass extends StatelessWidget {
  final Widget child;
  final double radius;
  final bool circle;
  /// voile sombre sous le verre : reste lisible sur une image claire ou sur la vidéo
  final bool dim;
  /// faux : toujours le verre dépoli (sous un fondu, le verre liquide apparaîtrait d'un coup)
  final bool liquid;
  const IosGlass({super.key, required this.child, this.radius = 22, this.circle = false, this.dim = false, this.liquid = true});

  static final LiquidGlassSettings _dimmed = LiquidGlassSettings.ios27Dark.copyWith(backerColor: const Color(0x4D000000));

  @override
  Widget build(BuildContext context) {
    if (liquidOn && liquid) {
      return GlassContainer(
        useOwnLayer: true,
        shape: circle ? const LiquidOval() : LiquidRoundedSuperellipse(borderRadius: radius),
        settings: dim ? _dimmed : null,
        child: child,
      );
    }
    final ShapeBorder shape = circle
        ? const CircleBorder(side: BorderSide(color: Color(0x33FFFFFF), width: .6))
        : RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(radius), side: const BorderSide(color: Color(0x33FFFFFF), width: .6));
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: DecoratedBox(decoration: ShapeDecoration(color: dim ? const Color(0x99101318) : const Color(0x7A1C1F27), shape: shape), child: child),
      ),
    );
  }
}

/// bouton rond en verre (fermer, réglages, commandes du lecteur)
class IosGlassButton extends StatelessWidget {
  final IconData? icon;
  final Widget? glyph;
  final VoidCallback onTap;
  final String label;
  final double size, iconSize;
  final bool dim, liquid;
  const IosGlassButton({super.key, this.icon, this.glyph, required this.onTap, required this.label, this.size = 44, this.iconSize = 19, this.dim = true, this.liquid = true});

  @override
  Widget build(BuildContext context) => IosPress(
        onTap: onTap,
        label: label,
        scale: 0.88,
        child: IosGlass(
          circle: true,
          dim: dim,
          liquid: liquid,
          child: SizedBox(width: size, height: size, child: Center(child: glyph ?? Icon(icon, size: iconSize, color: Colors.white))),
        ),
      );
}

/// plusieurs boutons dans une seule capsule de verre : une seule surface à calculer (au-dessus d'une vidéo, chaque verre a un coût)
class IosGlassBar extends StatelessWidget {
  final List<Widget> children;
  final double height;
  const IosGlassBar({super.key, required this.children, this.height = 44});

  @override
  Widget build(BuildContext context) => IosGlass(
        radius: height / 2,
        dim: true,
        child: SizedBox(height: height, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Row(mainAxisSize: MainAxisSize.min, children: children))),
      );
}

/// bouton d'icône sans fond : dans une capsule de verre, ou posé sur l'image avec une ombre douce
class IosIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size, box;
  final bool shadow;
  const IosIconButton({super.key, required this.icon, required this.label, required this.onTap, this.size = 20, this.box = 44, this.shadow = false});

  @override
  Widget build(BuildContext context) => IosPress(
        onTap: onTap,
        label: label,
        scale: 0.85,
        child: SizedBox(
          width: box,
          height: box,
          child: Center(child: Icon(icon, size: size, color: Colors.white, shadows: shadow ? const [Shadow(color: Color(0x99000000), blurRadius: 14)] : null)),
        ),
      );
}

/// bouton plein (contenu) : blanc pour l'action principale, gris translucide sinon ; barre de reprise facultative
class IosActionButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool primary;
  final VoidCallback? onTap;
  final double height;
  /// 0 à 1 : avancement de la reprise, dessiné en bas du bouton (le bouton doit alors avoir une largeur imposée)
  final double progress;
  const IosActionButton({super.key, required this.label, this.icon, this.primary = false, this.onTap, this.height = 52, this.progress = 0});

  @override
  Widget build(BuildContext context) {
    final fg = primary ? const Color(0xFF0A0A0C) : kText;
    final content = Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 8)],
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(17, w: 650, color: fg))),
    ]);
    return IosPress(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: ShapeDecoration(color: primary ? Colors.white : const Color(0x29FFFFFF), shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(height * 0.32))),
        child: progress <= 0
            ? Center(widthFactor: 1, child: content)
            : Stack(fit: StackFit.expand, children: [
                Center(child: Padding(padding: const EdgeInsets.only(bottom: 4), child: content)),
                Positioned(left: 18, right: 18, bottom: 7, child: IosBar(value: progress, color: fg, height: 3)),
              ]),
      ),
    );
  }
}

/// barre d'avancement fine aux bouts arrondis
class IosBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const IosBar({super.key, required this.value, this.color = Colors.white, this.height = 4});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: color.withValues(alpha: .24), shape: const StadiumBorder()),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(decoration: ShapeDecoration(color: color, shape: const StadiumBorder())),
            ),
          ),
        ),
      );
}

/// rond plein avec une icône (« + » de la fiche)
class IosRoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  const IosRoundAction({super.key, required this.icon, required this.label, required this.onTap, this.size = 52});

  @override
  Widget build(BuildContext context) => IosPress(
        onTap: onTap,
        label: label,
        scale: 0.9,
        child: Container(
          width: size,
          height: size,
          decoration: const ShapeDecoration(color: Color(0x29FFFFFF), shape: CircleBorder()),
          child: Icon(icon, size: 22, color: Colors.white),
        ),
      );
}

/// petite action de la fiche : rond plein, légende dessous
class IosIconAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;
  const IosIconAction({super.key, required this.icon, required this.label, required this.onTap, this.on = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 82,
        child: IosPress(
          onTap: onTap,
          scale: 0.92,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 50,
              height: 50,
              decoration: ShapeDecoration(color: on ? const Color(0x4DFFFFFF) : const Color(0x24FFFFFF), shape: const CircleBorder()),
              child: Icon(icon, size: 22, color: Colors.white),
            ),
            const SizedBox(height: 7),
            Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: T(11.5, w: 550, color: const Color(0xFFB9C1CF), h: 1.2)),
          ]),
        ),
      );
}

/// petite étiquette à contour (4K, -12, VF…)
class IosBadge extends StatelessWidget {
  final String text;
  const IosBadge(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: ShapeDecoration(shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(5), side: const BorderSide(color: Color(0x99FFFFFF), width: 1))),
        child: Text(text, maxLines: 1, style: T(11, w: 700, color: const Color(0xFFE6EAF2), ls: 0.02)),
      );
}

/// bord de défilement d'iOS 26 : sous une barre, le contenu se floute et s'assombrit progressivement au lieu d'être coupé net
class IosScrollEdge extends StatelessWidget {
  /// 0 = rien, 1 = effet complet (peut suivre le défilement)
  final double strength;
  /// opacité du voile en haut
  final double shade;
  const IosScrollEdge({super.key, this.strength = 1, this.shade = 0.8});

  @override
  Widget build(BuildContext context) {
    final s = strength.clamp(0.0, 1.0);
    if (s <= 0.001) return const SizedBox.expand();
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: [
        if (liquidOn) ProgressiveBlur(maxSigma: 14 * s),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, .5, 1],
              colors: [kBg.withValues(alpha: shade * s), kBg.withValues(alpha: shade * s * .5), kBg.withValues(alpha: 0)],
            ),
          ),
        ),
      ]),
    );
  }
}

/// coupe seulement le bas d'un bloc : l'image d'en-tête peut s'agrandir vers le haut (tirée vers le bas) sans déborder sur le contenu en dessous
class IosClipBelow extends CustomClipper<Rect> {
  const IosClipBelow();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-4000, -4000, size.width + 4000, size.height);
  @override
  bool shouldReclip(IosClipBelow oldClipper) => false;
}
