import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/modeles_page.dart';
import 'package:panieco/store.dart';

Future<Store> neuf() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

void main() {
  test('modèles : créer, renommer, ajouter, retirer, appliquer à la Liste, supprimer', () async {
    final s = await neuf();
    final id = await s.creerModele('Semaine type');
    await s.ajouterAuModele(id, 'Lait', rayon: 'Laitiers & œufs');
    await s.ajouterAuModele(id, 'Pâtes', rayon: 'Épicerie');
    await s.ajouterAuModele(id, 'lait'); // doublon ignoré
    await s.ajouterAuModele(id, 'Œufs', rayon: 'Laitiers & œufs');
    expect((s.modele(id)!['articles'] as List).length, 3);
    await s.retirerDuModele(id, 'Œufs');
    await s.renommerModele(id, 'Ma semaine');
    expect(s.modele(id)!['nom'], 'Ma semaine');
    await s.ajouter('Pâtes', 'Épicerie');
    s.articles.firstWhere((a) => a.nom == 'Pâtes').coche = false; // déjà là mais pas à acheter
    expect(await s.appliquerModele(id), 2); // Lait ajouté + Pâtes remis à acheter
    expect(s.articles.where((a) => a.coche).map((a) => a.nom).toSet(), {'Lait', 'Pâtes'});
    expect(await s.appliquerModele(id), 0); // rien de nouveau
    await s.supprimerModele(id);
    expect(s.modeles, isEmpty);
  });

  test('modèle depuis la Liste en cours', () async {
    final s = await neuf();
    await s.ajouter('Pain', 'Boulangerie');
    await s.ajouter('Riz', 'Épicerie');
    final id = await s.creerModele('Courses', depuis: s.articles);
    expect((s.modele(id)!['articles'] as List).map((a) => a['nom']), ['Pain', 'Riz']);
  });

  testWidgets('page des modèles : nouveau modèle, ajout de produit, ajout à la Liste (téléphone)', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await neuf();
    await t.pumpWidget(MaterialApp(home: ModelesPage(store: s)));
    await t.tap(find.byKey(const Key('modele-nouveau')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('modele-nom')), 'Semaine type');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('modele-ajout')), 'Lait demi-écrémé');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('Lait demi-écrémé'), findsOneWidget);
    await t.tap(find.byKey(const Key('modele-appliquer')));
    await t.pumpAndSettle();
    expect(s.contient('Lait demi-écrémé'), true);
  });
}
