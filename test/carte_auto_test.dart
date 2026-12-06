import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/geo.dart';
import 'package:panieco/plan_page.dart';
import 'package:panieco/store.dart';

void main() {
  testWidgets('le parcours s\'affiche en étapes (plus de carte), sans bouton Itinéraire', (t) async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl'], 'adresse': '1 rue Exemple, 99000 Villeneuve'});
    final s = Store();
    await s.init(memoire: true);
    await s.reglerDepart(Point(45.19, 1.72));
    await s.enregistrerMagasins([MagasinOsm('Lidl', '2 rue Test, 99000 Villeneuve', 45.2, 1.73)]);
    await s.ajouter('Pommes', 'Fruits & légumes');
    await s.ajouterPrix('Pommes', 'Lidl', 1.89);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PlanPage(store: s))));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(find.text('🗺 Itinéraire'), findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('etapes')), 300);
    expect(find.textContaining('Étape 1 : Lidl'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
    expect(find.text('Retour à la maison'), findsOneWidget);
    expect(find.text('Carte du trajet'), findsNothing);
    while (t.takeException() != null) {} // tuiles : pas de réseau dans les tests
  });

  for (final pays in ['France', 'Belgique']) testWidgets('parcours ($pays) : un magasin sans adresse précise (« Près de… ») n\'affiche jamais « null »', (t) async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Aldi', 'Carrefour'], 'adresse': '1 rue Exemple, 99000 Villeneuve', 'pays': pays});
    final s = Store();
    await s.init(memoire: true);
    await s.reglerDepart(Point(45.19, 1.72));
    await s.enregistrerMagasins([MagasinOsm('Aldi', 'Près de Villeneuve', 45.2, 1.73), MagasinOsm('Carrefour', '', 45.21, 1.74)]);
    await s.ajouter('Pommes', 'Fruits & légumes');
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouterPrix('Pommes', 'Aldi', 1.5);
    await s.ajouterPrix('Lait', 'Carrefour', 0.9);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PlanPage(store: s))));
    await t.pump(const Duration(milliseconds: 600));
    while (t.takeException() != null) {}
    await t.scrollUntilVisible(find.byKey(const Key('etapes')), 300);
    expect(find.textContaining('null'), findsNothing);
    expect(find.textContaining('Étape 1 : '), findsOneWidget);
    expect(find.textContaining('Étape 2 : '), findsOneWidget);
    await t.pump(const Duration(seconds: 40)); // laisse finir la minuterie du réseau (aucun accès réel dans les tests)
    while (t.takeException() != null) {}
  });
}
