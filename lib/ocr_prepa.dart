import 'dart:io';
import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

/// Prépare une photo de ticket pour la reconnaissance de texte : orientation, niveaux de gris,
/// agrandissement (la largeur doit faire au moins ~1800 px), contraste étiré, léger renforcement des contours.
/// Retourne le chemin d'une image temporaire PNG (ou l'original si la préparation échoue).
Future<String> preparerTicket(String chemin) => compute(_preparer, chemin);

String _preparer(String chemin) {
  try {
    var im = img.decodeImage(File(chemin).readAsBytesSync());
    if (im == null) return chemin;
    im = img.bakeOrientation(im);
    if (im.width < 1800) im = img.copyResize(im, width: 1800, interpolation: img.Interpolation.cubic);
    if (im.width > 3200) im = img.copyResize(im, width: 3200, interpolation: img.Interpolation.average);
    im = img.grayscale(im);
    im = img.normalize(im, min: 0, max: 255); // étire le contraste (ticket pâle, éclairage inégal)
    im = img.adjustColor(im, contrast: 1.25);
    final sortie = '${Directory.systemTemp.path}${Platform.pathSeparator}panieco_ticket_${DateTime.now().millisecondsSinceEpoch}.png';
    File(sortie).writeAsBytesSync(img.encodePng(im));
    return sortie;
  } catch (_) {
    return chemin;
  }
}

/// Regroupe des morceaux de texte (avec leur position) en lignes visuelles : libellé à gauche et prix à droite
/// qui sont sur la même ligne du ticket restent ensemble, même si le lecteur les a séparés.
String assemblerLignes(List<({String texte, double x, double yCentre, double hauteur})> morceaux) {
  if (morceaux.isEmpty) return '';
  final tri = [...morceaux]..sort((a, b) => a.yCentre.compareTo(b.yCentre));
  final lignes = <List<({String texte, double x, double yCentre, double hauteur})>>[];
  for (final m in tri) {
    if (lignes.isNotEmpty) {
      final ref = lignes.last.first;
      if ((m.yCentre - ref.yCentre).abs() < (ref.hauteur > m.hauteur ? ref.hauteur : m.hauteur) * 0.6) {
        lignes.last.add(m);
        continue;
      }
    }
    lignes.add([m]);
  }
  return lignes.map((l) => (l..sort((a, b) => a.x.compareTo(b.x))).map((m) => m.texte).join('  ')).join('\n');
}
