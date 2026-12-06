import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/sources/repli_curl.dart';
import 'package:panieco/sources/reseau.dart';
import 'package:panieco/sources/reseau_base.dart';

void main() {
  late List<List<String>> appels;
  setUp(() {
    appels = [];
    surWindows = true;
  });
  tearDown(() => lanceurCommande = (c, a) => Process.run(c, a));

  void faux(int code, {String corps = 'bonjour', int sortie = 0, String err = ''}) {
    lanceurCommande = (cmd, args) async {
      appels.add([cmd, ...args]);
      File(args[args.indexOf('--output') + 1]).writeAsStringSync(corps);
      return ProcessResult(1, sortie, '$code', err);
    };
  }

  test('erreurCertificat reconnaît le refus de certificat', () {
    expect(erreurCertificat(const HandshakeException('x')), isTrue);
    expect(erreurCertificat(Exception('CERTIFICATE_VERIFY_FAILED: self signed certificate')), isTrue);
    expect(erreurCertificat(const SocketException('hors ligne')), isFalse);
  });

  test('repli curl : octets reçus, la vérification des certificats reste active', () async {
    faux(200, corps: 'données');
    expect(utf8.decode(await octetsViaCurl('https://exemple.fr/x', agent: 'Panieco', accept: 'text/html')), 'données');
    final a = appels.single;
    expect(a.first, 'curl.exe');
    expect(a, isNot(contains('--insecure')));
    expect(a, isNot(contains('-k')));
    expect(a, containsAll(['--location', 'https://exemple.fr/x']));
  });

  test('repli curl : 403 et 429 = blocage, autre code = erreur', () async {
    faux(403);
    await expectLater(octetsViaCurl('https://e.fr'), throwsA(isA<Blocage>()));
    faux(429);
    await expectLater(octetsViaCurl('https://e.fr'), throwsA(isA<Blocage>()));
    faux(500);
    await expectLater(octetsViaCurl('https://e.fr'), throwsA(isA<HttpException>()));
  });

  test('repli curl : échec de curl signalé avec son message', () async {
    faux(0, sortie: 60, err: 'curl: (60) SSL certificate problem');
    await expectLater(octetsViaCurl('https://e.fr'), throwsA(predicate((e) => e.toString().contains('SSL certificate'))));
  });

  test('curl.exe introuvable : erreur de certificat claire', () async {
    lanceurCommande = (c, a) async => throw const ProcessException('curl.exe', []);
    await expectLater(octetsViaCurl('https://e.fr'), throwsA(isA<HandshakeException>()));
  });

  test('de bout en bout : certificat inconnu (auto-signé) → repli curl sur Windows, refus ailleurs', () async {
    HttpOverrides.global = null;
    final d = await Directory.systemTemp.createTemp('cert');
    // openssl n'est pas installé partout (absent d'un PC Windows ordinaire) : on saute alors ce test
    try {
      await Process.run('openssl', ['version']);
    } on ProcessException {
      markTestSkipped('openssl absent');
      return;
    }
    final r = await Process.run('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1', '-subj', '/CN=localhost', '-keyout', '${d.path}/k.pem', '-out', '${d.path}/c.pem']);
    expect(r.exitCode, 0);
    final ctx = SecurityContext()
      ..useCertificateChain('${d.path}/c.pem')
      ..usePrivateKey('${d.path}/k.pem');
    final srv = await HttpServer.bindSecure('127.0.0.1', 0, ctx);
    srv.listen((q) {
      q.response.write('promos');
      q.response.close();
    });
    final url = 'https://127.0.0.1:${srv.port}/x';
    // hors Windows : le refus de certificat n'est PAS contourné
    surWindows = false;
    await expectLater(telechargerTexte(url), throwsA(isA<HandshakeException>()));
    // sur Windows : repli curl (simulé), la vérification de Dart n'est pas désactivée
    surWindows = true;
    faux(200, corps: 'promos via curl');
    expect(await telechargerTexte(url), 'promos via curl');
    expect(appels.single.first, 'curl.exe');
    await srv.close(force: true);
    await d.delete(recursive: true);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
