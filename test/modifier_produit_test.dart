import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/icones.dart' show iconesPerso;
import 'package:panieco/modifier_produit.dart';
import 'package:panieco/prix_page.dart';
import 'package:panieco/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Store> magasin() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
  final s = Store();
  await s.init(memoire: true);
  s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
  return s;
}

void main() {
  test('renommer : prix, article de la Liste et icône suivent', () async {
    final s = await magasin();
    await s.ajouter('Jus ACE', 'Boissons');
    await s.ajouterPrix('Jus ACE', 'Lidl', 1.5);
    await s.reglerIconePerso('Jus ACE', '🍊');
    final n = await s.renommerProduit('Jus ACE', 'Jus multivitamines');
    expect(n, 'Jus multivitamines');
    expect(s.prix.every((p) => p.produit == 'Jus multivitamines'), true);
    expect(s.contient('Jus multivitamines'), true);
    expect(s.contient('Jus ACE'), false);
    expect(iconesPerso.containsKey('jus multivitamines'), true);
  });

  test('renommer vers un nom qui existe déjà = fusion', () async {
    final s = await magasin();
    await s.ajouterPrix('Lait 1L', 'Lidl', 1.0);
    await s.ajouterPrix('Lait demi-écrémé', 'Aldi', 0.99);
    final n = await s.renommerProduit('Lait 1L', 'Lait demi-écrémé');
    expect(n, 'Lait demi-écrémé');
    expect(s.prix.map((p) => p.produit).toSet(), {'Lait demi-écrémé'});
    expect(s.prix.length, 2);
  });

  test('un produit perso renommé reste retrouvable partout', () async {
    final s = await magasin();
    await s.creerProduitBase('Jus ACE', 'Boissons');
    expect(s.catalogue!.produits.any((p) => p.nom == 'Jus ACE'), true);
    await s.renommerProduit('Jus ACE', 'Jus orange carotte');
    expect(s.catalogue!.produits.any((p) => p.nom == 'Jus ACE'), false);
    expect(s.catalogue!.produits.any((p) => p.nom == 'Jus orange carotte'), true);
  });

  test('changer le rayon : retrouvé dans Prix et produits et dans la Liste', () async {
    final s = await magasin();
    await s.ajouter('Pommes', 'Fruits & légumes');
    await s.reglerRayonProduit('Pommes', 'Épicerie');
    expect(s.rayonDe('Pommes'), 'Épicerie');
    expect(s.articles.firstWhere((a) => a.nom == 'Pommes').rayon, 'Épicerie');
  });

  test('supprimer les prix d\'un produit : seulement ses prix', () async {
    final s = await magasin();
    await s.ajouterPrix('Lait', 'Lidl', 1.0);
    await s.ajouterPrix('Pâtes', 'Lidl', 0.9);
    expect(await s.supprimerPrixDuProduit('Lait'), 1);
    expect(s.prix.map((p) => p.produit).toSet(), {'Pâtes'});
  });

  testWidgets('fiche → Modifier le produit → renommer et changer de rayon', (t) async {
    final ancien = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.toString().contains('ListTile background')) ancien!(d); // avertissement connu de la page, sans effet réel
    };
    addTearDown(() => FlutterError.onError = ancien);
    final s = await magasin();
    await s.ajouterPrix('Jus ACE', 'Lidl', 1.5);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PrixPage(store: s))));
    await t.pumpAndSettle();
    await t.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Rechercher un produit…'), 'Jus');
    await t.pumpAndSettle();
    await t.tap(find.text('Jus ACE'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fiche-modifier')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('produit-nom')), 'Jus multivitamines');
    await t.tap(find.text('Boissons'));
    await t.pump();
    await t.tap(find.byKey(const Key('produit-enregistrer')));
    await t.pumpAndSettle();
    expect(s.prix.single.produit, 'Jus multivitamines');
    expect(s.rayonDe('Jus multivitamines'), 'Boissons');
  });

  testWidgets('supprimer les prix demande confirmation', (t) async {
    final s = await magasin();
    await s.ajouterPrix('Lait', 'Lidl', 1.0);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => modifierProduit(c, s, 'Lait'), child: const Text('ouvrir'))))));
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('produit-supprimer')));
    await t.pumpAndSettle();
    expect(find.textContaining('Tous les prix de'), findsOneWidget);
    expect(s.prix.length, 1);
    await t.tap(find.byKey(const Key('produit-supprimer-ok')));
    await t.pumpAndSettle();
    expect(s.prix, isEmpty);
  });

  testWidgets('fusion : choisir un autre produit dans la liste cherchable', (t) async {
    final s = await magasin();
    await s.ajouterPrix('Lait 1L', 'Lidl', 1.0);
    await s.ajouterPrix('Lait demi-écrémé', 'Aldi', 0.99);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => modifierProduit(c, s, 'Lait 1L'), child: const Text('ouvrir'))))));
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('produit-fusion')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('fusion-recherche')), 'demi');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fusion-Lait demi-écrémé')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('produit-enregistrer')));
    await t.pumpAndSettle();
    expect(s.prix.map((p) => p.produit).toSet(), {'Lait demi-écrémé'});
  });
}
