import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/reglages.dart' show changerPays;
import 'package:panieco/store.dart';

void main() {
  test('changer de pays ne vide pas les enseignes', () async {
    SharedPreferences.setMockInitialValues({'pays': 'France', 'enseignes': ['Lidl', 'Leclerc']});
    final s = Store();
    await s.init(memoire: true);
    await changerPays(s, 'France'); // même pays : rien ne change
    expect(s.enseignes, ['Lidl', 'Leclerc']);
    await changerPays(s, 'Belgique');
    expect(s.enseignes, ['Lidl']);
    await changerPays(s, 'France');
    expect(s.enseignes, ['Lidl']);
  });
  test('sans enseigne commune, toutes celles du nouveau pays', () async {
    SharedPreferences.setMockInitialValues({'pays': 'France', 'enseignes': ['Leclerc']});
    final s = Store();
    await s.init(memoire: true);
    await changerPays(s, 'Belgique');
    expect(s.enseignes, containsAll(['Lidl', 'Aldi', 'Delhaize']));
  });
}
