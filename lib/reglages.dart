import 'natif.dart';
import 'nouveautes.dart' show pageNouveautesInstallee;
import 'dart:io' show Platform;
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'foyer.dart';
import 'miseajour.dart';
import 'maj_ecran.dart';
import 'choix_theme.dart';
import 'invitation.dart';
import 'ocr.dart' show camera;
import 'geo.dart';
import 'maj_service.dart';
import 'onboarding.dart' show enseignesParPays, Onboarding;
import 'sauvegardes.dart';
import 'scan.dart';
import 'store.dart';
import 'plantage.dart' show lireJournal, dernierPlantage;
import 'theme.dart';
import 'tuto.dart';

const adresseSupport = 'panieco.support@gmail.com';
/// Numéro de version : lu depuis l'application installée (pubspec), jamais écrit à la main ailleurs.
/// La valeur ci-dessous ne sert que si la lecture échoue (tests, web).
String versionApp = '1.8.4';

Future<void> chargerVersion() async {
  try {
    final v = (await PackageInfo.fromPlatform()).version;
    if (v.isNotEmpty) versionApp = v;
  } catch (_) {}
}

Widget _page(String titre, List<Widget> enfants) => Scaffold(
      appBar: AppBar(title: Text(titre, maxLines: 2, style: const TextStyle(fontSize: T.sous)), backgroundColor: C.bg),
      body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 700), child: ListView(padding: const EdgeInsets.all(16), children: enfants))),
    );

/// Titre de rubrique dans Réglages.
Widget _rubrique(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 14, 0, 6), child: Text(t.toUpperCase(), style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700, letterSpacing: 1)));

Widget _texte(String t, {bool gras = false}) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(color: gras ? C.texte : C.muted, fontSize: T.texte, fontWeight: gras ? FontWeight.w700 : FontWeight.w400)));

