import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'magasins_locaux.dart';
import 'sources/reseau.dart';
import 'store.dart' show Store;

class Point {
  final double lat, lon;
  const Point(this.lat, this.lon);
}

class MagasinOsm {
  final String nom, adresse;
  final double lat, lon;
  const MagasinOsm(this.nom, this.adresse, this.lat, this.lon);
}

/// Distance à vol d'oiseau en km.
double volDOiseau(Point a, Point b) {
  double rad(double v) => v * pi / 180;
  final h = pow(sin(rad(b.lat - a.lat) / 2), 2) + cos(rad(a.lat)) * cos(rad(b.lat)) * pow(sin(rad(b.lon - a.lon) / 2), 2);
  return 12742 * asin(sqrt(h));
}

const _codePays = {'France': 'fr', 'Belgique': 'be'};

/// Situe une adresse (Nominatim / OpenStreetMap) et vérifie qu'elle correspond : code postal et ville doivent concorder.
/// Retourne null si introuvable.
Future<Point?> situer({required String rue, required String cp, required String ville, required String pays, Telecharger? dl}) async {
  final get = dl ?? telechargerTexte;
  final pc = _codePays[pays] ?? 'fr';
  String q(String s) => Uri.encodeQueryComponent(s);
  final base = 'https://nominatim.openstreetmap.org/search?format=jsonv2&addressdetails=1&limit=5&countrycodes=$pc';
  final aRue = rue.trim().isNotEmpty;
  // du plus précis au plus large : une recherche qui ne trouve rien (au lieu d'échouer) passe à la suivante
  final essais = <(String, Point? Function(dynamic))>[
    if (aRue) ('$base&street=${q(rue)}&postalcode=${q(cp)}&city=${q(ville)}', (r) => pointDe(r as List, cp: cp, ville: ville)),
    if (aRue) ('$base&q=${q('$rue, $cp $ville, $pays')}', (r) => pointDe(r as List, cp: cp, ville: ville)),
    ('$base&postalcode=${q(cp)}&city=${q(ville)}', (r) => pointDe(r as List, cp: cp, ville: ville)),
    ('$base&q=${q('$cp $ville, $pays')}', (r) => pointDe(r as List, cp: cp, ville: ville)),
    if (aRue) ('https://photon.komoot.io/api/?limit=5&q=${q('$rue, $cp $ville, $pays')}', (r) => pointPhoton((r['features'] as List?) ?? [], cp: cp, ville: ville)),
    ('https://photon.komoot.io/api/?limit=5&q=${q('$cp $ville, $pays')}', (r) => pointPhoton((r['features'] as List?) ?? [], cp: cp, ville: ville)),
  ];
  // Un VPN (Tailscale…) ou un service surchargé peut faire échouer un appel : on réessaie, et on continue avec le service suivant.
  final erreurs = <String>[];
  var reponduVide = false;
  for (final e in essais) {
    for (var i = 0; i < 2; i++) {
      try {
        final p = e.$2(jsonDecode(await get(e.$1)));
        if (p != null) return p;
        reponduVide = true;
        break; // le service a répondu : pas de résultat, inutile de réessayer la même recherche
      } catch (err) {
        erreurs.add('$err');
        await Future.delayed(Duration(milliseconds: dl == null ? 1500 : 0));
      }
    }
  }
  if (reponduVide) return null; // des services ont répondu, aucun ne connaît cette adresse
  throw Exception('aucun service de localisation ne répond (${erreurs.isEmpty ? '?' : erreurs.last})');
}

/// Résultat du second géocodeur (Photon / OpenStreetMap) : même vérification code postal + ville.
Point? pointPhoton(List features, {required String cp, required String ville}) {
  final v = _n(ville);
  for (final f in features) {
    final pr = (f['properties'] as Map?) ?? {};
    final cpR = (pr['postcode'] ?? '').toString().replaceAll(' ', '');
    final villeR = _n((pr['city'] ?? pr['town'] ?? pr['village'] ?? pr['name'] ?? '').toString());
    final ok = (cpR.isEmpty || cpR.startsWith(cp.replaceAll(' ', '').substring(0, min(2, cp.length)))) && (villeR.isEmpty || villeR.contains(v) || v.contains(villeR));
    final c = (f['geometry']?['coordinates']) as List?;
    if (ok && c != null && c.length >= 2) return Point((c[1] as num).toDouble(), (c[0] as num).toDouble());
  }
  return null;
}

