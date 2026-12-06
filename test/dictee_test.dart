import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/dictee.dart';

void main() {
  test('dictée : coupe « lait, pain et œufs » en produits propres', () {
    expect(decouperDictee('lait, pain et œufs'), ['Lait', 'Pain', 'Œufs']);
    expect(decouperDictee('du lait puis des pâtes ; le beurre'), ['Lait', 'Pâtes', 'Beurre']);
    expect(decouperDictee('lait, Lait'), ['Lait']);
    expect(decouperDictee('  '), isEmpty);
  });

  test('dictée : produits ajoutés à la Liste, dans leur rayon', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    await ajouterDictee(s, ['Lait', 'Pâtes']);
    expect(s.articles.map((a) => a.nom).toSet(), {'Lait', 'Pâtes'});
    expect(s.articles.every((a) => s.rayons.contains(a.rayon)), true);
    expect(s.articles.every((a) => a.coche), true);
  });
}
