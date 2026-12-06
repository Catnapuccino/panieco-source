import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/demarrage.dart';
import 'package:panieco/plan.dart';
import 'package:panieco/offres_page.dart';

void main() {
  late Store s;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    s = Store();
    await s.init(memoire: true);
  });

  test('chaque modification crée une sauvegarde, 5 conservées', () async {
    for (var i = 0; i < 8; i++) {
      await s.ajouter('Produit $i', 'Épicerie');
    }
    expect(s.sauvegardes.length, 5);
    expect(s.sauvegardes.first.articles.length, 8);
  });

  test('restauration rend la liste d\'une sauvegarde', () async {
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouter('Pâtes', 'Épicerie');
    final ancienne = s.sauvegardes.last; // 1 article
    await s.restaurer(ancienne);
    expect(s.articles.map((a) => a.nom), ['Lait']);
  });

  test('pas de doublon', () async {
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouter('lait', 'Laitiers & œufs');
    expect(s.articles.length, 1);
  });

  test('hors ligne détecté', () async {
    final r = await Demarrage.lancer([], testLigne: () async => false);
    expect(r.etat, EtatMaj.horsLigne);
  });

  test('source lente nommée, app ouverte quand même', () async {
    final r = await Demarrage.lancer([Source('Lidl', () => Future.delayed(const Duration(seconds: 5)))], limite: const Duration(milliseconds: 200), testLigne: () async => true);
    expect(r.etat, EtatMaj.partielle);
    expect(r.message, contains('Lidl'));
  });

  test('mise à jour terminée', () async {
    final r = await Demarrage.lancer([Source('Aldi', () async {})], testLigne: () async => true);
    expect(r.etat, EtatMaj.terminee);
  });

  test('plan : moins cher par produit, limite de magasins, à compléter', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi', 'Leclerc'], 'maxMagasins': 2, 'gainMin': 0.0});
    s = Store();
    await s.init(memoire: true);
    for (final n in ['Lait', 'Pâtes', 'Riz', 'Sel']) {
      await s.ajouter(n, 'Épicerie');
    }
    await s.ajouterPrix('Lait', 'Lidl', 1.0);
    await s.ajouterPrix('Lait', 'Aldi', 1.2);
    await s.ajouterPrix('Pâtes', 'Aldi', 0.8);
    await s.ajouterPrix('Pâtes', 'Leclerc', 0.9);
    await s.ajouterPrix('Riz', 'Leclerc', 1.5);
    await s.ajouterPrix('Riz', 'Aldi', 1.6);
    final r = calculerPlan(s);
    expect(r.aCompleter, ['Sel']);
    expect(r.parMagasin.length <= 2, true);
    expect(r.total, closeTo(1.0 + 0.8 + 1.6, 0.01)); // Lidl + Aldi
  });

  test('import copier-coller des offres', () async {
    final n = importerTexte(s, 'Lidl', 'Lait 1 L ; 0,99\nPain\tTexte\nBeurre ; 2,49 €');
    expect(n, 2);
    expect(s.dernierPrix('Beurre', 'Lidl')!.valeur, 2.49);
  });
  test('mise à jour automatique : activée par défaut, désactivable', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(memoire: true);
    expect(s.majAuto, true);
    await s.reglerMajAuto(false);
    expect(s.majAuto, false);
  });

  test('trajet actif par défaut dès qu\'une adresse est saisie, sauf choix contraire', () async {
    expect(s.trajetActif, isFalse);
    await s.terminerOnboarding(pays: 'France', adresse: '1 rue Test, 75001 Paris', enseignes: ['Lidl']);
    expect(s.trajetActif, isTrue);
    await s.reglerTrajet(actif: false);
    expect(s.trajetActif, isFalse);
  });
}
