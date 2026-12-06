import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/plan.dart';
import 'package:panieco/store.dart';
import 'package:panieco/unites.dart';

void main() {
  test('pas adaptés : 0,1 kg, 50 g, 1 dL…', () {
    expect(pasUnite('kg'), 0.1);
    expect(pasUnite('g'), 50);
    expect(pasUnite('pièce'), 1);
    expect(changerQuantite(1, 'kg', 1), 1.1); // plus de 1,5 d'un coup
    expect(changerQuantite(0.3, 'kg', 1), 0.4); // pas d'artefact 0.30000000000000004
    expect(changerQuantite(0.1, 'kg', -1), 0.1); // jamais sous un pas
    expect(changerQuantite(250, 'g', 1), 300);
    expect(formaterQuantite(0.4), '0,4');
    expect(formaterQuantite(2), '2');
  });

  test('conversion vers kg / L pour comparer les prix', () {
    expect(enBase('g', 500), ('kg', 0.5));
    expect(enBase('cL', 50), ('L', 0.5));
    expect(enBase('mL', 250), ('L', 0.25));
    expect(enBase('dL', 5), ('L', 0.5));
    expect(enBase('kg', 2), ('kg', 2.0));
  });

  test('coût d’un article en grammes avec un prix au kg', () {
    final p = Prix('Farine', 'Lidl', 1.20, DateTime.now(), qte: 1, unite: 'kg'); // 1,20 €/kg
    expect(coutArticle(Article('Farine', 'Épicerie', quantite: 500, unite: 'g'), p), closeTo(0.60, 1e-9));
    expect(coutArticle(Article('Farine', 'Épicerie', quantite: 2, unite: 'kg'), p), closeTo(2.40, 1e-9));
    final lait = Prix('Lait', 'Lidl', 1.0, DateTime.now(), qte: 1, unite: 'L');
    expect(coutArticle(Article('Lait', 'Laitiers & œufs', quantite: 25, unite: 'cL'), lait), closeTo(0.25, 1e-9));
  });
}
