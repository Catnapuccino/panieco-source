import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'demarrage.dart';
import 'miseajour.dart';
import 'alertes.dart';
import 'reglages.dart' show versionApp, chargerVersion;
import 'sources/sources.dart';
import 'sources/reseau_base.dart' show Telecharger;
import 'store.dart';

typedef Notifier = Future<bool> Function(String titre, String texte);

/// Travail quotidien de fond (Android) : actualise les prix, puis prévient des baisses et d'une nouvelle version.
/// Séparé de l'entrée native pour pouvoir être testé.
Future<int> executerTacheFond(Store s, Notifier notifier, {List<Source>? sources, Telecharger? telecharger, String? version}) async {
  var envoyees = 0;
  if (s.majAuto && s.majDue) {
    final r = await Demarrage.lancer(sources ?? [for (final src in sourcesPour(s)) Source(src.nom, () => src.actualiser(s))]);
    if (r.etat != EtatMaj.horsLigne) await s.marquerMaj();
  }
  if (await notifierBaisses(s, notifier: notifier) != null) envoyees++;
  final v = await verifierMiseAJour(s, version ?? versionApp, telecharger: telecharger);
  if (v != null && s.prefs?.getString('maj_notifiee') != v.version) {
    if (await notifier('Nouvelle version de Panieco', 'La version ${v.version} est disponible. Ouvrez Panieco > Réglages pour l’installer.')) {
      await s.prefs?.setString('maj_notifiee', v.version);
      envoyees++;
    }
  }
  return envoyees;
}

/// Point d'entrée lancé par Android (tâche quotidienne), sans écran.
@pragma('vm:entry-point')
Future<void> tacheFond() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  const canal = MethodChannel('fr.panieco/fond');
  try {
    await chargerVersion();
    final s = Store();
    await s.init();
    if (s.fondActif) {
      final n = await executerTacheFond(s, (t, x) async => await canal.invokeMethod<bool>('notifier', {'titre': t, 'texte': x}) ?? false);
      await s.prefs?.setString('fond_dernier', '${DateTime.now().toIso8601String()}|$n'); // visible dans Réglages › Alertes
    }
  } catch (_) {
    // silencieux : la tâche réessaiera demain
  } finally {
    await canal.invokeMethod('fini');
  }
}
