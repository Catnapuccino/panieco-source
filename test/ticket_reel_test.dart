import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/ticket.dart';

// Ticket inventé, avec des erreurs de lecture typiques d'une photo.
const _ocr = r'''
Ticket de vente  EUR
P.U.EUR Qtė
Article  Nectar frals abricot  2,35 1  2,35 A T
Sirop de menthe frais  1.65 1  1,65 A T
SOUPE frais Jardin  3,20  2  6,40 A T
Lessive liquide fam.  11,45  1  11,45 A T
1,75 1  1,75 A I
Cidre trais doux  9,21 A
Dinde PAC standard
1,236 kg x 7,45  EUR/Kg
125 6  6,90 A T
Crème légère  2,25 A T
Madeleine  0.55 3
Caroites râpées  1,12 2  2,24 A T
1,45 2  2  2,90 A I  T
Biscottes complètes  -0,30
Prix en baisse  3,80 A I  T
Moutarde à l'ancienne  99 1  T.35 1  1,35 A T
Sablés citron
Mix Soleil  2.40 1  2, 40 A T
Tomme Fermlere 6 mols  3,85 1  3,85 A T
Pâté extra  2,451  2,45 A T
Bretzels Original  1,32 1  1,32 A I
Miel de montagne  5,20 1  5,20 A T
Mélange de fruits  3,15 1  3.15 A I
Mix Soleil  2, 40  1  2,40 A
Galettes de riz  1,62 1  1,62 A T
Barres Cacaofresh (5  2,28 1  2,28 B T
Escalope fermière  8,65  2.  17,30 A T
Tofu nature  1,15 2  2,30 AT
Poire vrac  2,92 A TI
1,174 kg x 2,49  EUR/Kg
Oeufs plein air  2,05 1  2,05 A T
Pain de mie moulé  1,95 1  1,95 A T
Oignons filet 2.5kg  3.10  1  3,10 A T
Nombre de lignes: 27
A payer  Öo,40
Total él1gible TR (T)  96,18 HT
102,40
''';

void main() {
  final t = analyserTicket(_ocr);
  LigneTicket l(String debut) => t.lignes.firstWhere((x) => x.libelle.startsWith(debut), orElse: () => throw 'ligne absente : $debut');

  test('ticket type : la grande majorité des lignes est retenue', () {
    expect(t.lignes.length, greaterThanOrEqualTo(26));
  });
  test('quantités et prix unitaires', () {
    expect(l('SOUPE frais Jardin').quantite, 2);
    expect(l('SOUPE frais Jardin').prix, 3.20);
    expect(l('Escalope').quantite, 2);
    expect(l('Escalope').prix, 8.65);
    expect(l('Pâté').prix, 2.45);
    expect(l('Pâté').libelle, 'Pâté extra');
    expect(l('Madeleine').quantite, 3);
    expect(l('Moutarde à l\'ancienne').prix, 1.35);
    expect(l('Moutarde à l\'ancienne').libelle, 'Moutarde à l\'ancienne');
  });
  test('produits au poids', () {
    expect(l('Dinde').unite, 'kg');
    expect(l('Dinde').prix, 7.45);
    expect(l('Poire').unite, 'kg');
    expect(l('Poire').prix, 2.49);
  });
  test('remise appliquée à son propre article', () {
    expect(l('Biscottes').prix, closeTo(3.50, 0.001));
    expect(l('Tofu').prix, 1.15); // la remise n'a pas touché la ligne précédente
    expect(t.lignes.where((x) => x.libelle == 'Article sans nom').every((x) => !x.coche), true);
  });
  test('lignes sans nom : proposées mais décochées', () {
    final sans = t.lignes.where((x) => x.libelle == 'Article sans nom').toList();
    expect(sans.length, 2);
    expect(sans.map((x) => x.quantite).toList(), [1, 2]);
  });
  test('les totaux et le bruit ne deviennent pas des articles', () {
    expect(t.lignes.any((x) => x.libelle.toLowerCase().contains('total') || x.libelle.toLowerCase().contains('payer')), false);
  });
}
