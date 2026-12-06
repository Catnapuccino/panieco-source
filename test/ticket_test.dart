import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/ticket.dart';

// Tickets d'exemple inventés (aucune donnée réelle).
const lidl = '''
LIDL
12 AVENUE DES EXEMPLES
Tel 01 23 45 67 89
03/12/2026 17:42
Lait demi-écrémé UHT 1L    1,05 B
Spaghetti 500g   0,89 B
Remise fidélité -0,50
Faux-filet de bœuf   9,90 A
Yaourt nature x4
2 x 1,29
Pommes Golden
0,532 kg x 2,49 €/kg  1,32
SOUS-TOTAL 14,66
TOTAL A PAYER 14,66 EUR
CB VISA 14,66
TVA 5,5% 0,70
Merci de votre visite
''';

void main() {
  final cat = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
  final t = analyserTicket(lidl, catalogue: cat);

  test('magasin et date', () {
    expect(t.magasin, 'Lidl');
    expect(t.date, DateTime(2026, 12, 3));
  });

  test('lignes d\'articles, sans total ni TVA ni carte', () {
    final noms = t.lignes.map((l) => l.libelle).toList();
    expect(noms.any((n) => n.toLowerCase().contains('total')), false);
    expect(noms.any((n) => n.toLowerCase().contains('tva')), false);
    expect(noms.any((n) => n.toLowerCase().contains('visa')), false);
    expect(t.lignes.length, 5);
  });

  test('prix et rapprochement avec la base', () {
    LigneTicket l(String s) => t.lignes.firstWhere((x) => x.libelle.toLowerCase().contains(s));
    expect(l('lait').prix, 1.05);
    expect(l('spaghetti').prix, closeTo(0.39, 0.001)); // remise déduite
    expect(l('lait').produit, 'Lait demi-écrémé');
    expect(l('spaghetti').produit, 'Pâtes');
    expect(l('faux-filet').produit, 'Faux-filet');
  });

  test('quantité sur la ligne suivante : 2 x 1,29', () {
    final y = t.lignes.firstWhere((x) => x.libelle.toLowerCase().contains('yaourt'));
    expect(y.quantite, 2);
    expect(y.prix, 1.29);
  });

  test('article au poids', () {
    final p = t.lignes.firstWhere((x) => x.libelle.toLowerCase().contains('pommes'));
    expect(p.unite, 'kg');
    expect(p.prix, 2.49);
  });

  test('ticket vide ou illisible : aucune ligne', () {
    expect(analyserTicket('###\n---\n').lignes, isEmpty);
  });

  test('erreurs d\'OCR courantes sur les prix', () {
    expect(corrigerOcr('Lait 1L   1 ,05 B'), 'Lait 1L   1,05 B');
    expect(corrigerOcr('Pâtes 0.S9'), 'Pâtes 0.59');
    expect(corrigerOcr('Riz 2,4O'), 'Riz 2,40');
    final t = analyserTicket('LIDL\nLait UHT 1L   1 ,05 B\nPâtes 500g  0,S9 B\nTOTAL 1,64', catalogue: cat);
    expect(t.lignes.map((l) => l.prix), [1.05, 0.59]);
  });
}