Point? pointDe(List rep, {required String cp, required String ville}) {
  final v = _n(ville);
  for (final r in rep) {
    final a = (r['address'] as Map?) ?? {};
    final cpR = (a['postcode'] ?? '').toString().replaceAll(' ', '');
    final villeR = _n((a['city'] ?? a['town'] ?? a['village'] ?? a['municipality'] ?? '').toString());
    final ok = (cpR.isEmpty || cpR.startsWith(cp.replaceAll(' ', '').substring(0, min(2, cp.length)))) && (villeR.isEmpty || villeR.contains(v) || v.contains(villeR));
    if (ok) return Point(double.parse(r['lat'].toString()), double.parse(r['lon'].toString()));
  }
  return null;
}

String _n(String t) => t.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

final Map<String, Future<List<MagasinOsm>>> _magasinsEnCours = {};

/// Supermarchés autour d'un point (Overpass / OpenStreetMap). Aucune donnée personnelle envoyée, seulement des coordonnées.
/// Une même recherche demandée deux fois en même temps (mise à jour + carte du plan) ne part qu'une fois.
Future<List<MagasinOsm>> magasinsAutour(Point c, {double rayonKm = 8, Telecharger? dl}) async {
  if (dl != null) return _chercherMagasins(c, rayonKm, dl, Duration.zero);
  // liste intégrée à l'application : instantanée et hors ligne ; Overpass seulement si elle est absente
  final locaux = await magasinsLocaux(c, rayonKm);
  if (locaux != null) return locaux;
  final cle = '${c.lat.toStringAsFixed(3)},${c.lon.toStringAsFixed(3)},$rayonKm';
  return _magasinsEnCours[cle] ??= _chercherMagasins(c, rayonKm, telechargerTexte, const Duration(seconds: 5)).whenComplete(() => _magasinsEnCours.remove(cle));
}

/// Interroge plusieurs serveurs Overpass en décalé (un nouveau toutes les [decalage]) et garde la première réponse valide :
/// un serveur lent, surchargé (504) ou qui répond 200 avec une erreur XML n'empêche pas les suivants de répondre.
Future<List<MagasinOsm>> _chercherMagasins(Point c, double rayonKm, Telecharger dl, Duration decalage) {
  final d = rayonKm / 111.0, dLon = rayonKm / (111.0 * cos(c.lat * pi / 180));
  final zone = '${c.lat - d},${c.lon - dLon},${c.lat + d},${c.lon + dLon}';
  final formes = rayonKm > 15 ? 'supermarket' : 'supermarket|convenience|department_store'; // grand rayon : seulement les supermarchés (requête plus légère)
  final q = '[out:json][timeout:25];(nwr["shop"~"^($formes)\$"]($zone););out center tags;';
  const serveurs = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];
  final fin = Completer<List<MagasinOsm>>();
  var restants = serveurs.length * 2;
  Future<void> essayer(String h, Duration retard) async {
    await Future.delayed(retard);
    if (fin.isCompleted) return;
    try {
      final rep = jsonDecode(await dl('$h?data=${Uri.encodeQueryComponent(q)}').timeout(const Duration(seconds: 35)));
      // une réponse 200 peut être une page d'erreur (« runtime error ») : elle n'a pas de liste « elements »
      if (rep is Map && rep['elements'] is List && !fin.isCompleted) {
        fin.complete(magasinsDe(rep['elements'] as List, c, rayonKm));
        return;
      }
    } catch (_) {}
    if (--restants == 0 && !fin.isCompleted) fin.completeError(Exception('Les serveurs de cartes sont surchargés pour le moment. Réessayez dans quelques minutes.'));
  }
  for (var tour = 0; tour < 2; tour++) {
    for (var i = 0; i < serveurs.length; i++) {
      essayer(serveurs[i], decalage * (tour * serveurs.length + i) + (tour == 0 ? Duration.zero : const Duration(seconds: 0)));
    }
  }
  return fin.future;
}

