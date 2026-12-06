import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/geo.dart';
import 'package:panieco/magasins_locaux.dart';

const _tsv = '''# commentaire
Lidl\t45.1900\t5.7200\t
Carrefour City\t45.1850\t5.7000\t
Delhaize\t50.8500\t4.3500\t
Aldi\t45.5000\t5.9000\t12 rue X, 73000 Ville
ligne cassée
''';

void main() {
  test('liste intégrée : lecture du texte, filtre par rayon, tri par distance', () async {
    expect(lireMagasinsTsv(_tsv).length, 4);
    final grenoble = Point(45.188, 5.724);
    final r = (await magasinsLocaux(grenoble, 8, lire: () async => _tsv))!;
    expect(r.map((m) => m.nom), ['Lidl', 'Carrefour City']);
    final loin = (await magasinsLocaux(grenoble, 50, lire: () async => _tsv))!;
    expect(loin.map((m) => m.nom), ['Lidl', 'Carrefour City', 'Aldi']);
    final bruxelles = (await magasinsLocaux(Point(50.85, 4.35), 5, lire: () async => _tsv))!;
    expect(bruxelles.single.nom, 'Delhaize');
    expect(loin.last.adresse, '12 rue X, 73000 Ville');
  });

  test('liste absente ou vide : null (l\'application retombe sur Overpass)', () async {
    expect(await magasinsLocaux(Point(45, 5), 8, lire: () async => throw Exception('absent')), isNull);
    expect(await magasinsLocaux(Point(45, 5), 8, lire: () async => '# vide\n'), isNull);
  });

  test('rapprochement strict inchangé sur la liste intégrée', () async {
    final r = (await magasinsLocaux(Point(45.188, 5.724), 8, lire: () async => _tsv))!;
    expect(enseigneDe(r.first.nom, ['Lidl', 'Super U']), 'Lidl');
    expect(enseigneDe(r.last.nom, ['Lidl', 'Super U']), isNull);
  });

  test('magasin sans adresse : « Près de <localité la plus proche> », sans réseau ; adresse réelle conservée', () async {
    const loc = '# localités\nSaint-Martin-d\'Hères\t45.1850\t5.7650\nVoreppe\t45.2960\t5.6370\n';
    final r = (await magasinsLocaux(Point(45.188, 5.724), 8, lire: () async => _tsv, lireLocalites: () async => loc))!;
    expect(r.first.adresse, 'Près de Saint-Martin-d\'Hères');
    final loin = (await magasinsLocaux(Point(45.188, 5.724), 50, lire: () async => _tsv, lireLocalites: () async => loc))!;
    expect(loin.last.adresse, '12 rue X, 73000 Ville'); // adresse OSM conservée
    // sans fichier de localités : adresse vide, pas d'erreur
    final sans = (await magasinsLocaux(Point(45.188, 5.724), 8, lire: () async => _tsv, lireLocalites: () async => throw Exception('absent')))!;
    expect(sans.first.adresse, '');
    expect(lienVoirSurMaps(r.first), contains('%40')); // coordonnées, pas « Près de »
  });
}
