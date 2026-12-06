import 'catalogue.dart';
import 'store.dart';
import 'texte.dart';

const _rayons = {
  'Fruits & légumes': '🥬', 'Viandes & poissons': '🥩', 'Charcuterie & traiteur': '🥓', 'Laitiers & œufs': '🥛', 'Épicerie': '🥫',
  'Boissons': '🥤', 'Boulangerie': '🥖', 'Surgelés': '🧊', 'Maison & hygiène': '🧴', 'Bébé & animaux': '🍼', 'Biscuits & gâteaux': '🍪',
};

/// Icône propre à chaque produit de la base (chargée au démarrage depuis assets/icones_produits.json).
Map<String, String> get iconesProduits => Catalogue.icones;

/// Icône d'un produit de la base ; l'icône du rayon seulement si le produit n'en a pas.
String iconeProduit(String nom, String rayon) => iconesProduits[nom] ?? iconeRayon(rayon);

String iconeRayon(String r) => _rayons[r] ?? '🛒';

/// Icône d'un article de la liste : la sienne d'abord, celle du rayon en dernier recours.
String iconeArticle(Store s, Article a) => iconePourNom(s, a.nom, a.rayon);

/// Mots-clés → emoji, pour les produits qui ne sont pas dans la base (promos importées) : du plus précis au plus général.
const _motsCles = [
  ('velouté', '🥣'), ('soupe', '🥣'), ('bûche', '🎂'), ('gâteau', '🎂'), ('tarte', '🥧'), ('glace', '🍨'), ('sorbet', '🍨'), ('pizza', '🍕'),
  ('burger', '🍔'), ('hamburger', '🍔'), ('sandwich', '🥪'), ('wrap', '🌯'), ('rösti', '🥔'), ('rosti', '🥔'), ('frite', '🍟'), ('pomme de terre', '🥔'),
  ('soda', '🥤'), ('limonade', '🥤'), ('cola', '🥤'), ('jus', '🧃'), ('eau', '💧'), ('bière', '🍺'), ('biere', '🍺'), ('vin', '🍷'), ('champagne', '🍾'),
  ('café', '☕'), ('cafe', '☕'), ('thé', '🍵'), ('chocolat', '🍫'), ('bonbon', '🍬'), ('biscuit', '🍪'), ('cookie', '🍪'), ('chips', '🥔'),
  ('pain', '🥖'), ('baguette', '🥖'), ('croissant', '🥐'), ('brioche', '🥐'), ('fromage', '🧀'), ('camembert', '🧀'), ('mozzarella', '🧀'),
  ('yaourt', '🥛'), ('lait', '🥛'), ('beurre', '🧈'), ('crème', '🥛'), ('œuf', '🥚'), ('oeuf', '🥚'), ('jambon', '🥓'), ('saucisse', '🌭'),
  ('saumon', '🐟'), ('poisson', '🐟'), ('crevette', '🦐'), ('poulet', '🍗'), ('dinde', '🍗'), ('steak', '🥩'), ('bœuf', '🥩'), ('boeuf', '🥩'),
  ('porc', '🐖'), ('pâtes', '🍝'), ('pates', '🍝'), ('spaghetti', '🍝'), ('riz', '🍚'), ('huile', '🫒'), ('olive', '🫒'), ('miel', '🍯'),
  ('confiture', '🍯'), ('tomate', '🍅'), ('carotte', '🥕'), ('salade', '🥬'), ('pomme', '🍎'), ('banane', '🍌'), ('orange', '🍊'), ('citron', '🍋'),
  ('fraise', '🍓'), ('raisin', '🍇'), ('avocat', '🥑'), ('champignon', '🍄'), ('oignon', '🧅'), ('ail', '🧄'),
  ('lessive', '🧺'), ('shampoing', '🧴'), ('savon', '🧼'), ('papier', '🧻'), ('couche', '🍼'), ('croquette', '🐾'), ('pâtée', '🐾'),
];

/// Icônes choisies à la main par l'utilisateur (nom normalisé → emoji) ; rangées dans les préférences par le Store.
Map<String, String> iconesPerso = {};

/// Choix proposé quand l'appli ne sait pas quelle icône donner à un produit.
const choixIcones = [
  '🍎', '🍐', '🍊', '🍋', '🍌', '🍉', '🍇', '🍓', '🫐', '🍒', '🍑', '🥭', '🍍', '🥥', '🥝', '🥑', '🍅', '🥕', '🌽', '🥒', '🥬', '🥦', '🧄', '🧅', '🥔', '🍄', '🍆',
  '🥩', '🍖', '🍗', '🥓', '🌭', '🐟', '🦐', '🦑', '🥚', '🧀', '🥛', '🧈', '🍞', '🥖', '🥐', '🥨', '🥞', '🍝', '🍚', '🍜', '🍕', '🍔', '🌯', '🥗', '🥫', '🍲', '🥣',
  '🍪', '🍫', '🍬', '🍰', '🧁', '🍦', '🍯', '🥜', '🍷', '🍺', '🥤', '🧃', '💧', '☕', '🍵', '🧂', '🫒', '🧴', '🧼', '🧻', '🧺', '🍼', '🐶', '🐱', '🐾', '🛒',
];

/// Icône d'un produit d'après son nom : base de produits, puis mots-clés, puis rayon en dernier recours.
String iconePourNom(Store s, String nom, [String? rayon]) {
  final perso = iconesPerso[normaliser(nom)];
  if (perso != null) return perso;
  final n = nom.toLowerCase();
  String? cherche(Iterable<(String, String)> liste) {
    for (final k in liste) {
      final fin = k.$1.length <= 4 ? r's?(?![a-zà-ÿ])' : ''; // mots courts : mot entier (pas « vin » dans « vinaigre »)
      if (RegExp('(^|[^a-zà-ÿ])${RegExp.escape(k.$1)}$fin').hasMatch(n)) return k.$2;
    }
    return null;
  }

  // plats et produits transformés d'abord : « velouté de potiron » n'est pas un potiron
  final plat = cherche(_motsCles.take(_nbPlats));
  if (plat != null) return plat;
  final c = s.catalogue?.trouver(nom);
  if (c != null && iconesProduits.containsKey(c.produit.nom)) return iconesProduits[c.produit.nom]!;
  return cherche(_motsCles.skip(_nbPlats)) ?? iconeRayon(rayon ?? c?.produit.rayon ?? '');
}

const _nbPlats = 20; // nombre de mots-clés « plats » en tête de _motsCles

/// Vrai si l'appli sait quelle icône donner (choix manuel, base de produits ou mot-clé) ; sinon on proposera de choisir.
bool iconeConnue(Store s, String nom) {
  if (iconesPerso.containsKey(normaliser(nom))) return true;
  final c = s.catalogue?.trouver(nom);
  if (c != null && Catalogue.icones.containsKey(c.produit.nom)) return true;
  return iconePourNom(s, nom, '') != iconeRayon('');
}
