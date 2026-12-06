import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

import 'sources/reseau.dart';
import 'store.dart';

/// Dépôt GitHub des versions, au format « proprietaire/depot ». Vide = vérification désactivée.
/// À renseigner une fois le dépôt créé (voir GUIDE-MISE-A-JOUR.md).
const depotGithub = 'Catnapuccino/panieco';

class VersionDispo {
  final String version;
  final String lien; // fichier à télécharger (APK ou exe), sinon page de la release
  final String notes;
  final int taille; // octets annoncés par GitHub (0 = inconnu)
  final String empreinte; // sha256 en hexadécimal annoncé par GitHub ('' = inconnu)
  final bool direct; // true : [lien] est bien un fichier à installer (sinon simple page web)
  const VersionDispo(this.version, this.lien, this.notes, {this.taille = 0, this.empreinte = '', this.direct = false});
}

/// Compare « 1.10.0 » à « 1.9.2 » numériquement ; ignore un « v » initial et un suffixe « +build ».
int comparerVersions(String a, String b) {
  List<int> p(String v) => v.replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('.').map((x) => int.tryParse(x) ?? 0).toList();
  final x = p(a), y = p(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d.sign;
  }
  return 0;
}

/// Lit la réponse de « releases/latest » ; renvoie la version si elle est plus récente que [actuelle].
/// [plateforme] : 'android' (fichier .apk) ou 'windows' (fichier .exe ou .zip).
VersionDispo? lireRelease(String json, String actuelle, String plateforme) {
  final m = jsonDecode(json);
  if (m is! Map) return null;
  final tag = (m['tag_name'] ?? '').toString();
  if (tag.isEmpty || comparerVersions(tag, actuelle) <= 0) return null;
  final ext = plateforme == 'android' ? ['.apk'] : ['.exe', '.zip', '.msix'];
  var lien = (m['html_url'] ?? '').toString();
  var taille = 0, empreinte = '', direct = false;
  for (final a in (m['assets'] as List? ?? const [])) {
    final nom = (a['name'] ?? '').toString().toLowerCase();
    if (ext.any(nom.endsWith)) {
      lien = (a['browser_download_url'] ?? lien).toString();
      taille = (a['size'] is int) ? a['size'] as int : 0;
      final d = (a['digest'] ?? '').toString();
      if (d.startsWith('sha256:')) empreinte = d.substring(7).toLowerCase();
      direct = true;
      break;
    }
  }
  if (lien.isEmpty) return null;
  return VersionDispo(tag.replaceFirst(RegExp(r'^[vV]'), ''), lien, (m['body'] ?? '').toString(), taille: taille, empreinte: empreinte, direct: direct);
}

/// Vérifie au plus une fois par jour. Ne touche jamais aux données de l'utilisateur.
Future<VersionDispo?> verifierMiseAJour(Store s, String actuelle, {String depot = depotGithub, Telecharger? telecharger, bool force = false}) async {
  if (depot.isEmpty || kIsWeb) return null;
  final dernier = DateTime.tryParse(s.prefs?.getString('maj_appli_verifiee') ?? '');
  if (!force && dernier != null && DateTime.now().difference(dernier).inHours < 20) return null;
  try {
    final corps = await (telecharger ?? telechargerTexte)('https://api.github.com/repos/$depot/releases/latest');
    await s.prefs?.setString('maj_appli_verifiee', DateTime.now().toIso8601String());
    return lireRelease(corps, actuelle, Platform.isAndroid ? 'android' : 'windows');
  } catch (_) {
    return null; // hors ligne ou dépôt absent : silencieux
  }
}

/// Vérification manuelle (bouton dans Réglages) : toujours faite, et on distingue « à jour » de « impossible de vérifier ».
class ResultatVerif {
  final VersionDispo? dispo;
  final bool erreur;
  const ResultatVerif(this.dispo, this.erreur);
}

Future<ResultatVerif> verifierMaintenant(Store s, String actuelle, {String depot = depotGithub, Telecharger? telecharger}) async {
  if (depot.isEmpty || kIsWeb) return const ResultatVerif(null, true);
  try {
    final corps = await (telecharger ?? telechargerTexte)('https://api.github.com/repos/$depot/releases/latest');
    await s.prefs?.setString('maj_appli_verifiee', DateTime.now().toIso8601String());
    return ResultatVerif(lireRelease(corps, actuelle, Platform.isAndroid ? 'android' : 'windows'), false);
  } catch (_) {
    return const ResultatVerif(null, true);
  }
}

Future<void> ouvrirMiseAJour(VersionDispo v) => launchUrl(Uri.parse(v.lien), mode: LaunchMode.externalApplication);
