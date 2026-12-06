import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';

void main() {
  test('les prix français et belges ne se mélangent pas', () async {
    SharedPreferences.setMockInitialValues({'pays': 'France', 'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    await s.ajouterPrix('Lait', 'Lidl', 0.99, offre: true);
    await s.regler(pays: 'Belgique');
    expect(s.prix, isEmpty);
    await s.ajouterPrix('Beurre', 'Lidl', 2.49);
    await s.regler(pays: 'France');
    expect(s.prix.map((p) => p.produit), ['Lait']);
    expect(s.prix.single.offre, isTrue);
    await s.regler(pays: 'Belgique');
    expect(s.prix.map((p) => p.produit), ['Beurre']);
  });
  test('changer de domicile change aussi de carnet de prix', () async {
    SharedPreferences.setMockInitialValues({'pays': 'France', 'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    await s.ajouterPrix('Lait', 'Lidl', 0.99);
    await s.ajouterDomicile('Vacances');
    await s.regler(pays: 'Belgique');
    expect(s.prix, isEmpty);
    await s.changerDomicile('Principal');
    expect(s.prix.map((p) => p.produit), ['Lait']);
  });
}
