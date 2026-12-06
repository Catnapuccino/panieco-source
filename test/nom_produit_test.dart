import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/nom_produit.dart';

void main() {
  test('marque répétée en tête et en fin', () {
    expect(nettoyerNom('Deluxe velouté de potiron saveur épices de Noël Deluxe'), 'Velouté de potiron saveur épices de Noël');
  });
  test('marque en tête et marque voisine en fin', () {
    expect(nettoyerNom('Gelatelli bûche, vanille, fraise, Gelatini'), 'Bûche, vanille, fraise');
    expect(nettoyerNom('Gelatelli bûche vanille fraise Gelatini'), 'Bûche vanille fraise');
  });
  test('majuscules → casse normale', () {
    expect(nettoyerNom('RÖSTI DE PÂTE DOUCE'), 'Rösti de pâte douce');
    expect(nettoyerNom('Soda à l\'orange river'), 'Soda à l\'orange');
    expect(nettoyerNom('SODA À L\'ORANGE, RIVER'), 'Soda à l\'orange');
  });
  test('marque inconnue répétée aux deux bouts', () {
    expect(nettoyerNom('Dolcezza pâtes fraîches aux œufs Dolcezza'), 'Pâtes fraîches aux œufs');
  });
  test('rien de superflu : inchangé', () {
    expect(nettoyerNom('Lait demi-écrémé 1 L'), 'Lait demi-écrémé 1 L');
    expect(nettoyerNom('Pommes'), 'Pommes');
  });
  test('un nom réduit à la marque reste intact', () {
    expect(nettoyerNom('Deluxe'), 'Deluxe');
  });
}
