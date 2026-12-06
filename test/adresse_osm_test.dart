import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/geo.dart';

void main() {
  test('adresse OSM incomplète : repli sur le quartier ou la ville', () {
    final m = magasinsDe([
      {'lat': 50.63, 'lon': 5.57, 'tags': {'shop': 'supermarket', 'name': 'Aldi', 'addr:city': 'Liège'}},
      {'lat': 50.631, 'lon': 5.571, 'tags': {'shop': 'supermarket', 'name': 'Lidl', 'addr:street': 'Rue Neuve', 'addr:housenumber': '4', 'addr:postcode': '4000', 'addr:city': 'Liège'}},
    ], const Point(50.63, 5.57), 5);
    expect(m.firstWhere((x) => x.nom == 'Aldi').adresse, 'Liège');
    expect(m.firstWhere((x) => x.nom == 'Lidl').adresse, '4 Rue Neuve, 4000 Liège');
  });
}
