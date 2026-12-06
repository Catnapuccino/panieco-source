import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'offre.dart';
import 'reseau.dart';

const _page = 'https://www.aldi.fr/offres-et-bons-plans.html';
const _pageBe = 'https://www.aldi.be/fr/offres.html';

/// Les données des offres sont incluses dans la page (bloc __NEXT_DATA__).
List<Map<String, dynamic>> articlesAldi(String html) {
  final bloc = RegExp(r'<script id="__NEXT_DATA__"[^>]*>([\s\S]*?)</script>').firstMatch(html);
  if (bloc == null) return [];
  final out = <Map<String, dynamic>>[];
  void visiter(dynamic n) {
    if (n is Map) {
      n.forEach((k, v) {
        if (k == 'apiData' && v is String) {
          for (final e in jsonDecode(v) as List) {
            if (e is List && e.first.toString().startsWith('OFFER')) {
              final map = (e[1]?['res']?['algoliaDataMap'] as Map?)?.values ?? [];
              for (final x in map) {
                if (x is Map<String, dynamic>) out.add(x);
              }
            }
          }
        } else {
          visiter(v);
        }
      });
    } else if (n is List) {
      n.forEach(visiter);
    }
  }

  visiter(jsonDecode(bloc.group(1)!));
  return out;
}

Offre? offreAldi(Map<String, dynamic> a, {DateTime? aujourdhui, String ville = '', bool belgique = false}) {
  final auj = aujourdhui ?? DateTime.now();
  final o = a['currentPrice'] as Map?;
  final prix = (o?['priceValue'] as num?)?.toDouble() ?? 0;
  if (prix <= 0 || o?['validUntil'] == null || a['isAvailable'] == false) return null;
  final fin = jourDe(o!['validUntil']);
  if (fin == null || fin.isBefore(DateTime(auj.year, auj.month, auj.day))) return null;
  // offre valable dans toute la France, sauf magasins cités (« sauf à <ville> »)
  final v = ville.split(RegExp(r'[\s-]')).first;
  if (v.length > 2 && RegExp('sauf[^.]*$v', caseSensitive: false).hasMatch((a['longDescription'] ?? '').toString())) return null;
  if (plusieursProduits('${jsonEncode(o['priceTagLabels'] ?? {})} ${a['shortDescription'] ?? ''}')) return null;
  final marque = (a['brandName'] ?? '').toString();
  var lib = '${a['name']}${marque.isEmpty ? '' : ' $marque'}';
  if (lib.length > 90) lib = lib.substring(0, 90);
  return Offre(lib, prix, paquet: (a['salesUnit'] ?? '').toString(), fin: fin, url: urlAbsolue(belgique ? 'https://www.aldi.be' : 'https://www.aldi.fr', a['productUrl'] ?? a['url']));
}

List<Offre> _offresDePageAldi((String, String, bool) e) {
  final articles = articlesAldi(e.$1);
  return [for (final a in articles) if (offreAldi(a, ville: e.$2, belgique: e.$3) != null) offreAldi(a, ville: e.$2, belgique: e.$3)!];
}

Future<List<Offre>> offresAldi({Telecharger? dl, String ville = '', bool belgique = false}) async {
  final html = await (dl ?? telechargerTexte)(belgique ? _pageBe : _page);
  final offres = await compute(_offresDePageAldi, (html, ville, belgique));
  if (offres.isEmpty && articlesAldi(html).isEmpty) throw StateError('Offres introuvables : le site Aldi a sans doute changé.');
  return offres;
}
