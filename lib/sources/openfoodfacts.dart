import 'dart:convert';
import 'reseau.dart';

class ProduitCode {
  final String ean, nom, marque, quantite;
  const ProduitCode(this.ean, this.nom, this.marque, this.quantite);
  String get libelle => [nom, marque, quantite].where((x) => x.isNotEmpty).join(' ');
}

ProduitCode? produitDeReponse(String ean, String json) {
  final j = jsonDecode(json);
  if (j['status'] != 1 && j['product'] == null) return null;
  final p = j['product'] as Map?;
  if (p == null) return null;
  final nom = (p['product_name_fr'] ?? p['product_name'] ?? '').toString().trim();
  if (nom.isEmpty) return null;
  return ProduitCode(ean, nom, (p['brands'] ?? '').toString().split(',').first.trim(), (p['quantity'] ?? '').toString().trim());
}

/// Nom d'un produit à partir de son code-barres (Open Food Facts, base ouverte).
Future<ProduitCode?> produitParCode(String ean, {Telecharger? dl}) async {
  final propre = ean.replaceAll(RegExp(r'\D'), '');
  if (propre.length < 8) return null;
  final url = 'https://world.openfoodfacts.org/api/v2/product/$propre.json?fields=product_name,product_name_fr,brands,quantity';
  try {
    return produitDeReponse(propre, await (dl ?? telechargerTexte)(url));
  } catch (e) {
    if ('$e'.contains('404')) return null; // « produit absent de la base » : ce n'est pas une panne
    rethrow;
  }
}
