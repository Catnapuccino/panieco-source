import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/geo.dart';
import 'package:panieco/store.dart';

Map<String, dynamic> _e(Map<String, String> tags, double lat, double lon) => {'type': 'node', 'lat': lat, 'lon': lon, 'tags': {'shop': 'supermarket', ...tags}};

void main() {
  final c = Point(45.19, 1.72);
  test('un magasin repris par Super U (brand=Lidl oublié, name=Super U) n\'est pas un Lidl', () {
    final m = magasinsDe([
      _e({'brand': 'Lidl', 'name': 'Super U Exemple'}, 45.19, 1.73),
      _e({'brand': 'Lidl', 'name': 'U Express'}, 45.20, 1.73),
      _e({'brand': 'Lidl', 'name': 'Lidl'}, 45.21, 1.74),
      _e({'name': 'Lidl'}, 45.22, 1.75),
    ], c, 20);
    final lidl = m.where((x) => enseigneDe(x.nom, ['Lidl']) != null).toList();
    expect(lidl.length, 2);
    expect(m.where((x) => enseigneDe(x.nom, ['Super U']) != null).length, 2);
  });
  test('brand seul ou name seul : comportement inchangé', () {
    final m = magasinsDe([_e({'brand': 'Aldi'}, 45.19, 1.73), _e({'name': 'Carrefour Market'}, 45.2, 1.73)], c, 20);
    expect(m.map((x) => x.nom).toSet(), {'Aldi', 'Carrefour Market'});
  });
  test('brand=Lidl mais operator d\'une autre enseigne et pas de name : on suit l\'operator', () {
    final m = magasinsDe([_e({'brand': 'Lidl', 'operator': 'Système U'}, 45.19, 1.73)], c, 20);
    expect(enseigneDe(m.first.nom, ['Lidl']), isNull);
  });

  test('le Lidl du plan n\'est jamais un Super U ou un U Express, même plus proche', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Super U']});
    final s = Store();
    await s.init(memoire: true);
    await s.reglerDepart(c);
    await s.enregistrerMagasins([
      MagasinOsm('U Express', 'a', 45.190, 1.721),
      MagasinOsm('Super U Exemple', 'b', 45.191, 1.722),
      MagasinOsm('Lidl', 'c', 45.25, 5.80),
    ]);
    expect(s.magasinOsmDe('Lidl')!.adresse, 'c');
    expect(s.magasinOsmDe('Super U')!.adresse, 'a');
  });
}
