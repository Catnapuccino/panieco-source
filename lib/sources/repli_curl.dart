import 'dart:io';

import 'reseau_base.dart';

/// Indique si l'on est sur Windows (modifiable par les tests).
bool surWindows = Platform.isWindows;

/// Lance une commande (remplaçable par les tests).
Future<ProcessResult> Function(String, List<String>) lanceurCommande = (cmd, args) => Process.run(cmd, args);

/// Vrai si l'erreur vient de la vérification d'un certificat HTTPS (typiquement un antivirus ou un pare-feu
/// qui inspecte le trafic avec son propre certificat, que Dart ne connaît pas).
bool erreurCertificat(Object e) => e is HandshakeException || e is TlsException || e.toString().contains('CERTIFICATE_VERIFY_FAILED');

/// Repli Windows : refait la requête avec curl.exe (livré avec Windows 10/11). Il utilise le magasin de certificats
/// de Windows (Schannel), qui contient celui de l'antivirus. La vérification des certificats reste ACTIVE.
/// Écrit le corps dans [dest] si fourni ; renvoie le code HTTP.
Future<int> curlVers(String url, File dest, {String agent = 'Panieco', String? accept, int delai = 60}) async {
  final args = ['--silent', '--show-error', '--location', '--max-time', '$delai', '--user-agent', agent, if (accept != null) ...['--header', 'Accept: $accept', '--header', 'Accept-Language: fr-BE,fr'], '--output', dest.path, '--write-out', '%{http_code}', url];
  ProcessResult r;
  try {
    r = await lanceurCommande('curl.exe', args);
  } on ProcessException {
    throw const HandshakeException('Certificat refusé et curl.exe est introuvable.');
  }
  final code = int.tryParse(r.stdout.toString().trim()) ?? 0;
  if (r.exitCode != 0 || code == 0) {
    final err = r.stderr.toString().trim();
    throw HttpException(err.isEmpty ? 'Échec du téléchargement (curl ${r.exitCode}).' : err);
  }
  return code;
}

/// Télécharge [url] via curl.exe et renvoie les octets (échoue comme le chemin normal : Blocage, HttpException).
Future<List<int>> octetsViaCurl(String url, {String agent = 'Panieco', String? accept}) async {
  final tmp = File('${Directory.systemTemp.path}${Platform.pathSeparator}panieco-curl-${DateTime.now().microsecondsSinceEpoch}.tmp');
  try {
    final code = await curlVers(url, tmp, agent: agent, accept: accept);
    if (code == 403 || code == 429) throw Blocage('accès refusé (HTTP $code)');
    if (code != 200) throw HttpException('HTTP $code');
    return await tmp.readAsBytes();
  } finally {
    if (await tmp.exists()) await tmp.delete();
  }
}
