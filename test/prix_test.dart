import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/plan.dart';
import 'package:panieco/texte.dart';

Future<Store> neuf() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

void main() {
  test('prix au kg : 500 g à 1,50 € vaut 3 €/kg', () {
    final p = Prix('Pâtes', 'Lidl', 1.5, DateTime.now(), qte: 0.5, unite: 'kg');
    expect(p.pu, 3.0);
  });

  test('contenu lu dans un libellé', () {
    expect(contenuDe('Spaghetti 500g')!.qte, 0.5);
    expect(contenuDe('Lait 6 x 1L')!.qte, 6);
    expect(contenuDe('Jus 1,5 L')!.unite, 'L');
    expect(contenuDe('Oeufs x12')!.unite, 'pièce');
  });

  test('le plan compare au kg quand les paquets diffèrent', () async {
    final s = await neuf();
    await s.ajouter('Pâtes', 'Épicerie');
    await s.reglerArticle(s.articles.first, quantite: 1, unite: 'kg');
    await s.ajouterPrix('Pâtes', 'Lidl', 1.50, qte: 0.5, unite: 'kg'); // 3 €/kg
    await s.ajouterPrix('Pâtes', 'Aldi', 2.40, qte: 1, unite: 'kg'); // 2,4 €/kg : moins cher malgré le prix plus haut
    final r = calculerPlan(s);
    expect(r.parMagasin.keys, ['Aldi']);
  });

  test('historique, baisse et « toujours bon »', () async {
    final s = await neuf();
    await s.ajouterPrix('Lait', 'Lidl', 1.00, date: DateTime.now().subtract(const Duration(days: 20)));
    await s.ajouterPrix('Lait', 'Lidl', 0.90, date: DateTime.now().subtract(const Duration(days: 2)));
    expect(s.historique('Lait', 'Lidl').length, 2);
    expect(s.variation('Lait', 'Lidl'), closeTo(-10, 0.01));
    expect(s.baisses().length, 1);
    await s.confirmerPrix(s.prix.last);
    expect(s.historique('Lait', 'Lidl').length, 3);
    expect(s.dernierPrix('Lait', 'Lidl')!.valeur, 0.90);
  });

  test('faux doublons : mots courts, accents et nombres distincts ne fusionnent pas', () async {
    final s = await neuf();
    for (final n in ['Pâtes', 'Pâté', 'Puzzle 1000 pièces', 'Puzzle 6000 pièces', 'Yaourt 4 x 125 g', 'Yaourt 8 x 125 g']) {
      await s.ajouterPrix(n, 'Lidl', 1);
    }
    expect(s.doublons(), isEmpty);
  });

  test('doublons et fusion', () async {
    final s = await neuf();
    await s.ajouterPrix('Spaghetti', 'Lidl', 1);
    await s.ajouterPrix('Spaghettis', 'Aldi', 1.1);
    await s.ajouterPrix('Lait', 'Lidl', 1);
    expect(s.doublons().length, 1);
    await s.ignorerDoublon('Spaghetti', 'Spaghettis');
    expect(s.doublons(), isEmpty);
    await s.fusionner('Spaghetti', 'Spaghettis');
    expect({for (final p in s.prix) p.produit}, {'Spaghetti', 'Lait'});
  });

  test('orthographe', () {
    expect(corriger('Sapghetti', ['Spaghetti', 'Lait']), 'Spaghetti');
    expect(corriger('Lait', ['Lait']), isNull);
    expect(corriger('Xyzxyz', ['Lait']), isNull);
  });

  test('annuler un import', () async {
    final s = await neuf();
    final lot = await s.nouveauLot();
    await s.ajouterPrix('A', 'Lidl', 1, lot: lot);
    await s.ajouterPrix('B', 'Lidl', 2, lot: lot);
    await s.ajouterPrix('C', 'Lidl', 3);
    expect(await s.annulerImport(lot), 2);
    expect(s.prix.length, 1);
  });

  test('courses terminées, dernière liste, favoris et panier habituel', () async {
    final s = await neuf();
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouter('Pâtes', 'Épicerie');
    await s.basculerFavori(s.articles.first); // Lait favori
    await s.terminerCourses();
    expect(s.articles.map((a) => a.nom), ['Lait']); // favori gardé, décoché
    expect(s.articles.first.coche, false);
    expect(s.aUneDerniereListe, true);
    final n = await s.retrouverDerniereListe();
    expect(n, 1); // Pâtes revient
    // un 2e achat pour le panier habituel
    await s.terminerCourses(); // 2e achat de Pâtes
    expect(s.panierHabituel().any((e) => e.$1 == 'Pâtes'), true);
  });
}
