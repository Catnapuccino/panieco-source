import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'store.dart';

const portFoyer = 8787;

class ResultatSync {
  final bool ok;
  final String message;
  const ResultatSync(this.ok, this.message);
}

/// Code d'invitation lisible (sans 0/O, 1/I).
String nouveauCode() {
  const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(6, (_) => a[r.nextInt(a.length)]).join();
}

/// Adresse Tailscale de cet appareil (plage 100.64.0.0/10), si Tailscale est actif.
Future<String?> monAdresseTailscale() async {
  try {
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in i.addresses) {
        final p = a.address.split('.').map(int.parse).toList();
        if (p[0] == 100 && p[1] >= 64 && p[1] <= 127) return a.address;
      }
    }
  } catch (_) {}
  return null;
}

HttpServer? _serveur;
int _portServeur = portFoyer;

/// Écoute les autres appareils du foyer. Rien n'est ouvert hors foyer.
Future<void> demarrerServeurFoyer(Store s, {int port = portFoyer}) async {
  if (_serveur != null || !s.dansUnFoyer) return;
  try {
    _serveur = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _portServeur = port;
  } catch (_) {
    return;
  }
  _serveur!.listen((req) async {
    try {
      if (req.method == 'POST' && req.uri.path == '/sync') {
        final corps = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
        if (s.foyerCode.isEmpty || corps['code'] != s.foyerCode) {
          req.response.statusCode = 403;
        } else {
          final de = (corps['de'] as Map?) ?? {};
          // l'appareil qui nous contacte est ajouté tout seul : personne n'a à saisir son adresse
          final adr = req.connectionInfo?.remoteAddress.address;
          final port = de['port'] is int ? de['port'] as int : portFoyer;
          if (adr != null) await s.apprendreAdresse(port == portFoyer ? adr : '$adr:$port');
          await s.appliquer(corps['etat'] as Map<String, dynamic>, demander: s.foyerDemander);
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(s.etat()));
        }
      } else {
        req.response.statusCode = 404;
      }
    } catch (_) {
      req.response.statusCode = 400;
    }
    await req.response.close();
  });
}

Future<void> arreterServeurFoyer() async {
  await _serveur?.close(force: true);
  _serveur = null;
}

/// Synchronise avec chaque appareil du foyer : envoie son état, reçoit et fusionne le leur.
Future<ResultatSync> synchroniser(Store s, {int port = portFoyer, bool? demander}) async {
  if (!s.dansUnFoyer) return const ResultatSync(false, 'Pas de foyer.');
  var ok = 0;
  final echecs = <String>[];
  s.reperAjoutsHorsLigne();
  for (final pair in s.foyerPairs) {
    final hote = pair.contains(':') ? pair.split(':').first : pair;
    final p = pair.contains(':') ? int.parse(pair.split(':').last) : port;
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await c.postUrl(Uri.parse('http://$hote:$p/sync')).timeout(const Duration(seconds: 6));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'code': s.foyerCode, 'de': {'id': s.foyerId, 'port': _portServeur}, 'etat': s.etat()}));
      final rep = await req.close().timeout(const Duration(seconds: 15));
      if (rep.statusCode == 403) {
        echecs.add('$hote : code refusé');
      } else if (rep.statusCode == 200) {
        await s.appliquer(jsonDecode(await utf8.decoder.bind(rep).join()) as Map<String, dynamic>, demander: demander ?? s.foyerDemander);
        ok++;
      } else {
        echecs.add('$hote : erreur ${rep.statusCode}');
      }
    } catch (_) {
      echecs.add('$hote : injoignable (Tailscale actif ? appareil allumé ?)');
    } finally {
      c.close();
    }
  }
  if (ok > 0) await s.noterSynchroReussie();
  if (echecs.isEmpty) return ResultatSync(true, 'Foyer à jour.');
  return ResultatSync(ok > 0, echecs.join(' · '));
}

// ---------------------------------------------------------------- synchronisation automatique
/// « à jour », « envoi en attente (hors ligne) »… affiché dans la page Foyer.
final ValueNotifier<String> etatSync = ValueNotifier('');
final ValueNotifier<DateTime?> derniereSync = ValueNotifier(null);

String _empreinte(Store s) => jsonEncode(s.etat());

class _Auto with WidgetsBindingObserver {
  final Store s;
  final int port;
  final Duration delai, reprise;
  Timer? _debounce, _retry;
  String _dernier = '';
  bool _enCours = false;
  _Auto(this.s, this.port, this.delai, this.reprise) {
    _dernier = _empreinte(s);
    s.addListener(_change);
    WidgetsBinding.instance.addObserver(this);
  }

  void _change() {
    if (!s.dansUnFoyer || !s.foyerAuto || s.foyerPairs.isEmpty || _enCours) return;
    if (_empreinte(s) == _dernier) return;
    _debounce?.cancel();
    _debounce = Timer(delai, envoyer);
  }

  Future<void> envoyer() async {
    if (_enCours || !s.dansUnFoyer || s.foyerPairs.isEmpty) return;
    _enCours = true;
    try {
      final r = await synchroniser(s, port: port);
      _dernier = _empreinte(s);
      if (r.ok) {
        _retry?.cancel();
        _retry = null;
        etatSync.value = 'Foyer à jour';
        derniereSync.value = DateTime.now();
      } else {
        etatSync.value = 'Hors ligne : envoi en attente, nouvel essai automatique';
        _dernier = ''; // il reste à envoyer
        _retry ??= Timer.periodic(reprise, (_) => envoyer());
      }
    } finally {
      _enCours = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed && s.dansUnFoyer && s.foyerAuto) envoyer();
  }

  void arreter() {
    _debounce?.cancel();
    _retry?.cancel();
    s.removeListener(_change);
    WidgetsBinding.instance.removeObserver(this);
  }
}

_Auto? _auto;

/// Envoie les changements au foyer dès qu'ils ont lieu (≈ 0,3 s), et réessaie seul après une coupure.
void lancerSynchroAuto(Store s, {int port = portFoyer, Duration delai = const Duration(milliseconds: 300), Duration reprise = const Duration(seconds: 20)}) {
  _auto?.arreter();
  _auto = _Auto(s, port, delai, reprise);
}

void arreterSynchroAuto() {
  _auto?.arreter();
  _auto = null;
}
