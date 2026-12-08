import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;

import 'perf.dart';
import 'ui.dart';

/// écran d'attente de marque (à la place du rond de chargement) : le chat apparaît en fondu avec un léger zoom,
/// un halo rouge respire derrière lui et un reflet de lumière le traverse ; la télé garde seulement le fondu et le halo
class BrandIntro extends StatefulWidget {
  final String? status;
  const BrandIntro({super.key, this.status});
  @override
  State<BrandIntro> createState() => _BrandIntroState();
}

class _BrandIntroState extends State<BrandIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  static const _lines = ['Le chat s\'étire…', 'On prépare le pop-corn…', 'Allumage de l\'écran…', 'Réglage du son…', 'Chargement de ta bibliothèque…'];
  int _n = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 2200), (_) => mounted ? setState(() => _n = (_n + 1) % _lines.length) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = Device.tv ? 170.0 : 120.0;
    final lite = Perf.lite || MediaQuery.of(context).disableAnimations;
    final msg = widget.status ?? _lines[_n];
    return Scaffold(
      backgroundColor: kBg,
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final glow = 0.5 - 0.5 * (t * 2 - 1).abs();      // 0 → 1 → 0
          final a = lite ? 0.0 : 2 * 3.14159265 * t;
          return Stack(children: [
            // projecteur : lueur rouge en haut, faisceau chaud qui vacille légèrement (refonte « Cinéma de nuit »)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(center: const Alignment(0, -1.05), radius: 1.0, colors: [Color.fromRGBO(229, 72, 77, 0.30 + 0.06 * glow), const Color(0x00E5484D)]),
                ),
              ),
            ),
            if (!lite) Positioned.fill(child: CustomPaint(painter: _BeamPainter(0.8 + 0.2 * _sin(a * 3)))),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1000),
                  curve: const Cubic(0.2, 0.8, 0.2, 1),
                  builder: (_, v, child) => Opacity(opacity: v, child: Transform.scale(scale: 0.8 + 0.2 * v, child: child)),
                  child: Transform.translate(
                    offset: Offset(0, lite ? 0 : -4 * _sin(a)),      // le chat flotte
                    child: Stack(alignment: Alignment.center, children: [
                      Container(
                        width: h * 2.4,
                        height: h * 2.4,
                        decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color.fromRGBO(229, 72, 77, 0.18 + 0.24 * glow), const Color(0x00E5484D)])),
                      ),
                      CustomPaint(size: Size(h, h), painter: _CatPainter(t)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1300),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child)),
                  child: Text('MinouFlix', style: T(Device.tv ? 44 : 34, w: 800, ls: 0.01)),
                ),
                const SizedBox(height: 34),
                // barre de chargement : une bande de film qui défile
                SizedBox(width: Device.tv ? 300 : 230, height: 24, child: CustomPaint(painter: _FilmPainter(t))),
                const SizedBox(height: 18),
                SizedBox(
                  height: 24,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: Text(msg, key: ValueKey(msg), textAlign: TextAlign.center, style: T(Device.tv ? 17 : 15, w: 600, color: kMut)),
                  ),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  double _sin(double x) => math.sin(x);
}

/// le chat du logo dessiné à la main (même formes que assets/logo.svg) pour pouvoir le faire bouger : respiration, tête qui penche,
/// clignement des yeux, oreille qui frétille, queue qui balaie. Quelques ovales seulement : léger même avec 1 Go de mémoire.
class _CatPainter extends CustomPainter {
  final double t;      // 0 → 1, boucle de 3,2 s
  final double wink;   // 0 → 1 → 0 : clin d'œil (œil droit seulement)
  _CatPainter(this.t, [this.wink = 0]);

  static const _ink = Color(0xFF1A0508), _ear = Color(0xFFC92A35), _earIn = Color(0xFFFF8D92);

  double _bump(double c, double w) {      // 0 → 1 → 0 autour de c (largeur w), en boucle
    var d = (t - c).abs();
    if (d > 0.5) d = 1 - d;
    return d >= w ? 0 : 0.5 + 0.5 * math.cos(math.pi * d / w);
  }

  void _poly(Canvas c, List<Offset> p, Color col) {
    c.drawPath(Path()..addPolygon(p, true), Paint()..color = col);
  }

