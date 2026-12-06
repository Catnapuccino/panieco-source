import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'offre.dart';
import 'reseau.dart';

const _site = 'https://www.lidl.fr';
final _rayons = RegExp(r'/c/store/(fruits-et-legumes-frais|viandes-volailles-et-poissons|pains-et-viennoiseries|offres-moins-cher|offres-lidl-plus|offres-flash|produits-deluxe)/a\d+');

List<Map<String, dynamic>> articlesLidl(String html) => [
      for (final m in RegExp('data-grid-data="([^"]*)"').allMatches(html))
        ...(() {
          try {
            final j = jsonDecode(decoderHtml(m.group(1)!));
            return j is Map<String, dynamic> ? [j] : <Map<String, dynamic>>[];
          } catch (_) {
            return <Map<String, dynamic>>[];
          }
        })()
    ];

/// Offre alimentaire en magasin encore valable, sinon null (même logique que la version précédente).
Offre? offreLidl(Map<String, dynamic> a, {DateTime? aujourdhui}) {
  final auj = aujourdhui ?? DateTime.now();
  final badge = jsonEncode(a['stockAvailability']?['badgeInfo'] ?? '');
  if (!badge.contains('En supermarché')) return null;
  final regions = (a['regionsPrices'] as Map?)?.values.first as Map? ?? {};
  final prixNormal = regions['currentPrice'] as Map?;
  final plus = prixNormal?['price'] == null;
  final Map? plusPrix = (regions['currentLidlPlusPrice'] as Map?)?['price'] as Map?;
  final Map? offre = plus ? plusPrix : prixNormal;
  final prix = (offre?['price'] as num?)?.toDouble() ?? 0;
  final fin = jourDe(offre?['endDate']);
  if (prix <= 0 || fin == null || fin.isBefore(DateTime(auj.year, auj.month, auj.day))) return null;
  final paquet = ((offre?['packaging'] as Map?)?['text'] ?? '').toString().trim();
  final base = ((offre?['basePrice'] as Map?)?['text'] ?? '').toString();
  final remise = ((offre?['discount'] as Map?)?['discountText'] ?? '').toString();
  if (plusieursProduits('$paquet $base $remise')) return null;
  final nomMarque = (a['brand'] as Map?)?['name']?.toString() ?? '';
  final marque = nomMarque.isNotEmpty && nomMarque != '-' ? ' $nomMarque' : '';
  final nom = (a['fullTitle'] ?? a['title'] ?? '').toString();
  var lib = '$nom$marque${plus ? ' (avec Lidl Plus)' : ''}';
  if (lib.length > 90) lib = lib.substring(0, 90);
  return Offre(lib, prix, paquet: paquet, fin: fin, url: urlAbsolue('https://www.lidl.fr', a['canonicalUrl'] ?? a['url']));
}

final _siteBe = 'https://www.lidl.be';
final _rayonsBe = RegExp(r'/c/fr-BE/(?:store/)?(?:actions-cette-semaine|promotions-cette-semaine|deals-week-end)/a\d+');

/// Offre alimentaire belge (lidl.be, en français) en magasin cette semaine, sinon null. Le format des pages diffère du site français :
/// prix en haut de la fiche (`price`), dates en secondes (`storeStartDate`/`storeEndDate`), « à venir » = `store` faux.
Offre? offreLidlBE(Map<String, dynamic> a, {DateTime? aujourdhui}) {
  final auj = aujourdhui ?? DateTime.now();
  if (a['store'] != true) return null; // pas encore en magasin (semaine suivante) ou en ligne seulement
  final cat = ((a['keyfacts'] as Map?)?['analyticsCategory'] ?? a['category'] ?? '').toString();
  if (RegExp(r'fleurs|plantes|textile|bricolage', caseSensitive: false).hasMatch(cat)) return null;
  final pr = a['price'] as Map?;
  final prix = (pr?['price'] as num?)?.toDouble() ?? 0;
  final fin = jourDe(a['storeEndDate']);
  if (prix <= 0 || fin == null || fin.isBefore(DateTime(auj.year, auj.month, auj.day))) return null;
  final base = ((pr?['basePrice'] as Map?)?['text'] ?? '').toString().replaceAll('\u00a0', ' ').trim();
  if (plusieursProduits(base) || RegExp(r'^\d+ x ').hasMatch(base) || base.contains('plusieurs')) return null;
  final nom = (a['fullTitle'] ?? a['title'] ?? '').toString();
  if (nom.isEmpty) return null;
  return Offre(nom.length > 90 ? nom.substring(0, 90) : nom, prix, paquet: base, fin: fin, url: urlAbsolue(_siteBe, a['canonicalUrl'] ?? a['url']));
}

Map<String, Offre> _offresDePageBe(String html) {
  final out = <String, Offre>{};
  for (final a in articlesLidl(html)) {
    final o = offreLidlBE(a);
    if (o != null) out[(a['productId'] ?? a['canonicalUrl'] ?? a['title']).toString()] = o;
  }
  return out;
}

/// Offres Lidl Belgique de la semaine (lidl.be, pages publiques). Lève [Blocage] si le site refuse.
Future<List<Offre>> offresLidlBE({Telecharger? dl}) async {
  final get = dl ?? telechargerTexte;
  final accueil = await get('$_siteBe/');
  // « actions-cette-semaine » et « promotions-cette-semaine » sont la même page (même identifiant) : une seule lecture
  final parId = {for (final m in _rayonsBe.allMatches(accueil)) m.group(0)!.split('/').last: m.group(0)!};
  final pages = parId.values.toList();
  if (pages.isEmpty) throw StateError("Pages d'offres introuvables : le site Lidl Belgique a sans doute changé.");
  final vus = <String, Offre>{};
  for (final p in pages) {
    try {
      for (final e in (await compute(_offresDePageBe, await get('$_siteBe$p'))).entries) {
        vus[e.key] = e.value;
      }
    } on Blocage {
      rethrow;
    } catch (_) {/* page ignorée */}
  }
  return vus.values.toList();
}

/// Toutes les offres Lidl de la semaine. Lève [Blocage] si le site refuse.
Future<List<Offre>> offresLidl({Telecharger? dl}) async {
  final get = dl ?? telechargerTexte;
  final accueil = await get('$_site/');
  final pages = _rayons.allMatches(accueil).map((m) => m.group(0)!).toSet().take(16).toList();
  if (pages.isEmpty) throw StateError("Pages d'offres introuvables : le site Lidl a sans doute changé.");
  final vus = <String, Offre>{};
  for (final p in pages) {
    try {
      // l'analyse de la page se fait hors de l'écran (isolate) pour ne pas figer l'application
      for (final e in (await compute(_offresDePage, await get('$_site$p'))).entries) {
        vus[e.key] = e.value;
      }
    } on Blocage {
      rethrow;
    } catch (_) {/* page ignorée */}
  }
  return vus.values.toList();
}

/// Analyse d'une page Lidl (exécutée hors du fil de l'interface) : identifiant -> offre.
Map<String, Offre> _offresDePage(String html) {
  final out = <String, Offre>{};
  for (final a in articlesLidl(html)) {
    final o = offreLidl(a);
    if (o != null) out[(a['productId'] ?? a['canonicalUrl'] ?? a['title']).toString()] = o;
  }
  return out;
}