class ReglagesPage extends StatelessWidget {
  final Store store;
  const ReglagesPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    Widget ligne(IconData i, String t, Widget Function() page, {String? sous}) => InkWell(
          key: Key('reglage-$t'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page())),
          child: Carte(child: Row(children: [
            Icon(i, color: C.orange, size: ic(24)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t), if (sous != null) Text(sous, style: TextStyle(color: C.muted, fontSize: T.petit))])),
            Icon(Icons.chevron_right, color: C.muted),
          ])),
        );
    return ListenableBuilder(
      listenable: store,
      builder: (_, __) => _page('Réglages', [
        _rubrique('Mes courses'),
        ligne(Icons.place_rounded, 'Domicile et région', () => DomicilePage(store: store), sous: store.adresse.isEmpty ? 'Adresse non renseignée' : '${store.domicileActif} · ${store.ville}'),
        ligne(Icons.credit_card_rounded, 'Cartes de fidélité', () => CartesPage(store: store), sous: '${store.cartes.length} carte(s)'),
        ligne(Icons.groups_rounded, 'Foyer et synchro Tailscale', () => FoyerPage(store: store), sous: store.dansUnFoyer ? 'Foyer ${store.foyerCode}' : 'Pas de foyer'),
        _rubrique('Prix et alertes'),
        ligne(Icons.sync_rounded, 'Synchronisation des promotions', () => SyncPromosPage(store: store), sous: store.majAuto ? 'Automatique chaque jour' : 'Désactivée (manuelle)'),
        InkWell(
          key: const Key('reglage-alertes-prix'),
          onTap: () => reglerAlertes(context, store),
          child: Carte(child: Row(children: [
            Icon(Icons.notifications_active_rounded, color: C.orange, size: ic(24)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Alertes de baisse de prix'), Text(store.alertesPrix ? 'Activées' : 'Désactivées', style: TextStyle(color: C.muted, fontSize: T.petit))])),
            Icon(Icons.chevron_right, color: C.muted),
          ])),
        ),
        ligne(Icons.backup_rounded, 'Sauvegardes', () => SauvegardesPage(store: store), sous: '${store.sauvegardes.length} sauvegarde(s)'),
        _rubrique('Apparence'),
        InkWell(
          key: const Key('reglage-theme'),
          onTap: () => choisirTheme(context, store),
          child: Carte(child: Row(children: [
            Icon(Icons.palette_rounded, color: C.orange, size: ic(24)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Thème'), Text(nomTheme(store.theme), style: TextStyle(color: C.muted, fontSize: T.petit))])),
            Icon(Icons.chevron_right, color: C.muted),
          ])),
        ),
        ligne(Icons.text_fields_rounded, 'Taille du texte et des icônes', () => TaillePage(store: store), sous: store.echelleTexte < 1 ? 'Petit' : store.echelleTexte > 1 ? 'Grand' : 'Moyen'),
        _rubrique('L’application'),
        InkWell(
          key: const Key('reglage-verifier-maj'),
          onTap: () => verifierMajManuelle(context, store),
          child: Carte(child: Row(children: [
            Icon(Icons.system_update_rounded, color: C.orange, size: ic(24)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Vérifier les mises à jour de Panieco'), Text('Version installée : $versionApp', style: TextStyle(color: C.muted, fontSize: T.petit))])),
            Icon(Icons.chevron_right, color: C.muted),
          ])),
        ),
        ligne(Icons.new_releases_rounded, 'Nouveautés de cette version', pageNouveautesInstallee, sous: 'Version $versionApp'),
        ligne(Icons.help_rounded, 'Comment ça marche', () => Tuto(onFini: () => Navigator.pop(context))),
        ligne(Icons.info_rounded, 'Sources et licences', () => const SourcesPage()),
        ligne(Icons.gavel_rounded, 'Mentions légales et conditions', () => const MentionsPage()),
        ligne(Icons.info_outline_rounded, 'À propos', () => const AProposPage()),
        InkWell(
          key: const Key('refaire-assistant'),
          onTap: () async {
            await store.prefs?.setBool('onboarding', false);
            if (context.mounted) {
              Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => Builder(builder: (ob) => Onboarding(store: store, onFini: () { if (ob.mounted) Navigator.of(ob).pop(); }))), (r) => r.isFirst);
            }
          },
          child: Carte(child: Row(children: [Icon(Icons.replay_rounded, color: C.orange, size: ic(24)), SizedBox(width: 12), Expanded(child: Text('Refaire l’assistant de départ'))])),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Domicile et région
/// Change de pays sans vider « Mes enseignes » (sinon plus aucune promo) : on garde celles qui existent aussi
/// dans le nouveau pays, et à défaut on les prend toutes.
Future<void> changerPays(Store s, String pays) async {
  if (pays == s.pays) return;
  final liste = enseignesParPays[pays]!;
  final gardees = s.enseignes.where(liste.contains).toList();
  await s.regler(pays: pays, enseignes: gardees.isEmpty ? [...liste] : gardees);
}

class DomicilePage extends StatefulWidget {
  final Store store;
  const DomicilePage({super.key, required this.store});
  @override
  State<DomicilePage> createState() => _DomicilePageState();
}

/// État de la vérification d'adresse : elle continue si l'on quitte la page, et le résultat est affiché au retour.
final ValueNotifier<bool> verificationEnCours = ValueNotifier(false);
final ValueNotifier<String?> verificationEtat = ValueNotifier(null);

class _DomicilePageState extends State<DomicilePage> {
  final _carte = MapController();
  MagasinOsm? _sel;
  Point? _centre;
  late final _rue = TextEditingController(), _cp = TextEditingController(), _ville = TextEditingController();
  Store get s => widget.store;

  @override
  void initState() {
    super.initState();
    final a = s.adresse.split(',');
    _rue.text = a.first.trim();
    if (a.length > 1) {
      final m = RegExp(r'^(\d{4,5})\s+(.*)$').firstMatch(a.last.trim());
      _cp.text = m?.group(1) ?? '';
      _ville.text = m?.group(2) ?? a.last.trim();
    }
  }

  Future<void> _verifier() async {
    final rue = _rue.text, cp = _cp.text, ville = _ville.text;
    verificationEnCours.value = true;
    verificationEtat.value = null;
    final store = s;
    // le travail ne dépend pas de la page : il se termine même si l'on revient en arrière
    () async {
      Point? p;
      try {
        p = await situer(rue: rue, cp: cp, ville: ville, pays: store.pays).timeout(const Duration(seconds: 90));
      } catch (_) {
        verificationEtat.value = 'La localisation n’a pas pu aboutir malgré plusieurs essais. Vérifiez votre connexion, ou mettez Tailscale en pause quelques secondes, puis réessayez.';
      }
      if (p != null) {
        await store.regler(adresse: '${rue.trim()}, ${cp.trim()} ${ville.trim()}');
        await store.reglerDepart(p);
        // la mise à jour des magasins proches et des prix se lance toute seule (MajService) : adresse, pays, rayon et enseignes la déclenchent
        MajService.pour(store).relancerLieu(); // même adresse revalidée : la mise à jour part quand même
        verificationEtat.value = 'Adresse trouvée et enregistrée. Mise à jour des magasins et des prix en cours (voir l’onglet Offres).';
      } else if (verificationEtat.value == null) {
        verificationEtat.value = 'Adresse introuvable : vérifiez la rue, le code postal et la ville.';
      }
      verificationEnCours.value = false;
    }();
  }

  Future<void> _changerRayon(int km) async {
    await s.reglerRayon(km.toDouble());
    if (s.depart == null) return;
    // magasins proches et prix sont relus automatiquement (MajService)
    verificationEtat.value = 'Rayon de $km km enregistré : magasins et prix mis à jour automatiquement.';
  }

  Widget _champ(String t, TextEditingController c) => Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: c, decoration: InputDecoration(hintText: t, filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([s, MajService.pour(s), verificationEnCours, verificationEtat]),
        builder: (_, __) {
          final _enCours = verificationEnCours.value;
          final _etat = verificationEtat.value;
          final liste = enseignesParPays[s.pays]!;
          final proches = s.magasinsProches;
          final dep = s.depart;
          // la carte ne se recentre pas toute seule quand l'adresse change : on la déplace sur le nouveau domicile
          if (dep != null && !kIsWeb && (_centre == null || _centre!.lat != dep.lat || _centre!.lon != dep.lon)) {
            final avant = _centre;
            _centre = dep;
            if (avant != null) WidgetsBinding.instance.addPostFrameCallback((_) { try { _carte.move(LatLng(dep.lat, dep.lon), s.rayonKm <= 5 ? 13 : s.rayonKm <= 15 ? 12 : s.rayonKm <= 30 ? 10.5 : 9.5); } catch (_) {} });
          }
          return _page('Domicile et région', [
            _texte('Domicile', gras: true),
            Wrap(children: [for (final n in s.nomsDomiciles) BoutonPuce(n, actif: n == s.domicileActif, onTap: () async {
              if (n == s.domicileActif) return;
              await s.changerDomicile(n);
              if (mounted) setState(() {});
            }), BoutonPuce('+ Autre domicile', onTap: _ajouter)]),
            const SizedBox(height: 6),
            _texte('Pays', gras: true),
            Wrap(children: [for (final p in enseignesParPays.keys) BoutonPuce(p, actif: s.pays == p, onTap: () => changerPays(s, p))]),
            _texte('Adresse', gras: true),
            _champ('Rue', _rue),
            _champ('Code postal', _cp),
            _champ('Ville', _ville),
            BoutonPlein(_enCours ? 'Vérification…' : 'Vérifier et enregistrer l’adresse', onTap: _enCours ? null : _verifier),
            if (_etat != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_etat!, style: TextStyle(color: C.orange, fontSize: T.texte))),
            const SizedBox(height: 14),
            _texte('Mes enseignes', gras: true),
            Wrap(children: [
              BoutonPuce('Tout sélectionner', actif: true, onTap: () => s.regler(enseignes: liste)),
              BoutonPuce('Tout désélectionner', onTap: () => s.regler(enseignes: [])),
            ]),
            Wrap(children: [
              for (final n in {...liste, ...s.enseignes}) BoutonPuce(n, actif: s.enseignes.contains(n), onTap: () => s.regler(enseignes: s.enseignes.contains(n) ? (s.enseignes.toList()..remove(n)) : [...s.enseignes, n])),
              BoutonPuce('+ Autre…', onTap: _autreEnseigne),
            ]),
            if (dep != null) ...[
              const SizedBox(height: 10),
              _texte('Rayon de recherche des magasins', gras: true),
              Wrap(children: [for (final km in Store.rayonsKm) BoutonPuce('$km km', key: Key('rayon-$km'), actif: s.rayonKm.round() == km, onTap: () => _changerRayon(km))]),
              _texte('Magasins autour (${proches.length})', gras: true),
              if (proches.isEmpty && MajService.pour(s).enCours) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('Recherche des magasins autour de la nouvelle adresse…', style: TextStyle(color: C.muted, fontSize: T.petit))),
              if (!kIsWeb)
                SizedBox(
                  height: 220,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: FlutterMap(
                      mapController: _carte,
                      options: MapOptions(initialCenter: LatLng(dep.lat, dep.lon), initialZoom: 12),
                      children: [
                        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'fr.panieco.panieco'),
                        MarkerLayer(markers: [
                          Marker(point: LatLng(dep.lat, dep.lon), child: Icon(Icons.home_rounded, color: C.orange, size: 30)),
                          for (final m in proches.take(40)) Marker(point: LatLng(m.lat, m.lon), width: 30, height: 30, child: Icon(Icons.shopping_cart, color: identical(m, _sel) ? C.texte : C.orange, size: identical(m, _sel) ? 28 : 20)),
                        ]),
                      ],
                    ),
                  ),
                ),
              Padding(padding: EdgeInsets.only(top: 4), child: Text('Fond de carte © OpenStreetMap', style: TextStyle(color: C.muted, fontSize: T.petit))),
              const SizedBox(height: 6),
              for (final m in proches.take(15))
                InkWell(
                  onTap: () {
                    setState(() => _sel = m);
                    if (!kIsWeb) _carte.move(LatLng(m.lat, m.lon), 15);
                  },
                  child: Carte(child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.nom), Text(m.adresse, style: TextStyle(color: C.muted, fontSize: T.petit))])),
                    Text('${volDOiseau(dep, Point(m.lat, m.lon)).toStringAsFixed(1)} km', style: TextStyle(color: C.orange)),
                    Builder(builder: (_) {
                      final ens = enseigneDe(m.nom, s.enseignes);
                      if (ens == null) return const SizedBox.shrink();
                      final fav = s.favorisMagasins[ens] == Store.cleDe(m);
                      return IconButton(
                        tooltip: fav ? 'Retirer mon $ens' : 'Choisir comme mon $ens',
                        icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: C.orange),
                        onPressed: () => s.choisirFavori(ens, fav ? null : m),
                      );
                    }),
                  ])),
                ),
            ],
            TextButton(
              onPressed: () async {
                await s.regler(adresse: '');
                await s.enregistrerMagasins([]);
                await s.prefs?.remove('depart_lat');
                await s.prefs?.remove('depart_lon');
                _rue.clear();
                _cp.clear();
                _ville.clear();
                s.notifyListeners();
              },
              child: const Text('Effacer ma région'),
            ),
          ]);
        },
      );

  Future<void> _autreEnseigne() async {
    final c = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Autre enseigne'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Nom du magasin (ex. Biocoop)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () async {
            if (c.text.trim().isNotEmpty) await s.ajouterEnseigne(c.text.trim());
            if (ctx.mounted) Navigator.pop(ctx);
          }, child: const Text('Ajouter')),
        ],
      ),
    );
  }

  Future<void> _ajouter() async {
    final c = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Nouveau domicile'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Nom (ex. Résidence secondaire)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () async {
            if (c.text.trim().isNotEmpty) await s.ajouterDomicile(c.text.trim());
            if (ctx.mounted) Navigator.pop(ctx);
            _rue.clear();
            _cp.clear();
            _ville.clear();
          }, child: const Text('Créer')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Cartes de fidélité
