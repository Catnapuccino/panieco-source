import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/non_alimentaire.dart';
import 'package:panieco/store.dart';

void main() {
  test('non alimentaire reconnu, alimentaire jamais écarté', () {
    for (final n in ['Console de jeu Toilino', 'Pantalon homme', 'Puzzle 1000 pièces', 'Canapé 3 places', 'Perceuse visseuse', 'Mini-poinsettia']) {
      expect(estNonAlimentaire(n), true, reason: n);
    }
    for (final n in ['Moules de bouchot', 'Botte de radis', 'Fleur de sel', 'Saumon four', 'Jean Hervé beurre', 'Lait demi-écrémé', 'Pâtes', 'Papier toilette', 'Lessive liquide', 'Pain cocotte', 'Miel de sapin']) {
      expect(estNonAlimentaire(n), false, reason: n);
    }
  });
  test('les offres non alimentaires ne sont pas importées', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(memoire: true);
    await s.remplacerOffres('Lidl', [Prix('Console de jeu', 'Lidl', 99, DateTime.now(), offre: true), Prix('Lait', 'Lidl', 1, DateTime.now(), offre: true)]);
    expect(s.prix.map((p) => p.produit), ['Lait']);
  });
  test('un produit supprimé ne revient pas avec la mise à jour', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(memoire: true);
    await s.remplacerOffres('Lidl', [Prix('Chocolat noir', 'Lidl', 2, DateTime.now(), offre: true)]);
    expect(await s.supprimerProduit('Chocolat noir'), 1);
    expect(s.prix, isEmpty);
    await s.remplacerOffres('Lidl', [Prix('Chocolat noir', 'Lidl', 1.5, DateTime.now(), offre: true)]);
    expect(s.prix, isEmpty);
    expect(await s.ajouterPrixExternes([Prix('Chocolat noir', 'Aldi', 1.9, DateTime.now())]), 0);
  });
}
