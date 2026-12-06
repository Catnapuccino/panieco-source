import 'package:flutter/material.dart';
import 'plan_page.dart' show eur;
import 'store.dart';
import 'theme.dart';

const _couleurs = [Color(0xFFF4A340), Color(0xFF4FC3F7), Color(0xFF81C784), Color(0xFFE57373), Color(0xFFBA68C8), Color(0xFFFFD54F)];

/// Courbe du prix d'un produit dans le temps, une ligne par magasin.
/// [serie] : magasin → points (date, prix) triés par date. Moins de 2 points au total : rien à tracer.
class GraphePrix extends StatelessWidget {
  final Map<String, List<(DateTime, double)>> serie;
  const GraphePrix({super.key, required this.serie});

  /// Séries d'un produit : prix au kg/L si connu, sinon prix affiché ; les promos sont des points comme les autres.
  static Map<String, List<(DateTime, double)>> depuis(Store s, String produit, Iterable<String> magasins) => {
        for (final m in magasins)
          if (s.historique(produit, m).isNotEmpty) m: [for (final p in s.historique(produit, m)) (p.date, p.auKgL ? p.pu : p.valeur)],
      };

  @override
  Widget build(BuildContext context) {
    final pts = [for (final l in serie.values) ...l];
    if (pts.length < 2) return const SizedBox.shrink();
    final noms = serie.keys.toList();
    final mini = pts.map((e) => e.$2).reduce((a, b) => a < b ? a : b);
    final maxi = pts.map((e) => e.$2).reduce((a, b) => a > b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        key: const Key('graphe-prix'),
        height: 150,
        width: double.infinity,
        child: CustomPaint(painter: _Pinceau(serie, noms, MediaQuery.textScalerOf(context))),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(spacing: 12, children: [
          for (var i = 0; i < noms.length; i++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: _couleurs[i % _couleurs.length], shape: BoxShape.circle)),
              const SizedBox(width: 4),
              Text(noms[i], style: TextStyle(color: C.muted, fontSize: T.petit)),
            ]),
        ]),
      ),
      Text('De ${eur(mini)} à ${eur(maxi)}', style: TextStyle(color: C.muted, fontSize: T.petit)),
    ]);
  }
}

class _Pinceau extends CustomPainter {
  final TextScaler scaler;
  final Map<String, List<(DateTime, double)>> serie;
  final List<String> noms;
  _Pinceau(this.serie, this.noms, this.scaler);

  @override
  void paint(Canvas canvas, Size size) {
    final pts = [for (final l in serie.values) ...l];
    final t0 = pts.map((e) => e.$1.millisecondsSinceEpoch).reduce((a, b) => a < b ? a : b).toDouble();
    var t1 = pts.map((e) => e.$1.millisecondsSinceEpoch).reduce((a, b) => a > b ? a : b).toDouble();
    if (t1 == t0) t1 = t0 + 1;
    var lo = pts.map((e) => e.$2).reduce((a, b) => a < b ? a : b);
    var hi = pts.map((e) => e.$2).reduce((a, b) => a > b ? a : b);
    if (hi - lo < 0.05) {
      lo -= 0.05;
      hi += 0.05;
    }
    final marge = (hi - lo) * .15;
    lo -= marge;
    hi += marge;
    final f = scaler.scale(10) / 10;
    final g = 34.0 * f, b = 18.0 * f; // marge gauche (prix) et basse (dates)
    final w = size.width - g - 6, h = size.height - b - 6;
    Offset pos(DateTime d, double v) => Offset(g + (d.millisecondsSinceEpoch - t0) / (t1 - t0) * w, 6 + (1 - (v - lo) / (hi - lo)) * h);
    final grille = Paint()..color = const Color(0x33FFFFFF)..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = 6 + h * i / 2;
      canvas.drawLine(Offset(g, y), Offset(size.width - 6, y), grille);
      final v = hi - (hi - lo) * i / 2;
      final tp = TextPainter(text: TextSpan(text: v.toStringAsFixed(2), style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 11)), textDirection: TextDirection.ltr, textScaler: scaler)..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    for (final (i, d) in [(0, DateTime.fromMillisecondsSinceEpoch(t0.round())), (1, DateTime.fromMillisecondsSinceEpoch(t1.round()))]) {
      final tp = TextPainter(text: TextSpan(text: '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}', style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 11)), textDirection: TextDirection.ltr, textScaler: scaler)..layout();
      tp.paint(canvas, Offset(i == 0 ? g : size.width - 6 - tp.width, size.height - tp.height));
    }
    for (var i = 0; i < noms.length; i++) {
      final l = serie[noms[i]]!;
      final c = _couleurs[i % _couleurs.length];
      final trait = Paint()..color = c..strokeWidth = 2..style = PaintingStyle.stroke;
      final chemin = Path();
      for (var j = 0; j < l.length; j++) {
        final p = pos(l[j].$1, l[j].$2);
        j == 0 ? chemin.moveTo(p.dx, p.dy) : chemin.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(chemin, trait);
      for (final e in l) {
        canvas.drawCircle(pos(e.$1, e.$2), 3, Paint()..color = c);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Pinceau o) => o.serie != serie || o.scaler != scaler;
}
