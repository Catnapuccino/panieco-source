import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:panieco/carte_feuille.dart';
import 'package:panieco/geo.dart';

void main() {
  test('fond de carte : tuiles assemblées, points placés dans le cadre', () async {
    final tuile = img.encodePng(img.Image(width: 256, height: 256)..clear(img.ColorRgb8(200, 220, 190)));
    final urls = <String>[];
    final f = await fondDeCarte([Point(45.19, 1.72), Point(45.2, 1.74)], dl: (u) async {
      urls.add(u);
      return tuile;
    });
    expect(f, isNotNull);
    expect(urls.length, lessThan(20)); // usage léger
    expect(urls.every((u) => u.startsWith('https://tile.openstreetmap.org/')), isTrue);
    final a = f!.xy(Point(45.19, 1.72)), b = f.xy(Point(45.2, 1.74));
    for (final p in [a, b]) {
      expect(p.$1, inInclusiveRange(0, 750));
      expect(p.$2, inInclusiveRange(0, 300));
    }
    expect(img.decodePng(f.png)!.width, 750);
  });
  test('fond de carte : null si le réseau ne répond pas', () async {
    expect(await fondDeCarte([Point(45.19, 1.72)], dl: (u) async => throw Exception('hors ligne')), isNull);
  });
}
