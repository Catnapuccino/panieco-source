import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/geo.dart';
import 'package:panieco/maj_carte.dart';
import 'package:panieco/maj_service.dart';
import 'package:panieco/offres_page.dart' show SourceOffres;
import 'package:panieco/store.dart';

class Faux implements SourceOffres {
  @override
  final String nom;
  final int n;
  final Duration duree;
  final bool casse;
  int appels = 0;
  Faux(this.nom, {this.n = 3, this.duree = Duration.zero, this.casse = false});
  @override
  Future<int> actualiser(Store s) async {
    appels++;
    await Future.delayed(duree);
    if (casse) throw StateError('site changé');
    return n;
  }
}

Future<(Store, MajService)> prepare(List<SourceOffres> src, {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({'pays': 'Belgique', 'enseignes': ['Lidl', 'Aldi', 'Carrefour'], ...prefs});
  final s = Store();
  await s.init(memoire: true);
  final m = MajService(s)
    ..sources = ((_) => src)
    ..magasins = ((_) async => 5)
    ..enLigne = (() async => true)
    ..delaiRelance = const Duration(milliseconds: 20);
  return (s, m);
}

void main() {
  test('états par source, compte, et une seule notification à la fin', () async {
    final a = Faux('Lidl', n: 54, duree: const Duration(milliseconds: 30)), b = Faux('Aldi', n: 153);
    final (s, m) = await prepare([a, b]);
    var notifs = 0;
    var enCoursALaNotif = true;
    m.alertes = (_) async {
      notifs++;
      enCoursALaNotif = m.enCours;
      return 'Lait : 1 € → 0,9 €';
    };
    final f = m.lancer();
    expect(m.enCours, true);
    await Future.delayed(const Duration(milliseconds: 5));
    expect(m.lignes.map((l) => l.etat), [EtatSource.enCours, EtatSource.ok]); // Aldi a déjà fini, Lidl tourne encore
    expect(notifs, 0); // rien pendant le travail
    await f;
    expect(m.enCours, false);
    expect(notifs, 1);
    expect(enCoursALaNotif, false); // envoyée une fois le travail terminé
    expect(m.baisses.value, contains('Lait'));
    expect(m.lignes.map((l) => l.detail), ['54 offres', '153 offres']);
    expect(m.derniereComplete, isNotNull);
    expect(m.sync.enCours, false);
    expect(s.derniereMaj, isNotNull);
  });

  test('une source en échec n’empêche pas les autres et l’état le dit', () async {
    final (_, m) = await prepare([Faux('Lidl', casse: true), Faux('Aldi')]);
    await m.lancer();
    expect(m.lignes[0].etat, EtatSource.echec);
    expect(m.lignes[1].etat, EtatSource.ok);
    expect(m.derniereComplete, isNull); // pas « tout est à jour »
    expect(m.sync.message, 'Mise à jour incomplète.');
  });

  test('une source trop lente est signalée, pas attendue indéfiniment', () async {
    final (_, m) = await prepare([Faux('Lidl', duree: const Duration(seconds: 5))]);
    m.limiteSource = const Duration(milliseconds: 30);
    await m.lancer();
    expect(m.lignes.single.etat, EtatSource.echec);
    expect(m.lignes.single.detail, contains('lent'));
  });

  test('hors ligne : message clair, rien n’est lancé', () async {
    final a = Faux('Lidl');
    final (_, m) = await prepare([a]);
    m.enLigne = () async => false;
    await m.lancer();
    expect(m.horsLigne, true);
    expect(a.appels, 0);
    expect(m.enCours, false);
  });

  test('une demande ordinaire se joint au travail en cours : pas de deuxième mise à jour', () async {
    final a = Faux('Lidl', duree: const Duration(milliseconds: 40));
    final (_, m) = await prepare([a]);
    final f1 = m.lancer();
    final f2 = m.lancer();
    await Future.wait([f1, f2]);
    expect(a.appels, 1);
  });

  test('changer l’adresse, le rayon, le pays ou les enseignes relance la mise à jour (une seule fois pour une rafale)', () async {
    final a = Faux('Lidl');
    final (s, m) = await prepare([a]);
    m.surveiller();
    await s.regler(adresse: '1 rue A, 1000 Bruxelles');
    await s.reglerDepart(Point(50.85, 4.35)); // adresse puis position : rafale
    await Future.delayed(const Duration(milliseconds: 150));
    expect(a.appels, 1);
    await s.reglerRayon(15);
    await Future.delayed(const Duration(milliseconds: 150));
    expect(a.appels, 2);
    await s.regler(enseignes: ['Lidl']);
    await Future.delayed(const Duration(milliseconds: 150));
    expect(a.appels, 3);
    await s.regler(adresse: '2 rue B, 1000 Bruxelles'); // adresse MODIFIÉE
    await Future.delayed(const Duration(milliseconds: 150));
    expect(a.appels, 4);
    await s.regler(pays: 'France');
    await Future.delayed(const Duration(milliseconds: 150));
    expect(a.appels, 5);
    m.dispose();
  });

  test('un changement pendant une mise à jour en refait une juste après, avec les nouveaux réglages', () async {
    final a = Faux('Lidl', duree: const Duration(milliseconds: 80));
    final (s, m) = await prepare([a]);
    m.surveiller();
    final f = m.lancer();
    await Future.delayed(const Duration(milliseconds: 10));
    await s.reglerRayon(30);
    await Future.delayed(const Duration(milliseconds: 40)); // la relance est demandée, la première tourne encore
    await f;
    await Future.delayed(const Duration(milliseconds: 200));
    expect(a.appels, 2);
    expect(m.enCours, false);
    m.dispose();
  });

  test('changer un réglage sans effet sur les prix (thème, trajet) ne relance rien', () async {
    final a = Faux('Lidl');
    final (s, m) = await prepare([a]);
    m.surveiller();
    await s.reglerPlan(maxMagasins: 2);
    await s.reglerTheme('sombre');
    await Future.delayed(const Duration(milliseconds: 100));
    expect(a.appels, 0);
    m.dispose();
  });

  testWidgets('la carte montre l’état exact, les lignes et les enseignes sans source', (t) async {
    final (s, m) = await prepare([Faux('Lidl', n: 54), Faux('Aldi', casse: true)]);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: CarteMaj(store: s, service: m)))));
    expect(find.text('Mise à jour des offres'), findsOneWidget);
    expect(find.byKey(const Key('maj-manuel-Carrefour')), findsNothing); // pas de source automatique : rien à afficher
    await t.runAsync(() => m.lancer());
    await t.pump();
    expect(find.text('Mise à jour incomplète'), findsOneWidget);
    expect(find.text('54 offres'), findsOneWidget);
    expect(find.textContaining('site changé'), findsOneWidget);
    expect(find.text('Coller des offres'), findsNothing);
  });

  test('magasins proches en échec : nouvel essai seul, puis arrêt après les essais prévus', () async {
    final (s, m) = await prepare([Faux('Lidl')]);
    await s.reglerDepart(const Point(50.85, 4.35));
    var appels = 0;
    m.magasins = (_) async {
      appels++;
      throw Exception('serveurs surchargés');
    };
    m.delaisEssais = const [Duration(milliseconds: 30), Duration(milliseconds: 30)];
    await m.lancer();
    await Future.delayed(const Duration(milliseconds: 300));
    expect(appels, 3); // 1 essai + 2 réessais, pas plus
    m.dispose();
  });

  test('libellés clairs : aucun nouveau prix, une seule offre', () async {
    final (_, m) = await prepare([Faux('Open Prices', n: 0), Faux('Lidl', n: 1), Faux('Aldi', n: 0)]);
    await m.lancer();
    expect(m.lignes.map((l) => l.detail), ['À jour, aucun nouveau prix', '1 offre', 'À jour, aucune offre cette semaine']);
  });

  test('adresse revalidée sans rien changer : la mise à jour part quand même', () async {
    final lidl = Faux('Lidl');
    final (_, m) = await prepare([lidl]);
    m.relancerLieu();
    await Future.delayed(const Duration(milliseconds: 200));
    expect(lidl.appels, 1);
  });

  test('un nouvel essai des magasins est silencieux : le logo ne tourne pas', () async {
    final (s, m) = await prepare([Faux('Lidl')]);
    await s.reglerDepart(const Point(50.85, 4.35));
    m.magasins = (_) async => throw Exception('serveurs surchargés');
    m.delaisEssais = const [Duration(milliseconds: 20)];
    var logoTourne = false;
    m.sync.addListener(() { if (m.sync.enCours) logoTourne = true; });
    await m.lancer(); // premier échec : affiché normalement
    logoTourne = false;
    await Future.delayed(const Duration(milliseconds: 150)); // le nouvel essai passe
    expect(logoTourne, false);
    m.dispose();
  });

  test('rayon réduit : les magasins connus qui restent dans le rayon sont gardés', () async {
    final (s, _) = await prepare([Faux('Lidl')]);
    await s.reglerDepart(const Point(50.85, 4.35));
    await s.enregistrerMagasins([const MagasinOsm('Lidl', 'Rue 1', 50.86, 4.35)]);
    expect(s.magasinsProches.length, 1);
    await s.reglerRayon(3); // rayon réduit : le magasin à ~1,5 km reste
    expect(s.magasinsProches.length, 1);
    await s.reglerRayon(1); // plus petit que la distance : filtré
    expect(s.magasinsProches, isEmpty);
  });
}
