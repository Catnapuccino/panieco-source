import 'catalogue.dart';

/// Mots qui désignent à coup sûr un produit qui ne se mange pas ni ne se boit (vêtements, meubles, jouets, outils, appareils…).
/// Les promos des grandes surfaces en contiennent beaucoup : Panieco ne garde que l'alimentation. Produits d'entretien et d'hygiène : gardés.
final RegExp _nonAlim = RegExp(
  r'(^| )('
  r'console|jeu video|jeux video|puzzle|jouet|lego|playmobil|poupee|peluche|jeu de societe|jeu de construction|trottinette|velo|tente|sac de couchage|'
  r'pantalon|jogging|legging|t shirt|tee shirt|pull|sweat|gilet|veste|manteau|doudoune|blouson|robe|jupe|chemise|chemisier|pyjama|peignoir|'
  r'chaussette|chaussure|basket|pantoufle|sandale|gant|bonnet|echarpe|casquette|sous vetement|culotte|soutien gorge|collant|maillot|'
  r'sac a dos|valise|cartable|'
  r'meuble|canape|fauteuil|chaise|tabouret|table basse|etagere|commode|armoire|bureau|lit|matelas|couette|oreiller|drap|housse|coussin|plaid|rideau|tapis|'
  r'lampe|luminaire|guirlande|decoration|deco|cadre|miroir|vase|bougie|photophore|horloge|'
  r'perceuse|visseuse|scie|tournevis|marteau|outil|caisse a outils|echelle|'
  r'aspirateur|robot|friteuse|grille pain|mixeur|blender|cafetiere|bouilleur|bouilloire|micro onde|fer a repasser|ventilateur|radiateur|chauffage|'
  r'television|tele|tv|ecran|casque|enceinte|smartphone|telephone|tablette|chargeur|cable|ordinateur|clavier|souris|ecouteur|montre|'
  r'ampoule|pile|batterie|rallonge|'
  r'poele|casserole|mug|tasse|plat a four|set de couteaux|'
  r'poinsettia|terreau|pot de fleurs'
  r')s?( |$)',
);

/// Vrai si [nom] est clairement un produit non alimentaire (hors produits d'entretien et d'hygiène).
bool estNonAlimentaire(String nom) => _nonAlim.hasMatch(normaliser(nom));