  /// refonte du 08/12/2026 (direction « Cinéma de nuit ») : tête de chat rouge aux yeux de lentille ambrée, dessinée en 120 × 120
  @override
  void paint(Canvas c, Size size) {
    final k = size.width / 120, a = 2 * math.pi * t;
    c.save();
    c.scale(k);
    // tête : penche doucement et respire
    c.save();
    c.translate(60, 100);
    c.rotate(0.05 * math.sin(a));
    c.scale(1 + 0.01 * math.sin(a * 2), 1 + 0.02 * math.sin(a * 2));
    c.translate(-60, -100);
    // oreilles (la droite frétille deux fois par boucle)
    _poly(c, const [Offset(20, 54), Offset(27, 10), Offset(56, 34)], _ear);
    _poly(c, const [Offset(28, 44), Offset(31, 22), Offset(46, 35)], _earIn);
    final tw = 0.22 * _bump(0.62, 0.05) * math.sin(a * 14);
    c.save();
    c.translate(86, 40);
    c.rotate(tw);
    c.translate(-86, -40);
    _poly(c, const [Offset(100, 54), Offset(93, 10), Offset(64, 34)], _ear);
    _poly(c, const [Offset(92, 44), Offset(89, 22), Offset(74, 35)], _earIn);
    c.restore();
    c.drawOval(Rect.fromCenter(center: const Offset(60, 68), width: 84, height: 76),
        Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF5A5F), Color(0xFFA81D28)]).createShader(const Rect.fromLTWH(18, 30, 84, 76)));
    // yeux : lentilles ambrées qui pulsent, clignent et regardent à gauche puis à droite
    final pulse = 0.5 + 0.5 * math.sin(a * 2);
    final blink = 1 - 0.92 * math.max(_bump(0.30, 0.025), _bump(0.80, 0.025));
    final look = 1.6 * math.sin(a);
    for (final x in const [42.0, 78.0]) {
      final b = blink * (x > 60 ? 1 - 0.95 * wink : 1.0);
      c.drawCircle(Offset(x, 64), 15 + 2 * pulse, Paint()..color = Color.fromRGBO(255, 200, 87, 0.10 + 0.12 * pulse));
      final eye = Rect.fromCenter(center: Offset(x, 64), width: 22, height: 24 * b);
      c.drawOval(eye, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF2C4), Color(0xFFFFC857), Color(0xFFFF9D2E)], stops: [0, 0.55, 1]).createShader(eye));
      if (b > 0.3) {
        c.drawOval(Rect.fromCenter(center: Offset(x + look * 0.7, 64), width: 6, height: 18 * b), Paint()..color = _ink);
        c.drawOval(Rect.fromCenter(center: Offset(x + 3 + look * 0.7, 59), width: 4.4, height: 5.2 * b), Paint()..color = const Color(0xD9FFFFFF));
      }
    }
    c.drawPath(Path()..addPolygon(const [Offset(54, 79), Offset(66, 79), Offset(60, 86)], true), Paint()..color = const Color(0xFF5A0D14));
    final mouth = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF5A0D14)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    c.drawPath(Path()..moveTo(60, 86)..quadraticBezierTo(55, 92, 50, 88)..moveTo(60, 86)..quadraticBezierTo(65, 92, 70, 88), mouth);
    // moustaches : frémissent
    final w = Paint()
      ..color = const Color(0xBF2A0509)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final f = 1.2 * math.sin(a * 4);
    c.drawLine(const Offset(30, 80), Offset(10, 76 + f), w);
    c.drawLine(const Offset(30, 85), Offset(11, 90 - f), w);
    c.drawLine(const Offset(90, 80), Offset(110, 76 + f), w);
    c.drawLine(const Offset(90, 85), Offset(109, 90 - f), w);
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(_CatPainter o) => o.t != t || o.wink != wink;
}


/// animation de lancement à durée fixe (comme un logo d'ouverture) : le chat apparaît en grossissant, son nom se révèle, un reflet le traverse, puis le tout s'efface sur l'accueil
/// qui s'est préparé derrière. 2,8 s, une seule fois par démarrage ; en mode léger, pas de reflet ni de halo animé
class LaunchIntro extends StatefulWidget {
  final VoidCallback onDone;
  const LaunchIntro({super.key, required this.onDone});
  @override
  State<LaunchIntro> createState() => _LaunchIntroState();
}

