import 'dart:async';
import 'dart:io' show File;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';

const adresseRapport = 'panieco.support@gmail.com';

/// Dernier problème rencontré (null = tout va bien). L'interface l'écoute pour proposer l'envoi du rapport.
final ValueNotifier<String?> dernierPlantage = ValueNotifier(null);
int _compte = 0;

/// Journal des erreurs (release comprise) : un fichier texte dans le dossier de l'application, limité à ~200 Ko.
Future<File?> _fichierJournal() async {
  if (kIsWeb) return null;
  try {
    return File('${(await getApplicationSupportDirectory()).path}/panieco-erreurs.log');
  } catch (_) {
    return null;
  }
}

Future<void> journaliser(Object erreur, StackTrace? pile) async {
  try {
    final f = await _fichierJournal();
    if (f == null) return;
    var ancien = f.existsSync() ? await f.readAsString() : '';
    if (ancien.length > 200000) ancien = ancien.substring(ancien.length - 100000);
    final ligne = '--- ${DateTime.now().toIso8601String()} ---\n$erreur\n${(pile?.toString() ?? '').split('\n').take(15).join('\n')}\n';
    await f.writeAsString(ancien + ligne);
  } catch (_) {}
}

/// Contenu du journal (les dernières lignes), ou un message s'il est vide.
Future<String> lireJournal() async {
  try {
    final f = await _fichierJournal();
    if (f == null || !f.existsSync()) return 'Aucune erreur enregistrée.';
    final t = await f.readAsString();
    return t.length > 6000 ? t.substring(t.length - 6000) : (t.isEmpty ? 'Aucune erreur enregistrée.' : t);
  } catch (e) {
    return 'Journal illisible ($e)';
  }
}

void signaler(Object erreur, StackTrace? pile) {
  journaliser(erreur, pile);
  _compte++;
  if (_compte > 20) return; // évite de répéter la même erreur en boucle
  final lignes = (pile?.toString() ?? '').split('\n').take(12).join('\n');
  dernierPlantage.value = '$erreur\n\n$lignes';
}

/// À appeler dans main() : capte les erreurs de l'interface et du code asynchrone.
void surveillerPlantages() {
  final ancien = FlutterError.onError;
  FlutterError.onError = (d) {
    ancien?.call(d);
    signaler(d.exception, d.stack);
  };
  PlatformDispatcher.instance.onError = (e, s) {
    signaler(e, s);
    return true;
  };
}

Future<void> envoyerRapport(String texte) async {
  final corps = 'Bonjour,\n\nPanieco a rencontré un problème. Rapport (aucune donnée personnelle) :\n\n$texte\n\nPlateforme : ${defaultTargetPlatform.name}\n';
  final uri = Uri(scheme: 'mailto', path: adresseRapport, query: 'subject=${Uri.encodeComponent('[Panieco] Rapport d’erreur')}&body=${Uri.encodeComponent(corps)}');
  await launchUrl(uri);
}

/// Bandeau discret en bas de l'écran : « Un problème est survenu — envoyer le rapport ».
class BandeauPlantage extends StatelessWidget {
  final Widget enfant;
  const BandeauPlantage({super.key, required this.enfant});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
        valueListenable: dernierPlantage,
        builder: (_, texte, __) => Stack(children: [
          Positioned.fill(child: enfant),
          if (texte != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 86,
              child: Material(
                color: C.cream,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    const Expanded(child: Text('Un problème est survenu. Voulez-vous envoyer le rapport ?', style: TextStyle(color: C.ink, fontSize: T.texte))),
                    TextButton(onPressed: () { envoyerRapport(texte); dernierPlantage.value = null; }, child: const Text('Envoyer')),
                    IconButton(onPressed: () => dernierPlantage.value = null, icon: const Icon(Icons.close, color: C.ink, size: 18)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
