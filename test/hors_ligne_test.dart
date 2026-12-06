import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/main.dart';

void main() {
  test('message hors ligne : date des prix', () {
    final n = DateTime.now();
    expect(messageHorsLigne(null), contains('pas encore'));
    expect(messageHorsLigne(n), contains('d’aujourd’hui'));
    expect(messageHorsLigne(n.subtract(const Duration(days: 1, hours: 1))), contains('d’hier'));
    expect(messageHorsLigne(n.subtract(const Duration(days: 5))), contains('il y a 5 jours'));
  });
}
