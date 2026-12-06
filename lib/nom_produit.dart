/// Nettoyage des noms de produits venus des promos : marque retirée, casse normale.
/// « Deluxe velouté de potiron saveur épices de Noël Deluxe » → « Velouté de potiron saveur épices de Noël ».

/// Marques de distributeur et marques courantes des prospectus (en minuscules, sans accents superflus).
final marquesConnues = <String>{
  // Lidl
  'deluxe', 'milbona', 'chef select', 'freshona', 'cien', 'bellarom', 'combino', 'crivit', 'vemondo', 'pilos', 'dulano', 'sondey', 'formil',
  'mister choc', 'lupilu', 'silvercrest', 'lacura', 'alesto', 'fin carré', 'fin carre', 'italiamo', 'mcennedy', 'belbake', 'baktat', 'oven baked',
  'rio d\'oro', 'saika', 'favorina', 'kania', 'nixe', 'eridanous', 'tandil', 'w5', 'grandessa', 'cucina', 'gelatelli', 'gelatini', 'river',
  'bio organic', 'biotrend', 'solevita', 'sol & mar', 'sol et mar', 'vitasia', 'trattoria alfredo', 'maribel', 'pikok', 'baresa', 'perlenbacher',
  'hofburger', 'dulce vida', 'parkside', 'esmara', 'livarno', 'ernesto', 'florabest', 'brooklea', 'ehrmann',
  // Aldi
  'mamia', 'gut bio', 'moser roth', 'choceur', 'cowbelle', 'lyttos', 'meine metzgerei', 'specially selected', 'mondarella', 'nature active',
  'fine life', 'maxwell', 'bio village', 'all seasons', 'bon gusto', 'bonne maman', 'harvest morn', 'milsani', 'mamia',
  'north bay', 'sweet valley', 'meadow fresh', 'the deli', 'asia green garden', 'saint-hubert', 'gourmet finest cuisine',
  // distributeurs français
  'carrefour', 'carrefour bio', 'carrefour original', 'carrefour classic', 'reflets de france', 'auchan', 'auchan bio', 'leclerc',
  'marque repère', 'marque repere', 'eco+', 'nos régions ont du talent', 'nos regions ont du talent', 'intermarché', 'intermarche', 'chabrior',
  'pâturages', 'paturages', 'top budget', 'cap saveur', 'marque u', 'u bio', 'leader price', 'casino', 'monoprix', 'franprix', 'cora', 'netto',
  'colruyt', 'delhaize', 'spar', 'simpl', 'simply',
};

final _lettresMaj = RegExp(r'[A-ZÀ-ÖØ-Þ]');
final _lettresMin = RegExp(r'[a-zà-öø-ÿ]');

String _cle(String s) => s.toLowerCase().replaceAll(RegExp(r'[®™*]'), '').replaceAll(RegExp(r"[^a-zà-ÿ0-9&+' ]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Marque en tête de nom : renvoie le nombre de mots à retirer (0 si aucune).
int _motsMarqueDebut(List<String> mots) {
  for (var n = 3; n >= 1; n--) {
    if (mots.length <= n) continue;
    final c = _cle(mots.take(n).join(' '));
    if (marquesConnues.contains(c) && !(n == 1 && c.length <= 2)) return n;
  }
  return 0;
}

int _motsMarqueFin(List<String> mots) {
  for (var n = 3; n >= 1; n--) {
    if (mots.length <= n) continue;
    final c = _cle(mots.skip(mots.length - n).join(' '));
    if (marquesConnues.contains(c) && !(n == 1 && c.length <= 2)) return n;
  }
  return 0;
}

String nettoyerNom(String libelle) {
  var s = libelle.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.isEmpty) return s;
  // casse : tout en majuscules → phrase normale
  final maj = _lettresMaj.allMatches(s).length, min = _lettresMin.allMatches(s).length;
  if (maj > 3 && min == 0) s = s.toLowerCase();
  // marques en tête et en fin (plusieurs passages : « Gelatelli bûche … Gelatini »)
  for (var i = 0; i < 3; i++) {
    final mots = s.split(' ');
    final d = _motsMarqueDebut(mots);
    if (d > 0) {
      s = mots.skip(d).join(' ');
      continue;
    }
    final f = _motsMarqueFin(mots);
    if (f > 0) {
      s = mots.take(mots.length - f).join(' ');
      continue;
    }
    break;
  }
  // marque inconnue répétée au début et à la fin : « Dolce vita … Dolce vita »
  final mots = s.split(' ');
  for (var n = 2; n >= 1; n--) {
    if (mots.length > 2 * n + 1) {
      final deb = _cle(mots.take(n).join(' ')), fin = _cle(mots.skip(mots.length - n).join(' '));
      if (deb == fin && deb.length > 2) {
        s = mots.take(mots.length - n).skip(n).join(' ');
        break;
      }
    }
  }
  s = s.replaceAll(RegExp(r'^[\s,;:\-–·]+|[\s,;:\-–·]+$'), '').replaceAll(RegExp(r'\s*,\s*,+'), ',').trim();
  if (s.isEmpty) return libelle.trim();
  return s[0].toUpperCase() + s.substring(1);
}
