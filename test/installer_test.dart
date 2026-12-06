import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/installer.dart';
import 'package:panieco/maj_ecran.dart';
import 'package:panieco/miseajour.dart';
import 'package:panieco/theme.dart';

void main() {
  test('lireRelease : taille, empreinte et fichier direct', () {
    const j = '{"tag_name":"v1.8.0","html_url":"https://p","assets":[{"name":"Panieco.apk","browser_download_url":"https://dl/apk","size":1234,"digest":"sha256:ABCD"}]}';
    final v = lireRelease(j, '1.7.0', 'android')!;
    expect(v.taille, 1234);
    expect(v.empreinte, 'abcd');
    expect(v.direct, isTrue);
    final sans = lireRelease('{"tag_name":"v1.8.0","html_url":"https://p","assets":[]}', '1.7.0', 'android')!;
    expect(sans.direct, isFalse);
    expect(sans.lien, 'https://p');
  });

  group('verifierFichier', () {
    late Directory d;
    late File f;
    setUp(() async {
      d = await Directory.systemTemp.createTemp('maj');
      f = File('${d.path}/x.bin')..writeAsBytesSync([1, 2, 3, 4]);
    });
    tearDown(() => d.delete(recursive: true));

    test('taille et empreinte correctes', () async {
      final h = sha256.convert([1, 2, 3, 4]).toString();
      await verifierFichier(f, VersionDispo('1.8.0', 'u', '', taille: 4, empreinte: h));
    });
    test('taille inconnue acceptée', () async {
      await verifierFichier(f, const VersionDispo('1.8.0', 'u', ''));
    });
    test('mauvaise taille refusée', () async {
      expect(verifierFichier(f, const VersionDispo('1.8.0', 'u', '', taille: 5)), throwsA(isA<ErreurMaj>()));
    });
    test('mauvaise empreinte refusée', () async {
      expect(verifierFichier(f, const VersionDispo('1.8.0', 'u', '', empreinte: 'deadbeef')), throwsA(isA<ErreurMaj>()));
    });
    test('fichier vide refusé', () async {
      f.writeAsBytesSync([]);
      expect(verifierFichier(f, const VersionDispo('1.8.0', 'u', '')), throwsA(isA<ErreurMaj>()));
    });
  });

  test('script Windows : attend l\'app, vérifie l\'exe, ne supprime pas le dossier, échappe les apostrophes', () {
    final s = scriptWindows(zip: r"C:\Temp\p'.zip", dossierApp: r'C:\Panieco', exe: 'Panieco.exe', pid: 4242, temp: r'C:\Temp');
    expect(s, contains('Wait-Process -Id 4242'));
    expect(s, contains("p''.zip"));
    expect(s, contains('Test-Path -LiteralPath (Join-Path \$src \'Panieco.exe\')'));
    expect(s, contains("Start-Process -FilePath (Join-Path 'C:\\Panieco' 'Panieco.exe')"));
    expect(s, isNot(contains('-Recurse -Force\nStart')));
    expect(RegExp(r"Remove-Item -LiteralPath '?C:\\Panieco").hasMatch(s), isFalse);
  });

  test('téléchargement réel depuis un petit serveur local, avec progression', () async {
    HttpOverrides.global = null; // le banc de test remplace sinon toute requête par un 400
    final srv = await HttpServer.bind('127.0.0.1', 0);
    final data = List<int>.generate(200000, (i) => i % 251);
    srv.listen((r) {
      r.response.headers.contentLength = data.length;
      r.response.add(data);
      r.response.close();
    });
    final d = await Directory.systemTemp.createTemp('dl');
    final f = File('${d.path}/a.apk');
    var dernier = 0.0;
    await telechargerVers('http://127.0.0.1:${srv.port}/a', f, (r, t) => dernier = r / t);
    expect(dernier, 1.0);
    await verifierFichier(f, VersionDispo('1', 'u', '', taille: data.length, empreinte: sha256.convert(data).toString()));
    await srv.close(force: true);
    await d.delete(recursive: true);
  });

  testWidgets('autorisation Android : explication, bouton paramètres, reprise au retour', (t) async {
    var essais = 0, ouvert = 0;
    await t.pumpWidget(MaterialApp(theme: panieThemeData(), home: EcranMiseAJour(
      v: const VersionDispo('1.8.0', 'u', '', direct: true),
      ouvrirParametres: () async => ouvert++,
      installer: (v, etat) async {
        if (essais++ == 0) throw const ErreurMaj('Autorisez Panieco.', autorisation: true);
      },
    )));
    await t.pump();
    await t.pump();
    expect(find.byKey(const Key('maj-parametres')), findsOneWidget);
    expect(find.byKey(const Key('maj-reessayer')), findsNothing);
    await t.tap(find.byKey(const Key('maj-parametres')));
    expect(ouvert, 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump();
    expect(essais, 2);
    expect(find.textContaining('Terminé'), findsOneWidget);
  });

  group('écran de mise à jour', () {
    const v = VersionDispo('1.8.0', 'https://dl', '', direct: true);

    testWidgets('progression puis fin', (t) async {
      await t.pumpWidget(MaterialApp(theme: panieThemeData(), home: EcranMiseAJour(v: v, installer: (v, etat) async {
        etat(.4, 'Téléchargement… 40 %');
      })));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Terminé'), findsOneWidget);
      expect(find.byKey(const Key('maj-fermer')), findsOneWidget);
    });

    testWidgets('erreur puis nouvel essai réussi', (t) async {
      var n = 0;
      await t.pumpWidget(MaterialApp(theme: panieThemeData(), home: EcranMiseAJour(v: v, installer: (v, etat) async {
        if (n++ == 0) throw const ErreurMaj('Pas de connexion.');
      })));
      await t.pump();
      await t.pump();
      expect(find.byKey(const Key('maj-erreur')), findsOneWidget);
      await t.tap(find.byKey(const Key('maj-reessayer')));
      await t.pump();
      await t.pump();
      expect(find.byKey(const Key('maj-erreur')), findsNothing);
      expect(find.textContaining('Terminé'), findsOneWidget);
    });
  });
}