class CartesPage extends StatelessWidget {
  final Store store;
  const CartesPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => _page('Cartes de fidélité', [
          _texte('Enregistrez le numéro de vos cartes : elles s’affichent en code-barres, prêtes à scanner en caisse.'),
          for (final e in {...store.enseignes, ...store.codesCartes.keys})
            InkWell(
              onTap: () => _editer(context, e),
              child: Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text('Carte $e')), Icon(store.codesCartes[e] == null ? Icons.add_circle_outline : Icons.edit, color: C.orange)]),
                if (store.codesCartes[e] != null) ...[
                  const SizedBox(height: 8),
                  Container(color: Colors.white, padding: const EdgeInsets.all(8), child: BarcodeWidget(barcode: Barcode.code128(), data: store.codesCartes[e]!, height: 60, style: const TextStyle(color: Colors.black))),
                ],
              ])),
            ),
          BoutonPuce('+ Autre carte…', onTap: () => _editer(context, null)),
        ]),
      );

  Future<void> _editer(BuildContext context, String? enseigneInit) async {
    final nouvelle = enseigneInit == null;
    final nom = TextEditingController(text: enseigneInit ?? '');
    final c = TextEditingController(text: store.codesCartes[enseigneInit] ?? '');
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: C.card,
          title: Text(nouvelle ? 'Nouvelle carte' : 'Carte $enseigneInit'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (nouvelle) TextField(key: const Key('carte-nom'), controller: nom, decoration: const InputDecoration(hintText: 'Nom de la carte (ex. Decathlon)')),
            TextField(key: const Key('carte-code'), controller: c, decoration: const InputDecoration(hintText: 'Numéro de la carte')),
            TextButton.icon(
              onPressed: () async {
                final v = await scannerCode(ctx, titre: 'Scanner la carte ${nom.text}');
                if (v != null) set(() => c.text = v);
              },
              icon: Icon(Icons.qr_code_scanner, color: C.orange),
              label: const Text('Scanner la carte'),
            ),
          ]),
          actions: [
            if (!nouvelle && store.codesCartes[enseigneInit] != null) TextButton(onPressed: () { store.reglerCarte(enseigneInit!, null); Navigator.pop(ctx); }, child: const Text('Retirer', style: TextStyle(color: Colors.redAccent))),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () { final n = nom.text.trim(); if (n.isNotEmpty && c.text.trim().isNotEmpty) store.reglerCarte(n, c.text.trim()); Navigator.pop(ctx); }, child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Foyer
class FoyerPage extends StatefulWidget {
  final Store store;
  const FoyerPage({super.key, required this.store});
  @override
  State<FoyerPage> createState() => _FoyerPageState();
}

class _FoyerPageState extends State<FoyerPage> {
  String? _ip, _msg;
  Store get s => widget.store;

  @override
  void initState() {
    super.initState();
    monAdresseTailscale().then((v) => mounted ? setState(() => _ip = v) : null);
  }

  String get _invitation => fabriquerInvitation(s.foyerCode, _ip);

  Future<void> _demarrer() async {
    await demarrerServeurFoyer(s);
    lancerSynchroAuto(s);
  }

  Future<void> _creer() async {
    await s.reglerFoyer(code: nouveauCode(), pairs: []);
    await _demarrer();
    setState(() => _msg = 'Foyer créé. Faites scanner le QR code aux autres appareils : rien d’autre à saisir.');
  }

  Future<void> _rejoindre() async {
    final inv = await _lireInvitation();
    if (inv == null || !mounted) return;
    var garder = true;
    if (s.articles.isNotEmpty) {
      // la question demandée : les articles déjà présents rejoignent-ils la liste du foyer ?
      final r = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: C.card,
          title: const Text('Vos articles actuels'),
          content: Text('Vous avez déjà ${s.articles.length} article(s) dans votre liste.\nLes ajouter à la liste du foyer ?'),
          actions: [
            TextButton(key: const Key('anciens-non'), onPressed: () => Navigator.pop(ctx, false), child: const Text('Non')),
            FilledButton(key: const Key('anciens-oui'), style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx, true), child: const Text('Oui, les ajouter')),
          ],
        ),
      );
      if (r == null) return;
      garder = r;
    }
    await s.rejoindreFoyer(inv.code, inv.hote, garderAnciens: garder);
    await _demarrer();
    final res = await synchroniser(s, demander: false); // on vient de rejoindre : la liste du foyer arrive d'un coup
    setState(() => _msg = res.ok ? 'Foyer rejoint et synchronisé.' : 'Foyer enregistré, mais : ${res.message}');
  }

  /// QR code scanné (Android) ou invitation collée / saisie (PC, ou si la caméra est refusée).
  Future<Invitation?> _lireInvitation() async {
    if (camera) {
      final v = await scannerCode(context, titre: 'Scanner le QR code du foyer');
      final inv = v == null ? null : lireInvitation(v);
      if (inv != null) return inv;
      if (v != null && mounted) setState(() => _msg = 'Ce QR code n’est pas une invitation Panieco.');
      if (v != null) return null;
    }
    if (!mounted) return null;
    final c = TextEditingController();
    String? erreur;
    return showDialog<Invitation>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, maj) => AlertDialog(
          backgroundColor: C.card,
          title: const Text('Rejoindre un foyer'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Collez l’invitation reçue (texte « PANIECO|… » copié depuis l’autre appareil), ou tapez le code suivi de l’adresse Tailscale.', style: TextStyle(color: C.muted, fontSize: T.petit)),
            TextField(key: const Key('foyer-code'), controller: c, autofocus: true, decoration: InputDecoration(hintText: 'PANIECO|CODE|100.x.x.x', errorText: erreur)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
              onPressed: () {
                final inv = lireInvitation(c.text);
                if (inv == null) {
                  maj(() => erreur = 'Invitation non reconnue');
                } else {
                  Navigator.pop(ctx, inv);
                }
              },
              child: const Text('Continuer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _renommer() async {
    final c = TextEditingController(text: s.foyerNom);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Nom de cet appareil'),
        content: TextField(key: const Key('foyer-nom'), controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Ex. : Téléphone de Marie')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () { s.reglerFoyerNom(c.text); Navigator.pop(ctx); }, child: const Text('Enregistrer')),
        ],
      ),
    );
  }

  Widget _statut() => ValueListenableBuilder<String>(
        valueListenable: etatSync,
        builder: (_, v, __) => ValueListenableBuilder<DateTime?>(
          valueListenable: derniereSync,
          builder: (_, d, __) {
            if (v.isEmpty && d == null) return const SizedBox.shrink();
            final h = d == null ? '' : ' · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
            return Padding(padding: const EdgeInsets.only(top: 6), child: Text('$v$h', key: const Key('foyer-statut'), style: TextStyle(color: C.orange, fontSize: T.petit)));
          },
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, __) => _page('Foyer et synchro Tailscale', [
          _texte('Partagez votre liste, votre panier coché et vos prix avec les personnes de votre foyer, sans serveur ni compte. Les appareils se parlent directement, en privé, grâce à Tailscale. Vos réglages, vos promos et vos lieux restent chez vous.'),
          if (!s.dansUnFoyer) ...[
            const Carte(child: Text('Chaque personne installe Tailscale (gratuit) et se connecte. Un appareil crée le foyer et affiche un QR code ; les autres le scannent. C’est tout : le code et les adresses sont échangés automatiquement.', style: TextStyle(fontSize: T.texte))),
            BoutonPlein('Créer un foyer', onTap: _creer),
            BoutonPlein(camera ? 'Rejoindre en scannant un QR code' : 'Rejoindre avec une invitation', contour: true, onTap: _rejoindre),
          ] else ...[
            Carte(bordure: C.orange, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Inviter quelqu’un', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Center(child: Container(color: Colors.white, padding: const EdgeInsets.all(10), child: BarcodeWidget(key: const Key('foyer-qr'), barcode: Barcode.qrCode(), data: _invitation, width: 190, height: 190))),
              const SizedBox(height: 8),
              Center(child: SelectableText('Code : ${s.foyerCode}', style: const TextStyle(fontSize: T.titre, fontWeight: FontWeight.w800, letterSpacing: 2))),
              if (_ip == null) Text('Adresse Tailscale introuvable : Tailscale est-il actif sur cet appareil ? Le QR code ne contient pas encore l’adresse.', style: TextStyle(color: C.muted, fontSize: T.petit)),
              TextButton.icon(
                key: const Key('foyer-copier'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _invitation));
                  setState(() => _msg = 'Invitation copiée : collez-la dans un message.');
                },
                icon: Icon(Icons.copy_rounded, size: ic(20), color: C.orange),
                label: Text('Copier l’invitation (sans QR code)', style: TextStyle(color: C.orange, fontSize: T.petit)),
              ),
            ])),
            Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('Dans le foyer', style: TextStyle(fontWeight: FontWeight.w700))),
                TextButton(key: const Key('foyer-renommer'), onPressed: _renommer, child: Text('Nom de cet appareil', style: TextStyle(color: C.orange, fontSize: T.petit))),
              ]),
              for (final m in s.foyerMembres)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Icon(m['id'] == s.foyerId ? Icons.smartphone_rounded : Icons.devices_other_rounded, size: ic(20), color: C.muted),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${m['nom']}${m['id'] == s.foyerId ? ' (cet appareil)' : ''}', style: const TextStyle(fontSize: T.texte))),
                  ]),
                ),
              if (s.foyerMembres.length < 2) Text('Personne d’autre pour l’instant.', style: TextStyle(color: C.muted, fontSize: T.petit)),
            ])),
            SwitchListTile(
              key: const Key('foyer-auto'),
              value: s.foyerAuto,
              activeColor: C.orange,
              contentPadding: EdgeInsets.zero,
              title: const Text('Synchronisation automatique', style: TextStyle(fontSize: T.texte)),
              subtitle: const Text('Chaque changement est envoyé aussitôt. Hors ligne, il part dès que la connexion revient.', style: TextStyle(fontSize: T.petit)),
              onChanged: (v) {
                s.reglerFoyerAuto(v);
                if (v) lancerSynchroAuto(s);
              },
            ),
            SwitchListTile(
              key: const Key('foyer-demander'),
              value: s.foyerDemander,
              activeColor: C.orange,
              contentPadding: EdgeInsets.zero,
              title: const Text('Demander avant d’ajouter ou retirer', style: TextStyle(fontSize: T.texte)),
              subtitle: const Text('Désactivé (conseillé) : la liste commune se met à jour en direct. Activé : les articles ajoutés ou retirés par les autres vous sont proposés. Dans tous les cas, ce que vous ajoutez hors connexion vous est demandé avant de partir dans la liste commune.', style: TextStyle(fontSize: T.petit)),
              onChanged: s.reglerFoyerDemander,
            ),
            if (s.propositions.isNotEmpty) BoutonPlein('Voir les ${s.propositions.length} proposition(s) du foyer', onTap: () => repondrePropositions(context, s)),
            BoutonPlein('Synchronisation manuelle', onTap: () async {
              setState(() => _msg = 'Synchronisation…');
              final r = await synchroniser(s);
              if (r.ok) {
                etatSync.value = 'Foyer à jour';
                derniereSync.value = DateTime.now();
              }
              setState(() => _msg = r.message);
            }),
            _statut(),
            BoutonPlein('Ajouter un appareil à la main', contour: true, onTap: _ajouterPair),
            TextButton(onPressed: () async { arreterSynchroAuto(); await arreterServeurFoyer(); await s.quitterFoyer(); }, child: const Text('Quitter le foyer')),
          ],
          if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, key: const Key('foyer-msg'), style: TextStyle(color: C.orange, fontSize: T.texte))),
        ]),
      );

  Future<void> _ajouterPair() async {
    final c = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Ajouter un appareil'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Adresse Tailscale (100.x.x.x)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () { if (c.text.trim().isNotEmpty) s.reglerFoyer(pairs: [...s.foyerPairs, c.text.trim()]); Navigator.pop(ctx); }, child: const Text('Ajouter')),
        ],
      ),
    );
  }
}

