import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/liste_page.dart';
import 'package:panieco/store.dart';

void main() {
  testWidgets('un produit importé depuis un ticket se retrouve dans la recherche de la Liste', (t) async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
    await s.ajouterPrix('Jus frais ACE', 'Lidl', 2.5);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListePage(store: s, voirPlan: () {}))));
    await t.enterText(find.byType(TextField).first, 'ACE');
    await t.pumpAndSettle();
    expect(find.text('Jus frais ACE'), findsOneWidget);
    expect(find.text('prix connu'), findsOneWidget);
    // le « + » ajoute directement
    await t.tap(find.byKey(const Key('plus-Jus frais ACE')));
    await t.pumpAndSettle();
    expect(s.contient('Jus frais ACE'), true);
  });

  Future<Store> magasin() async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
    return s;
  }

  testWidgets('appui sur le produit : fiche de prix (le moins cher en premier), sans l\'ajouter à la liste', (t) async {
    final s = await magasin();
    await s.ajouterPrix('Lait demi-écrémé', 'Lidl', 1.09);
    await s.ajouterPrix('Lait demi-écrémé', 'Aldi', 0.99);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListePage(store: s, voirPlan: () {}))));
    await t.enterText(find.byType(TextField).first, 'Lait demi');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sugg-Lait demi-écrémé')));
    await t.pumpAndSettle();
    expect(find.textContaining('Prix par magasin'), findsOneWidget);
    expect(find.text('Aldi'), findsOneWidget);
    expect(s.contient('Lait demi-écrémé'), false);
    await t.scrollUntilVisible(find.byKey(const Key('fiche-rayon')), 200, scrollable: find.byType(Scrollable).last); // la fiche est plus longue : on défile
    expect(find.byKey(const Key('fiche-rayon')), findsOneWidget);
  });

  testWidgets('« Voir dans le rayon » : recherche fermée, rayon ouvert, produit présent', (t) async {
    final s = await magasin();
    await s.ajouterPrix('Lait demi-écrémé', 'Lidl', 1.09);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListePage(store: s, voirPlan: () {}))));
    await t.enterText(find.byType(TextField).first, 'Lait demi');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sugg-Lait demi-écrémé')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fiche-rayon')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sugg-Lait demi-écrémé')), findsNothing); // la recherche est fermée
    expect(find.text('Lait demi-écrémé'), findsOneWidget);
    expect(find.byKey(const Key('pastille-Lait demi-écrémé')), findsOneWidget);
    await t.pump(const Duration(seconds: 5)); // fin du halo
  });

  testWidgets('produit sans prix : la fiche le dit et propose de l\'ajouter', (t) async {
    final s = await magasin();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListePage(store: s, voirPlan: () {}))));
    await t.enterText(find.byType(TextField).first, 'Pommes');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sugg-Pommes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fiche-sans-prix')), findsOneWidget);
    await t.tap(find.byKey(const Key('fiche-ajouter')));
    await t.pumpAndSettle();
    expect(s.contient('Pommes'), true);
  });
}
