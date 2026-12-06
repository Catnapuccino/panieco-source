import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Écran de mise à jour : le panier « en travaux », deux marteaux qui tapent, un peu de fumée.
class EcranTravaux extends StatefulWidget {
  final double progres; // 0..1, ou -1 si inconnu
  final String texte;
  final Widget? bas; // boutons éventuels sous la barre (erreur, réessayer…)
  final bool animer; // false : animation arrêtée (erreur ou fin)
  final double? figer; // tests/aperçus : fige l'animation à cet instant (0..1)
  const EcranTravaux({super.key, this.progres = -1, this.texte = 'Mise à jour en cours…', this.figer, this.bas, this.animer = true});
  @override
  State<EcranTravaux> createState() => _EcranTravauxState();
}

class _EcranTravauxState extends State<EcranTravaux> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EcranTravaux old) {
    super.didUpdateWidget(old);
    if (widget.animer && !_c.isAnimating) _c.repeat();
    if (!widget.animer && _c.isAnimating) _c.stop();
  }

  @override
  Widget build(BuildContext context) {
    final th = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 300,
            height: 300,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) {
                final t = widget.figer ?? _c.value;
                // angle du marteau (rad, sens horaire depuis la verticale) : 0.35 = levé, 2.18 = frappe sur le panier
                double balancier(double ph) {
                  final x = (t + ph) % 1;
                  if (x < .65) return 2.18 - 1.83 * Curves.easeInOut.transform(x / .65);
                  if (x < .78) return .35 + 1.83 * Curves.easeIn.transform((x - .65) / .13);
                  return 2.18;
                }
                // tremblement du panier juste après chaque impact
                double tremble(double ph) {
                  final x = (t + ph) % 1;
                  if (x < .78 || x > .95) return 0;
                  final k = 1 - (x - .78) / .17;
                  return 3.5 * sin(x * 90) * k;
                }
                final choc = tremble(0) != 0 || tremble(.5) != 0;
                final dx = tremble(0) + tremble(.5);
                return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                  CustomPaint(size: const Size(300, 300), painter: _Fumee(t)),
                  Transform.translate(offset: Offset(dx, choc ? 2 : 0), child: SvgPicture.asset('assets/logo.svg', width: 170)),
                  Positioned(left: -15, top: -70, child: _Marteau(balancier(0))),
                  Positioned(left: 245, top: -70, child: _Marteau(-balancier(.5))),
                ]);
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.texte, style: th.textTheme.titleMedium),
          const SizedBox(height: 14),
          if (widget.animer) SizedBox(width: 220, child: LinearProgressIndicator(value: widget.progres < 0 ? null : widget.progres, minHeight: 8, borderRadius: BorderRadius.circular(8))),
          if (widget.animer) ...[const SizedBox(height: 10), Text('Ne fermez pas l\'application.', style: th.textTheme.bodySmall)],
          if (widget.bas != null) ...[const SizedBox(height: 14), widget.bas!],
        ]),
      ),
    );
  }
}

/// Marteau tenu par le bas du manche (la main) : il pivote autour de ce point.
class _Marteau extends StatelessWidget {
  final double angle;
  const _Marteau(this.angle);
  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      alignment: Alignment.bottomCenter,
      child: const SizedBox(width: 70, height: 130, child: CustomPaint(painter: _MarteauPeint())),
    );
  }
}

class _MarteauPeint extends CustomPainter {
  const _MarteauPeint();
  @override
  void paint(Canvas c, Size s) {
    final manche = Paint()..color = const Color(0xFF9C6B3F)..strokeWidth = 10..strokeCap = StrokeCap.round;
    c.drawLine(Offset(s.width / 2, s.height), Offset(s.width / 2, 24), manche);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(6, 4, s.width - 12, 28), const Radius.circular(6)), Paint()..color = const Color(0xFF8A969A));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(6, 4, 14, 28), const Radius.circular(6)), Paint()..color = const Color(0xFFF4A340));
  }
  @override
  bool shouldRepaint(_) => false;
}

class _Fumee extends CustomPainter {
  final double t;
  _Fumee(this.t);
  @override
  void paint(Canvas c, Size s) {
    for (var i = 0; i < 6; i++) {
      final x = (t + i / 6) % 1;
      final cx = s.width / 2 + (i.isEven ? -1 : 1) * (30 + 40 * x) + sin(i * 2.0) * 10;
      final cy = s.height * .62 - 120 * x;
      c.drawCircle(Offset(cx, cy), 10 + 22 * x, Paint()..color = Colors.white.withOpacity(.28 * (1 - x)));
    }
  }
  @override
  bool shouldRepaint(_) => true;
}