/// Fenêtre « Propositions du foyer » : cases à cocher, « Accepter la sélection » ou « Refuser la sélection ».
Future<void> repondrePropositions(BuildContext context, Store s) async {
  final choisis = <String>{for (final p in s.propositions) p['id'] as String};
  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final l = s.propositions;
        return AlertDialog(
          key: const Key('fenetre-propositions'),
          backgroundColor: C.card,
          title: const Text('Propositions du foyer'),
          content: SizedBox(
            width: 420,
            child: l.isEmpty
                ? const Text('Plus rien à valider.')
                : SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final p in l)
                        CheckboxListTile(
                          key: Key('proposition-${p['id']}'),
                          value: choisis.contains(p['id']),
                          activeColor: C.orange,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('${p['type'] == 'ajout' ? 'Ajouter' : 'Retirer'} : ${p['nom']}'),
                          subtitle: Text('proposé par ${p['de']}', style: const TextStyle(fontSize: T.petit)),
                          onChanged: (v) => set(() => v == true ? choisis.add(p['id'] as String) : choisis.remove(p['id'])),
                        ),
                    ]),
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Plus tard')),
            if (l.isNotEmpty) ...[
              TextButton(key: const Key('propositions-refuser'), onPressed: () async { await s.refuserPropositions(choisis); choisis.removeWhere((id) => !s.propositions.any((p) => p['id'] == id)); if (ctx.mounted) set(() {}); }, child: const Text('Refuser')),
              FilledButton(key: const Key('propositions-accepter'), style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () async { await s.accepterPropositions(choisis); choisis.removeWhere((id) => !s.propositions.any((p) => p['id'] == id)); if (ctx.mounted) set(() {}); }, child: const Text('Accepter')),
            ],
          ],
        );
      },
    ),
  );
}

