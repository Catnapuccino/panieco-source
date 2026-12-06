import 'dart:convert';

final Map<String, String> _memoNorm = {};
String normaliser(String t) => _memoNorm.length > 20000 ? _normaliser(t) : (_memoNorm[t] ??= _normaliser(t));

String _normaliser(String t) {
  const de = 'àâäáãçéèêëíìîïñóòôöõúùûüýÿœ';
  const vers = 'aaaaaceeeeiiiinooooouuuuyyo';
  var r = t.toLowerCase().replaceAll('œ', 'oe').replaceAll(RegExp("['’\\-/]"), ' ');
  final b = StringBuffer();
  for (final c in r.split('')) {
    final i = de.indexOf(c);
    b.write(i >= 0 ? vers[i] : c);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

const _outils = {'de', 'du', 'des', 'le', 'la', 'les', 'un', 'une', 'a', 'au', 'aux', 'et', 'en', 'd', 'l', 'pour', 'avec', 'sans', 'x'};
const _banals = {'bio', 'lot', 'pack', 'format', 'familial', 'maxi', 'frais', 'fraiche', 'promo', 'barquette', 'sachet', 'boite', 'bouteille', 'origine', 'france', 'qualite', 'paquet', 'piece'};

String _sing(String m) => m.length > 3 ? m.replaceAll(RegExp(r'[sx]$'), '') : m;

Set<String> mots(String t, {bool garderBanals = false}) => normaliser(t)
    .split(' ')
    .where((m) => m.length > 1 && !_outils.contains(m) && !RegExp(r'^\d').hasMatch(m) && (garderBanals || !_banals.contains(m)))
    .map(_sing)
    .toSet();

class ProduitBase {
  final String nom, famille, categorie, rayon;
  final String? icone; // emoji propre au produit
  final List<String> synonymes, exclus;
  late final List<Set<String>> _cands = [for (final x in [nom, ...synonymes]) mots(x, garderBanals: true)];
  late final Set<String> _exclus = exclus.map((e) => _sing(normaliser(e))).toSet();
  ProduitBase(this.nom, this.famille, this.categorie, this.rayon, this.synonymes, this.exclus, [this.icone]);
  static ProduitBase fromJson(Map<String, dynamic> j) => ProduitBase(j['nom'], j['famille'], j['categorie'], j['rayon'], List<String>.from(j['synonymes']), List<String>.from(j['exclus']), j['icone'] as String?);
}

class Correspondance {
  final ProduitBase produit;
  final bool sur; // false = à confirmer par l'utilisateur
  Correspondance(this.produit, this.sur);
}

/// Base de produits par catégorie > famille > produit, et rapprochement de libellés.
class Catalogue {
  final List<ProduitBase> produits;
  Catalogue(this.produits);
  /// Icône de chaque produit de la base, par nom (lue dans produits_base.json : un seul fichier, rien à charger à part).
  static Map<String, String> icones = {};
  factory Catalogue.depuisJson(String json) {
    final c = Catalogue([for (final j in jsonDecode(json)) ProduitBase.fromJson(j)]);
    icones = {for (final p in c.produits) if (p.icone != null) p.nom: p.icone!};
    return c;
  }

  /// À appeler quand la liste de produits change (mémo de rapprochement).
  void vider() => _memoTrouver.clear();

  Set<String> get familles => {for (final p in produits) p.famille};

  /// Famille dont le nom est exactement [texte] (ex. « Bœuf »), sinon null.
  String? familleNommee(String texte) {
    final n = normaliser(texte);
    for (final f in familles) {
      if (normaliser(f) == n) return f;
    }
    return null;
  }

  /// Rapproche un libellé (« Faux-filet de bœuf Charal 400 g ») d'un produit de la base.
  final Map<String, Correspondance?> _memoTrouver = {};
  Correspondance? trouver(String libelle) => _memoTrouver.length > 20000 ? _trouver(libelle) : (_memoTrouver.containsKey(libelle) ? _memoTrouver[libelle] : _memoTrouver[libelle] = _trouver(libelle));

  Correspondance? _trouver(String libelle) {
    final lib = mots(libelle, garderBanals: true);
    if (lib.isEmpty) return null;
    final scores = <ProduitBase, int>{};
    for (final p in produits) {
      var meilleur = 0;
      for (final c in p._cands) {
        if (c.isEmpty || !c.every(lib.contains)) continue;
        // un mot exclu présent dans le libellé (et pas dans le synonyme) rejette le produit
        if (lib.any((m) => p._exclus.contains(m) && !c.contains(m))) continue;
        final sc = c.length * 10 + (c.length == lib.length ? 5 : 0);
        if (sc > meilleur) meilleur = sc;
      }
      if (meilleur > 0) scores[p] = meilleur;
    }
    if (scores.isEmpty) return null;
    final tri = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = tri.first;
    final egal = tri.where((e) => e.value == top.value && e.key.nom != top.key.nom).isNotEmpty;
    return Correspondance(top.key, !egal);
  }
}

/// Plat ou produit transformé (« velouté de potiron » n'est pas un potiron) : le rayon se devine d'après le nom, pas d'après l'ingrédient.
bool estPlat(String libelle) => RegExp(r'veloute|soupe|buche|lasagne|ravioli|pizza|burger|plat cuisine').hasMatch(normaliser(libelle));

/// Rayon le plus probable pour un libellé hors base, d'après des mots-clés (« Autres » seulement en dernier recours).
String rayonProbable(String libelle) {
  final n = normaliser(libelle);
  const regles = <String, String>{
    'veloute|soupe|bouillon|lasagne|ravioli|plat cuisine|plat prepare': 'Épicerie',
    'buche': 'Biscuits & gâteaux',
    'pizza|burger|nuggets': 'Surgelés',
    'palet|biscuit|cookie|sable|madeleine|gateau|brownie|muffin|gaufre|crepe|speculoos|chocolat|bonbon|confiserie|caramel|barre|cake|tarte|eclair|financier|nougat|guimauve|reglisse|chewing|sucette|viennoiserie|brioche sucre': 'Biscuits & gâteaux',
    'surgele|glace|sorbet|frites|pizza surgelee|nuggets|poelee|legumes surgeles': 'Surgelés',
    'pomme|poire|banane|orange|citron|fraise|raisin|kiwi|melon|peche|abricot|cerise|tomate|carotte|salade|courgette|poireau|oignon|ail |champignon|haricot vert|concombre|poivron|aubergine|legume|fruit|avocat|patate|pomme de terre': 'Fruits & légumes',
    'boeuf|steak|veau|agneau|poulet|dinde|porc|canard|lapin|saumon|cabillaud|thon frais|poisson|crevette|moule|viande|escalope|filet|cote|roti|saucisse fraiche|merguez': 'Viandes & poissons',
    'jambon|saucisson|lardon|pate de|rillette|charcuterie|traiteur|quiche|salade composee|houmous|tzatziki|surimi': 'Charcuterie & traiteur',
    'lait|yaourt|fromage|beurre|creme|oeuf|emmental|mozzarella|camembert|skyr|dessert lacte|fromage blanc': 'Laitiers & œufs',
    'eau|jus|soda|cola|biere|vin |limonade|sirop|boisson|the glace|energie|champagne|cidre|whisky|vodka': 'Boissons',
    'pain|baguette|croissant|pain au chocolat|brioche': 'Boulangerie',
    'bebe|couche|lingette|biberon|chien|chat|croquette|litiere|pate pour': 'Bébé & animaux',
    'lessive|liquide vaisselle|vaisselle|eponge|nettoy|savon|shampoing|gel douche|dentifrice|papier toilette|essuie|sopalin|javel|deodorant|rasoir|mouchoir|sac poubelle|adoucissant|detartrant|desinfect|brosse|coton|serviette': 'Maison & hygiène',
    'chips|cacahuete|aperitif|biscuit apero|olive|pistache|noix de cajou|tuc|cracker': 'Épicerie',
    'cereale|cafe|the |confiture|miel|pate a tartiner|muesli|flocon|petit dejeuner|compote|pate|riz|semoule|farine|huile|sauce|conserve|epice|sucre|sel|vinaigre|moutarde|bouillon|soupe|lentille|ble|quinoa': 'Épicerie',
  };
  for (final e in regles.entries) {
    if (RegExp('(^| )(${e.key})').hasMatch(n)) return e.value;
  }
  return 'Autres';
}
