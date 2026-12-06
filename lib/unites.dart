/// Unités de quantité d'un article, avec le pas du « + / − » adapté à chacune (0,1 kg et non 0,5 kg).
const unitesQuantite = ['pièce', 'kg', 'g', 'L', 'dL', 'cL', 'mL'];

/// Pas du + / − : 1 pièce, 0,1 kg, 50 g, 0,1 L, 1 dL, 5 cL, 50 mL.
double pasUnite(String u) => switch (u) {
      'kg' || 'L' => 0.1,
      'g' || 'mL' => 50,
      'cL' => 5,
      'dL' => 1,
      _ => 1,
    };

/// Quantité vers l'unité de base de comparaison des prix : (kg | L | pièce, valeur).
(String, double) enBase(String unite, double q) => switch (unite) {
      'g' => ('kg', q / 1000),
      'mL' => ('L', q / 1000),
      'cL' => ('L', q / 100),
      'dL' => ('L', q / 10),
      _ => (unite, q),
    };

/// 2.0 → « 2 », 0.3 → « 0,3 » (sans artefact de virgule flottante).
String formaterQuantite(double q) {
  final r = double.parse(q.toStringAsFixed(3));
  final t = r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  return t.replaceAll('.', ',');
}

/// Quantité suivante en respectant le pas de l'unité (jamais en dessous d'un pas).
double changerQuantite(double q, String unite, int sens) {
  final p = pasUnite(unite);
  final n = double.parse((q + sens * p).toStringAsFixed(3));
  return n < p ? p : n;
}