/// Fenêtre de choix du thème (les trois vignettes, application immédiate).
Future<void> choisirTheme(BuildContext context, Store store) => showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('fenetre-theme'),
        backgroundColor: C.card,
        title: const Text('Thème'),
        content: SizedBox(width: 420, child: ChoixTheme(store: store)),
        actions: [FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx), child: const Text('Fermer'))],
      ),
    );

/// Fenêtre des alertes de baisse de prix : interrupteur + produits suivis à la main.
Future<void> reglerAlertes(BuildContext context, Store store) => showDialog(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => AlertDialog(
          key: const Key('fenetre-alertes'),
          backgroundColor: C.card,
          title: const Text('Alertes de baisse de prix'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(
                key: const Key('alertes-interrupteur'),
                value: store.alertesPrix,
                activeColor: C.orange,
                contentPadding: EdgeInsets.zero,
                title: const Text('Me prévenir'),
                subtitle: const Text('Une notification quand un produit de votre Liste, ou suivi, devient moins cher.', style: TextStyle(fontSize: T.petit)),
                onChanged: store.reglerAlertesPrix,
              ),
              const SizedBox(height: 6),
              Text('Produits suivis à la main', style: TextStyle(color: C.muted, fontSize: T.petit)),
              if (store.suivis.isEmpty) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Aucun. Dans la fiche d’un produit, activez « Me prévenir si le prix baisse ».', style: TextStyle(fontSize: T.petit))),
              for (final n in store.suivis.toList()..sort())
                Row(children: [Expanded(child: Text(n)), IconButton(tooltip: 'Ne plus suivre', onPressed: () => store.basculerSuivi(n), icon: Icon(Icons.close_rounded, size: ic(20), color: C.muted))]),
            ]),
          ),
          actions: [FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx), child: const Text('Fermer'))],
        ),
      ),
    );

