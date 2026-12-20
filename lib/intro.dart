import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;

import 'perf.dart';
import 'ui.dart';

/// écran d'attente de marque (à la place du rond de chargement) : le chat apparaît en fondu avec un léger zoom,
/// un halo rouge respire derrière lui et un reflet de lumière le traverse ; la télé garde seulement le fondu et le halo
/// 09/12 (Romain) : au premier lancement l'appli n'ouvre pas tant que le catalogue n'est pas chargé ; l'accueil prévient ici de son avancement réel et signale une panne
class StartGate {
  final ready = ValueNotifier<bool>(false);
  /// avancement global du chargement, de 0 à 1, qui ne recule jamais : une seule page de chargement du lancement jusqu'à l'accueil prêt
  final fraction = ValueNotifier<double>(0.02);
  void bump(double v, [String? text]) {
    if (v > fraction.value) fraction.value = v > 1 ? 1 : v;
    if (text != null) step.value = text;
  }
  final progress = ValueNotifier<(int, int)>((0, 0));      // (fait, total) du chargement du catalogue
  final step = ValueNotifier<String>('Connexion au fournisseur…');
  final error = ValueNotifier<String?>(null);
  VoidCallback? retry;
}

class BrandIntro extends StatefulWidget {
  final String? status;
  final StartGate? gate;
  const BrandIntro({super.key, this.status, this.gate});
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
    return Scaffold(
      backgroundColor: kBg,
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final msg = widget.status ?? (widget.gate != null ? widget.gate!.step.value : _lines[_n]);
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
            // l'ensemble se réduit pour tenir dans l'écran (box en 960×540 dp : la barre et le message restaient hors écran)
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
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
                // barre de chargement : une bande de film qui défile (ou, au premier lancement, la vraie progression du catalogue)
                if (widget.gate != null)
                  ValueListenableBuilder<double>(
                    valueListenable: widget.gate!.fraction,
                    builder: (_, f, __) => TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: f),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(width: Device.tv ? 300 : 230, height: 24, child: CustomPaint(painter: _FilmPainter(t, v.clamp(0.02, 1.0)))),
                        const SizedBox(height: 10),
                        Text('${(100 * v).clamp(0, 100).round()} %', style: T(Device.tv ? 16 : 13, w: 700, color: kMut)),
                      ]),
                    ),
                  )
                else
                  SizedBox(width: Device.tv ? 300 : 230, height: 24, child: CustomPaint(painter: _FilmPainter(t))),
                const SizedBox(height: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 24, maxWidth: 620),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: Text(msg, key: ValueKey(msg), textAlign: TextAlign.center, style: T(Device.tv ? 17 : 15, w: 600, color: kMut, h: 1.35)),
                  ),
                ),
                if (widget.gate != null)
                  ValueListenableBuilder<String?>(
                    valueListenable: widget.gate!.error,
                    builder: (_, err, __) => err == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(width: 300, child: Text(err, textAlign: TextAlign.center, style: T(Device.tv ? 16 : 14, color: kMut))),
                              const SizedBox(height: 12),
                              FocusCard(radius: 99, onTap: () => widget.gate!.retry?.call(), child: Container(padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12), color: kAccent, child: Text('Réessayer', style: T(15, w: 700)))),
                            ]),
                          ),
                  ),
              ]),
                ),
              ),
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

  static const _dark = Color(0xFF6B0000), _red = Color(0xFFFF2D45), _ink = Color(0xFF060610);

  double _bump(double c, double w) {      // 0 → 1 → 0 autour de c (largeur w), en boucle
    var d = (t - c).abs();
    if (d > 0.5) d = 1 - d;
    return d >= w ? 0 : 0.5 + 0.5 * math.cos(math.pi * d / w);
  }

  void _poly(Canvas c, List<Offset> p, Color col) {
    c.drawPath(Path()..addPolygon(p, true), Paint()..color = col);
  }

  @override
  void paint(Canvas c, Size size) {
    final k = size.width / 100, a = 2 * math.pi * t;
    c.save();
    c.scale(k);
    final grad = Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF2D45), Color(0xFF8B0000)]).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    // queue : balaie d'un côté à l'autre
    c.save();
    c.translate(78, 70);
    c.rotate(0.28 * math.sin(a * 2));
    c.translate(-78, -70);
    c.drawPath(Path()..moveTo(78, 72)..quadraticBezierTo(92, 60, 88, 45)..quadraticBezierTo(84, 38, 80, 42)..quadraticBezierTo(84, 55, 76, 68)..close(), Paint()..color = _dark);
    c.restore();
    // pattes avant : petit pétrissage en alternance
    c.drawOval(Rect.fromCenter(center: Offset(36, 83 - 1.6 * math.max(0, math.sin(a * 3))), width: 20, height: 12), Paint()..color = _dark);
    c.drawOval(Rect.fromCenter(center: Offset(64, 83 - 1.6 * math.max(0, -math.sin(a * 3))), width: 20, height: 12), Paint()..color = _dark);
    // corps : respire
    c.save();
    c.translate(50, 86);
    c.scale(1 + 0.012 * math.sin(a * 2), 1 + 0.025 * math.sin(a * 2));
    c.translate(-50, -86);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 62), width: 56, height: 48), grad);
    c.restore();
    // tête : penche doucement
    c.save();
    c.translate(50, 56);
    c.rotate(0.07 * math.sin(a));
    c.translate(-50, -56);
    // oreilles (la droite frétille deux fois par boucle)
    _poly(c, const [Offset(30, 24), Offset(22, 6), Offset(40, 18)], _dark);
    _poly(c, const [Offset(32, 22), Offset(26, 10), Offset(38, 19)], _red);
    final tw = 0.22 * _bump(0.62, 0.05) * math.sin(a * 14);
    c.save();
    c.translate(66, 22);
    c.rotate(tw);
    c.translate(-66, -22);
    _poly(c, const [Offset(70, 24), Offset(78, 6), Offset(60, 18)], _dark);
    _poly(c, const [Offset(68, 22), Offset(74, 10), Offset(62, 19)], _red);
    c.restore();
    c.drawOval(Rect.fromCenter(center: const Offset(50, 38), width: 44, height: 40), grad);
    // yeux : clignent, et regardent à gauche puis à droite
    final blink = 1 - 0.92 * math.max(_bump(0.30, 0.025), _bump(0.80, 0.025));
    final look = 1.6 * math.sin(a);
    for (final x in const [42.0, 58.0]) {
      final b = blink * (x > 50 ? 1 - 0.95 * wink : 1.0);
      c.drawOval(Rect.fromCenter(center: Offset(x, 36), width: 10, height: 12 * b), Paint()..color = _ink);
      if (b > 0.5) c.drawOval(Rect.fromCenter(center: Offset(x + 1.5 + look * 0.5, 34), width: 3, height: 4 * b), Paint()..color = const Color(0x99FFFFFF));
    }
    c.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 6, height: 4), Paint()..color = _ink);
    // moustaches : frémissent
    final w = Paint()
      ..color = _ink
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final f = 1.2 * math.sin(a * 4);
    c.drawLine(const Offset(47, 43), Offset(28, 40 + f), w);
    c.drawLine(const Offset(47, 44), Offset(28, 46 - f), w);
    c.drawLine(const Offset(53, 43), Offset(72, 40 + f), w);
    c.drawLine(const Offset(53, 44), Offset(72, 46 - f), w);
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));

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
  final double? p;      // progression réelle 0 → 1 (sinon reflet qui parcourt la bande)
  _FilmPainter(this.t, [this.p]);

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
    if (p != null) {
      final w = size.width * p!;
      c.drawRect(Rect.fromLTWH(0, 0, w, size.height), Paint()..shader = const LinearGradient(colors: [Color(0x66E5484D), Color(0xFFE5484D)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height)));
      c.restore();
      c.drawRRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF2C1A20));
      return;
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
  bool shouldRepaint(_FilmPainter o) => o.t != t || o.p != p;
}
