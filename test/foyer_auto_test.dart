import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/foyer_io.dart';
import 'package:panieco/invitation.dart';

Future<Store> appareil() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

/// Attend qu'une condition soit vraie (jusqu'à 15 s) : les refus de connexion peuvent prendre ~2 s sous Windows.
Future<void> attendre(bool Function() ok) async {
  for (var i = 0; i < 150 && !ok(); i++) {
    await Future.delayed(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('invitation : un seul texte, lu depuis le QR ou saisi', () {
    final t = fabriquerInvitation('ab12cd', '100.64.0.7');
    final i = lireInvitation(t)!;
    expect(i.code, 'AB12CD');
    expect(i.hote, '100.64.0.7');
    expect(lireInvitation('ab12cd 100.64.0.7')!.hote, '100.64.0.7');
    expect(lireInvitation('n’importe quoi'), isNull);
  });

  test('panier coché : la dernière action gagne, par magasin', () async {
    final a = await appareil(), b = await appareil();
    await a.cocherPanier(['Lidl|Lait', 'Aldi|Pâtes']);
    await b.appliquer(a.etat());
    expect(b.panier, {'Lidl|Lait', 'Aldi|Pâtes'});
    await Future.delayed(const Duration(milliseconds: 10));
    await b.basculerPanier('Lidl', 'Lait'); // décoché chez B
    await a.appliquer(b.etat());
    expect(a.panier, {'Aldi|Pâtes'});
    await a.viderPanier();
    await b.appliquer(a.etat());
    expect(b.panier, isEmpty);
  });

  test('l’état partagé ne contient ni réglages, ni promos, ni lieux', () async {
    final a = await appareil();
    expect(a.etat().keys.toSet(), {'articles', 'prix', 'supprimes', 'prix_supprimes', 'panier', 'panier_maj', 'membres', 'auteur'});
  });

  test('foyer : adresse apprise toute seule, membres, « a rejoint », envoi immédiat, reprise hors ligne', () async {
    final hote = await appareil(), invite = await appareil();
    await hote.reglerFoyerDemander(false);
    await invite.reglerFoyerDemander(false);
    await hote.reglerFoyer(code: 'ZZ9999', pairs: []);
    await hote.reglerFoyerNom('Camille');
    await demarrerServeurFoyer(hote, port: 18788);
    // l'invité n'a que l'invitation : code + adresse de l'hôte
    final inv = lireInvitation(fabriquerInvitation('ZZ9999', '127.0.0.1:18788'))!;
    await invite.rejoindreFoyer(inv.code, inv.hote, garderAnciens: true);
    await invite.reglerFoyerNom('Marie');
    final venus = <String>[];
    hote.aRejoint.addListener(() { if (hote.aRejoint.value != null) venus.add(hote.aRejoint.value!); });
    final r = await synchroniser(invite, port: 18788);
    expect(r.ok, true);
    // l'hôte a appris l'adresse de l'invité sans saisie, et sait qui a rejoint
    expect(hote.foyerPairs, isNotEmpty);
    expect(hote.foyerMembres.map((m) => m['nom']).toSet(), {'Camille', 'Marie'});
    expect(invite.foyerMembres.map((m) => m['nom']).toSet(), {'Camille', 'Marie'});
    expect(venus, ['Marie']);

    // envoi immédiat à chaque changement (≈ 0,3 s ici 50 ms)
    lancerSynchroAuto(invite, port: 18788, delai: const Duration(milliseconds: 50), reprise: const Duration(milliseconds: 300));
    await invite.ajouter('Lait', 'Laitiers & œufs');
    await attendre(() => hote.articles.any((x) => x.nom == 'Lait'));
    await attendre(() => etatSync.value.contains('à jour'));
    expect(hote.articles.map((x) => x.nom), contains('Lait'));
    expect(etatSync.value, contains('à jour'));

    // coupure : le changement attend, puis part tout seul au retour de la connexion
    await arreterServeurFoyer();
    await invite.cocherPanier(['Lidl|Lait']);
    await attendre(() => etatSync.value.contains('Hors ligne'));
    expect(etatSync.value, contains('Hors ligne'));
    expect(hote.panier, isEmpty);
    await demarrerServeurFoyer(hote, port: 18788);
    await attendre(() => hote.panier.isNotEmpty);
    await attendre(() => etatSync.value.contains('à jour'));
    expect(hote.panier, {'Lidl|Lait'});
    expect(etatSync.value, contains('à jour'));

    // synchro automatique désactivée : rien ne part
    await invite.reglerFoyerAuto(false);
    await invite.ajouter('Pain', 'Boulangerie');
    await Future.delayed(const Duration(milliseconds: 800));
    expect(hote.articles.any((x) => x.nom == 'Pain'), false);
    arreterSynchroAuto();
    await arreterServeurFoyer();
  });
}