/// Bouton « Vérifier les mises à jour » : cherche tout de suite et dit « à jour », « impossible » ou propose la mise à jour.
Future<void> verifierMajManuelle(BuildContext context, Store store, {Future<ResultatVerif> Function()? verif}) async {
  final f = (verif ?? () => verifierMaintenant(store, versionApp))();
  await showDialog(
    context: context,
    builder: (ctx) => FutureBuilder<ResultatVerif>(
      future: f,
      builder: (ctx, snap) {
        final r = snap.data;
        final Widget corps = r == null
            ? const Row(children: [SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 14), Text('Vérification…')])
            : r.erreur
                ? const Text('Impossible de vérifier pour l’instant. Vérifiez votre connexion Internet, puis réessayez.', key: Key('maj-erreur'))
                : r.dispo == null
                    ? Text('Panieco est à jour (version $versionApp).', key: const Key('maj-a-jour'))
                    : Text('La version ${r.dispo!.version} est disponible.', key: const Key('maj-dispo'));
        return AlertDialog(
          backgroundColor: C.card,
          title: const Text('Mises à jour'),
          content: corps,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(r?.dispo != null ? 'Plus tard' : 'OK')),
            if (r?.dispo != null)
              FilledButton(
                key: const Key('maj-installer'),
                style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranMiseAJour(v: r!.dispo!)));
                },
                child: const Text('Mettre à jour'),
              ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------- Sources et licences, aide
class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});
  @override
  Widget build(BuildContext context) => _page('Sources et licences', [
        _texte('Panieco lit uniquement des sources publiques, sans contourner aucune protection ni aucun robots.txt.'),
        _texte('Open Prices / Open Food Facts : prix et produits collectés par la communauté (licences ODbL / DbCL), lus automatiquement autour de votre adresse pour vos enseignes. Un prix n’est pas forcément actuel : regardez sa date.', gras: false),
        _texte('Selon votre pays, les offres viennent de pages publiques des enseignes (lues au rythme doux), de données ouvertes, ou de votre propre saisie : texte collé, ticket de caisse, prix tapé à la main. Les prix habituels viennent de vos tickets et de votre saisie.'),
        _texte('Pour une enseigne sans lecture automatique, vous collez le texte de sa page d’offres.'),
        _texte('OpenStreetMap (adresses, magasins, cartes, itinéraires) : © contributeurs OpenStreetMap, ODbL. La liste des supermarchés de France et de Belgique intégrée à Panieco en est extraite (via Geofabrik) ; elle fonctionne sans connexion.'),
        _texte('Composants : Flutter (BSD), flutter_map (BSD), ML Kit (reconnaissance de texte sur Android), Tesseract (Apache 2.0, Windows).'),
        _texte('Vos données (liste, prix, adresse, cartes) restent sur vos appareils. Rien n’est envoyé sans votre action.'),
      ]);
}

