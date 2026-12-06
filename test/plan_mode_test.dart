import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/plan.dart';
import 'package:panieco/store.dart';

// Lidl à ~1,6 km à vol d'oiseau du départ (≈ 2 km par la route, donc au-dessus d'un seuil de 1 km)
Future<Store> avecTrajet(String mode, {double seuil = 1.0}) async {
  SharedPreferences.setMockInitialValues({
    'enseignes': ['Lidl'],
    'depart_lat': 50.85,
    'depart_lon': 4.35,
    'trajet_actif': true,
    'modeTrajet': mode,
    'seuil_marche': seuil,
    'magasins_osm': jsonEncode([{'n': 'Lidl', 'a': '', 'la': 50.864, 'lo': 4.35}]),
  });
  final s = Store();
  await s.init(memoire: true);
  await s.ajouter('Lait', 'Épicerie');
  await s.ajouterPrix('Lait', 'Lidl', 1.0);
  return s;
}

void main() {
  test('Voiture : le carburant compte', () async {
    final r = calculerPlan(await avecTrajet('Voiture'));
    expect(r.carburant, greaterThan(0));
  });
  test('À pied : aucun carburant', () async {
    final r = calculerPlan(await avecTrajet('À pied'));
    expect(r.carburant, 0);
    expect(r.km, greaterThan(0)); // la distance reste affichée
  });
  test('Mixte : à pied si chaque étape tient dans « Marcher jusqu’à », sinon voiture', () async {
    expect(calculerPlan(await avecTrajet('Mixte', seuil: 5)).carburant, 0);
    expect(calculerPlan(await avecTrajet('Mixte', seuil: 0.5)).carburant, greaterThan(0));
  });
  test('changer le mode, le seuil, le prix du litre ou la consommation recalcule le plan', () async {
    final s = await avecTrajet('Voiture');
    final c1 = calculerPlan(s).carburant;
    await s.reglerTrajet(prixLitre: 3.5);
    expect(calculerPlan(s).carburant, greaterThan(c1));
    await s.reglerTrajet(conso: 12.0);
    final c3 = calculerPlan(s).carburant;
    expect(c3, greaterThan(c1 * 2));
    await s.reglerPlan(mode: 'À pied');
    expect(calculerPlan(s).carburant, 0);
    await s.reglerPlan(mode: 'Mixte');
    await s.reglerSeuilMarche(0.5);
    expect(calculerPlan(s).carburant, greaterThan(0));
    await s.reglerSeuilMarche(5);
    expect(calculerPlan(s).carburant, 0);
  });
}