/// Table des enseignes connues et de leurs variantes de nom (une enseigne = une ligne).
/// Pour couvrir une nouvelle enseigne, il suffit d'ajouter une ligne ici (et ses variantes dans test/enseignes_test.dart).
/// La correspondance est stricte : un nom ne désigne qu'une seule enseigne, jamais une autre.
final List<(String, RegExp)> enseignesTable = [
  ('Lidl', _mot(r'lidl')),
  ('Aldi', _mot(r'aldi')),
  ('Leclerc', _mot(r'(e\s*\.?\s*)?leclerc')),
  ('Carrefour', _mot(r'carrefour')),
  ('Intermarché', _mot(r'intermarche')),
  ('Auchan', _mot(r'auchan')),
  ('Super U', RegExp(r'(^|[^a-z])((super|hyper)\s*u|u\s*express|systeme\s*u|utile|marche\s*u)([^a-z]|$)')),
  ('Spar', _mot(r'(euro|inter)?spar')),
  ('Colruyt', _mot(r'colruyt')),
  ('Delhaize', _mot(r'(ad\s*)?delhaize')),
  ('Casino', _mot(r'(petit\s*)?casino|vival')),
  ('Monoprix', _mot(r'monoprix|monop')),
  ('Franprix', _mot(r'franprix')),
  ('Picard', _mot(r'picard')),
  ('Netto', _mot(r'netto')),
  ('Cora', _mot(r'cora')),
  ('Biocoop', _mot(r'biocoop')),
  ('Match', _mot(r'(supermarches\s*)?match')),
  ('Leader Price', _mot(r'leader\s*price')),
  ('Grand Frais', _mot(r'grand\s*frais')),
];
RegExp _mot(String motif) => RegExp('(^|[^a-z])($motif)([^a-z]|\$)');

/// Minuscules sans accents.
String sansAccents(String t) {
  const de = 'àâäáãçéèêëíìîïñóòôöõúùûüýÿœ', vers = 'aaaaaceeeeiiiinooooouuuuyyo';
  final b = StringBuffer();
  for (final c in t.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i >= 0 ? vers[i] : c);
  }
  return b.toString();
}

/// Enseigne (nom canonique de la table) désignée par un nom de magasin, ou null si elle n'est pas dans la table.
String? chaineDe(Object? v) {
  if (v == null) return null;
  final n = sansAccents(v.toString());
  for (final (nom, re) in enseignesTable) {
    if (re.hasMatch(n)) return nom;
  }
  return null;
}

/// Nom d'enseigne d'un magasin OSM. La balise « brand » passe d'habitude avant « name », mais quand les deux
/// désignent des enseignes différentes (un magasin repris par une autre enseigne dont seul le nom a été mis à jour),
/// on suit le nom visible sur place, sinon un Super U passerait pour un Lidl.
String? _nomEnseigne(Map t) {
  final brand = t['brand']?.toString(), name = t['name']?.toString();
  final cb = chaineDe(brand), cn = chaineDe(name), co = chaineDe(t['operator']);
  if (brand != null && cb != null) {
    if (cn != null && cn != cb) return name;
    if (cn == null && co != null && co != cb) return t['operator'].toString();
  }
  return (brand ?? name)?.toString();
}

