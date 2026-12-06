import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'miseajour.dart';
import 'sources/repli_curl.dart';

/// Progression affichée à l'écran : [progres] entre 0 et 1 (null = indéterminé) et un texte court.
typedef EtatMaj = void Function(double? progres, String texte);

class ErreurMaj implements Exception {
  final String message;
  /// true : l'utilisateur doit d'abord faire un geste (ex. autoriser l'installation), pas de nouvel essai automatique.
  final bool autorisation;
  const ErreurMaj(this.message, {this.autorisation = false});
  @override
  String toString() => message;
}

/// Contrôle le fichier téléchargé : taille puis empreinte SHA-256 annoncées par GitHub (si elles existent).
Future<void> verifierFichier(File f, VersionDispo v) async {
  final taille = await f.length();
  if (taille == 0) throw const ErreurMaj('Le fichier téléchargé est vide.');
  if (v.taille > 0 && taille != v.taille) {
    throw ErreurMaj('Téléchargement incomplet ($taille octets reçus sur ${v.taille}).');
  }
  if (v.empreinte.isNotEmpty) {
    final h = (await sha256.bind(f.openRead()).first).toString();
    if (h != v.empreinte.toLowerCase()) throw const ErreurMaj('Le fichier est altéré (empreinte différente) : mise à jour annulée.');
  }
}

/// Télécharge [url] dans [dest] en signalant l'avancement (octets reçus, total ou -1).
Future<void> telechargerVers(String url, File dest, void Function(int recu, int total) progres) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.userAgentHeader, 'Panieco');
    final rep = await req.close();
    if (rep.statusCode != 200) throw ErreurMaj('Le serveur a répondu ${rep.statusCode}.');
    final total = rep.contentLength;
    var recu = 0;
    final sortie = dest.openWrite();
    try {
      await for (final bloc in rep.timeout(const Duration(seconds: 30))) {
        sortie.add(bloc);
        recu += bloc.length;
        progres(recu, total);
      }
    } finally {
      await sortie.close();
    }
  } on SocketException {
    throw const ErreurMaj('Pas de connexion pour télécharger la mise à jour.');
  } on HandshakeException {
    // un antivirus inspecte le HTTPS : on passe par curl.exe (magasin de certificats de Windows), certificats toujours vérifiés
    if (!surWindows) throw const ErreurMaj('Le certificat du serveur est refusé.');
    progres(0, -1);
    final code = await curlVers(url, dest, agent: 'Panieco', delai: 600);
    if (code != 200) throw ErreurMaj('Le serveur a répondu $code.');
  } on TimeoutException {
    throw const ErreurMaj('Le téléchargement est trop lent ou interrompu.');
  } finally {
    client.close(force: true);
  }
}

const _canal = MethodChannel('fr.panieco/installer');

/// Script PowerShell qui attend la fermeture de l'app, remplace ses fichiers par ceux du zip, puis la relance.
/// Il ne supprime rien dans le dossier de l'app (Tesseract, etc. restent en place) et n'écrase rien sans avoir vérifié
/// que le zip contient bien l'exécutable.
String scriptWindows({required String zip, required String dossierApp, required String exe, required int pid, required String temp}) {
  String q(String x) => "'${x.replaceAll("'", "''")}'";
  return '''
\$ErrorActionPreference = 'Stop'
\$journal = Join-Path ${q(temp)} 'maj-journal.txt'
try { Wait-Process -Id $pid -Timeout 60 -ErrorAction SilentlyContinue } catch {}
Start-Sleep -Seconds 1
try {
  \$tmp = Join-Path ${q(temp)} 'panieco-maj'
  if (Test-Path \$tmp) { Remove-Item -LiteralPath \$tmp -Recurse -Force }
  Expand-Archive -LiteralPath ${q(zip)} -DestinationPath \$tmp -Force
  \$src = \$tmp
  \$items = @(Get-ChildItem -LiteralPath \$tmp)
  if (\$items.Count -eq 1 -and \$items[0].PSIsContainer) { \$src = \$items[0].FullName }
  if (-not (Test-Path -LiteralPath (Join-Path \$src ${q(exe)}))) { throw 'Le zip ne contient pas ${exe.replaceAll("'", "")}.' }
  Copy-Item -Path (Join-Path \$src '*') -Destination ${q(dossierApp)} -Recurse -Force
  Remove-Item -LiteralPath \$tmp -Recurse -Force
  Remove-Item -LiteralPath ${q(zip)} -Force
  'OK ' + (Get-Date) | Out-File -LiteralPath \$journal
} catch {
  \$_.Exception.Message | Out-File -LiteralPath \$journal
}
Start-Process -FilePath (Join-Path ${q(dossierApp)} ${q(exe)})
''';
}

/// Ouvre directement la page Android « Installer des applications inconnues » de Panieco.
Future<void> ouvrirAutorisationInstallation() async {
  if (Platform.isAndroid) await _canal.invokeMethod('autoriser');
}

/// Télécharge puis installe la version [v]. Sur Android, lance l'installateur du système (un appui sur « Installer »
/// reste obligatoire). Sur Windows, remplace les fichiers puis relance l'app (le processus se termine).
Future<void> installerMiseAJour(VersionDispo v, EtatMaj etat) async {
  if (!v.direct) {
    await ouvrirMiseAJour(v);
    return;
  }
  final android = Platform.isAndroid;
  if (android) {
    final ok = await _canal.invokeMethod<bool>('peutInstaller') ?? false;
    if (!ok) {
      throw const ErreurMaj(
        'Pour installer la mise à jour, autorisez Panieco dans les paramètres Android : activez « Autoriser depuis cette source ». Ce n\'est à faire qu\'une fois.',
        autorisation: true,
      );
    }
  }
  final dossier = await getTemporaryDirectory();
  final f = File('${dossier.path}${Platform.pathSeparator}panieco-${v.version}${android ? '.apk' : '.zip'}');
  if (await f.exists()) await f.delete();
  etat(null, 'Connexion…');
  await telechargerVers(v.lien, f, (r, t) {
    final p = t > 0 ? (r / t).clamp(0.0, 1.0).toDouble() : null;
    etat(p, p == null ? 'Téléchargement…' : 'Téléchargement… ${(p * 100).round()} %');
  });
  etat(null, 'Vérification du fichier…');
  await verifierFichier(f, v);
  if (android) {
    final sur = await _canal.invokeMethod<bool>('verifierSignature', {'chemin': f.path}) ?? false;
    if (!sur) {
      await f.delete();
      throw const ErreurMaj('Ce fichier n\'est pas signé par le même éditeur que Panieco : installation refusée.');
    }
    etat(null, 'Appuyez sur « Installer » dans la fenêtre Android');
    await _canal.invokeMethod('installer', {'chemin': f.path});
    return;
  }
  etat(null, 'Installation… Panieco va redémarrer');
  final exe = Platform.resolvedExecutable;
  final script = File('${dossier.path}${Platform.pathSeparator}panieco-maj.ps1');
  await script.writeAsString('﻿${scriptWindows(zip: f.path, dossierApp: File(exe).parent.path, exe: File(exe).uri.pathSegments.last, pid: pid, temp: dossier.path)}', encoding: utf8);
  await Process.start('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', script.path], mode: ProcessStartMode.detached);
  await Future.delayed(const Duration(milliseconds: 600));
  exit(0);
}
