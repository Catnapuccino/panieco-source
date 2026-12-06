import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/plan.dart';
import 'package:panieco/store.dart';

Future<Store> magasin(Map<String, Object> p) async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi', 'Leclerc'], ...p});
  final s = Store();
  await s.init(memoire: true);
  for (final n in ['Lait', 'Pâtes', 'Riz']) {
    await s.ajouter(n, 'Épicerie');
  }
  return s;
}

void main() {
  test('chaque produit n’existe que dans un magasin : le maximum est tout de même respecté', () async {
    final s = await magasin({'maxMagasins': 2, 'gainMin': 0.0});
    await s.ajouterPrix('Lait', 'Lidl', 1.0);
    await s.ajouterPrix('Pâtes', 'Aldi', 0.8);
    await s.ajouterPrix('Riz', 'Leclerc', 1.5);
    final r = calculerPlan(s);
    expect(r.parMagasin.length, 2);
    expect(r.aCompleter.length, 1); // le produit du magasin écarté passe dans « à compléter »
  });
  test('modifier le maximum recalcule le plan', () async {
    final s = await magasin({'maxMagasins': 1, 'gainMin': 0.0});
    await s.ajouterPrix('Lait', 'Lidl', 1.0);
    await s.ajouterPrix('Lait', 'Aldi', 3.0);
    await s.ajouterPrix('Pâtes', 'Aldi', 0.8);
    await s.ajouterPrix('Pâtes', 'Lidl', 4.0);
    await s.ajouterPrix('Riz', 'Leclerc', 1.5);
    await s.ajouterPrix('Riz', 'Aldi', 5.0);
    expect(calculerPlan(s).parMagasin.length, 1);
    await s.reglerPlan(maxMagasins: 3);
    expect(calculerPlan(s).parMagasin.length, 3);
  });
  test('le gain minimum écarte un magasin même si le maximum le permet, et le plan le dit', () async {
    final s = await magasin({'maxMagasins': 3, 'gainMin': 2.0});
    await s.ajouterPrix('Lait', 'Lidl', 1.0);
    await s.ajouterPrix('Lait', 'Aldi', 1.2);
    await s.ajouterPrix('Pâtes', 'Aldi', 0.8);
    await s.ajouterPrix('Pâtes', 'Lidl', 0.9);
    await s.ajouterPrix('Riz', 'Aldi', 1.6);
    await s.ajouterPrix('Riz', 'Lidl', 1.7);
    final r = calculerPlan(s);
    expect(r.parMagasin.length, 1);
    expect(r.retiresParGain, greaterThan(0));
  });
}
