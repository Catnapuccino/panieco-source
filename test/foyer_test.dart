import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/foyer_io.dart';

Future<Store> appareil() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

void main() {
  test('la modification la plus récente gagne, la suppression aussi', () async {
    final a = await appareil(), b = await appareil();
    await a.ajouter('Lait', 'Laitiers & œufs');
    await a.ajouter('Pâtes', 'Épicerie');
    await b.appliquer(a.etat());
    expect(b.articles.length, 2);
    await Future.delayed(const Duration(milliseconds: 10));
    await b.basculer(b.articles.firstWhere((x) => x.nom == 'Lait')); // décoché chez B
    await a.retirer(a.articles.firstWhere((x) => x.nom == 'Pâtes')); // supprimé chez A
    await a.appliquer(b.etat());
    await b.appliquer(a.etat());
    expect(a.articles.map((x) => x.nom), ['Lait']);
    expect(b.articles.map((x) => x.nom), ['Lait']);
    expect(a.articles.first.coche, false);
    expect(b.articles.first.coche, false);
  });

  test('conflit : la dernière modification l\'emporte des deux côtés', () async {
    final a = await appareil(), b = await appareil();
    await a.ajouter('Lait', 'Laitiers & œufs');
    await b.appliquer(a.etat());
    await Future.delayed(const Duration(milliseconds: 10));
    await a.basculer(a.articles.first); // décoché
    await Future.delayed(const Duration(milliseconds: 10));
    await b.basculer(b.articles.first); // décoché puis...
    await b.basculer(b.articles.first); // recoché : plus récent
    await a.appliquer(b.etat());
    expect(a.articles.first.coche, true);
  });

  test('les prix se fusionnent', () async {
    final a = await appareil(), b = await appareil();
    await a.ajouterPrix('Lait', 'Lidl', 1.0);
    await b.ajouterPrix('Pâtes', 'Lidl', 0.8);
    await a.appliquer(b.etat());
    await b.appliquer(a.etat());
    expect(a.prix.length, 2);
    expect(b.prix.length, 2);
  });

  test('rejoindre un foyer : anciens articles ajoutés ou non', () async {
    final hote = await appareil();
    await hote.ajouter('Beurre', 'Laitiers & œufs');
    // invité A : garde ses anciens articles
    final a = await appareil();
    await a.ajouter('Pommes', 'Fruits & légumes');
    await a.rejoindreFoyer('abc234', '100.64.0.1', garderAnciens: true);
    await a.appliquer(hote.etat());
    expect(a.articles.map((x) => x.nom).toSet(), {'Pommes', 'Beurre'});
    // invité B : ne les ajoute pas
    final b = await appareil();
    await b.ajouter('Pommes', 'Fruits & légumes');
    await b.rejoindreFoyer('abc234', '100.64.0.1', garderAnciens: false);
    await b.appliquer(hote.etat());
    expect(b.articles.map((x) => x.nom).toSet(), {'Beurre'});
    expect(b.sauvegardes.isNotEmpty, true); // les anciens restent restaurables
    expect(b.foyerCode, 'ABC234');
  });

  test('synchronisation réelle entre deux appareils (localhost)', () async {
    final hote = await appareil(), invite = await appareil();
    await hote.reglerFoyerDemander(false);
    await invite.reglerFoyerDemander(false);
    await hote.reglerFoyer(code: 'ZZ9999');
    await demarrerServeurFoyer(hote, port: 18787);
    await hote.ajouter('Lait', 'Laitiers & œufs');
    await invite.ajouter('Pâtes', 'Épicerie');
    await invite.reglerFoyer(code: 'ZZ9999', pairs: ['127.0.0.1:18787']);
    final r = await synchroniser(invite, port: 18787);
    expect(r.ok, true);
    expect(invite.articles.map((x) => x.nom).toSet(), {'Lait', 'Pâtes'});
    expect(hote.articles.map((x) => x.nom).toSet(), {'Lait', 'Pâtes'});
    // mauvais code refusé
    await invite.reglerFoyer(code: 'MAUVAI', pairs: ['127.0.0.1:18787']);
    final refus = await synchroniser(invite, port: 18787);
    expect(refus.ok, false);
    expect(refus.message, contains('refusé'));
    // un autre foyer sur le même réseau : rien n'est mélangé, dans aucun sens
    await invite.ajouter('Secret', 'Épicerie');
    await hote.ajouter('Confidentiel', 'Épicerie');
    await synchroniser(invite, port: 18787);
    expect(hote.articles.any((x) => x.nom == 'Secret'), false);
    expect(invite.articles.any((x) => x.nom == 'Confidentiel'), false);
    await arreterServeurFoyer();
  });
}
