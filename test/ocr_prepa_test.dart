import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/ocr_prepa.dart';

void main() {
  test('assemblerLignes : libellé et prix sur la même ligne restent ensemble', () {
    final t = assemblerLignes([
      (texte: '1,89', x: 400, yCentre: 102, hauteur: 20),
      (texte: 'POMMES GALA', x: 10, yCentre: 100, hauteur: 20),
      (texte: 'LAIT 1L', x: 10, yCentre: 150, hauteur: 20),
      (texte: '0,99', x: 400, yCentre: 149, hauteur: 20),
    ]);
    expect(t, 'POMMES GALA  1,89\nLAIT 1L  0,99');
  });
}
