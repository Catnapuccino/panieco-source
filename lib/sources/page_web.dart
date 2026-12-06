import 'dart:convert';
import 'aldi.dart';
import 'lidl.dart';
import 'offre.dart';

/// Extrait des offres « produit + prix » d'une page web quelconque : données structurées (schema.org) d'abord,
/// sinon texte visible contenant des prix en euros. Aucun contournement : la page doit être publique.
List<Offre> offresDepuisPage(String html, {String? source}) {
  String? lien(Object? v) => source == null ? null : urlAbsolue(source, v);
  final out = <Offre>[];
  // 1) JSON-LD
  for (final m in RegExp(r'<script[^>]*application/ld\+json[^>]*>([\s\S]*?)</script>').allMatches(html)) {
    try {
      void visiter(dynamic n) {
        if (n is List) {
          n.forEach(visiter);
        } else if (n is Map) {
          final nom = n['name'];
          final offre = n['offers'];
          final o = offre is List && offre.isNotEmpty ? offre.first : offre;
          if (nom is String && o is Map && o['price'] != null) {
            final v = double.tryParse(o['price'].toString().replaceAll(',', '.'));
            if (v != null && v > 0) out.add(Offre(nom.trim(), v, fin: jourDe(o['priceValidUntil']), debut: jourDe(o['validFrom']), url: lien(o['url'] ?? n['url']) ?? lien(source)));
          }
          n.values.forEach(visiter);
        }
      }
      visiter(jsonDecode(m.group(1)!));
    } catch (_) {}
  }
  if (out.isNotEmpty) return out;
  // 2) texte visible : « Libellé … 1,99 € »
  final texte = decoderHtml(html
      .replaceAll(RegExp(r'<(script|style)[\s\S]*?</\1>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<(br|/p|/div|/li|/h\d|/tr|/article)[^>]*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), ' '));
  final vus = <String>{};
  // prix « 1,99 € », « 1€99 », « 1.99€ » ; un prix au kg / au litre (« 5,99 €/kg », « le kg ») n'est pas le prix du produit
  final prix = RegExp(r'(\d{1,3})\s*(?:[.,]\s*|€\s*)(\d{2})\s*€?');
  final auKg = RegExp(r'/\s*(kg|l|litre|100)|\b(le|au|par)\s+(kg|litre|l)\b|€\s*/|\bkg\b', caseSensitive: false);
  String? precedent; // dernière ligne qui ressemble à un nom de produit (le prix est souvent sur la ligne suivante)
  void ajouter(String nom, double v) {
    if (v <= 0 || v > 200) return;
    final n = nom.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (n.length >= 3 && vus.add('$n|$v')) out.add(Offre(n, v, url: lien(source)));
  }
  for (final l in texte.split(RegExp(r'\r?\n'))) {
    final ligne = l.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (ligne.isEmpty) continue;
    final m = RegExp(r'^(.{4,90}?)\s+(\d{1,3}(?:[.,]\d{2}|€\d{2}))\s*€?(?!\s*/)').firstMatch(ligne);
    if (m != null && ligne.contains('€') && !auKg.hasMatch(ligne.substring(m.start + m.group(1)!.length))) {
      ajouter(m.group(1)!, double.tryParse(m.group(2)!.replaceAll(',', '.').replaceAll('€', '.')) ?? 0);
      precedent = null;
      continue;
    }
    final seul = ligne.contains('€') ? prix.firstMatch(ligne) : null;
    if (seul != null && ligne.replaceFirst(seul.group(0)!, '').replaceAll(RegExp(r'[€\s\-–]'), '').length <= 12) {
      if (!auKg.hasMatch(ligne) && precedent != null) {
        ajouter(precedent, double.parse('${seul.group(1)}.${seul.group(2)}'));
        precedent = null;
      }
      continue;
    }
    if (!ligne.contains('€') && ligne.length >= 4 && ligne.length <= 90 && RegExp(r'[A-Za-zÀ-ÿ]{3}').hasMatch(ligne)) precedent = ligne;
  }
  return out;
}

/// Lit une page d'offres en réutilisant, selon le site, les lecteurs dédiés (Lidl, Aldi, France et Belgique) ; sinon, lecture générique.
List<Offre> offresDepuisSite(String url, String html) {
  final h = (Uri.tryParse(url)?.host ?? '').toLowerCase();
  List<Offre> dedie = [];
  try {
    if (h.contains('lidl.')) {
      final be = h.endsWith('.be');
      dedie = [for (final a in articlesLidl(html)) if ((be ? offreLidlBE(a) : offreLidl(a)) != null) (be ? offreLidlBE(a) : offreLidl(a))!];
    } else if (h.contains('aldi.')) {
      dedie = [for (final a in articlesAldi(html)) if (offreAldi(a, belgique: h.endsWith('.be')) != null) offreAldi(a, belgique: h.endsWith('.be'))!];
    }
  } catch (_) {}
  return dedie.isNotEmpty ? dedie : offresDepuisPage(html, source: url);
}
