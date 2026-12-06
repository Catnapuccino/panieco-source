import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'repli_curl.dart';
import 'reseau_base.dart';
export 'reseau_base.dart';

DateTime _derniere = DateTime.fromMillisecondsSinceEpoch(0);

/// Téléchargement « doux » : un à la fois, 3 s d'écart, aucun contournement.
/// En cas de blocage (403, 429, captcha) la source est abandonnée.
Future<String> telechargerTexte(String url) async {
  try {
    return await _texteDart(url);
  } catch (e) {
    if (!surWindows || !erreurCertificat(e)) rethrow;
    final corps = utf8.decode(await octetsViaCurl(url, agent: 'Panieco/0.5 (comparateur de courses; usage personnel)', accept: 'text/html,application/json'), allowMalformed: true);
    if (RegExp(r'captcha-delivery|g-recaptcha-response|cf-challenge-running', caseSensitive: false).hasMatch(corps)) throw Blocage('captcha demandé');
    return corps;
  }
}

Future<String> _texteDart(String url) async {
  final attente = _derniere.add(const Duration(seconds: 3)).difference(DateTime.now());
  if (attente > Duration.zero) await Future.delayed(attente);
  _derniere = DateTime.now();
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await c.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 30));
    req.headers.set('User-Agent', 'Panieco/0.5 (comparateur de courses; usage personnel)');
    req.headers.set('Accept', 'text/html,application/json');
    req.headers.set('Accept-Language', 'fr-BE,fr'); // lidl.be répond en néerlandais sans langue demandée
    final rep = await req.close().timeout(const Duration(seconds: 45));
    if (rep.statusCode == 403 || rep.statusCode == 429) throw Blocage('accès refusé (HTTP ${rep.statusCode})');
    if (rep.statusCode != 200) throw HttpException('HTTP ${rep.statusCode}');
    final corps = await rep.transform(utf8.decoder).join();
    if (RegExp(r'captcha-delivery|g-recaptcha-response|cf-challenge-running', caseSensitive: false).hasMatch(corps)) throw Blocage('captcha demandé');
    return corps;
  } finally {
    c.close();
  }
}

/// Télécharge un fichier (tuile de carte, image) : un User-Agent clair, aucune donnée personnelle.
Future<List<int>> telechargerOctets(String url) async {
  try {
    return await _octetsDart(url);
  } catch (e) {
    if (!surWindows || !erreurCertificat(e)) rethrow;
    return octetsViaCurl(url, agent: 'Panieco/1.5 (liste de courses; usage personnel)');
  }
}

Future<List<int>> _octetsDart(String url) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await c.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 20));
    req.headers.set('User-Agent', 'Panieco/1.5 (liste de courses; usage personnel)');
    final rep = await req.close().timeout(const Duration(seconds: 30));
    if (rep.statusCode != 200) throw HttpException('HTTP ${rep.statusCode}');
    final b = BytesBuilder();
    await for (final x in rep) {
      b.add(x);
    }
    return b.takeBytes();
  } finally {
    c.close();
  }
}
