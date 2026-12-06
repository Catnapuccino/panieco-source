import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/geo.dart';

void main() {
  test('Overpass : erreur XML en 200 puis serveur valide', () async {
    var n = 0;
    final m = await magasinsAutour(const Point(50.85, 4.35), dl: (u) async {
      n++;
      return n < 3 ? '<?xml version="1.0"?><remark>runtime error: open64</remark>' : '{"elements":[]}';
    });
    expect(m, isEmpty);
    expect(n, greaterThanOrEqualTo(3));
  });
  test('Overpass : tous en échec = message lisible', () async {
    await expectLater(magasinsAutour(const Point(50.85, 4.35), dl: (u) async => 'pas du json'),
        throwsA(predicate((e) => e.toString().contains('surchargés') && !e.toString().contains('FormatException'))));
  });
}
