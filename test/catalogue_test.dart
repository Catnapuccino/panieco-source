import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/store.dart';
import 'package:panieco/offres_page.dart';

void main() {
  final cat = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());

  test('au moins 200 produits, 9 catégories', () {
    expect(cat.produits.length, greaterThanOrEqualTo(200));
    expect({for (final p in cat.produits) p.categorie}.length, greaterThanOrEqualTo(9));
  });

  // libellé réel -> produit attendu (null = ne doit rien rapprocher)
  const cas = {
    'Faux-filet de bœuf Charal 400 g': 'Faux-filet',
    'FAUX FILET BOEUF X2': 'Faux-filet',
    'Entrecôte de bœuf maturée 300g': 'Entrecôte',
    'Steak haché pur bœuf 15% MG x4': 'Bœuf haché',
    'Rumsteak de boeuf': 'Rumsteck',
    'Escalopes de poulet jaune': 'Blanc de poulet',
    'Lardons fumés 2x100 g': 'Lardons',
    'Jambon blanc découenné 4 tranches': 'Jambon blanc',
    'Lait demi-écrémé UHT 6x1L': 'Lait demi-écrémé',
    'Lait sans lactose Candia': 'Lait sans lactose',
    'Oeufs plein air x12': 'Œufs',
    'Pommes Golden 1kg': 'Pommes',
    'Spaghetti n°5 500g Panzani': 'Pâtes',
    'Tomates grappe': 'Tomates',
    'Jus d\'orange pressé 1L': 'Jus d\'orange',
    'Saumon fumé 4 tranches': 'Saumon fumé',
    'Pavé de saumon frais': 'Saumon',
    'Papier toilette 12 rouleaux': 'Papier toilette',
    'Camembert de Normandie': 'Camembert',
    'Baguette tradition': 'Baguette',
    // faux amis : ne doit PAS être pris pour de la viande
    'Sauce bœuf bourguignon': null,
    'Chips saveur boeuf': null,
  };
  cas.forEach((libelle, attendu) {
    test('« $libelle » -> ${attendu ?? 'rien'}', () {
      final c = cat.trouver(libelle);
      if (attendu == null) {
        expect(c?.produit.famille, isNot('Bœuf'));
      } else {
        expect(c?.produit.nom, attendu);
      }
    });
  });

  test('un article « Bœuf » (famille) prend le moins cher de la famille', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = cat;
    await s.ajouter('Bœuf', 'Viandes & poissons');
    importerTexte(s, 'Lidl', 'Faux-filet de bœuf 400 g ; 9,90\nSteak haché pur bœuf ; 7,50');
    expect(s.dernierPrix('Bœuf', 'Lidl')!.valeur, 7.5);
  });

  test('un article précis ne prend que son produit', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = cat;
    await s.ajouter('Faux filet', 'Viandes & poissons');
    importerTexte(s, 'Lidl', 'Faux-filet de bœuf 400 g ; 9,90\nSteak haché pur bœuf ; 7,50');
    expect(s.dernierPrix('Faux filet', 'Lidl')!.valeur, 9.9);
  });
  rayonsProbables();
}

void rayonsProbables() {
  test('« Autres » reste presque vide', () {
    expect(rayonProbable('Palets bretons pur beurre 300 g'), 'Biscuits & gâteaux');
    expect(rayonProbable('Lessive liquide 2 L'), 'Maison & hygiène');
    expect(rayonProbable('Croquettes pour chat'), 'Bébé & animaux');
    expect(rayonProbable('Cacahuètes grillées'), 'Épicerie');
    expect(rayonProbable('Nuggets de poulet surgelés'), 'Surgelés');
  });

  test('plats : le rayon suit le plat, pas l\'ingrédient', () {
    expect(estPlat('Velouté de potiron saveur épices de Noël'), isTrue);
    expect(rayonProbable('Velouté de potiron saveur épices de Noël'), 'Épicerie');
    expect(rayonProbable('Bûche vanille fraise'), 'Biscuits & gâteaux');
    expect(estPlat('Potiron'), isFalse);
  });
}