// ---------------------------------------------------------------- Support
class SupportPage extends StatefulWidget {
  final Store? store; // pour joindre un résumé sans donnée personnelle (nombre d'articles, de prix…)
  const SupportPage({super.key, this.store});
  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  String _type = 'Problème';
  bool _infos = true;
  bool _erreurs = true;
  String _journal = '';
  final _msg = TextEditingController();
  String? _erreur;

  @override
  void initState() {
    super.initState();
    lireJournal().then((t) {
      if (mounted) setState(() => _journal = t.startsWith('Aucune erreur') ? '' : (t.length > 1500 ? t.substring(t.length - 1500) : t));
    });
  }

  /// Résumé technique sans donnée personnelle : version, système, taille des données, dernières erreurs.
  String _technique() {
    final st = widget.store;
    final b = StringBuffer('Panieco $versionApp · ${kIsWeb ? 'web' : Platform.operatingSystem} ${kIsWeb ? '' : Platform.operatingSystemVersion}');
    if (st != null) b.write('\nDonnées : ${st.articles.length} articles, ${st.prix.length} prix, ${st.enseignes.length} enseignes, pays ${st.pays}');
    return b.toString();
  }

  String corps() {
    final infos = _infos ? '\n\n---\n${_technique()}' : '';
    final err = (_erreurs && _type == 'Problème' && (_journal.isNotEmpty || dernierPlantage.value != null)) ? '\n\nDernières erreurs :\n${dernierPlantage.value ?? _journal}' : '';
    return '${_msg.text.trim()}$infos$err';
  }

  Future<void> _envoyer() async {
    if (_msg.text.trim().isEmpty) {
      setState(() => _erreur = 'Écrivez votre message avant d’envoyer.');
      return;
    }
    final uri = Uri(scheme: 'mailto', path: adresseSupport, query: 'subject=${Uri.encodeComponent('[Panieco] $_type')}&body=${Uri.encodeComponent(corps())}');
    final ok = await launchUrl(uri);
    setState(() => _erreur = ok ? null : 'Aucune application e-mail trouvée. Utilisez « Copier le message » puis écrivez à $adresseSupport.');
  }

  @override
  Widget build(BuildContext context) => _page('Support', [
        _texte('Un souci ou une idée ? Décrivez-le, il arrive par e-mail à l’équipe.'),
        Wrap(children: [for (final t in ['Problème', 'Idée', 'Question']) BoutonPuce(t, actif: _type == t, onTap: () => setState(() => _type = t))]),
        TextField(key: const Key('support-message'), controller: _msg, onChanged: (_) => setState(() {}), maxLines: 7, decoration: InputDecoration(hintText: 'Votre message', filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
        CheckboxListTile(value: _infos, activeColor: C.orange, contentPadding: EdgeInsets.zero, onChanged: (v) => setState(() => _infos = v ?? true), title: const Text('Joindre les infos de mon appareil', style: TextStyle(fontSize: T.texte)), subtitle: Text('Version de l’app et du système, rien de personnel.', style: TextStyle(fontSize: T.petit, color: C.muted))),
        if (_type == 'Problème')
          CheckboxListTile(key: const Key('support-erreurs'), value: _erreurs, activeColor: C.orange, contentPadding: EdgeInsets.zero, onChanged: (v) => setState(() => _erreurs = v ?? true), title: const Text('Joindre les dernières erreurs de l’application', style: TextStyle(fontSize: T.texte)), subtitle: const Text('Aide à comprendre le problème. Aucune donnée personnelle.', style: TextStyle(fontSize: T.petit))),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const Key('support-apercu'),
            tilePadding: EdgeInsets.zero,
            iconColor: C.orange,
            collapsedIconColor: C.orange,
            title: Text('Voir ce qui sera envoyé', style: TextStyle(color: C.orange, fontSize: T.texte)),
            children: [Align(alignment: Alignment.centerLeft, child: Text(corps().isEmpty ? '(message vide)' : corps(), key: const Key('support-texte'), style: TextStyle(color: C.muted, fontSize: T.petit)))],
          ),
        ),
        Text('Une capture d’écran ? Après avoir appuyé sur « Envoyer », votre application mail s’ouvre : ajoutez-y la capture en pièce jointe (trombone 📎).', style: TextStyle(color: C.muted, fontSize: T.petit)),
        if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_erreur!, style: TextStyle(color: C.orange, fontSize: T.texte))),
        BoutonPlein('Envoyer par e-mail', onTap: _envoyer),
        BoutonPlein('Copier le message', contour: true, onTap: () async {
          await Clipboard.setData(ClipboardData(text: 'À : $adresseSupport\nObjet : [Panieco] $_type\n\n${corps()}'));
          if (mounted) setState(() => _erreur = 'Message copié.');
        }),
      ]);
}

const auteurApp = 'Catnapuccino';

class MentionsPage extends StatelessWidget {
  const MentionsPage({super.key});
  @override
  Widget build(BuildContext context) => _page('Mentions légales et conditions', [
        _texte('Éditeur et propriétaire : $auteurApp. Contact : $adresseSupport.'),
        _texte('Panieco est un outil personnel de comparaison de prix. Il est fourni « tel quel », sans garantie : les prix affichés viennent de sources publiques, de tickets ou de saisies et peuvent être inexacts ou périmés. Vérifiez en magasin.', gras: false),
        _texte('Données personnelles : votre liste, vos prix, votre adresse et vos cartes restent sur votre appareil. Rien n’est envoyé sans votre action (rapport d’erreur par mail, synchronisation de foyer que vous activez). Aucun compte, aucune publicité, aucun suivi.', gras: false),
        _texte('Sources : les données OpenStreetMap et Open Food Facts / Open Prices sont réutilisées selon leurs licences (ODbL / DbCL). Les marques citées appartiennent à leurs propriétaires ; Panieco n’est affilié à aucune enseigne.', gras: false),
        _texte('Utilisation : vous restez responsable de l’usage que vous faites de l’application. Ce texte est un modèle simple et n’a pas de valeur d’engagement juridique.', gras: false),
        _texte('Licence : le code de Panieco est en « source disponible » sous licence PolyForm Noncommercial 1.0.0, © $auteurApp. Vous pouvez l’utiliser, le lire et le modifier pour un usage personnel ou non commercial ; la revente et tout usage commercial sont interdits.', gras: false),
      ]);
}

