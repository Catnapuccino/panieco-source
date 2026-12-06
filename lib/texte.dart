import 'catalogue.dart' show normaliser;
export 'catalogue.dart' show normaliser;

/// Distance de Levenshtein entre deux textes.
int distance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 0; i < a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final cout = a[i] == b[j] ? 0 : 1;
      cur[j + 1] = [cur[j] + 1, prev[j + 1] + 1, prev[j] + cout].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Correction d'orthographe : propose le nom connu le plus proche d'une saisie, s'il y a une faute probable.
String? corriger(String saisie, Iterable<String> connus) {
  final n = normaliser(saisie);
  if (n.length < 4) return null;
  String? meilleur;
  var d0 = 3;
  for (final c in connus) {
    final nc = normaliser(c);
    if (nc == n) return null;
    final d = distance(n, nc);
    if (d < d0 && d <= (n.length > 6 ? 2 : 1)) {
      d0 = d;
      meilleur = c;
    }
  }
  return meilleur;
}

/// Contenu (kg, L, pièces) lu dans un libellé : « 500 g », « 1,5 L », « x6 », « 6 x 33 cl ».
({double qte, String unite})? contenuDe(String libelle) {
  final t = libelle.toLowerCase().replaceAll(',', '.');
  final m = RegExp(r'(?:(\d+)\s*[x×]\s*)?(\d+(?:\.\d+)?)\s*(kg|g|cl|ml|l)\b').firstMatch(t);
  if (m != null) {
    final n = m.group(1) == null ? 1 : int.parse(m.group(1)!);
    final v = double.parse(m.group(2)!);
    switch (m.group(3)) {
      case 'kg': return (qte: n * v, unite: 'kg');
      case 'g': return (qte: n * v / 1000, unite: 'kg');
      case 'l': return (qte: n * v, unite: 'L');
      case 'cl': return (qte: n * v / 100, unite: 'L');
      case 'ml': return (qte: n * v / 1000, unite: 'L');
    }
  }
  final p = RegExp(r'(?:\bx\s*(\d{1,2})\b|\b(\d{1,2})\s*(?:oeufs|œufs|pi[eè]ces|tranches))').firstMatch(t);
  if (p != null) return (qte: double.parse((p.group(1) ?? p.group(2))!), unite: 'pièce');
  return null;
}
