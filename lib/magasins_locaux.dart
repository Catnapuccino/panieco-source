import 'dart:math';
import 'package:flutter/services.dart' show rootBundle;
import 'geo.dart';

/// Liste de supermarchés France + Belgique intégrée à l'application (OpenStreetMap, ODbL), extraite par tools/extraire_magasins.py.
/// Elle répond instantanément et hors ligne ; Overpass n'est plus qu'un secours si le fichier est absent.
const fichierMagasins = 'assets/magasins_fr_be.tsv';
const fichierLocalites = 'assets/localites_fr_be.tsv';

List<MagasinOsm>? _tous;
Future<List<MagasinOsm>?>? _chargement;

/// Lit le texte « nom<TAB>lat<TAB>lon<TAB>adresse » (lignes # = commentaires).
List<MagasinOsm> lireMagasinsTsv(String texte) {
  final out = <MagasinOsm>[];
  for (final l in texte.split('\n')) {
    if (l.isEmpty || l.startsWith('#')) continue;
    final c = l.split('\t');
    if (c.length < 3) continue;
    final lat = double.tryParse(c[1]), lon = double.tryParse(c[2]);
    if (lat == null || lon == null) continue;
    out.add(MagasinOsm(c[0], c.length > 3 ? c[3].trim() : '', lat, lon));
  }
  return out;
}

/// Charge la liste une seule fois (null si le fichier est absent ou vide : on utilise alors Overpass).
Future<List<MagasinOsm>?> chargerMagasinsLocaux({Future<String> Function()? lire}) {
  if (lire == null && _tous != null) return Future.value(_tous);
  Future<List<MagasinOsm>?> charger() async {
    try {
      final t = await (lire ?? () => rootBundle.loadString(fichierMagasins))();
      final l = lireMagasinsTsv(t);
      if (lire == null && l.isNotEmpty) _tous = l;
      return l.isEmpty ? null : l;
    } catch (_) {
      return null;
    }
  }

  if (lire != null) return charger();
  return _chargement ??= charger().whenComplete(() => _chargement = null);
}

/// Magasins à moins de [rayonKm] de [c], du plus proche au plus éloigné ; null si la liste intégrée n'est pas disponible.
Future<List<MagasinOsm>?> magasinsLocaux(Point c, double rayonKm, {Future<String> Function()? lire, Future<String> Function()? lireLocalites}) async {
  final tous = await chargerMagasinsLocaux(lire: lire);
  if (tous == null) return null;
  final d = rayonKm / 111.0, dLon = rayonKm / (111.0 * max(.05, cos(c.lat * pi / 180)));
  final out = [
    for (final m in tous)
      if ((m.lat - c.lat).abs() <= d && (m.lon - c.lon).abs() <= dLon && volDOiseau(c, Point(m.lat, m.lon)) <= rayonKm) m
  ]..sort((a, b) => volDOiseau(c, Point(a.lat, a.lon)).compareTo(volDOiseau(c, Point(b.lat, b.lon))));
  return avecLocalite(out, lire: lireLocalites);
}

/// Localités « nom<TAB>lat<TAB>lon ».
List<(String, double, double)> lireLocalitesTsv(String texte) {
  final out = <(String, double, double)>[];
  for (final l in texte.split('\n')) {
    if (l.isEmpty || l.startsWith('#')) continue;
    final c = l.split('\t');
    final lat = c.length > 2 ? double.tryParse(c[1]) : null, lon = c.length > 2 ? double.tryParse(c[2]) : null;
    if (lat != null && lon != null) out.add((c[0], lat, lon));
  }
  return out;
}

List<(String, double, double)>? _localites;

/// Localité la plus proche de [m] (à moins de [maxKm]), ou null. Aucun appel réseau : la liste est dans l'application.
String? localiteProche(List<(String, double, double)> l, double lat, double lon, {double maxKm = 15}) {
  String? meilleur;
  var dmin = maxKm;
  final d = maxKm / 111.0;
  for (final (nom, la, lo) in l) {
    if ((la - lat).abs() > d) continue;
    final k = volDOiseau(Point(lat, lon), Point(la, lo));
    if (k < dmin) {
      dmin = k;
      meilleur = nom;
    }
  }
  return meilleur;
}

/// Complète les magasins sans adresse par « Près de <localité> » (liste intégrée ; sans elle, l'adresse reste vide).
Future<List<MagasinOsm>> avecLocalite(List<MagasinOsm> l, {Future<String> Function()? lire}) async {
  if (!l.any((m) => m.adresse.isEmpty)) return l;
  List<(String, double, double)>? loc = lire == null ? _localites : null;
  if (loc == null) {
    try {
      loc = lireLocalitesTsv(await (lire ?? () => rootBundle.loadString(fichierLocalites))());
      if (lire == null) _localites = loc;
    } catch (_) {
      return l;
    }
  }
  final liste = loc;
  return [
    for (final m in l)
      if (m.adresse.isNotEmpty)
        m
      else
        MagasinOsm(m.nom, localiteProche(liste, m.lat, m.lon) == null ? '' : 'Près de ${localiteProche(liste, m.lat, m.lon)}', m.lat, m.lon)
  ];
}