List<MagasinOsm> magasinsDe(List elements, Point c, double rayonKm) {
  final vus = <String>{};
  final out = <MagasinOsm>[];
  for (final e in elements) {
    final t = (e['tags'] as Map?) ?? {};
    final lat = (e['lat'] ?? e['center']?['lat']) as num?, lon = (e['lon'] ?? e['center']?['lon']) as num?;
    final nom = _nomEnseigne(t);
    if (nom == null || lat == null || lon == null) continue;
    // adresse OSM, avec des replis quand elle est incomplète : rue sans numéro, quartier, lieu-dit, ou au moins la ville
    final rue = [t['addr:housenumber'] ?? t['contact:housenumber'], t['addr:street'] ?? t['contact:street'] ?? t['addr:place']].where((x) => x != null).join(' ');
    final ville = [t['addr:postcode'] ?? t['contact:postcode'], t['addr:city'] ?? t['contact:city'] ?? t['addr:suburb'] ?? t['addr:municipality']].where((x) => x != null).join(' ');
    final adr = [rue, ville].where((x) => x.isNotEmpty).join(', ');
    final cle = '$nom${lat.toStringAsFixed(4)}${lon.toStringAsFixed(4)}';
    if (!vus.add(cle)) continue;
    if (volDOiseau(c, Point(lat.toDouble(), lon.toDouble())) > rayonKm) continue;
    out.add(MagasinOsm(nom.length > 60 ? nom.substring(0, 60) : nom, adr, lat.toDouble(), lon.toDouble()));
  }
  out.sort((a, b) => volDOiseau(c, Point(a.lat, a.lon)).compareTo(volDOiseau(c, Point(b.lat, b.lon))));
  return out;
}

/// Enseigne (parmi [connues]) désignée par un nom de magasin OSM, ou null. Correspondance stricte :
/// un nom d'une enseigne de la table ne correspond qu'à elle (un Super U n'est jamais un Lidl) ;
/// une enseigne hors table (ajoutée par l'utilisateur) est reconnue par son nom, mot entier.
String? enseigneDe(String nom, Iterable<String> connues) {
  final canon = chaineDe(nom);
  if (canon != null) {
    final cn = sansAccents(canon);
    for (final e in connues) {
      if (sansAccents(e) == cn) return e;
    }
    return null;
  }
  final n = sansAccents(nom);
  for (final e in connues) {
    final en = sansAccents(e).trim();
    if (en.isEmpty || chaineDe(en) != null) continue; // enseigne de la table : déjà traitée ci-dessus
    if (RegExp('(^|[^a-z0-9])${RegExp.escape(en)}([^a-z0-9]|\$)').hasMatch(n)) return e;
  }
  return null;
}

class Trajet {
  final double km; // aller-retour
  final int minutes;
  final bool estime; // vrai si estimé à vol d'oiseau (service d'itinéraire injoignable)
  final List<Point> trace; // tracé de la route (ou ligne droite entre les points si estimé)
  const Trajet(this.km, this.minutes, this.estime, [this.trace = const []]);
}

/// Distance routière entre points (OSRM public) ; à défaut, estimation à vol d'oiseau × 1,3.
Future<Trajet> trajetEntre(List<Point> pts, {String mode = 'Voiture', Telecharger? dl}) async {
  double km = 0;
  var estime = false;
  var trace = <Point>[...pts];
  try {
    final profil = mode == 'À pied' ? 'foot' : 'driving';
    final coords = pts.map((p) => '${p.lon},${p.lat}').join(';');
    final rep = jsonDecode(await (dl ?? telechargerTexte)('https://router.project-osrm.org/route/v1/$profil/$coords?overview=full&geometries=geojson'));
    km = (rep['routes'][0]['distance'] as num) / 1000.0;
    final c = rep['routes'][0]['geometry']?['coordinates'] as List?;
    if (c != null && c.length >= 2) trace = [for (final x in c) Point((x[1] as num).toDouble(), (x[0] as num).toDouble())];
  } catch (_) {
    estime = true;
    for (var i = 0; i < pts.length - 1; i++) {
      km += volDOiseau(pts[i], pts[i + 1]) * 1.3;
    }
  }
  final vitesse = mode == 'À pied' ? 5.0 : 35.0;
  return Trajet(km, (km / vitesse * 60).round(), estime, trace);
}

/// Ordre des magasins : plus proche voisin depuis le départ.
List<T> ordonner<T>(Point depart, List<T> items, Point Function(T) pos) {
  final reste = [...items];
  final out = <T>[];
  var cur = depart;
  while (reste.isNotEmpty) {
    reste.sort((a, b) => volDOiseau(cur, pos(a)).compareTo(volDOiseau(cur, pos(b))));
    final p = reste.removeAt(0);
    out.add(p);
    cur = pos(p);
  }
  return out;
}

