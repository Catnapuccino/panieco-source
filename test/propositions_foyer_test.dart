import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';

Future<Store> appareil({String nom = ''}) async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
  final s = Store();
  await s.init(memoire: true);
  if (nom.isNotEmpty) await s.reglerFoyerNom(nom);
  return s;
}

void main() {
  test('ajouts de l’autre : proposés, pas appliqués ; cocher et prix passent tout seuls', () async {
    final marie = await appareil(nom: 'Marie'), moi = await appareil();
    await marie.ajouter('Lait', 'Laitiers & œufs');
    await marie.ajouter('Pâtes', 'Épicerie');
    await marie.ajouterPrix('Lait', 'Lidl', 1.0);
    final aviser = <String>[];
    moi.aPropose.addListener(() { if (moi.aPropose.value != null) aviser.add(moi.aPropose.value!); });
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.articles, isEmpty); // rien d'ajouté sans accord
    expect(moi.propositions.length, 2);
    expect(moi.propositions.first['de'], 'Marie');
    expect(moi.prix.length, 1); // les prix passent seuls
    expect(aviser, isNotEmpty);
    // pas de doublon à la synchro suivante
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.propositions.length, 2);
    // accepter Lait seulement
    await moi.accepterPropositions(['ajout|lait']);
    expect(moi.articles.map((a) => a.nom), ['Lait']);
    expect(moi.propositions.length, 1);
    // refuser Pâtes : plus reproposé
    await moi.refuserPropositions(['ajout|pates']);
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.propositions, isEmpty);
    expect(moi.articles.map((a) => a.nom), ['Lait']);
    // mais si Marie modifie Pâtes plus tard, c'est reproposé
    await Future.delayed(const Duration(milliseconds: 10));
    await marie.basculer(marie.articles.firstWhere((a) => a.nom == 'Pâtes'));
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.propositions.length, 1);
  });

  test('retrait par l’autre : proposé, l’article reste tant qu’on n’a pas accepté', () async {
    final marie = await appareil(nom: 'Marie'), moi = await appareil();
    await marie.ajouter('Lait', 'Laitiers & œufs');
    await moi.appliquer(marie.etat()); // accepté d'office (sans demander)
    expect(moi.articles.length, 1);
    await Future.delayed(const Duration(milliseconds: 10));
    await marie.retirer(marie.articles.first);
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.articles.length, 1); // toujours là
    expect(moi.propositions.single['type'], 'retrait');
    expect(moi.propositions.single['de'], 'Marie');
    await moi.accepterPropositions(['retrait|lait']);
    expect(moi.articles, isEmpty);
    // la suppression est mémorisée : un renvoi de l'ancien article ne le ressuscite pas
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.articles, isEmpty);
    expect(moi.propositions, isEmpty);
  });

  test('retrait refusé : l’article reste et n’est plus proposé', () async {
    final marie = await appareil(nom: 'Marie'), moi = await appareil();
    await marie.ajouter('Lait', 'Laitiers & œufs');
    await moi.appliquer(marie.etat());
    await Future.delayed(const Duration(milliseconds: 10));
    await marie.retirer(marie.articles.first);
    await moi.appliquer(marie.etat(), demander: true);
    await moi.refuserPropositions(['retrait|lait']);
    await moi.appliquer(marie.etat(), demander: true);
    expect(moi.articles.length, 1);
    expect(moi.propositions, isEmpty);
  });

  test('réglage : par défaut le foyer est en direct (sans demande), activable', () async {
    final s = await appareil();
    expect(s.foyerDemander, false);
    await s.reglerFoyerDemander(true);
    expect(s.foyerDemander, true);
  });

  test('hors connexion : mes ajouts me sont demandés, ceux des autres sont appliqués d\'office', () async {
    final s = await appareil();
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.noterSynchroReussie();
    // synchro courte (moins de 5 min) : rien n'est retenu
    await s.ajouter('Pain', 'Boulangerie');
    s.reperAjoutsHorsLigne();
    expect(s.ajoutsHorsLigne.value, isNull);
    // hors connexion depuis longtemps
    await s.prefs?.setString('foyer_dernier_ok', DateTime.now().subtract(const Duration(hours: 3)).toIso8601String());
    await s.ajouter('Beurre', 'Laitiers & œufs');
    s.reperAjoutsHorsLigne();
    expect(s.ajoutsHorsLigne.value, containsAll(['Pain', 'Beurre']));
    expect(s.etat()['articles'].map((a) => a['nom']), ['Lait']); // retenus : ne partent pas encore
    await s.repondreAjoutsHorsLigne(true);
    expect(s.etat()['articles'].length, 3);
    // un changement de l'autre appareil s'applique sans proposition
    await s.appliquer({'auteur': 'Autre', 'articles': [Article('Riz', 'Épicerie', modifie: DateTime.now()).toJson()]});
    expect(s.contient('Riz'), true);
    expect(s.propositions, isEmpty);
  });
}
