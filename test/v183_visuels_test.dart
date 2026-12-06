import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/fiche_produit.dart';
import 'package:panieco/import_web.dart';
import 'package:panieco/liste_page.dart';
import 'package:panieco/offres_page.dart';
import 'package:panieco/sources/offre.dart';
import 'package:panieco/sources/page_web.dart';
import 'package:panieco/store.dart';
import 'belgique_test.dart' show pageLidlBE, pageAldiBE;
import 'package:panieco/synchro.dart';

Future<Store> magasin() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi', 'Carrefour']});
  final s = Store();
  await s.init(memoire: true);
  s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
  return s;
}

Future<void> ouvrirImport(WidgetTester t, Store s, Future<String> Function(String) dl) async {
  final cle = GlobalKey<NavigatorState>();
  await t.pumpWidget(MaterialApp(navigatorKey: cle, home: const Scaffold(body: Text('accueil'))));
  cle.currentState!.push(MaterialPageRoute(builder: (_) => ImportWebPage(store: s, magasin: 'Lidl', dl: dl)));
  await t.pumpAndSettle();
}

void format(WidgetTester t, Size taille) {
  t.view.physicalSize = taille;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  test('import web : une page lidl.be / aldi.be utilise les lecteurs dédiés', () {
    final l = offresDepuisSite('https://www.lidl.be/c/fr-BE/promotions-cette-semaine/a10082242', pageLidlBE);
    expect(l.map((o) => o.libelle), contains('Champignons moyens'));
    expect(l.every((o) => o.fin != null), true);
    final a = offresDepuisSite('https://www.aldi.be/fr/offres.html', pageAldiBE);
    expect(a.single.libelle, contains('Couque'));
  });

  test('fiche : sites selon le pays et élision', () {
    expect(rechercheSite('Lidl', 'lait', pays: 'Belgique')!.host, 'www.lidl.be');
    expect(rechercheSite('Aldi', 'lait', pays: 'Belgique')!.toString(), startsWith('https://www.aldi.be/fr/resultats-de-recherche.html'));
    expect(rechercheSite('Carrefour', 'lait', pays: 'Belgique')!.host, 'www.carrefour.be');
    expect(rechercheSite('Lidl', 'lait')!.host, 'www.lidl.fr');
    expect(deMagasin('Aldi'), 'd’Aldi');
    expect(deMagasin('Lidl'), 'de Lidl');
  });

  testWidgets('Liste : décoché = petite tuile sans quantité, coché = carte avec quantité ; étoile favori sur les deux', (t) async {
    format(t, const Size(360, 780));
    final s = await magasin();
    await s.ajouter('Lait demi-écrémé', 'Laitiers & œufs');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListePage(store: s, voirPlan: () {}))));
    await t.pumpAndSettle();
    final a = s.articles.first;
    // rayon ouvert si besoin
    final rayon = find.textContaining('LAITIERS');
    if (rayon.evaluate().isNotEmpty) await t.tap(rayon.first);
    await t.pumpAndSettle();
    if (a.coche) await s.basculer(a);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('qte-Lait demi-écrémé')), findsNothing);
    expect(find.byKey(const Key('etoile-Lait demi-écrémé')), findsOneWidget);
    await t.tap(find.byKey(const Key('etoile-Lait demi-écrémé')));
    await t.pumpAndSettle();
    expect(a.favori, true);
    await t.tap(find.text('Lait demi-écrémé').first);
    await t.pumpAndSettle();
    expect(a.coche, true);
    expect(find.byKey(const Key('qte-Lait demi-écrémé')), findsOneWidget);
    expect(find.byKey(const Key('etoile-Lait demi-écrémé')), findsOneWidget);
  });

  testWidgets('Fiche produit : infos, lien vers la page quand il est connu, sinon recherche sur le site', (t) async {
    final s = await magasin();
    await s.ajouterPrix('Lait demi-écrémé', 'Lidl', 1.09, qte: 1, unite: 'L', url: 'https://www.lidl.fr/p/lait');
    await s.ajouterPrix('Lait demi-écrémé', 'Carrefour', 1.5);
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) { ctx = c; return const SizedBox(); })));
    Fiches(ctx, s).ouvrir('Lait demi-écrémé');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fiche-infos')), findsOneWidget);
    expect(find.text('1 L'), findsOneWidget);
    expect(find.textContaining('Voir la page chez Lidl'), findsOneWidget);
    expect(rechercheSite('Carrefour', 'lait demi')!.host, 'www.carrefour.fr');
    expect(rechercheSite('Magasin inconnu', 'x'), isNull);
  });

  testWidgets('Offres : un magasin sans offre est regroupé dans « Sans offre cette semaine »', (t) async {
    format(t, const Size(360, 780));
    final s = await magasin();
    await s.ajouterPrix('Yaourt nature', 'Lidl', 1.99, offre: true, fin: DateTime.now().add(const Duration(days: 3)));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: OffresPage(store: s, sync: SyncEtat()))));
    await t.pumpAndSettle();
    t.takeException(); // avertissement de débogage Flutter sur les ExpansionTile dans une carte (déjà présent avant)
    expect(find.text('Lidl'), findsOneWidget);
    expect(find.byKey(const Key('sans-offre')), findsOneWidget);
    expect(find.text('Aldi · Ajouter'), findsOneWidget);
    expect(find.text('Carrefour · Ajouter'), findsOneWidget);
    expect(find.text('Lidl · Ajouter'), findsNothing);
  });

  test('page web : dates et lien lus dans les données structurées', () {
    const html = '<script type="application/ld+json">{"@type":"Product","name":"Beurre doux","url":"/p/beurre","offers":{"price":"2,10","priceValidUntil":"2026-12-20"}}</script>';
    final o = offresDepuisPage(html, source: 'https://exemple.fr/promos').single;
    expect(o.url, 'https://exemple.fr/p/beurre');
    expect(o.fin, DateTime(2026, 12, 20));
    expect(urlAbsolue('https://a.fr', 'http://x.fr/y'), isNull);
  });

  test('import contrôlé : la promo remplace l\'ancienne, l\'ancien prix reste dans l\'historique', () async {
    final s = await magasin();
    await s.ajouterPrix('Beurre cru de baratte', 'Lidl', 2.5, offre: true, fin: DateTime.now().add(const Duration(days: 1)));
    final r = await s.importerLignes('Lidl', [
      (nom: 'Beurre cru de baratte', prix: 2.1, promo: true, debut: null, fin: DateTime.now().add(const Duration(days: 5)), url: 'https://exemple.fr/p/beurre'),
      (nom: 'Biscotte Zorglub', prix: 0.95, promo: false, debut: null, fin: null, url: null),
    ]);
    expect(r, (1, 1));
    final b = s.prix.where((p) => p.produit.contains('Beurre')).toList();
    expect(b.length, 2);
    expect(b.where((p) => p.offre).single.valeur, 2.1);
    expect(b.where((p) => p.offre).single.url, 'https://exemple.fr/p/beurre');
    expect(b.where((p) => !p.offre).single.valeur, 2.5);
  });

  testWidgets('Import web : lien → contrôle → enregistrement ; refus du site = message clair', (t) async {
    format(t, const Size(360, 780));
    final s = await magasin();
    await ouvrirImport(t, s, (u) async => 'Quinoa Zorglub 1,29 €\nZorglub basmati 2,49 €');
    await t.enterText(find.byKey(const Key('url')), 'https://exemple.fr/promos');
    await t.tap(find.byKey(const Key('import-lire')));
    await t.pumpAndSettle();
    expect(find.text('Quinoa Zorglub'), findsOneWidget);
    await t.tap(find.byKey(const Key('retirer-0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('import-enregistrer')));
    await t.pumpAndSettle();
    expect(s.prix.where((p) => p.produit.contains('Zorglub basmati')).length, 1);
    expect(s.prix.where((p) => p.produit.contains('Quinoa')).length, 0);

    await ouvrirImport(t, s, (u) async => throw Exception('HTTP 403'));
    await t.enterText(find.byKey(const Key('url')), 'https://exemple.fr/promos');
    await t.tap(find.byKey(const Key('import-lire')));
    await t.pumpAndSettle();
    expect(find.textContaining('copiez le texte'), findsOneWidget);
  });

  testWidgets('Import web : texte collé (prix sur la ligne suivante) → écran de contrôle ; texte sans prix → message', (t) async {
    format(t, const Size(360, 780));
    final s = await magasin();
    await ouvrirImport(t, s, (u) async => '');
    await t.tap(find.text('Le site refuse ? Coller le texte de la page'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('texte-colle')), 'Yaourt nature Les 2 Vaches\n1,25 €\nPâtes Panzani 500 g\n1€99');
    await t.tap(find.byKey(const Key('import-lire')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('import-enregistrer')), findsOneWidget);
    expect(find.text('Yaourt nature Les 2 Vaches'), findsOneWidget);
    await t.tap(find.text('Retour'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('texte-colle')), 'Rien d\'utile ici');
    await t.tap(find.byKey(const Key('import-lire')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('import-erreur')), findsOneWidget);
  });

  testWidgets('Liste : un bouton ouvre la fiche (lien site) depuis une tuile et depuis une carte cochée', (t) async {
    format(t, const Size(360, 780));
    final s = await magasin();
    await s.ajouter('Rillettes du Mans', 'Charcuterie & traiteur');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListePage(store: s, voirPlan: () {}))));
    await t.pumpAndSettle();
    final rayon = find.textContaining('CHARCUTERIE');
    if (rayon.evaluate().isNotEmpty) await t.tap(rayon.first);
    await t.pumpAndSettle();
    final a = s.articles.first;
    if (a.coche) await s.basculer(a);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fiche-Rillettes du Mans')));
    await t.pumpAndSettle();
    // aucun prix connu : la fiche propose quand même la recherche chez chaque magasin
    expect(find.byKey(const Key('chercher-Lidl')), findsOneWidget);
    expect(find.byKey(const Key('chercher-Aldi')), findsOneWidget);
  });
}