/// Coût du carburant pour [km] : conso (L/100 km) × prix du litre.
double coutCarburant(double km, {double prixLitre = 1.75, double conso = 6.5}) => km / 100 * conso * prixLitre;

/// Itinéraire Google Maps : domicile (ou position actuelle si inconnue) → magasins dans l'ordre. Le dernier magasin est la destination,
/// les autres sont des étapes ; le retour n'est pas inclus (Maps refuse souvent un trajet dont l'arrivée est le départ).
String lienItineraire(Point? depart, List<Point> etapes, {String mode = 'driving', List<String?>? libelles}) {
  String c(Point p) => '${p.lat.toStringAsFixed(6)},${p.lon.toStringAsFixed(6)}';
  // un libellé « Lidl, 12 rue X, 99000 Villeneuve » est résolu par Maps d'après ses propres données (à jour) ; sinon coordonnées OSM
  String l(int i) {
    final t = libelles != null && i < libelles.length ? libelles[i] : null;
    return t != null && t.trim().isNotEmpty ? Uri.encodeQueryComponent(t) : c(etapes[i]);
  }
  if (etapes.isEmpty) return 'https://www.google.com/maps/@?api=1&map_action=map';
  final q = <String>['api=1', if (depart != null) 'origin=${c(depart)}', 'destination=${l(etapes.length - 1)}', 'travelmode=$mode'];
  if (etapes.length > 1) q.add('waypoints=${[for (var i = 0; i < etapes.length - 1; i++) l(i)].join('%7C')}');
  return 'https://www.google.com/maps/dir/?${q.join('&')}';
}

/// Mode Google Maps pour le mode choisi : en « Mixte », on marche si chaque trajet fait moins que le seuil, sinon voiture.
String modeMaps(String mode, double seuilKm, Point? depart, List<Point> etapes) {
  if (mode == 'À pied') return 'walking';
  if (mode != 'Mixte' || depart == null) return 'driving';
  var cur = depart;
  for (final p in etapes) {
    if (volDOiseau(cur, p) * 1.3 > seuilKm) return 'driving';
    cur = p;
  }
  return 'walking';
}

/// Recherche Google Maps d'un magasin par son nom et son adresse : permet de vérifier que le magasin existe bien à cet endroit.
String lienVoirSurMaps(MagasinOsm m) => 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeQueryComponent(m.adresse.isEmpty || m.adresse.startsWith('Près de') ? '${m.nom} @${m.lat},${m.lon}' : '${m.nom}, ${m.adresse}')}';

/// Lien Waze pour aller à un magasin (Waze ne gère qu'une destination à la fois).
String lienWaze(Point p, {String? libelle}) => libelle != null && libelle.trim().isNotEmpty ? 'https://waze.com/ul?q=${Uri.encodeQueryComponent(libelle)}&navigate=yes' : 'https://waze.com/ul?ll=${p.lat},${p.lon}&navigate=yes';

/// Complète en arrière-plan la localisation du domicile : position de l'adresse, puis magasins autour.
/// Si une étape a échoué la dernière fois (service lent, VPN…), elle est réessayée à chaque lancement.
Future<bool> localiserAdresseSaisie(Store s) async {
  if (s.adresse.trim().isEmpty) return false;
  try {
    var p = s.depart;
    if (p == null) {
      final m = RegExp(r'^(.*),\s*(\d{4,5})\s+(.+)$').firstMatch(s.adresse.trim());
      if (m == null) return false;
      p = await situer(rue: m.group(1)!, cp: m.group(2)!, ville: m.group(3)!, pays: s.pays);
      if (p == null) return false;
      await s.reglerDepart(p);
    }
    if (s.magasinsProches.isEmpty) await s.enregistrerMagasins(await magasinsAutour(p, rayonKm: s.rayonKm));
    return s.magasinsProches.isNotEmpty;
  } catch (_) {
    return false; // sera réessayé au prochain lancement
  }
}

/// Une route réelle est crédible si elle reste proche des étapes à vol d'oiseau (×1,3 de détour, ×1,6 de marge).
bool routePlausible(double kmRoute, double kmVolDOiseau) => kmRoute <= kmVolDOiseau * 1.3 * 1.6 + 0.3;
