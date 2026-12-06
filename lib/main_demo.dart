// Point d'entrée de TEST uniquement (aperçus/captures) : données fictives, rien n'est livré.
import 'package:flutter/material.dart';
import 'panier_saute.dart';
import 'tuto.dart';
import 'geo.dart';
import 'travaux.dart';
import 'maj_ecran.dart';
import 'installer.dart';
import 'miseajour.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'catalogue.dart';
import 'main.dart';
import 'theme.dart';
import 'ticket_page.dart';
import 'demarrage.dart';
import 'dart:async';
import 'maj_service.dart';
import 'offres_page.dart' show SourceOffres;
import 'store.dart';
import 'reglages.dart' show versionApp;
import 'fiche_produit.dart' show Fiches;
import 'reglages.dart' show FoyerPage, SupportPage;
import 'sauvegardes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final etat = Uri.base.queryParameters['etat'] ?? 'liste';
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({if (etat != 'nouveautes') 'nouveautes_vue': versionApp, 'theme': Uri.base.queryParameters['theme'] ?? 'defaut', 'onboarding': etat != 'onboarding', 'enseignes': ['Lidl', 'Aldi', 'Leclerc']});
  final store = Store();
  await store.init(memoire: true);
  C.mode = store.theme;
  store.catalogue = Catalogue.depuisJson(await rootBundle.loadString('assets/produits_base.json'));
  final onglet = int.tryParse(Uri.base.queryParameters['onglet'] ?? '0') ?? 0;
  if (etat == 'liste' || etat == 'nouveautes' || etat == 'graphe' || etat == 'fiche' || etat == 'majbandeau' || etat == 'sauv' || etat == 'tuto' || etat == 'tuto2' || etat == 'propo' || etat == 'majcours' || etat == 'majfini') {
    for (final e in [('Pommes', 'Fruits & légumes'), ('Carottes', 'Fruits & légumes'), ('Lait', 'Laitiers & œufs'), ('Pâtes', 'Épicerie')]) {
      await store.ajouter(e.$1, e.$2);
    }
    await store.basculer(store.articles[2]);
    for (final p in [('Pommes', 'Lidl', 1.89), ('Pommes', 'Aldi', 2.49), ('Carottes', 'Lidl', 0.99), ('Lait', 'Aldi', 1.05), ('Lait', 'Leclerc', 1.09), ('Pâtes', 'Leclerc', 0.89)]) {
      await store.ajouterPrix(p.$1, p.$2, p.$3);
    }
    await store.ajouterPrix('Deluxe velouté de potiron saveur épices de Noël Deluxe', 'Lidl', 1.99, offre: true, fin: DateTime.now().add(const Duration(days: 6)));
    await store.ajouterPrix('Velouté de potiron saveur épices de Noël', 'Carrefour', 2.45);
    await store.ajouterPrix('Velouté de potiron saveur épices de Noël', 'Auchan', 2.6, offre: true, fin: DateTime.now().add(const Duration(days: 4)));
  }
  if (etat == 'propo') {
    // propositions du foyer : Marie ajoute deux articles et retire « Carottes »
    final dist = store.etat();
    final arts = [for (final a in dist['articles'] as List) Map<String, dynamic>.from(a as Map)];
    final modele = arts.first;
    for (final n in [('Yaourts', 'Laitiers & œufs'), ('Café', 'Épicerie')]) {
      arts.add({...modele, 'nom': n.$1, 'rayon': n.$2, 'modifie': DateTime.now().toIso8601String()});
    }
    dist['articles'] = arts.where((a) => a['nom'] != 'Carottes').toList();
    dist['supprimes'] = {'carottes': DateTime.now().add(const Duration(seconds: 5)).toIso8601String()};
    dist['auteur'] = 'Marie';
    await store.appliquer(dist, demander: true);
  }
  if (etat == 'tuto' || etat == 'majfini') {
    // données de démonstration pour les captures du tutoriel
    for (final a in store.articles) {
      if (!a.coche) await store.basculer(a);
    }
    for (final p in [('Spaghetti', 'Lidl', .89), ('Yaourt nature', 'Aldi', 1.2), ('Lait demi-écrémé', 'Leclerc', 1.09)]) {
      await store.ajouterPrix(p.$1, p.$2, p.$3, offre: true, fin: DateTime.now().add(const Duration(days: 5)));
    }
    await store.ajouterDomicile('Vacances');
    await store.changerDomicile('Principal');
    final m = await store.creerModele('Semaine type');
    for (final n in ['Lait demi-écrémé', 'Pain de mie', 'Pâtes', 'Pommes', 'Yaourt nature']) {
      await store.ajouterAuModele(m, n);
    }
    await store.creerModele('Barbecue du week-end');
  }
  if (etat == 'tuto2') {
    // lieu et magasins fictifs pour les captures du choix de magasin
    for (final a in store.articles) {
      if (!a.coche) await store.basculer(a);
    }
    for (final p in [('Pâtes', 'Lidl', 1.29), ('Lait', 'Lidl', 1.79), ('Carottes', 'Aldi', 1.49), ('Pommes', 'Leclerc', 1.99), ('Carottes', 'Leclerc', 1.10), ('Pommes', 'Aldi', 2.49), ('Pâtes', 'Aldi', 0.95)]) {
      await store.ajouterPrix(p.$1, p.$2, p.$3);
    }
    await store.regler(adresse: '1 rue Exemple, 99000 Ville');
    await store.reglerDepart(Point(45.19, 1.72));
    await store.enregistrerMagasins([
      MagasinOsm('Lidl', '12 rue des Exemples, 99000 Ville A', 45.190, 1.722),
      MagasinOsm('Lidl', '5 avenue du Test, 99240 Ville B', 45.205, 1.745),
      MagasinOsm('Lidl', '88 route de Démo, 99100 Ville C', 45.235, 1.78),
      MagasinOsm('Aldi', '3 place Exemple, 99000 Ville A', 45.197, 1.73),
      MagasinOsm('Leclerc', '40 boulevard Test, 99600 Ville D', 45.21, 1.76),
    ]);
  }
  if (etat == 'dev') {
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: EcranDeveloppement(onFini: () {})));
    return;
  }
  if (etat == 'travaux') {
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: EcranTravaux(progres: .45, texte: 'Téléchargement… 45 %', figer: double.tryParse(Uri.base.queryParameters['t'] ?? ''))));
    return;
  }
  if (etat == 'majerreur') {
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: EcranMiseAJour(v: const VersionDispo('1.8.0', 'https://exemple', '', direct: true), installer: (v, e) async => throw const ErreurMaj('Pas de connexion pour télécharger la mise à jour.'))));
    return;
  }
  if (etat == 'majauto') {
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: EcranMiseAJour(v: const VersionDispo('1.8.0', 'https://exemple', '', direct: true), ouvrirParametres: () async {}, installer: (v, e) async => throw const ErreurMaj('Pour installer la mise à jour, autorisez Panieco dans les paramètres Android : activez « Autoriser depuis cette source ». Ce n\'est à faire qu\'une fois.', autorisation: true))));
    return;
  }
  if (etat == 'graphe') {
    final auj = DateTime.now();
    for (final p in [('Lidl', 60, 2.09), ('Lidl', 40, 1.99), ('Lidl', 20, 1.95), ('Aldi', 55, 2.49), ('Aldi', 30, 2.29), ('Aldi', 8, 2.19), ('Leclerc', 45, 2.39), ('Leclerc', 12, 2.05)]) {
      await store.ajouterPrix('Pommes', p.$1, p.$3, date: auj.subtract(Duration(days: p.$2)));
    }
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: Builder(builder: (ctx) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Fiches(ctx, store).details('Pommes'));
      return const Scaffold();
    })));
    return;
  }
  if (etat == 'fiche') {
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: Builder(builder: (ctx) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Fiches(ctx, store).ouvrir('Pommes', voirDansRayon: () {}, ajouter: () {}));
      return const Scaffold();
    })));
    return;
  }
  if (etat == 'danse') {
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: const Scaffold(body: Center(child: PanierSauteur(largeur: 240)))));
    return;
  }
  if (etat == 'foyer' || etat == 'support') {
    if (etat == 'foyer') {
      await store.reglerFoyer(code: 'K7M2QX', pairs: ['100.101.12.8']);
      await store.reglerFoyerNom('Mon téléphone');
      store.fusionnerMembres([
        {'id': 'x1', 'nom': 'Téléphone de Camille', 'vu': DateTime.now().toIso8601String()},
      ]);
    }
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: etat == 'foyer' ? FoyerPage(store: store) : SupportPage(store: store)));
    return;
  }
  if (etat == 'ticket') {
  runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: panieThemeData(), home: TicketPage(store: store, texteInitial: _ticketExemple)));
    return;
  }
  if (etat == 'majcours' || etat == 'majfini') {
    // aperçu de la carte « Mise à jour » (onglet Offres) : Belgique, quatre lignes
    await store.regler(pays: 'Belgique', adresse: '1 rue Exemple, 1000 Ville');
    await store.reglerDepart(Point(50.85, 4.35));
    await store.reglerRayon(15);
    await store.marquerMaj();
    final m = MajService.pour(store);
    final lent = etat == 'majcours';
    m.sources = (_) => [_SourceDemo('Lidl', 54, false), _SourceDemo('Aldi', 153, false), _SourceDemo('Open Prices', 41, lent)];
    m.magasins = (_) => lent ? Completer<int>().future : Future.value(5);
    m.enLigne = () async => true;
    m.alertes = (_) async => null;
    m.lancer(raison: 'Lieu ou réglages modifiés');
  }
  runApp(PaniecoApp(
    store: store,
    onglet: onglet,
    dispoDemo: etat == 'majbandeau' ? const VersionDispo('1.8.0', 'https://exemple', '', direct: true) : null,
    ouverture: etat == 'ouverture' ? const Duration(days: 1) : const Duration(milliseconds: 100),
    sources: etat == 'maj' ? [Source('Lidl', () => Future.delayed(const Duration(days: 1)))] : null,
    testLigne: etat == 'horsligne' ? () async => false : null,
  ));
  if (etat == 'sauv') {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 1500));
      final ctx = rootNavigatorContext();
      if (ctx != null) apercuRestauration(ctx, store, store.sauvegardes[2]);
    });
  }
}

BuildContext? rootNavigatorContext() => WidgetsBinding.instance.rootElement == null ? null : _find(WidgetsBinding.instance.rootElement!);
BuildContext? _find(Element e) {
  BuildContext? r;
  void v(Element x) {
    if (x.widget is Scaffold && r == null) r = x;
    x.visitChildren(v);
  }
  e.visitChildren(v);
  return r;
}

const _ticketExemple = '''
LIDL
03/12/2026 17:42
Lait demi-écrémé UHT 1L    1,05 B
Spaghetti 500g   0,89 B
Remise fidélité -0,50
Faux-filet de bœuf   9,90 A
Yaourt nature x4
2 x 1,29
Pommes Golden
0,532 kg x 2,49 €/kg  1,32
Biscuits fourrés XYZ  1,99
TOTAL A PAYER 14,66 EUR
''';

class _SourceDemo implements SourceOffres {
  @override
  final String nom;
  final int n;
  final bool infinie;
  _SourceDemo(this.nom, this.n, this.infinie);
  @override
  Future<int> actualiser(Store s) => infinie ? Completer<int>().future : Future.value(n);
}
