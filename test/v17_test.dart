import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/choix_magasin.dart';
import 'package:panieco/choix_produit.dart';
import 'package:panieco/geo.dart';
import 'package:panieco/store.dart';

Future<Store> nouveau() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
  final s = Store();
  await s.init(memoire: true);
  s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
  await s.reglerDepart(Point(45.19, 1.72));
  await s.enregistrerMagasins([
    MagasinOsm('Lidl', 'proche', 45.190, 1.721),
    MagasinOsm('Lidl', 'loin', 45.25, 5.80),
    MagasinOsm('Aldi', 'aldi', 45.20, 1.73),
  ]);
  return s;
}

void main() {
  test('magasin favori : prioritaire sur le plus proche, retirable, par enseigne', () async {
    final s = await nouveau();
    expect(s.magasinOsmDe('Lidl')!.adresse, 'proche');
    await s.choisirFavori('Lidl', s.magasinsDeEnseigne('Lidl').last);
    expect(s.magasinOsmDe('Lidl')!.adresse, 'loin');
    expect(s.magasinOsmDe('Aldi')!.adresse, 'aldi'); // sans favori : le plus proche
    await s.choisirFavori('Lidl', null);
    expect(s.magasinOsmDe('Lidl')!.adresse, 'proche');
  });

  test('le favori est propre à chaque lieu', () async {
    final s = await nouveau();
    await s.choisirFavori('Lidl', s.magasinsDeEnseigne('Lidl').last);
    await s.ajouterDomicile('Vacances');
    expect(s.favorisMagasins, isEmpty);
    await s.changerDomicile('Principal');
    expect(s.magasinOsmDe('Lidl')!.adresse, 'loin');
  });

  test('un favori masqué ou disparu : retour au plus proche', () async {
    final s = await nouveau();
    final loin = s.magasinsDeEnseigne('Lidl').last;
    await s.choisirFavori('Lidl', loin);
    await s.masquerMagasin(loin);
    expect(s.magasinOsmDe('Lidl')!.adresse, 'proche');
  });

  test('rayon : 8 km par défaut, réglable, propre à chaque lieu', () async {
    final s = await nouveau();
    expect(s.rayonKm, 8);
    expect(Store.rayonsKm, [3, 5, 8, 15, 20, 30, 40, 50]);
    await s.reglerRayon(30);
    await s.ajouterDomicile('Vacances');
    expect(s.rayonKm, 8);
    await s.changerDomicile('Principal');
    expect(s.rayonKm, 30);
  });

  test('produit de base créé : retrouvé par le rapprochement et conservé', () async {
    final s = await nouveau();
    final n = await s.creerProduitBase('Jus ACE', 'Boissons');
    expect(n, 'Jus ACE');
    expect(s.catalogue!.produits.any((p) => p.nom == 'Jus ACE' && p.rayon == 'Boissons'), true);
    expect(s.catalogue!.trouver('Jus ACE bio 1L')?.produit.nom, 'Jus ACE');
    // nouveau chargement du catalogue (relance de l'app) : le produit est toujours là
    s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
    expect(s.catalogue!.produits.where((p) => p.nom == 'Jus ACE').length, 1);
    // pas de doublon
    expect(await s.creerProduitBase('jus ace', 'Boissons'), 'Jus ACE');
    expect(s.produitsPerso.length, 1);
  });

  testWidgets('choisir mon magasin : liste, choix, mention « mon choix »', (t) async {
    final s = await nouveau();
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => Scaffold(body: Center(child: ElevatedButton(onPressed: () => choisirMagasin(c, s, 'Lidl'), child: const Text('ouvrir')))))));
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    expect(find.text('Choisir mon Lidl'), findsOneWidget);
    expect(find.text('le plus proche'), findsOneWidget);
    await t.tap(find.byKey(const Key('magasin-1')));
    await t.pump();
    await t.tap(find.byKey(const Key('choisir-favori')));
    await t.pumpAndSettle();
    expect(s.magasinOsmDe('Lidl')!.adresse, 'loin');
  });

  testWidgets('produit de base : recherche puis création si absent', (t) async {
    final s = await nouveau();
    ChoixProduit? r;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => Scaffold(body: Center(child: ElevatedButton(onPressed: () async => r = await choisirProduitBase(c, s), child: const Text('ouvrir')))))));
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('recherche-base')), 'lait');
    await t.pump();
    expect(find.textContaining('trouvé'), findsOneWidget);
    await t.enterText(find.byKey(const Key('recherche-base')), 'Jus ACE');
    await t.pump();
    await t.tap(find.byKey(const Key('creer-produit')));
    await t.pumpAndSettle();
    await t.dragUntilVisible(find.byKey(const Key('rayon-creation-Boissons')), find.byType(ListView), const Offset(0, -100));
    await t.ensureVisible(find.byKey(const Key('rayon-creation-Boissons')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('rayon-creation-Boissons')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(r?.nom, 'Jus ACE');
    expect(s.catalogue!.produits.any((p) => p.nom == 'Jus ACE' && p.rayon == 'Boissons'), true);
  });
}
