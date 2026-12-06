import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/sources/page_web.dart';

void main() {
  testsTexteColle();
  test('page web : données structurées', () {
    const html = '<script type="application/ld+json">{"@type":"Product","name":"Lait 1 L","offers":{"price":"0.99"}}</script>';
    final o = offresDepuisPage(html);
    expect(o.single.libelle, 'Lait 1 L');
    expect(o.single.prix, 0.99);
  });
  test('page web : texte visible', () {
    final o = offresDepuisPage('<div>Beurre doux 250 g 2,15 €</div><div>Mentions légales</div><li>Pâtes 500 g 0,89 €</li>');
    expect(o.map((e) => e.libelle), ['Beurre doux 250 g', 'Pâtes 500 g']);
  });
}

void testsTexteColle() {
  test('texte collé (ex. Leclerc Drive) : prix sur la ligne suivante, formats 1€99, prix au kg ignoré', () {
    const t = 'Yaourt nature Les 2 Vaches\n1,25 €\n5,00 € / kg\n\nPâtes Panzani spaghetti 500 g\n1€99\n\nLait demi-écrémé 1 L 0,95 €\nFromage râpé\n2.49€\n3,98 € le kg\nAjouter au panier';
    final o = offresDepuisPage(t);
    expect(o.map((e) => '${e.libelle}|${e.prix}'), ['Yaourt nature Les 2 Vaches|1.25', 'Pâtes Panzani spaghetti 500 g|1.99', 'Lait demi-écrémé 1 L|0.95', 'Fromage râpé|2.49']);
  });
}
