import 'package:flutter/foundation.dart';
import 'store.dart';

class ResultatSync {
  final bool ok;
  final String message;
  const ResultatSync(this.ok, this.message);
}

Future<String?> monAdresseTailscale() async => '100.101.12.7'; // démo web seulement
Future<void> demarrerServeurFoyer(Store s) async {}
Future<ResultatSync> synchroniser(Store s, {bool? demander}) async => const ResultatSync(false, 'Synchronisation indisponible ici.');
String nouveauCode() => 'DEMO42';
Future<void> arreterServeurFoyer() async {}
final ValueNotifier<String> etatSync = ValueNotifier('');
final ValueNotifier<DateTime?> derniereSync = ValueNotifier(null);
void lancerSynchroAuto(Store s, {int port = 8787, Duration delai = const Duration(milliseconds: 300), Duration reprise = const Duration(seconds: 20)}) {}
void arreterSynchroAuto() {}
