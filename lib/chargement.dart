import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'theme.dart';

/// Produits qui tombent en boucle dans le panier du logo (60 images/s).
class ChargementPanier extends StatefulWidget {
  final String texte;
  const ChargementPanier({super.key, this.texte = 'Mise à jour des prix…'});
  @override
  State<ChargementPanier> createState() => _ChargementPanierState();
}

class _ChargementPanierState extends State<ChargementPanier> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();
  static const items = ['🍎', '🥕', '🥛', '🍌', '🧀', '🥚', '🍞'];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const taille = 200.0;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: taille,
          height: taille,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Stack(clipBehavior: Clip.none, children: [
              SvgPicture.asset('assets/anse.svg', width: taille, height: taille),
              for (var i = 0; i < items.length; i++) _produit(i, taille),
              SvgPicture.asset('assets/panier.svg', width: taille, height: taille),
            ]),
          ),
        ),
        const SizedBox(height: 28),
        Text(widget.texte, style: TextStyle(color: C.muted, fontSize: T.texte)),
      ]),
    );
  }

  Widget _produit(int i, double taille) {
    const periode = 2.8, chute = 1.0, decal = 0.4;
    final t = (((_c.value * periode - i * decal) % periode) + periode) % periode;
    if (t > chute) return const SizedBox.shrink();
    final u = t / chute;
    final y = (-70 + u * u * 190) / 256 * taille;
    final x = (96 + ((i * 37) % 64)) / 256 * taille;
    return Positioned(
      left: x - 19,
      top: y - 38,
      child: Opacity(
        opacity: min(1, u * 8),
        child: Transform.rotate(angle: (u * 140 - 40) * pi / 180, child: Text(items[i], style: const TextStyle(fontSize: 34))),
      ),
    );
  }
}
