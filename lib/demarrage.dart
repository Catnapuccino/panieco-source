import 'dart:async';
import 'dart:io' show InternetAddress;
import 'package:flutter/foundation.dart';

class Source {
  final String nom;
  final Future<void> Function() maj;
  const Source(this.nom, this.maj);
}

enum EtatMaj { enCours, terminee, partielle, horsLigne }

class ResultatMaj {
  final EtatMaj etat;
  final String message;
  /// Sources encore en cours quand la limite est atteinte : (nom, travail) — elles continuent en arrière-plan.
  final List<(String, Future<void>)> enAttente;
  const ResultatMaj(this.etat, this.message, {this.enAttente = const []});
}

/// Mise à jour automatique au démarrage.
/// - hors ligne : détecté d'emblée, on ouvre l'app avec les données locales ;
/// - source lente (> limite) : on la nomme et on ouvre quand même ;
/// - tout fini : message « Mise à jour terminée ».
class Demarrage {
  static const limite = Duration(seconds: 15);

  static Future<bool> enLigne() async {
    if (kIsWeb) return true;
    try {
      final r = await InternetAddress.lookup('example.com').timeout(const Duration(seconds: 4));
      return r.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<ResultatMaj> lancer(List<Source> sources, {Duration limite = limite, Future<bool> Function()? testLigne}) async {
    if (!await (testLigne ?? enLigne)()) {
      return const ResultatMaj(EtatMaj.horsLigne, 'Vous êtes hors ligne : prix non mis à jour.');
    }
    final lentes = <(String, Future<void>)>[];
    final fin = DateTime.now().add(limite);
    await Future.wait(sources.map((s) async {
      final reste = fin.difference(DateTime.now());
      final travail = s.maj();
      try {
        await travail.timeout(reste.isNegative ? Duration.zero : reste);
      } on TimeoutException {
        lentes.add((s.nom, travail.catchError((_) {})));
      } catch (_) {
        // erreur franche (accès refusé, site changé…) : on n'attend pas, la source sera réessayée plus tard
        lentes.add((s.nom, Future.value()));
      }
    }));
    if (lentes.isEmpty) return const ResultatMaj(EtatMaj.terminee, 'Mise à jour terminée.');
    final enCours = lentes.where((e) => true).map((e) => e.$1).join(', ');
    return ResultatMaj(EtatMaj.partielle, '$enCours : encore en cours de mise à jour…', enAttente: lentes);
  }
}
