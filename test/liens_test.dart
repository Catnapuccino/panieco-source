import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/geo.dart';

void main() {
  test('liens Maps (étapes) et Waze', () {
    final d = Point(45.19, 1.72);
    final u = lienItineraire(d, [Point(45.2, 1.73), Point(45.21, 1.74)]);
    expect(u, contains('api=1'));
    expect(u, contains('origin=45.190000,1.720000'));
    expect(u, contains('destination=45.210000,1.740000'));
    expect(u, contains('waypoints=45.200000,1.730000'));
    expect(u, contains('travelmode=driving'));
    expect(modeMaps('Mixte', 1.0, d, [Point(45.1905, 1.7205)]), 'walking');
    expect(modeMaps('Mixte', 1.0, d, [Point(45.3, 5.9)]), 'driving');
    expect(lienItineraire(null, [Point(45.2, 1.73)]), isNot(contains('origin')));
    expect(lienWaze(Point(45.2, 1.73)), 'https://waze.com/ul?ll=45.2,1.73&navigate=yes');
  });

  test('Maps/Waze : l\'adresse du magasin (texte) remplace les coordonnées OSM quand elle existe', () {
    final u = lienItineraire(Point(45.19, 1.72), [Point(45.2, 1.73)], libelles: ['Lidl, 12 rue X, 99000 Villeneuve']);
    expect(u, contains('destination=Lidl%2C+12+rue+X%2C+99000+Villeneuve'));
    expect(lienWaze(Point(45.2, 1.73), libelle: 'Lidl, 12 rue X, 99000 Villeneuve'), contains('waze.com/ul?q=Lidl'));
    expect(lienItineraire(Point(45.19, 1.72), [Point(45.2, 1.73)], libelles: [null]), contains('destination=45.200000,1.730000'));
  });

  test('trajet : le tracé de la route est lu dans la réponse du service', () async {
    final t = await trajetEntre([Point(45.19, 1.72), Point(45.2, 1.73)], dl: (u) async => '{"routes":[{"distance":2500,"geometry":{"coordinates":[[1.72,45.19],[1.725,45.195],[1.73,45.2]]}}]}');
    expect(t.km, 2.5);
    expect(t.estime, isFalse);
    expect(t.trace.length, 3);
    final e = await trajetEntre([Point(45.19, 1.72), Point(45.2, 1.73)], dl: (u) async => throw Exception('x'));
    expect(e.estime, isTrue);
  });
}
