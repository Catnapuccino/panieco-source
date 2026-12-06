import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'geo.dart';
import 'sources/reseau.dart';

/// Fond de carte (tuiles OpenStreetMap assemblées) pour la feuille imprimée, avec de quoi placer des points dessus.
class FondCarte {
  final Uint8List png;
  final int largeur, hauteur; // en pixels du fond
  final double _x0, _y0; // coin haut-gauche du fond, en pixels « monde » au zoom z
  final int zoom;
  FondCarte(this.png, this.largeur, this.hauteur, this._x0, this._y0, this.zoom);

  /// Position d'un point sur le fond, en pixels.
  (double, double) xy(Point p) => (_mx(p.lon, zoom) - _x0, _my(p.lat, zoom) - _y0);
}

double _mx(double lon, int z) => (lon + 180) / 360 * pow(2, z) * 256;
double _my(double lat, int z) {
  final r = lat * pi / 180;
  return (1 - log(tan(r) + 1 / cos(r)) / pi) / 2 * pow(2, z) * 256;
}

/// Assemble les tuiles qui couvrent [pts] dans un cadre [largeur]×[hauteur] pixels. Renvoie null si le réseau ne répond pas
/// (la feuille garde alors son schéma simple). Quelques tuiles seulement : usage léger, conforme à la politique d'OpenStreetMap.
Future<FondCarte?> fondDeCarte(List<Point> pts, {int largeur = 750, int hauteur = 300, TelechargerOctets? dl}) async {
  if (pts.isEmpty) return null;
  final get = dl ?? telechargerOctets;
  const marge = 70.0;
  var z = 17;
  for (; z > 4; z--) {
    final xs = pts.map((p) => _mx(p.lon, z)), ys = pts.map((p) => _my(p.lat, z));
    if (xs.reduce(max) - xs.reduce(min) <= largeur - 2 * marge && ys.reduce(max) - ys.reduce(min) <= hauteur - 2 * marge) break;
  }
  final xs = pts.map((p) => _mx(p.lon, z)), ys = pts.map((p) => _my(p.lat, z));
  final cx = (xs.reduce(max) + xs.reduce(min)) / 2, cy = (ys.reduce(max) + ys.reduce(min)) / 2;
  final x0 = cx - largeur / 2, y0 = cy - hauteur / 2;
  final tx0 = (x0 / 256).floor(), tx1 = ((x0 + largeur) / 256).floor(), ty0 = (y0 / 256).floor(), ty1 = ((y0 + hauteur) / 256).floor();
  final max2 = pow(2, z).toInt();
  final toile = img.Image(width: largeur, height: hauteur, numChannels: 3)..clear(img.ColorRgb8(232, 232, 226));
  var ok = 0;
  final taches = <Future<void>>[];
  for (var tx = tx0; tx <= tx1; tx++) {
    for (var ty = ty0; ty <= ty1; ty++) {
      if (ty < 0 || ty >= max2) continue;
      final tuile = tx % max2;
      taches.add(() async {
        try {
          final octets = await get('https://tile.openstreetmap.org/$z/$tuile/$ty.png').timeout(const Duration(seconds: 12));
          final im = img.decodeImage(Uint8List.fromList(octets));
          if (im == null) return;
          img.compositeImage(toile, im, dstX: (tx * 256 - x0).round(), dstY: (ty * 256 - y0).round());
          ok++;
        } catch (_) {}
      }());
    }
  }
  await Future.wait(taches);
  if (ok == 0) return null;
  return FondCarte(Uint8List.fromList(img.encodePng(toile)), largeur, hauteur, x0, y0, z);
}