class _LaunchIntroState extends State<LaunchIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) widget.onDone();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double v, double a, double b, [Curve k = Curves.easeOutCubic]) => k.transform(((v - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final h = Device.tv ? 190.0 : 130.0;
    final lite = Perf.lite;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final v = _c.value;
        final cat = _seg(v, 0.0, 0.30, Curves.easeOutBack);
        final catOp = _seg(v, 0.0, 0.18);
        final glow = _seg(v, 0.05, 0.45);
        final word = _seg(v, 0.26, 0.58);
        final sweep = _seg(v, 0.58, 0.84, Curves.easeInOut);
        final out = 1 - _seg(v, 0.88, 1.0, Curves.easeIn);
        final wink = _seg(v, 0.62, 0.68, Curves.easeOut) * (1 - _seg(v, 0.74, 0.80, Curves.easeIn));      // clin d'œil une fois le nom révélé
        Widget title = Text('MinouFlix', style: T(Device.tv ? 52 : 40, w: 850, ls: 0.01 + 0.18 * (1 - word)));
        if (!lite && sweep > 0 && sweep < 1) {
          title = ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(begin: Alignment(-1.6 + 3.2 * sweep, 0), end: Alignment(-0.6 + 3.2 * sweep, 0), colors: const [Color(0x00FFFFFF), Color(0xCCFFFFFF), Color(0x00FFFFFF)]).createShader(r),
            child: title,
          );
        }
        return IgnorePointer(
          ignoring: out < 0.05,
          child: Opacity(
            opacity: out,
            child: Material(
              color: kBg,
              child: Stack(children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.1), radius: 0.4 + 0.9 * glow, colors: [Color.fromRGBO(229, 72, 77, 0.30 * glow), const Color(0x00E5484D)])),
                  ),
                ),
                Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Opacity(
                      opacity: catOp,
                      child: Transform.translate(
                        offset: Offset(0, -70 * (1 - _seg(v, 0.0, 0.40, Curves.bounceOut))),      // le chat tombe et rebondit
                        child: Transform.scale(scale: 0.72 + 0.28 * cat, child: CustomPaint(size: Size(h, h), painter: _CatPainter((v * 2.6) % 1.0, wink))),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Opacity(opacity: word, child: Transform.translate(offset: Offset(0, 12 * (1 - word)), child: title)),
                  ]),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}


/// faisceau de projecteur : un cône chaud qui part du haut de l'écran
class _BeamPainter extends CustomPainter {
  final double k;      // intensité 0,6 → 1
  _BeamPainter(this.k);

  @override
  void paint(Canvas c, Size size) {
    final cx = size.width / 2;
    final path = Path()
      ..moveTo(cx - size.width * 0.03, 0)
      ..lineTo(cx + size.width * 0.03, 0)
      ..lineTo(cx + size.width * 0.62, size.height * 0.85)
      ..lineTo(cx - size.width * 0.62, size.height * 0.85)
      ..close();
    c.drawPath(
      path,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.fromRGBO(255, 200, 87, 0.20 * k), Color.fromRGBO(229, 72, 77, 0.07 * k), const Color(0x00000000)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.85)),
    );
  }

  @override
  bool shouldRepaint(_BeamPainter o) => o.k != k;
}

/// bande de film : perforations qui défilent et reflet rouge qui parcourt la bande
class _FilmPainter extends CustomPainter {
  final double t;
  _FilmPainter(this.t);

  @override
  void paint(Canvas c, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4));
    c.drawRRect(r, Paint()..color = const Color(0xFF14090E));
    c.save();
    c.clipRRect(r);
    final x0 = -((t * 24) % 12.0);
    final hole = Paint()..color = const Color(0xFF2C1A20);
    for (double x = x0; x < size.width; x += 12) {
      c.drawRect(Rect.fromLTWH(x, 3, 6, 4), hole);
      c.drawRect(Rect.fromLTWH(x, size.height - 7, 6, 4), hole);
    }
    final sweep = size.width * (-0.3 + 1.6 * t);
    c.drawRect(
      Rect.fromLTWH(sweep, 0, size.width * 0.3, size.height),
      Paint()..shader = const LinearGradient(colors: [Color(0x00E5484D), Color(0xCCE5484D), Color(0x00E5484D)]).createShader(Rect.fromLTWH(sweep, 0, size.width * 0.3, size.height)),
    );
    c.restore();
    c.drawRRect(r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF2C1A20));
  }

  @override
  bool shouldRepaint(_FilmPainter o) => o.t != t;
}
