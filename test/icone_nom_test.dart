import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/icones.dart';
import 'package:panieco/store.dart';

void main() {
  test('icône d\'un produit importé : base, mots-clés, rayon en dernier', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
    expect(iconePourNom(s, 'Velouté de potiron saveur épices de Noël'), '🥣');
    expect(iconePourNom(s, 'Bûche vanille fraise'), '🎂');
    expect(iconePourNom(s, 'Soda à l\'orange'), '🥤');
    expect(iconePourNom(s, 'Vinaigre balsamique', 'Épicerie'), iconeRayon('Épicerie')); // pas « vin »
    expect(iconePourNom(s, 'Objet inconnu', 'Boissons'), iconeRayon('Boissons'));
    expect(iconePourNom(s, 'Bananes'), iconesProduits['Bananes']);
  });

  test('audit : tout produit de la base a son icône, truite = poisson, inconnu = choix manuel', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
    for (final p in s.catalogue!.produits) {
      expect(Catalogue.icones[p.nom], isNotNull, reason: p.nom);
      expect(iconePourNom(s, p.nom, p.rayon), isNot(''), reason: p.nom);
    }
    expect(iconePourNom(s, 'Truite', 'Viandes & poissons'), '🐟');
    expect(iconePourNom(s, 'Truite fumée', 'Viandes & poissons'), '🐟');
    expect(iconeConnue(s, 'Zzyzx machin'), isFalse);
    await s.reglerIconePerso('Zzyzx machin', '🧴');
    expect(iconeConnue(s, 'Zzyzx machin'), isTrue);
    expect(iconePourNom(s, 'zzyzx MACHIN'), '🧴');
    // les produits d'un même rayon n'ont pas tous la même icône
    final fl = s.catalogue!.produits.where((p) => p.rayon == 'Fruits & légumes').map((p) => Catalogue.icones[p.nom]).toSet();
    expect(fl.length, greaterThan(10));
  });
}
