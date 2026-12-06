import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Le panier saute sur place, lève les bras en l'air, les baisse en retombant, puis ressaute.
class PanierSauteur extends StatefulWidget {
  final double largeur;
  const PanierSauteur({super.key, this.largeur = 200});
  @override
  State<PanierSauteur> createState() => _PanierSauteurState();
}

class _PanierSauteurState extends State<PanierSauteur> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.largeur / 336; // l'espace de dessin fait 336 × 380 unités
    return SizedBox(
      width: widget.largeur,
      height: 380 * k,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final air = sin(pi * _c.value); // 0 au sol, 1 au sommet
          final s = air * air * (3 - 2 * air);
          final crouch = (_c.value < .08 || _c.value > .92) ? 5.0 : 0.0;
          final dy = -52 * s + crouch;
          return Stack(children: [
            CustomPaint(size: Size(336 * k, 380 * k), painter: _Pieds(s, dy, k, derriere: true)),
            Positioned(left: 40 * k, top: (80 + dy) * k, width: 256 * k, height: 256 * k, child: SvgPicture.asset('assets/logo.svg')),
            CustomPaint(size: Size(336 * k, 380 * k), painter: _Pieds(s, dy, k, derriere: false)),
          ]);
        },
      ),
    );
  }
}

class _Pieds extends CustomPainter {
  final double s, dy, k;
  final bool derriere; // true : ombre + jambes ; false : bras
  _Pieds(this.s, this.dy, this.k, {required this.derriere});

  static const _encre = Color(0xFF1D2729);

  void _membre(Canvas c, List<Offset> pts) {
    final p = Paint()
      ..color = _encre
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    c.drawPath(path, p);
    c.drawCircle(pts.last, 7, Paint()..color = _encre);
  }

  @override
  void paint(Canvas c, Size size) {
    c.scale(k);
    c.translate(40, 80);
    if (derriere) {
      c.drawOval(Rect.fromCenter(center: const Offset(128, 276), width: 2 * (60 - 18 * s), height: 14), Paint()..color = Colors.black.withValues(alpha: .25 - .12 * s));
      c.save();
      c.translate(0, dy);
      final e = 7 * s;
      _membre(c, [const Offset(104, 214), Offset(100 - e * .5, 243), Offset(98 - e, 269 - 6 * s)]);
      _membre(c, [const Offset(152, 214), Offset(156 + e * .5, 243), Offset(158 + e, 269 - 6 * s)]);
      c.restore();
    } else {
      c.translate(0, dy);
      for (final cote in [(-1.0, 66.0), (1.0, 190.0)]) {
        const l = 36.0;
        final a = min(s * pi * 0.93 * 0.95 + 0.35, 3.0);
        final b = a + 0.35 * (a < 2.4 ? 1 : 0.3);
        final e = Offset(cote.$2 + cote.$1 * l * sin(a), 140 + l * cos(a));
        final w = Offset(e.dx + cote.$1 * l * sin(b), e.dy + l * cos(b));
        _membre(c, [Offset(cote.$2, 140), e, w]);
      }
    }
  }

  @override
  bool shouldRepaint(_Pieds o) => o.s != s || o.dy != dy;
}
