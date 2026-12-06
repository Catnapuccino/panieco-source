import 'dart:convert';
import '../geo.dart';
import '../offres_page.dart' show SourceOffres;
import '../store.dart';
import 'reseau.dart';

const _api = 'https://prices.openfoodfacts.org/api/v1';
const _codesPays = {'France': 'FR', 'Belgique': 'BE'};

/// Enseigne de l'utilisateur pour un magasin Open Prices : même rapprochement STRICT que pour OpenStreetMap (geo.dart).
String? _enseigne(List<String> enseignes, Map l) {
  for (final t in [l['osm_brand'], l['osm_name']]) {
    final e = t == null ? null : enseigneDe(t.toString(), enseignes);
    if (e != null) return e;
  }
  return null;
}

class MagasinOP {
  final int id;
  final String enseigne;
  final Point position;
  final int nbPrix;
  MagasinOP(this.id, this.enseigne, this.position, this.nbPrix);
}

/// Magasins d'Open Prices autour de [centre], dans le pays, qui sont une enseigne de l'utilisateur (les plus proches d'abord,
/// au plus [parEnseigne] par enseigne). Lecture seule de l'API publique, au rythme doux : une page à la fois.
Future<List<MagasinOP>> magasinsOpenPrices(Telecharger get, {required String pays, required Point centre, required double rayonKm, required List<String> enseignes, int pagesMax = 5, int parEnseigne = 3}) async {
  final trouves = <MagasinOP>[];
  for (var page = 1; page <= pagesMax; page++) {
    // le filtre par pays et par nombre de prix se fait côté serveur (vérifié) ; le type « shop » reste filtré ici (le serveur le refuse)
    final j = jsonDecode(await get('$_api/locations?size=100&page=$page&osm_address_country_code=$pays&price_count__gte=3&order_by=-price_count')) as Map<String, dynamic>;
    final items = (j['items'] as List?) ?? [];
    for (final l in items.whereType<Map>()) {
      if ((l['price_count'] as num? ?? 0) < 3 || l['osm_address_country_code'] != pays || l['osm_tag_key'] != 'shop') continue;
      final lat = (l['osm_lat'] as num?)?.toDouble(), lon = (l['osm_lon'] as num?)?.toDouble();
      final e = _enseigne(enseignes, l);
      if (lat == null || lon == null || e == null || l['id'] is! int) continue;
      final p = Point(lat, lon);
      if (volDOiseau(centre, p) <= rayonKm) trouves.add(MagasinOP(l['id'] as int, e, p, (l['price_count'] as num).toInt()));
    }
    if (items.isEmpty || page >= ((j['pages'] as num?)?.toInt() ?? 1)) break;
  }
  trouves.sort((a, b) => volDOiseau(centre, a.position).compareTo(volDOiseau(centre, b.position)));
  final n = <String, int>{};
  return [for (final m in trouves) if ((n[m.enseigne] = (n[m.enseigne] ?? 0) + 1) <= parEnseigne) m];
}

/// Prix « normaux » (pas seulement les promos) lus dans une réponse de l'API pour un magasin. Ignore le vrac, les autres devises,
/// les doublons et les prix sans nom de produit.
List<Prix> prixDeReponse(String corps, String magasin, {String devise = 'EUR'}) {
  final out = <Prix>[];
  final items = ((jsonDecode(corps) as Map<String, dynamic>)['items'] as List?) ?? [];
  for (final p in items.whereType<Map>()) {
    final v = (p['price'] as num?)?.toDouble() ?? 0;
    final info = p['product'] is Map ? p['product'] as Map : const {};
    final nom = [info['product_name'], p['product_name']].map((x) => x?.toString().trim() ?? '').firstWhere((x) => x.isNotEmpty && x.length <= 90, orElse: () => '');
    final date = DateTime.tryParse(p['date']?.toString() ?? '');
    if (v <= 0 || p['currency'] != devise || p['duplicate_of'] != null || p['product_code'] == null || nom.isEmpty || date == null) continue;
    final q = num.tryParse(info['product_quantity']?.toString() ?? '')?.toDouble() ?? 0;
    final u = (info['product_quantity_unit'] ?? '').toString().toLowerCase();
    final (double qte, String unite) = q > 0 && (u == 'g' || u == 'kg') ? (u == 'g' ? q / 1000 : q, 'kg') : q > 0 && (u == 'ml' || u == 'cl' || u == 'l') ? (u == 'ml' ? q / 1000 : u == 'cl' ? q / 100 : q, 'L') : (0.0, 'pièce');
    out.add(Prix(nom, magasin, v, date, qte: qte, unite: unite));
  }
  return out;
}

/// Prix normaux autour de l'adresse (Belgique et France) depuis Open Prices : base ouverte alimentée par la communauté.
class SourceOpenPrices implements SourceOffres {
  final Telecharger? dl;
  final int joursMax;
  SourceOpenPrices({this.dl, this.joursMax = 60});
  @override
  String get nom => 'Open Prices';
  @override
  Future<int> actualiser(Store s) async {
    final centre = s.depart, pays = _codesPays[s.pays];
    if (centre == null || pays == null || s.enseignes.isEmpty) return 0;
    final get = dl ?? telechargerTexte;
    final depuis = DateTime.now().subtract(Duration(days: joursMax));
    final jour = '${depuis.year}-${depuis.month.toString().padLeft(2, '0')}-${depuis.day.toString().padLeft(2, '0')}';
    final magasins = await magasinsOpenPrices(get, pays: pays, centre: centre, rayonKm: s.rayonKm, enseignes: s.enseignes);
    final nouveaux = <Prix>[];
    for (final m in magasins) {
      try {
        for (final p in prixDeReponse(await get('$_api/prices?location_id=${m.id}&date__gte=$jour&order_by=-date&size=100&page=1'), m.enseigne)) {
          final c = s.catalogue?.trouver(p.produit);
          if (c != null && c.sur) p.produit = c.produit.nom;
          nouveaux.add(p);
        }
      } on Blocage {
        rethrow;
      } catch (_) {
        // un magasin qui ne répond pas ne bloque pas les autres
      }
    }
    return s.ajouterPrixExternes(nouveaux);
  }
}