class AProposPage extends StatelessWidget {
  const AProposPage({super.key});
  @override
  Widget build(BuildContext context) => _page('À propos', [
        _texte('Panieco · version $versionApp'),
        _texte('Créé par $auteurApp.', gras: false),
        _texte('Comparateur de courses pour la France et la Belgique : où acheter chaque produit au moins cher.', gras: false),
        _texte('Support : $adresseSupport', gras: false),
        Builder(builder: (context) => TextButton.icon(
          onPressed: () async {
            final j = await lireJournal();
            if (!context.mounted) return;
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: C.card,
                title: const Text('Journal des erreurs'),
                content: SingleChildScrollView(child: SelectableText(j, style: const TextStyle(fontSize: T.petit, fontFamily: 'monospace'))),
                actions: [TextButton(onPressed: () => Clipboard.setData(ClipboardData(text: j)), child: const Text('Copier')), TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer'))],
              ),
            );
          },
          icon: Icon(Icons.bug_report_outlined, color: C.orange, size: 18),
          label: const Text('Journal des erreurs', style: TextStyle(fontSize: T.petit)),
        )),
      ]);
}

class TaillePage extends StatelessWidget {
  final Store store;
  const TaillePage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => _page('Taille du texte et des icônes', [
          Wrap(children: [for (final e in {'Petit': 0.9, 'Moyen': 1.0, 'Grand': 1.2}.entries) BoutonPuce(e.key, actif: store.echelleTexte == e.value, onTap: () => store.reglerEchelleTexte(e.value))]),
          const SizedBox(height: 8),
          Text('Taille des icônes', style: TextStyle(color: C.muted, fontSize: T.petit)),
          Wrap(children: [for (final e in {'Petit': 0.9, 'Moyen': 1.2, 'Grand': 1.5}.entries) BoutonPuce(e.key, actif: store.echelleIcones_ == e.value, onTap: () => store.reglerEchelleIcones(e.value))]),
          const SizedBox(height: 12),
          Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Exemple (il change quand vous choisissez)', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              Text('🍎', style: TextStyle(fontSize: ic(20))),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Pommes'), Text('1 kg · Lidl 1,89 €', style: TextStyle(color: C.muted, fontSize: T.petit))])),
              Icon(Icons.star_border_rounded, size: ic(24), color: C.orange),
              Icon(Icons.edit_rounded, size: ic(20), color: C.muted),
              Icon(Icons.check_circle_rounded, size: ic(24), color: C.orange),
            ]),
          ])),
          Carte(child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final e in {'Petit': 0.9, 'Moyen': 1.2, 'Grand': 1.5}.entries)
              Column(children: [
                Text('🍎', style: TextStyle(fontSize: T.titre * e.value)),
                Text(e.key, style: TextStyle(fontSize: T.petit, color: store.echelleIcones_ == e.value ? C.orange : C.muted, fontWeight: store.echelleIcones_ == e.value ? FontWeight.w700 : FontWeight.w400)),
              ]),
          ])),
        ]),
      );
}

class SyncPromosPage extends StatelessWidget {
  final Store store;
  const SyncPromosPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => _page('Synchronisation des promotions', [
          SwitchListTile(
            key: const Key('maj-auto'),
            contentPadding: EdgeInsets.zero,
            activeColor: C.orange,
            title: const Text('Mise à jour automatique'),
            subtitle: Text('Une fois par jour, à l’ouverture de l’application.', style: TextStyle(color: C.muted, fontSize: T.petit)),
            value: store.majAuto,
            onChanged: store.reglerMajAuto,
          ),
          if (Natif.dispo)
            SwitchListTile(
              key: const Key('fond'),
              contentPadding: EdgeInsets.zero,
              activeColor: C.orange,
              title: const Text('Surveiller en arrière-plan'),
              subtitle: Text('Plusieurs fois par jour, même application fermée : actualise les prix (une fois par jour) puis vous prévient d’une baisse de prix ou d’une nouvelle version, par une seule notification. Application ouverte : bandeau dans l’application seulement.${_derniereFond(store)}', style: TextStyle(color: C.muted, fontSize: T.petit)),
              value: store.fondActif,
              onChanged: (v) {
                store.reglerFond(v);
                Natif.planifier(v);
              },
            ),
          _texte(store.majAuto ? 'Au premier lancement de la journée, l’application charge les promotions avant de s’ouvrir (quelques secondes selon votre connexion).' : 'Désactivée : l’application s’ouvre tout de suite. Les promotions ne sont mises à jour que si vous appuyez sur « Tout actualiser » dans l’onglet Offres.', gras: false),
        ]),
      );
}

/// « Dernière vérification en arrière-plan : … » (vide si elle n'a jamais tourné) : permet de contrôler que la surveillance fonctionne.
String _derniereFond(Store s) {
  final v = s.prefs?.getString('fond_dernier');
  final d = DateTime.tryParse((v ?? '').split('|').first);
  if (d == null) return '\nPas encore de vérification en arrière-plan sur cet appareil.';
  final n = int.tryParse((v ?? '').split('|').last) ?? 0;
  return '\nDernière vérification en arrière-plan : ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} à ${d.hour.toString().padLeft(2, '0')} h ${d.minute.toString().padLeft(2, '0')} ($n notification${n > 1 ? 's' : ''}).';
}
