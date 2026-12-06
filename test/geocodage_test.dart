import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/geo.dart';

void main() {
  test('géocodage : le second service prend le relais quand le premier échoue (502)', () async {
    var appels = <String>[];
    Future<String> dl(String url) async {
      appels.add(url);
      if (url.contains('nominatim')) throw Exception('HTTP 502');
      return '{"features":[{"properties":{"postcode":"99000","city":"Villeneuve"},"geometry":{"coordinates":[1.72,45.19]}}]}';
    }

    final p = await situer(rue: '1 rue Test', cp: '99000', ville: 'Villeneuve', pays: 'France', dl: dl);
    expect(p!.lat, 45.19);
    expect(appels.where((u) => u.contains('nominatim')).length, greaterThanOrEqualTo(2));
    expect(appels.any((u) => u.contains('photon')), true);
  });

  test('géocodage : message d’échec seulement si tout échoue', () async {
    expect(() => situer(rue: 'a', cp: '99000', ville: 'Villeneuve', pays: 'France', dl: (u) async => throw Exception('HTTP 502')), throwsException);
  });

  test('géocodage : adresse précise inconnue → repli sur la ville (Chambéry)', () async {
    final appels = <String>[];
    Future<String> dl(String url) async {
      appels.add(url);
      if (url.contains('street=') || url.contains('q=Chamb') && url.contains('%2C')) return '[]'; // le service répond mais ne connaît pas la rue
      return '[{"lat":"45.5646","lon":"5.9178","address":{"postcode":"73000","city":"Chambéry"}}]';
    }

    final p = await situer(rue: 'Chambéry', cp: '73000', ville: 'Chambéry', pays: 'France', dl: dl);
    expect(p, isNotNull);
    expect(p!.lat, closeTo(45.56, .01));
  });

  test('géocodage : aucun service ne connaît l\'adresse → null (pas une erreur de connexion)', () async {
    expect(await situer(rue: 'Rue Introuvable', cp: '73000', ville: 'Chambéry', pays: 'France', dl: (u) async => u.contains('photon') ? '{"features":[]}' : '[]'), isNull);
  });
}
