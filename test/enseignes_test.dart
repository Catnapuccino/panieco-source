import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/geo.dart';

/// Chaque enseigne de la table avec les noms qu'on trouve réellement sur la carte (OpenStreetMap) pour elle.
/// Pour couvrir une nouvelle enseigne : une ligne dans `enseignesTable` (geo.dart) + une ligne ici.
const variantes = <String, List<String>>{
  'Lidl': ['Lidl'],
  'Aldi': ['Aldi', 'ALDI Marché', 'Aldi Süd'],
  'Leclerc': ['E.Leclerc', 'E. Leclerc', 'Leclerc', 'E.Leclerc Express', 'E.LECLERC'],
  'Carrefour': ['Carrefour', 'Carrefour City', 'Carrefour Market', 'Carrefour Express', 'Carrefour Contact', 'Carrefour Bio'],
  'Intermarché': ['Intermarché', 'Intermarché Super', 'Intermarché Contact', 'Intermarché Express', 'Intermarché Hyper', 'INTERMARCHE'],
  'Auchan': ['Auchan', 'Auchan Supermarché', 'My Auchan', 'Auchan City', 'Auchan Drive'],
  'Super U': ['Super U', 'Hyper U', 'U Express', 'Système U', 'Utile', 'Marché U', 'SUPER U'],
  'Spar': ['Spar', 'Eurospar', 'Interspar', 'Spar Express'],
  'Colruyt': ['Colruyt', 'Colruyt Laagste Prijzen'],
  'Delhaize': ['Delhaize', 'AD Delhaize', 'Delhaize Proxy'],
  'Casino': ['Casino', 'Petit Casino', 'Vival'],
  'Monoprix': ['Monoprix', 'Monop\''],
  'Franprix': ['Franprix'],
  'Picard': ['Picard'],
  'Netto': ['Netto'],
  'Cora': ['Cora'],
  'Biocoop': ['Biocoop'],
  'Match': ['Match', 'Supermarchés Match'],
  'Leader Price': ['Leader Price'],
  'Grand Frais': ['Grand Frais'],
};

void main() {
  test('la table est couverte par les tests (une ligne de variantes par enseigne)', () {
    expect({for (final (n, _) in enseignesTable) n}, variantes.keys.toSet());
  });

  for (final e in variantes.keys) {
    test('$e : reconnue pour ses variantes, jamais pour celles d\'une autre enseigne', () {
      for (final f in variantes.keys) {
        for (final v in variantes[f]!) {
          final r = enseigneDe(v, [e]);
          if (f == e) {
            expect(r, e, reason: '« $v » devrait être $e');
          } else {
            expect(r, isNull, reason: '« $v » ($f) ne doit pas passer pour $e');
          }
        }
      }
    });
  }

  test('noms voisins qui ne sont pas des enseignes de la table : jamais pris pour une enseigne', () {
    for (final v in ['Bricolidl', 'Caldi Primeur', 'Superette du coin', 'Boulangerie Match Point', 'Utilex', 'Spartacus', 'Lidia']) {
      for (final e in variantes.keys) {
        // « Match Point » contient le mot « Match » : c'est le seul cas accepté (mot entier)
        if (v == 'Boulangerie Match Point' && e == 'Match') continue;
        expect(enseigneDe(v, [e]), isNull, reason: '« $v » ne doit pas passer pour $e');
      }
    }
  });

  test('enseigne ajoutée par l\'utilisateur, hors table : reconnue par son nom entier, sans confusion', () {
    expect(enseigneDe('Bio Planet Meylan', ['Bio Planet']), 'Bio Planet');
    expect(enseigneDe('Bio Planète', ['Bio Planet']), isNull);
    expect(enseigneDe('Lidl', ['Bio Planet']), isNull);
    expect(enseigneDe('Dispar Express', ['Dispar']), 'Dispar');
    expect(enseigneDe('Spar', ['Dispar']), isNull);
  });

  test('plusieurs enseignes demandées : la bonne est renvoyée', () {
    expect(enseigneDe('U Express', ['Lidl', 'Aldi', 'Super U']), 'Super U');
    expect(enseigneDe('Carrefour City', ['Lidl', 'Carrefour']), 'Carrefour');
  });
}
