import 'dart:convert';
import 'dart:math' show Random;
import 'dart:io' show File, Directory;
import 'package:path_provider/path_provider.dart';
import 'theme.dart' show echelleIcones;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalogue.dart';
import 'non_alimentaire.dart';
import 'texte.dart';
import 'icones.dart' show iconesPerso;
import 'nom_produit.dart';
import 'geo.dart';

class Article {
  final String nom;
  String rayon;
  bool coche;
  double quantite;
  String unite; // pièce, kg, L
  bool favori;
  DateTime modifie;
  Article(this.nom, this.rayon, {this.coche = true, this.quantite = 1, this.unite = 'pièce', this.favori = false, DateTime? modifie}) : modifie = modifie ?? DateTime.now();
  Map<String, dynamic> toJson() => {'nom': nom, 'rayon': rayon, 'coche': coche, 'q': quantite, 'u': unite, 'f': favori, 'm': modifie.toIso8601String()};
  static Article fromJson(Map<String, dynamic> j) => Article(j['nom'], j['rayon'], coche: j['coche'] ?? true, quantite: (j['q'] as num?)?.toDouble() ?? 1, unite: j['u'] ?? 'pièce', favori: j['f'] ?? false, modifie: DateTime.tryParse(j['m'] ?? ''));
  String get cle => normaliser(nom);
}

class Prix {
  String produit, magasin;
  double valeur;
  DateTime date;
  bool offre; // vient d'une offre de la semaine
  double qte; // contenu du paquet en kg, L ou pièces (0 = inconnu)
  String unite; // kg, L ou pièce
  String? lot; // identifiant d'import, pour pouvoir l'annuler
  DateTime? debut, fin; // période de validité d'une promo
  String? url; // page du produit sur le site du magasin, quand elle est connue
  Prix(this.produit, this.magasin, this.valeur, this.date, {this.offre = false, this.qte = 0, this.unite = 'pièce', this.lot, this.debut, this.fin, this.url});
  /// Prix au kg ou au litre quand on le connaît, sinon prix du paquet.
  double get pu => (unite != 'pièce' && qte > 0) ? valeur / qte : valeur;
  bool get auKgL => unite != 'pièce' && qte > 0;
  Map<String, dynamic> toJson() => {'p': produit, 'm': magasin, 'v': valeur, 'd': date.toIso8601String(), 'o': offre, 'q': qte, 'u': unite, 'l': lot, 'db': debut?.toIso8601String(), 'fn': fin?.toIso8601String(), 'w': url};
  static Prix fromJson(Map<String, dynamic> j) => Prix(j['p'], j['m'], (j['v'] as num).toDouble(), DateTime.parse(j['d']), offre: j['o'] ?? false, qte: (j['q'] as num?)?.toDouble() ?? 0, unite: j['u'] ?? 'pièce', lot: j['l'], debut: DateTime.tryParse(j['db'] ?? ''), fin: DateTime.tryParse(j['fn'] ?? ''), url: j['w']);
  String get cle => '${normaliser(produit)}|$magasin|${date.toIso8601String()}|$valeur';
}

class Sauvegarde {
  final int id;
  final DateTime date;
  final List<Article> articles;
  Sauvegarde(this.id, this.date, this.articles);
}

const rayonsParDefaut = ['Fruits & légumes', 'Viandes & poissons', 'Charcuterie & traiteur', 'Laitiers & œufs', 'Épicerie', 'Biscuits & gâteaux', 'Boissons', 'Boulangerie', 'Surgelés', 'Maison & hygiène', 'Bébé & animaux'];

/// Stockage local : SQLite sur Windows/Android, mémoire pour les tests/aperçus.
class Store extends ChangeNotifier {
  /// Résultats de calculs coûteux, valables jusqu'à la prochaine modification.
  final Map<String, Object?> _cache = {};
  /// Résultat mémorisé jusqu'au prochain notifyListeners (accès pour les calculs lourds hors du Store).
  T memoiser<T>(String cle, T Function() calcul) => _memo(cle, calcul);
  T _memo<T>(String cle, T Function() calcul) => _cache.containsKey(cle) ? _cache[cle] as T : (_cache[cle] = calcul()) as T;
  @override
  void notifyListeners() {
    _cache.clear();
    super.notifyListeners();
  }

  final List<Article> articles = [];
  final List<Sauvegarde> sauvegardes = [];
  final List<Prix> prix = [];
  Catalogue? _catalogue;
  Catalogue? get catalogue => _catalogue;
  set catalogue(Catalogue? c) {
    _catalogue = c;
    _appliquerProduitsPerso();
  }

  /// Produits de base créés par l'utilisateur (« Jus ACE » en Boissons) : gardés sur l'appareil, retrouvés partout comme ceux de la base.
  List<Map<String, dynamic>> get produitsPerso => (jsonDecode(prefs?.getString('produits_perso') ?? '[]') as List).cast<Map<String, dynamic>>();
  void _appliquerProduitsPerso() {
    final c = _catalogue;
    if (c == null) return;
    final deja = {for (final p in c.produits) normaliser(p.nom)};
    var ajoute = false;
    for (final j in produitsPerso) {
      if (deja.add(normaliser(j['nom'] as String))) {
        c.produits.add(ProduitBase(j['nom'], j['nom'], j['rayon'], j['rayon'], const [], const []));
        ajoute = true;
      }
    }
    if (ajoute) c.vider();
  }

  /// Crée un produit de base (nom + rayon). Renvoie le nom retenu (celui d'un produit existant s'il porte déjà ce nom).
  Future<String> creerProduitBase(String nom, String rayon) async {
    final n = nom.trim();
    final c = _catalogue;
    final ex = c?.produits.where((p) => normaliser(p.nom) == normaliser(n));
    if (ex != null && ex.isNotEmpty) return ex.first.nom;
    final l = produitsPerso..add({'nom': n, 'rayon': rayon});
    await prefs?.setString('produits_perso', jsonEncode(l));
    _appliquerProduitsPerso();
    notifyListeners();
    return n;
  }
  Database? _db;
  SharedPreferences? prefs;
  int _nextId = 1;

  Future<void> init({bool memoire = false}) async {
    prefs = await SharedPreferences.getInstance();
    echelleIcones = prefs?.getDouble('echelle_icones') ?? 1.2;
    _chargerIconesPerso();
    if (memoire || kIsWeb) return;
    if (defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.linux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    var dir = await getDatabasesPath();
    if (defaultTargetPlatform == TargetPlatform.windows) {
      // la base vit dans le profil utilisateur (et non à côté du programme) : remplacer le dossier du programme ne l'efface pas
      try {
        final neuf = (await getApplicationSupportDirectory()).path;
        final ancien = File(p.join(dir, 'panieco.db'));
        final cible = File(p.join(neuf, 'panieco.db'));
        if (!await cible.exists() && await ancien.exists()) {
          await Directory(neuf).create(recursive: true);
          await ancien.copy(cible.path); // copie : l'ancienne reste en secours
        }
        dir = neuf;
      } catch (_) {}
    }
    _db = await openDatabase(p.join(dir, 'panieco.db'), version: 5, onUpgrade: (db, o, n) => migrerBase(db), onOpen: migrerBase
    , onCreate: (db, v) async {
      await db.execute('CREATE TABLE articles(nom TEXT, rayon TEXT, coche INTEGER, quantite REAL, unite TEXT, favori INTEGER, modifie TEXT)');
      await db.execute('CREATE TABLE sauvegardes(id INTEGER PRIMARY KEY, date TEXT, json TEXT)');
      await db.execute('CREATE TABLE prix(produit TEXT, magasin TEXT, valeur REAL, date TEXT, offre INTEGER, qte REAL, unite TEXT, lot TEXT, debut TEXT, fin TEXT, url TEXT)');
    });
    for (final r in await _db!.query('articles')) {
      articles.add(Article(r['nom'] as String, r['rayon'] as String, coche: r['coche'] == 1, quantite: (r['quantite'] as num?)?.toDouble() ?? 1, unite: (r['unite'] as String?) ?? 'pièce', favori: r['favori'] == 1, modifie: DateTime.tryParse((r['modifie'] as String?) ?? '')));
    }
    for (final r in await _db!.query('prix')) {
      prix.add(Prix(r['produit'] as String, r['magasin'] as String, (r['valeur'] as num).toDouble(), DateTime.parse(r['date'] as String), offre: r['offre'] == 1, qte: (r['qte'] as num?)?.toDouble() ?? 0, unite: (r['unite'] as String?) ?? 'pièce', lot: r['lot'] as String?, debut: DateTime.tryParse((r['debut'] as String?) ?? ''), fin: DateTime.tryParse((r['fin'] as String?) ?? ''), url: r['url'] as String?));
    }
    for (final p in prix.where((p) => p.offre)) {
      p.produit = nettoyerNom(p.produit); // les promos déjà enregistrées sont nettoyées aussi
    }
    await nettoyerNonAlimentaire();
    for (final r in await _db!.query('sauvegardes', orderBy: 'id DESC', limit: 5)) {
      final l = (jsonDecode(r['json'] as String) as List).map((e) => Article.fromJson(e)).toList();
      sauvegardes.add(Sauvegarde(r['id'] as int, DateTime.parse(r['date'] as String), l));
      if ((r['id'] as int) >= _nextId) _nextId = (r['id'] as int) + 1;
    }
  }

  // --- icônes choisies à la main ---
  void _chargerIconesPerso() {
    try {
      iconesPerso = Map<String, String>.from(jsonDecode(prefs?.getString('icones_perso') ?? '{}'));
    } catch (_) {
      iconesPerso = {};
    }
  }

  Future<void> reglerIconePerso(String nom, String? emoji) async {
    final m = Map<String, String>.from(iconesPerso);
    if (emoji == null) {
      m.remove(normaliser(nom));
    } else {
      m[normaliser(nom)] = emoji;
    }
    iconesPerso = m;
    await prefs?.setString('icones_perso', jsonEncode(m));
    notifyListeners();
  }

  // --- réglages simples ---
  bool get premierLancementFait => prefs?.getBool('onboarding') ?? false;
  String get pays => prefs?.getString('pays') ?? 'France';
  Future<void> terminerOnboarding({required String pays, required String adresse, required List<String> enseignes}) async {
    await prefs?.setBool('onboarding', true);
    await _echangerPrix(this.pays, pays);
    await prefs?.setString('pays', pays);
    await prefs?.setString('adresse', adresse);
    await prefs?.setStringList('enseignes', enseignes);
    notifyListeners();
  }

  // --- région, cartes, synchro ---
  String get adresse => prefs?.getString('adresse') ?? '';
  String get ville => adresse.contains(',') ? adresse.split(',').last.trim().replaceFirst(RegExp(r'^\d{4,5}\s*'), '') : '';
  List<String> get cartes => prefs?.getStringList('cartes') ?? [];
  DateTime? get derniereMaj => DateTime.tryParse(prefs?.getString('derniere_maj') ?? '');
  Future<void> marquerMaj() async {
    await prefs?.setString('derniere_maj', DateTime.now().toIso8601String());
  }
  /// Une mise à jour automatique est due si la dernière date de plus de 20 h.
  /// Mise à jour automatique quotidienne des promotions (activée par défaut).
  bool get majAuto => prefs?.getBool('maj_auto') ?? true;
  Future<void> reglerMajAuto(bool v) async {
    await prefs?.setBool('maj_auto', v);
    notifyListeners();
  }

  /// Tâche quotidienne en arrière-plan (Android) : actualise les prix et envoie les notifications.
  bool get fondActif => prefs?.getBool('fond') ?? true;
  Future<void> reglerFond(bool v) async {
    await prefs?.setBool('fond', v);
    notifyListeners();
  }

  bool get majDue => derniereMaj == null || DateTime.now().difference(derniereMaj!).inHours >= 20;

  Future<void> regler({String? pays, String? adresse, List<String>? enseignes, List<String>? cartes}) async {
    if (pays != null) {
      await _echangerPrix(this.pays, pays);
      await prefs?.setString('pays', pays);
    }
    if (adresse != null) await prefs?.setString('adresse', adresse);
    if (enseignes != null) await prefs?.setStringList('enseignes', enseignes);
    if (cartes != null) await prefs?.setStringList('cartes', cartes);
    notifyListeners();
  }

  /// Chaque pays garde ses propres prix, pour ne jamais mélanger les promos belges et françaises : en changeant de pays,
  /// ceux de l'ancien sont mis de côté (rien n'est effacé) et ceux du nouveau reviennent.
  Future<void> _echangerPrix(String ancien, String nouveau) async {
    if (ancien == nouveau) return;
    await prefs?.setString('prix_$ancien', jsonEncode([for (final p in prix) p.toJson()]));
    final repris = [for (final e in jsonDecode(prefs?.getString('prix_$nouveau') ?? '[]') as List) Prix.fromJson(e)];
    prix
      ..clear()
      ..addAll(repris);
    await prefs?.remove('prix_$nouveau');
    await prefs?.remove('derniere_maj'); // les offres du nouveau pays sont à relire
    await _persisterPrix();
  }

  /// Remplace toutes les offres d'un magasin par celles qui viennent d'être lues.
  Future<void> remplacerOffres(String magasin, List<Prix> nouvelles) async {
    // les anciennes promos ne sont pas perdues : leur prix reste dans l'historique, mais elles ne sont plus des promos
    for (final p in prix.where((p) => p.magasin == magasin && p.offre)) {
      p.offre = false;
    }
    for (final n in nouvelles) {
      if (n.offre) n.produit = nettoyerNom(n.produit);
    }
    // seulement l'alimentation, et jamais un produit que l'utilisateur a supprimé
    nouvelles = [for (final n in nouvelles) if (!estNonAlimentaire(n.produit) && !produitExclu(n.produit)) n];
    prix.addAll(nouvelles);
    await _persisterPrix();
    notifyListeners();
  }

  /// Enregistre les lignes d'un import web contrôlé. Une promo (avec ou sans dates) remplace l'ancienne promo du même produit dans le même magasin :
  /// l'ancien prix reste dans l'historique, simplement ce n'est plus une promo. Retourne (promos créées, prix créés).
  Future<(int, int)> importerLignes(String magasin, List<({String nom, double prix, bool promo, DateTime? debut, DateTime? fin, String? url})> lignes) async {
    final lot = await nouveauLot();
    var promos = 0, simples = 0;
    for (final l in lignes) {
      final nom = l.promo ? nettoyerNom(l.nom) : l.nom.trim();
      if (nom.isEmpty || l.prix <= 0 || estNonAlimentaire(nom) || produitExclu(nom)) continue;
      if (l.promo) {
        for (final p in prix.where((p) => p.offre && p.magasin == magasin && normaliser(p.produit) == normaliser(nom))) {
          p.offre = false;
        }
      }
      final c = catalogue?.trouver(nom);
      prix.add(Prix(c != null && c.sur ? c.produit.nom : nom, magasin, l.prix, DateTime.now(), offre: l.promo, lot: lot, debut: l.promo ? (l.debut ?? DateTime.now()) : null, fin: l.promo ? l.fin : null, url: l.url));
      l.promo ? promos++ : simples++;
    }
    await _persisterPrix();
    notifyListeners();
    return (promos, simples);
  }

  /// Ajoute des prix venus d'une source publique (Open Prices) sans créer de doublon. Retourne le nombre de prix nouveaux.
  Future<int> ajouterPrixExternes(List<Prix> nouveaux) async {
    final connus = {for (final p in prix) p.cle};
    final ajoutes = [for (final n in nouveaux) if (!estNonAlimentaire(n.produit) && !produitExclu(n.produit) && connus.add(n.cle)) n];
    if (ajoutes.isEmpty) return 0;
    prix.addAll(ajoutes);
    await _persisterPrix();
    notifyListeners();
    return ajoutes.length;
  }

  // --- réglages du plan ---
  int get maxMagasins => prefs?.getInt('maxMagasins') ?? 3;
  double get gainMin => prefs?.getDouble('gainMin') ?? 2.0;
  String get modeTrajet => prefs?.getString('modeTrajet') ?? 'Voiture';
  /// Crée un magasin (Spar, Carrefour City, Biocoop…) : il rejoint la liste des magasins proposés partout.
  Future<void> ajouterEnseigne(String nom) async {
    final n = nom.trim();
    if (n.isEmpty || enseignes.any((e) => e.toLowerCase() == n.toLowerCase())) return;
    await prefs?.setStringList('enseignes', [...enseignes, n]);
    notifyListeners();
  }

  List<String> get enseignes => prefs?.getStringList('enseignes') ?? [];
  Future<void> reglerPlan({int? maxMagasins, double? gainMin, String? mode}) async {
    if (maxMagasins != null) await prefs?.setInt('maxMagasins', maxMagasins);
    if (gainMin != null) await prefs?.setDouble('gainMin', gainMin);
    if (mode != null) await prefs?.setString('modeTrajet', mode);
    notifyListeners();
  }

  // --- prix ---
  Future<void> ajouterPrix(String produit, String magasin, double valeur, {bool offre = false, DateTime? date, double qte = 0, String unite = 'pièce', String? lot, DateTime? debut, DateTime? fin, String? url}) async {
    final p = Prix(offre ? nettoyerNom(produit) : produit.trim(), magasin, valeur, date ?? DateTime.now(), offre: offre, qte: qte, unite: unite, lot: lot, debut: debut, fin: fin, url: url);
    prix.add(p);
    await _persisterPrix();
    notifyListeners();
  }

  Future<void> _persisterPrix() async {
    final db = _db;
    if (db == null) return;
    // une seule transaction, en lot : bien plus rapide que des écritures une par une
    await db.transaction((t) async {
      await t.delete('prix');
      final lot = t.batch();
      for (final p in prix) {
        lot.insert('prix', {'produit': p.produit, 'magasin': p.magasin, 'valeur': p.valeur, 'date': p.date.toIso8601String(), 'offre': p.offre ? 1 : 0, 'qte': p.qte, 'unite': p.unite, 'lot': p.lot, 'debut': p.debut?.toIso8601String(), 'fin': p.fin?.toIso8601String(), 'url': p.url});
      }
      await lot.commit(noResult: true);
    });
  }

  /// Une promo dont la date de fin est passée n'est plus une promo : on garde son prix comme prix relevé.
  Future<int> expirerOffres({DateTime? aujourdhui}) async {
    final auj = aujourdhui ?? DateTime.now();
    final jour = DateTime(auj.year, auj.month, auj.day);
    var n = 0;
    for (final p in prix) {
      if (p.offre && p.fin != null && p.fin!.isBefore(jour)) {
        p.offre = false;
        n++;
      }
    }
    if (n > 0) {
      await _persisterPrix();
      notifyListeners();
    }
    return n;
  }

  /// Corrige un prix déjà enregistré (ex. venu d'un ticket mal lu).
  Future<void> modifierPrix(Prix p, {String? produit, String? magasin, double? valeur, DateTime? date}) async {
    if (produit != null && produit.trim().isNotEmpty) p.produit = produit.trim();
    if (magasin != null) p.magasin = magasin;
    if (valeur != null && valeur > 0) p.valeur = valeur;
    if (date != null) p.date = date;
    await _persisterPrix();
    notifyListeners();
  }

  Future<void> supprimerPrix(Prix p) async {
    prix.remove(p);
    final ps = Map<String, String>.from(jsonDecode(prefs?.getString('prix_supprimes') ?? '{}'))..[p.cle] = DateTime.now().toIso8601String();
    await prefs?.setString('prix_supprimes', jsonEncode(ps));
    await _persisterPrix();
    notifyListeners();
  }

  /// Prix connu d'un article dans un magasin. Un prix récent (≤ 30 j) passe avant un ancien, même moins cher ;
  /// au-delà de 90 jours il est ignoré. Pour une famille entière, le moins cher.
  Prix? dernierPrix(String produit, String magasin) => _memo('dp|$produit|$magasin', () => _dernierPrix(produit, magasin));
  /// Index des prix par magasin : nom normalisé, produit de la base, famille (calculé une fois par état).
  Map<String, ({Map<String, List<Prix>> nom, Map<String, List<Prix>> produit, Map<String, List<Prix>> famille})> get _index => _memo('index', () {
        final m = <String, ({Map<String, List<Prix>> nom, Map<String, List<Prix>> produit, Map<String, List<Prix>> famille})>{};
        for (final p in prix) {
          final e = m[p.magasin] ??= (nom: <String, List<Prix>>{}, produit: <String, List<Prix>>{}, famille: <String, List<Prix>>{});
          (e.nom[normaliser(p.produit)] ??= []).add(p);
          final pp = catalogue?.trouver(p.produit)?.produit;
          if (pp != null) {
            (e.produit[pp.nom] ??= []).add(p);
            (e.famille[pp.famille] ??= []).add(p);
          }
        }
        return m;
      });

  List<Prix> _candidats(String article, String magasin) {
    final e = _index[magasin];
    if (e == null) return const [];
    final out = <Prix>{...?e.nom[normaliser(article)]};
    final cat = catalogue;
    if (cat != null) {
      final fam = cat.familleNommee(article);
      if (fam != null) {
        out.addAll(e.famille[fam] ?? const []);
      } else {
        final pa = cat.trouver(article);
        if (pa != null) out.addAll(e.produit[pa.produit.nom] ?? const []);
      }
    }
    return out.toList();
  }

  Prix? _dernierPrix(String produit, String magasin) {
    final pris = _candidats(produit, magasin).where((p) => filtreOk(produit, p)).toList();
    if (pris.isEmpty) return null;
    final now = DateTime.now();
    final valides = pris.where((p) => now.difference(p.date).inDays <= 90).toList();
    if (valides.isEmpty) return null;
    final recents = valides.where((p) => now.difference(p.date).inDays <= 30).toList();
    final pool = recents.isNotEmpty ? recents : valides;
    if (catalogue?.familleNommee(produit) != null) return pool.reduce((a, b) => a.pu <= b.pu ? a : b);
    return pool.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
  }

  /// Dernier prix, même ancien (pour l'affichage « estimation »).
  /// Meilleur prix connu d'un produit (le moins cher au kg/L ou à l'unité, tous magasins), ou null.
  Prix? meilleurPrix(String produit) => _memo('mp|$produit', () {
        Prix? b;
        double cle(Prix p) => p.auKgL ? p.pu : p.valeur;
        for (final m in {for (final p in prix) if (normaliser(p.produit) == normaliser(produit)) p.magasin}) {
          final p = dernierPrixAncien(produit, m);
          if (p != null && (b == null || cle(p) < cle(b))) b = p;
        }
        return b;
      });
  Prix? dernierPrixAncien(String produit, String magasin) => _memo('dpa|$produit|$magasin', () => _dernierPrixAncien(produit, magasin));
  Prix? _dernierPrixAncien(String produit, String magasin) {
    final pris = _candidats(produit, magasin);
    return pris.isEmpty ? null : pris.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
  }

  // ===== Filtres par article : pas ce produit, seulement celui-ci, bio, marques, taille =====
  Map<String, dynamic> get _filtres => _memo('filtres', () => Map<String, dynamic>.from(jsonDecode(prefs?.getString('filtres') ?? '{}')));
  Map<String, dynamic> filtreDe(String article) => Map<String, dynamic>.from(_filtres[normaliser(article)] ?? {});
  Future<void> reglerFiltre(String article, {List<String>? exclus, String? seulement, bool? bio, double? tailleMin, List<String>? marques, bool effacerSeulement = false}) async {
    final f = _filtres;
    final c = Map<String, dynamic>.from(f[normaliser(article)] ?? {});
    if (exclus != null) c['exclus'] = exclus;
    if (seulement != null) c['seulement'] = seulement;
    if (effacerSeulement) c.remove('seulement');
    if (bio != null) c['bio'] = bio;
    if (tailleMin != null) c['tailleMin'] = tailleMin;
    if (marques != null) c['marques'] = marques;
    f[normaliser(article)] = c;
    await prefs?.setString('filtres', jsonEncode(f));
    notifyListeners();
  }

  bool filtreOk(String article, Prix p) {
    final f = filtreDe(article);
    if (f.isEmpty) return true;
    final n = normaliser(p.produit);
    if ((f['exclus'] as List? ?? []).map((e) => normaliser(e.toString())).contains(n)) return false;
    if (f['seulement'] != null && normaliser(f['seulement']) != n) return false;
    if (f['bio'] == true && !n.contains('bio')) return false;
    if (((f['tailleMin'] as num?) ?? 0) > 0 && p.qte > 0 && p.qte < (f['tailleMin'] as num)) return false;
    final marques = (f['marques'] as List? ?? []).map((e) => normaliser(e.toString())).where((e) => e.isNotEmpty).toList();
    if (marques.isNotEmpty && !marques.any(n.contains)) return false;
    return true;
  }

  // ===== Rayons personnalisables =====
  List<String> get rayons {
    final l = prefs?.getStringList('rayons');
    if (l == null) return rayonsParDefaut;
    // nouveau rayon par défaut ajouté pour les utilisateurs existants (une seule fois, ils peuvent le supprimer ensuite)
    if (!l.contains('Biscuits & gâteaux') && prefs?.getBool('rayon_biscuits') != true) {
      prefs?.setBool('rayon_biscuits', true);
      final i = l.indexOf('Épicerie');
      final n = [...l]..insert(i < 0 ? l.length : i + 1, 'Biscuits & gâteaux');
      prefs?.setStringList('rayons', n);
      return n;
    }
    return l;
  }
  Future<void> _rayons(List<String> r) async {
    await prefs?.setStringList('rayons', r);
    notifyListeners();
  }
  Future<void> ajouterRayon(String nom) async {
    if (nom.trim().isEmpty || rayons.contains(nom.trim())) return;
    await _rayons([...rayons, nom.trim()]);
  }
  Future<void> renommerRayon(String ancien, String nouveau) async {
    if (nouveau.trim().isEmpty) return;
    for (final a in articles.where((a) => a.rayon == ancien)) {
      a.rayon = nouveau.trim();
      a.modifie = DateTime.now();
    }
    await _rayons([for (final r in rayons) r == ancien ? nouveau.trim() : r]);
    await _modifie();
  }
  /// Fusionne [absorbe] dans [garde] : ses articles passent dans [garde].
  Future<void> fusionnerRayons(String garde, String absorbe) async {
    for (final a in articles.where((a) => a.rayon == absorbe)) {
      a.rayon = garde;
      a.modifie = DateTime.now();
    }
    await _rayons(rayons.where((r) => r != absorbe).toList());
    await _modifie();
  }
  /// Un rayon vide seulement.
  Future<bool> supprimerRayon(String nom) async {
    if (articles.any((a) => a.rayon == nom)) return false;
    await _rayons(rayons.where((r) => r != nom).toList());
    return true;
  }

  // ===== Région, trajet, domiciles, cartes =====
  Point? get depart {
    final la = prefs?.getDouble('depart_lat'), lo = prefs?.getDouble('depart_lon');
    return la == null || lo == null ? null : Point(la, lo);
  }
  Future<void> reglerDepart(Point p) async {
    final ancien = depart;
    // nouvelle adresse (plus de ~100 m) : les magasins de l'ancien endroit ne valent plus, ils sont relus par la mise à jour
    if (ancien != null && ((ancien.lat - p.lat).abs() > 0.001 || (ancien.lon - p.lon).abs() > 0.001)) await prefs?.remove('magasins_osm');
    await prefs?.setDouble('depart_lat', p.lat);
    await prefs?.setDouble('depart_lon', p.lon);
    notifyListeners();
  }
  List<MagasinOsm> get magasinsProches {
    final masques = (prefs?.getStringList('magasins_masques') ?? []).toSet();
    return [
      for (final m in jsonDecode(prefs?.getString('magasins_osm') ?? '[]'))
        if (!masques.contains(_cleMagasin(m['n'], (m['la'] as num).toDouble(), (m['lo'] as num).toDouble()))) MagasinOsm(m['n'], m['a'], (m['la'] as num).toDouble(), (m['lo'] as num).toDouble())
    ];
  }

  /// Rayon de recherche des magasins autour du domicile (par lieu), en km.
  static const rayonsKm = [3, 5, 8, 15, 20, 30, 40, 50];
  double get rayonKm => prefs?.getDouble('rayon_km') ?? 8;
  Future<void> reglerRayon(double km) async {
    final avant = rayonKm;
    await prefs?.setDouble('rayon_km', km);
    // rayon réduit : on garde les magasins déjà connus qui restent dans le nouveau rayon (rien n'est perdu si le serveur de cartes est en panne)
    final dep = depart;
    if (km < avant && dep != null) {
      final reste = [for (final m in magasinsProches) if (volDOiseau(dep, Point(m.lat, m.lon)) <= km) m];
      await prefs?.setString('magasins_osm', jsonEncode([for (final m in reste) {'n': m.nom, 'a': m.adresse, 'la': m.lat, 'lo': m.lon}]));
    }
    notifyListeners();
  }

  /// Magasin préféré par enseigne (par lieu) : clé du magasin choisi, ou rien = le plus proche.
  Map<String, String> get favorisMagasins => (jsonDecode(prefs?.getString('magasins_favoris') ?? '{}') as Map).cast<String, String>();
  static String cleDe(MagasinOsm m) => _cleMagasin(m.nom, m.lat, m.lon);
  MagasinOsm? favoriDe(String enseigne) {
    final k = favorisMagasins[enseigne];
    if (k == null) return null;
    for (final m in magasinsProches) {
      if (cleDe(m) == k && enseigneDe(m.nom, [enseigne]) != null) return m;
    }
    return null;
  }

  Future<void> choisirFavori(String enseigne, MagasinOsm? m) async {
    final f = favorisMagasins;
    if (m == null) {
      f.remove(enseigne);
    } else {
      f[enseigne] = cleDe(m);
    }
    await prefs?.setString('magasins_favoris', jsonEncode(f));
    notifyListeners();
  }

  /// Tous les magasins d'une enseigne autour du domicile, du plus proche au plus loin.
  List<MagasinOsm> magasinsDeEnseigne(String nom) {
    final dep = depart;
    final l = [for (final m in magasinsProches) if (enseigneDe(m.nom, [nom]) != null) m];
    if (dep != null) l.sort((a, b) => volDOiseau(dep, Point(a.lat, a.lon)).compareTo(volDOiseau(dep, Point(b.lat, b.lon))));
    return l;
  }

  static String _cleMagasin(String nom, double lat, double lon) => '$nom|${lat.toStringAsFixed(4)}|${lon.toStringAsFixed(4)}';

  /// Cache un magasin faux ou fermé : il n'est plus proposé nulle part, le suivant le plus proche le remplace.
  Future<void> masquerMagasin(MagasinOsm m) async {
    final l = <String>[...(prefs?.getStringList('magasins_masques') ?? <String>[]), _cleMagasin(m.nom, m.lat, m.lon)];
    await prefs?.setStringList('magasins_masques', l);
    notifyListeners();
  }

  /// Dernière liste valide de magasins : jamais effacée sur un échec du serveur de cartes (seulement remplacée par une nouvelle liste valide,
  /// ou retirée si l'adresse change). Relue au plus une fois par semaine, ou dès que le lieu ou le rayon change.
  Future<void> enregistrerMagasins(List<MagasinOsm> l) async {
    await prefs?.setString('magasins_osm', jsonEncode([for (final m in l) {'n': m.nom, 'a': m.adresse, 'la': m.lat, 'lo': m.lon}]));
    await prefs?.setString('magasins_date', DateTime.now().toIso8601String());
    notifyListeners();
  }

  bool get magasinsAnciens {
    final d = DateTime.tryParse(prefs?.getString('magasins_date') ?? '');
    return d == null || DateTime.now().difference(d) > const Duration(days: 7);
  }
  // actif d'office dès qu'une adresse est saisie ; le choix explicite de l'utilisateur passe avant
  bool get trajetActif => prefs?.getBool('trajet_actif') ?? adresse.trim().isNotEmpty;
  double get prixLitre => prefs?.getDouble('prix_litre') ?? 1.75;
  double get conso => prefs?.getDouble('conso') ?? 6.5;
  Future<void> reglerTrajet({bool? actif, double? prixLitre, double? conso}) async {
    if (actif != null) await prefs?.setBool('trajet_actif', actif);
    if (prixLitre != null) await prefs?.setDouble('prix_litre', prixLitre);
    if (conso != null) await prefs?.setDouble('conso', conso);
    notifyListeners();
  }

  Map<String, String> get codesCartes => Map<String, String>.from(jsonDecode(prefs?.getString('codes_cartes') ?? '{}'));
  Future<void> reglerCarte(String enseigne, String? code) async {
    final m = codesCartes;
    if (code == null || code.isEmpty) {
      m.remove(enseigne);
    } else {
      m[enseigne] = code;
    }
    await prefs?.setString('codes_cartes', jsonEncode(m));
    final c = {...cartes};
    code == null || code.isEmpty ? c.remove(enseigne) : c.add(enseigne);
    await prefs?.setStringList('cartes', c.toList());
    notifyListeners();
  }

  /// Plusieurs domiciles : chacun garde adresse, pays, enseignes et cartes ; on bascule d'un clic.
  List<Map<String, dynamic>> get domiciles => (jsonDecode(prefs?.getString('domiciles') ?? '[]') as List).cast<Map<String, dynamic>>();
  String get domicileActif => prefs?.getString('domicile_actif') ?? 'Principal';
  Map<String, dynamic> _instantane() => {'nom': domicileActif, 'pays': pays, 'adresse': adresse, 'enseignes': enseignes, 'cartes': cartes, 'lat': depart?.lat, 'lon': depart?.lon, 'magasins': prefs?.getString('magasins_osm') ?? '[]', 'rayon': rayonKm, 'favoris': prefs?.getString('magasins_favoris') ?? '{}'};
  Future<void> _ecrireDomicile(Map<String, dynamic> d) async {
    await _echangerPrix(pays, d['pays'] ?? 'France');
    await prefs?.setString('pays', d['pays'] ?? 'France');
    await prefs?.setString('adresse', d['adresse'] ?? '');
    await prefs?.setStringList('enseignes', List<String>.from(d['enseignes'] ?? []));
    await prefs?.setStringList('cartes', List<String>.from(d['cartes'] ?? []));
    if (d['lat'] != null) {
      await prefs?.setDouble('depart_lat', (d['lat'] as num).toDouble());
      await prefs?.setDouble('depart_lon', (d['lon'] as num).toDouble());
    } else {
      await prefs?.remove('depart_lat');
      await prefs?.remove('depart_lon');
    }
    await prefs?.setString('magasins_osm', d['magasins'] ?? '[]');
    await prefs?.setDouble('rayon_km', ((d['rayon'] as num?) ?? 8).toDouble());
    await prefs?.setString('magasins_favoris', (d['favoris'] as String?) ?? '{}');
    await prefs?.setString('domicile_actif', d['nom']);
  }
  Future<void> ajouterDomicile(String nom) async {
    final liste = domiciles.where((d) => d['nom'] != domicileActif).toList()..add(_instantane());
    await prefs?.setString('domiciles', jsonEncode(liste));
    await _ecrireDomicile({'nom': nom, 'pays': pays, 'adresse': '', 'enseignes': enseignes, 'cartes': <String>[], 'lat': null, 'magasins': '[]', 'rayon': 8.0, 'favoris': '{}'});
    notifyListeners();
  }
  Future<void> changerDomicile(String nom) async {
    final liste = domiciles;
    final cible = liste.firstWhere((d) => d['nom'] == nom, orElse: () => {});
    if (cible.isEmpty) return;
    final reste = liste.where((d) => d['nom'] != nom && d['nom'] != domicileActif).toList()..add(_instantane());
    await prefs?.setString('domiciles', jsonEncode(reste));
    await _ecrireDomicile(cible);
    notifyListeners();
  }
  List<String> get nomsDomiciles => [domicileActif, ...domiciles.map((d) => d['nom'] as String).where((n) => n != domicileActif)];

  // --- liste ---
  Future<void> _persister() async {
    final db = _db;
    if (db != null) {
      await db.transaction((t) async {
        await t.delete('articles');
        for (final a in articles) {
          await t.insert('articles', {'nom': a.nom, 'rayon': a.rayon, 'coche': a.coche ? 1 : 0, 'quantite': a.quantite, 'unite': a.unite, 'favori': a.favori ? 1 : 0, 'modifie': a.modifie.toIso8601String()});
        }
      });
    }
  }

  /// Chaque modification crée aussitôt une sauvegarde (on garde les 5 dernières).
  Future<void> _sauvegarder() async {
    final s = Sauvegarde(_nextId++, DateTime.now(), articles.map((a) => Article(a.nom, a.rayon, coche: a.coche)).toList());
    sauvegardes.insert(0, s);
    while (sauvegardes.length > 5) {
      sauvegardes.removeLast();
    }
    final db = _db;
    if (db != null) {
      await db.insert('sauvegardes', {'id': s.id, 'date': s.date.toIso8601String(), 'json': jsonEncode(s.articles.map((a) => a.toJson()).toList())});
      await db.delete('sauvegardes', where: 'id NOT IN (SELECT id FROM sauvegardes ORDER BY id DESC LIMIT 5)');
    }
  }

  Future<void> _modifie() async {
    await _persister();
    await _sauvegarder();
    notifyListeners();
  }

  bool contient(String nom) => articles.any((a) => a.nom.toLowerCase() == nom.toLowerCase());

  Future<void> ajouter(String nom, String rayon) async {
    if (nom.trim().isEmpty || contient(nom.trim())) return;
    articles.add(Article(nom.trim(), rayon));
    await _modifie();
  }

  Future<void> basculer(Article a) async {
    a.coche = !a.coche;
    a.modifie = DateTime.now();
    await _modifie();
  }

  Future<void> toutCocher(bool v, Iterable<Article> cible) async {
    for (final a in cible) {
      a.coche = v;
      a.modifie = DateTime.now();
    }
    await _modifie();
  }

  Future<void> retirer(Article a) async {
    articles.remove(a);
    await _noterSuppression([a.cle]);
    await _modifie();
  }

  /// Restaure une sauvegarde (la liste actuelle est elle-même sauvegardée avant).
  Future<void> restaurer(Sauvegarde s) async {
    final reste = s.articles.map((a) => a.cle).toSet();
    await _noterSuppression([for (final a in articles) if (!reste.contains(a.cle)) a.cle]);
    articles
      ..clear()
      ..addAll(s.articles.map((a) => Article(a.nom, a.rayon, coche: a.coche)));
    await _modifie();
  }

  /// Promos en cours : magasin -> rayon -> prix (rayon = celui du produit de la base, sinon « Autres »).
  Map<String, Map<String, List<Prix>>> promosGroupees() => _memo('promos', () {
        final m = <String, Map<String, List<Prix>>>{};
        for (final p in prix.where((p) => p.offre)) {
          final r = catalogue?.trouver(p.produit)?.produit.rayon ?? rayonProbable(p.produit);
          ((m[p.magasin] ??= {})[r] ??= []).add(p);
        }
        for (final r in m.values) {
          for (final l in r.values) {
            l.sort((a, b) => a.produit.compareTo(b.produit));
          }
        }
        return m;
      });

  // ===== Taille du texte (petit / moyen / grand) =====
  double get echelleTexte => prefs?.getDouble('echelle_texte') ?? 1.0;
  double get echelleIcones_ => prefs?.getDouble('echelle_icones') ?? 1.2;
  Future<void> reglerEchelleIcones(double v) async {
    echelleIcones = v;
    await prefs?.setDouble('echelle_icones', v);
    notifyListeners();
  }

  Future<void> reglerEchelleTexte(double v) async {
    await prefs?.setDouble('echelle_texte', v);
    notifyListeners();
  }

  // ===== Magasin choisi par article (sinon le moins cher) =====
  Map<String, dynamic> get _magasinsChoisis => _memo('mag_choisis', () => Map<String, dynamic>.from(jsonDecode(prefs?.getString('magasins_choisis') ?? '{}')));
  String? magasinChoisi(String article) => _magasinsChoisis[normaliser(article)] as String?;
  Future<void> reglerMagasinChoisi(String article, String? magasin) async {
    final m = Map<String, dynamic>.from(_magasinsChoisis);
    magasin == null ? m.remove(normaliser(article)) : m[normaliser(article)] = magasin;
    await prefs?.setString('magasins_choisis', jsonEncode(m));
    notifyListeners();
  }

  // ===== Prix : historique, baisses, « toujours bon », doublons =====
  Map<String, List<Prix>> get _historiques => _memo('hist', () {
        final m = <String, List<Prix>>{};
        for (final p in prix) {
          (m['${normaliser(p.produit)}|${p.magasin}'] ??= []).add(p);
        }
        for (final l in m.values) {
          l.sort((a, b) => a.date.compareTo(b.date));
        }
        return m;
      });
  List<Prix> historique(String produit, String magasin) => _historiques['${normaliser(produit)}|$magasin'] ?? const [];

  /// Variation du dernier prix par rapport au précédent (en %, négatif = baisse), ou null.
  double? variation(String produit, String magasin) {
    final h = historique(produit, magasin).where((p) => !p.offre).toList(); // les promos ne comptent pas : ce ne sont pas de vraies baisses
    if (h.length < 2) return null;
    final a = h[h.length - 2].pu, b = h.last.pu;
    return a <= 0 ? null : (b - a) / a * 100;
  }

  /// Produits dont un prix a baissé d'au moins [seuil] % : (produit, magasin, %).
  List<(String, String, double)> baisses({double seuil = 5}) => _memo('baisses$seuil', () => _baisses(seuil));
  List<(String, String, double)> _baisses(double seuil) {
    final vus = <String>{};
    final out = <(String, String, double)>[];
    for (final p in prix.where((p) => !p.offre)) {
      final k = '${normaliser(p.produit)}|${p.magasin}';
      if (!vus.add(k)) continue;
      final v = variation(p.produit, p.magasin);
      if (v != null && v <= -seuil) out.add((p.produit, p.magasin, v));
    }
    out.sort((a, b) => a.$3.compareTo(b.$3));
    return out;
  }

  // ===== Alertes de baisse de prix =====
  bool get alertesPrix => prefs?.getBool('alertes_prix') ?? true;
  Future<void> reglerAlertesPrix(bool v) async {
    await prefs?.setBool('alertes_prix', v);
    notifyListeners();
  }

  /// Produits suivis à la main (en plus de ceux de la Liste, suivis d'office).
  Set<String> get suivis => (prefs?.getStringList('suivis') ?? []).toSet();
  bool estSuivi(String nom) => suivis.any((n) => normaliser(n) == normaliser(nom));
  Future<void> basculerSuivi(String nom) async {
    final l = suivis..removeWhere((n) => normaliser(n) == normaliser(nom));
    if (l.length == suivis.length) l.add(nom);
    await prefs?.setStringList('suivis', l.toList());
    notifyListeners();
  }

  /// Compare le meilleur prix actuel des produits suivis au dernier prix connu à la vérification précédente.
  /// Retourne les vraies baisses (au moins 3 % et 2 centimes) : (produit, magasin, ancien, nouveau). La première vérification note seulement les prix.
  List<(String, String, double, double)> nouvellesBaisses() {
    final ref = Map<String, dynamic>.from(jsonDecode(prefs?.getString('alerte_ref') ?? '{}'));
    // dernier prix déjà annoncé par produit : un prix qui remonte puis redescend au même niveau (promo qui revient) n'est pas une nouvelle baisse
    final annonce = Map<String, dynamic>.from(jsonDecode(prefs?.getString('alerte_annoncee') ?? '{}'));
    final out = <(String, String, double, double)>[];
    final noms = {...articles.map((a) => a.nom), ...suivis};
    for (final nom in noms) {
      final b = meilleurPrix(nom);
      if (b == null) continue;
      final v = b.auKgL ? b.pu : b.valeur;
      final k = normaliser(nom);
      final ancien = (ref[k] as num?)?.toDouble();
      final dejaAnnonce = (annonce[k] as num?)?.toDouble();
      if (ancien != null && v < ancien * 0.97 && ancien - v >= 0.02 && (dejaAnnonce == null || v < dejaAnnonce - 0.005)) {
        out.add((nom, b.magasin, ancien, v));
        annonce[k] = v;
      }
      ref[k] = v;
    }
    prefs?.setString('alerte_ref', jsonEncode(ref));
    prefs?.setString('alerte_annoncee', jsonEncode(annonce));
    return alertesPrix ? out : [];
  }

  /// « ✓ Toujours bon » : recopie le dernier prix à la date du jour.
  Future<void> confirmerPrix(Prix p) async {
    final h = historique(p.produit, p.magasin);
    final dernier = h.isEmpty ? p : h.last;
    prix.add(Prix(dernier.produit, dernier.magasin, dernier.valeur, DateTime.now(), offre: dernier.offre, qte: dernier.qte, unite: dernier.unite));
    await _persisterPrix();
    notifyListeners();
  }

  /// Produits que l'utilisateur ne veut pas : leurs prix sont supprimés et ils ne reviennent pas avec les mises à jour.
  Set<String> get produitsExclus => (prefs?.getStringList('produits_exclus') ?? []).toSet();
  bool produitExclu(String nom) => produitsExclus.contains(normaliser(nom));
  Future<int> supprimerProduit(String nom) async {
    final n = await supprimerPrixDuProduit(nom);
    await prefs?.setStringList('produits_exclus', {...produitsExclus, normaliser(nom)}.toList());
    notifyListeners();
    return n;
  }

  /// Une seule fois : retire des promos déjà enregistrées les produits non alimentaires (consoles, pantalons, meubles…).
  Future<void> nettoyerNonAlimentaire() async {
    if (prefs?.getBool('purge_non_alim') == true) return;
    await prefs?.setBool('purge_non_alim', true);
    final favorisOuListe = {for (final a in articles) normaliser(a.nom)};
    final noms = {for (final p in prix) if (p.offre && estNonAlimentaire(p.produit) && !favorisOuListe.contains(normaliser(p.produit))) p.produit};
    for (final n in noms) {
      await supprimerPrixDuProduit(n);
    }
  }

  Set<String> get doublonsIgnores => (prefs?.getStringList('doublons_ignores') ?? []).toSet();
  Future<void> ignorerDoublon(String a, String b) async {
    final k = ([normaliser(a), normaliser(b)]..sort()).join('|');
    await prefs?.setStringList('doublons_ignores', {...doublonsIgnores, k}.toList());
    notifyListeners();
  }

  static List<String> _nombres(String t) => [for (final m in RegExp(r'\d+').allMatches(t)) m.group(0)!];

  /// Produits du carnet de prix qui ont probablement le même sens : même produit de la base, ou noms très proches.
  List<(String, String)> doublons() => _memo('doublons', () {
        final ignores = doublonsIgnores;
        final noms = {for (final p in prix) p.produit}.toList()..sort();
        final nn = [for (final n in noms) normaliser(n)];
        final nombres = [for (final n in nn) _nombres(n).join(',')];
        final out = <(String, String)>[];
        for (var i = 0; i < noms.length; i++) {
          for (var j = i + 1; j < noms.length; j++) {
            final na = nn[i], nb = nn[j];
            final tol = na.length > 8 ? 2 : 1;
            if ((na.length - nb.length).abs() > tol || na == nb) continue;
            if (na.isEmpty || nb.isEmpty || na[0] != nb[0]) continue; // même initiale : évite les comparaisons inutiles
            // des mots courts à une lettre près (Pâtes / Pâté) ou des nombres différents (1000 / 6000 pièces) sont des produits distincts
            if (na.length < 7 || nb.length < 7) continue;
            if (nombres[i] != nombres[j]) continue;
            if (distance(na, nb) > tol) continue;
            final k = ([na, nb]..sort()).join('|');
            if (!ignores.contains(k)) out.add((noms[i], noms[j]));
            if (out.length >= 20) return out;
          }
        }
        return out;
      });

  /// Regroupe deux produits sous le même nom : [garde] remplace [absorbe] dans les prix et la liste.
  Future<void> fusionner(String garde, String absorbe) async {
    for (final p in prix) {
      if (normaliser(p.produit) == normaliser(absorbe)) p.produit = garde;
    }
    articles.removeWhere((a) => normaliser(a.nom) == normaliser(absorbe) && contient(garde));
    await _persisterPrix();
    await _modifie();
  }

  /// Annule un import : supprime tous les prix du lot.
  Future<int> annulerImport(String lot) async {
    final avant = prix.length;
    prix.removeWhere((p) => p.lot == lot);
    await _persisterPrix();
    notifyListeners();
    return avant - prix.length;
  }
  String? get dernierLot => prefs?.getString('dernier_lot');
  Future<String> nouveauLot() async {
    final l = 'lot${DateTime.now().millisecondsSinceEpoch}';
    await prefs?.setString('dernier_lot', l);
    return l;
  }

  // ===== Courses : terminées, dernière liste, favoris, panier habituel =====
  List<Map<String, dynamic>> get _achats => (jsonDecode(prefs?.getString('achats') ?? '[]') as List).cast<Map<String, dynamic>>();

  /// « Courses terminées » : garde la liste, note les achats, retire les articles cochees.
  Future<void> terminerCourses() async {
    final cochees = articles.where((a) => a.coche).toList();
    if (cochees.isEmpty) return;
    await prefs?.setString('derniere_liste', jsonEncode(articles.map((a) => a.toJson()).toList()));
    final achats = _achats..addAll([for (final a in cochees) {'n': a.nom, 'r': a.rayon, 'd': DateTime.now().toIso8601String()}]);
    await prefs?.setString('achats', jsonEncode(achats));
    await _noterSuppression([for (final a in articles) if (a.coche && !a.favori) a.cle]);
    articles.removeWhere((a) => a.coche && !a.favori);
    for (final a in articles.where((a) => a.favori)) {
      a.coche = false;
    }
    await _modifie();
  }

  bool get aUneDerniereListe => (prefs?.getString('derniere_liste') ?? '').isNotEmpty;
  /// « Retrouver ma dernière liste » : ajoute les articles de la liste d'avant qui manquent.
  Future<int> retrouverDerniereListe() async {
    final l = (jsonDecode(prefs?.getString('derniere_liste') ?? '[]') as List).map((e) => Article.fromJson(e)).toList();
    var n = 0;
    for (final a in l) {
      if (!contient(a.nom)) {
        articles.add(Article(a.nom, a.rayon, quantite: a.quantite, unite: a.unite, favori: a.favori));
        n++;
      }
    }
    if (n > 0) await _modifie();
    return n;
  }

  /// Panier habituel : produits achetés au moins 2 fois sur 90 jours, avec la fréquence par mois.
  List<(String, String, double)> panierHabituel() {
    final limite = DateTime.now().subtract(const Duration(days: 90));
    final compte = <String, int>{};
    final rayon = <String, String>{};
    for (final a in _achats) {
      if (DateTime.parse(a['d']).isAfter(limite)) {
        compte[a['n']] = (compte[a['n']] ?? 0) + 1;
        rayon[a['n']] = a['r'];
      }
    }
    final out = [for (final e in compte.entries) if (e.value >= 2) (e.key, rayon[e.key]!, e.value / 3.0)];
    out.sort((a, b) => b.$3.compareTo(a.$3));
    return out;
  }

  Future<void> basculerFavori(Article a) async {
    a.favori = !a.favori;
    a.modifie = DateTime.now();
    await _modifie();
  }

  Future<void> reglerArticle(Article a, {double? quantite, String? unite, String? rayon}) async {
    if (quantite != null && quantite > 0) a.quantite = quantite;
    if (unite != null) a.unite = unite;
    if (rayon != null) a.rayon = rayon;
    a.modifie = DateTime.now();
    await _modifie();
  }

  // ===== Modifier un produit : nom, rayon, suppression =====
  Map<String, String> get _rayonsProduits => Map<String, String>.from(jsonDecode(prefs?.getString('rayons_produits') ?? '{}'));

  /// Rayon d'un produit : celui que l'utilisateur a choisi, sinon [defaut] (base de produits ou rayon deviné).
  String rayonProduit(String nom, String defaut) => _rayonsProduits[normaliser(nom)] ?? defaut;

  /// Rayon d'un produit : choix de l'utilisateur, sinon base de produits, sinon rayon deviné d'après le nom.
  String rayonDe(String n) => rayonProduit(n, estPlat(n) ? rayonProbable(n) : (catalogue?.trouver(n)?.produit.rayon ?? rayonProbable(n)));

  Future<void> reglerRayonProduit(String nom, String rayon) async {
    final m = _rayonsProduits..[normaliser(nom)] = rayon;
    await prefs?.setString('rayons_produits', jsonEncode(m));
    for (final a in articles.where((a) => a.cle == normaliser(nom))) {
      a.rayon = rayon;
      a.modifie = DateTime.now();
    }
    final perso = produitsPerso;
    if (perso.any((j) => normaliser(j['nom'] as String) == normaliser(nom))) {
      for (final j in perso.where((j) => normaliser(j['nom'] as String) == normaliser(nom))) {
        j['rayon'] = rayon;
      }
      await prefs?.setString('produits_perso', jsonEncode(perso));
    }
    await _modifie();
  }

  /// Renomme un produit partout (prix, Liste, icône, rayon, filtres). Si le nouveau nom existe déjà, les deux sont fusionnés.
  /// Renvoie le nom retenu.
  Future<String> renommerProduit(String ancien, String nouveau) async {
    final n = nouveau.trim();
    if (n.isEmpty || n == ancien) return ancien;
    final ka = normaliser(ancien), kn = normaliser(n);
    if (ka != kn && (contient(n) || prix.any((p) => normaliser(p.produit) == kn))) {
      await fusionner(n, ancien);
      return n;
    }
    final ps = Map<String, String>.from(jsonDecode(prefs?.getString('prix_supprimes') ?? '{}'));
    for (final p in prix.where((p) => normaliser(p.produit) == ka)) {
      ps[p.cle] = DateTime.now().toIso8601String(); // l'ancienne clé disparaît chez les autres appareils du foyer
      p.produit = n;
    }
    await prefs?.setString('prix_supprimes', jsonEncode(ps));
    final i = articles.indexWhere((a) => a.cle == ka);
    if (i >= 0) {
      final a = articles[i];
      articles[i] = Article(n, a.rayon, coche: a.coche, quantite: a.quantite, unite: a.unite, favori: a.favori);
      if (ka != kn) await _noterSuppression([ka]);
    }
    final perso = produitsPerso;
    final etaitPerso = perso.any((j) => normaliser(j['nom'] as String) == ka);
    for (final j in perso.where((j) => normaliser(j['nom'] as String) == ka)) {
      j['nom'] = n;
    }
    await prefs?.setString('produits_perso', jsonEncode(perso));
    if (etaitPerso) _catalogue?.produits.removeWhere((p) => normaliser(p.nom) == ka); // recréé sous son nouveau nom ci-dessous
    Future<void> deplacer(String cle) async {
      final m = Map<String, dynamic>.from(jsonDecode(prefs?.getString(cle) ?? '{}'));
      if (m.containsKey(ka)) {
        m[kn] = m.remove(ka);
        await prefs?.setString(cle, jsonEncode(m));
      }
    }
    await deplacer('icones_perso');
    iconesPerso = Map<String, String>.from(jsonDecode(prefs?.getString('icones_perso') ?? '{}'));
    await deplacer('rayons_produits');
    await deplacer('filtres');
    await deplacer('magasins_choisis');
    _cache.clear();
    _catalogue?.vider();
    _appliquerProduitsPerso();
    await _persisterPrix();
    await _modifie();
    return n;
  }

  /// Supprime tous les prix d'un produit (la base de produits n'est jamais touchée). Renvoie le nombre de prix supprimés.
  Future<int> supprimerPrixDuProduit(String nom) async {
    final k = normaliser(nom);
    final a = prix.where((p) => normaliser(p.produit) == k).toList();
    final ps = Map<String, String>.from(jsonDecode(prefs?.getString('prix_supprimes') ?? '{}'));
    for (final p in a) {
      ps[p.cle] = DateTime.now().toIso8601String();
    }
    prix.removeWhere((p) => normaliser(p.produit) == k);
    await prefs?.setString('prix_supprimes', jsonEncode(ps));
    await _persisterPrix();
    notifyListeners();
    return a.length;
  }

  // ===== Foyer : état partageable et fusion =====
  Map<String, String> get _supprimes => Map<String, String>.from(jsonDecode(prefs?.getString('supprimes') ?? '{}'));
  Future<void> _noterSuppression(Iterable<String> cles) async {
    final m = _supprimes;
    final now = DateTime.now().toIso8601String();
    for (final c in cles) {
      m[c] = now;
    }
    await prefs?.setString('supprimes', jsonEncode(m));
  }

  String get foyerCode => prefs?.getString('foyer_code') ?? '';
  List<String> get foyerPairs => prefs?.getStringList('foyer_pairs') ?? [];
  bool get dansUnFoyer => foyerCode.isNotEmpty;
  Future<void> reglerFoyer({String? code, List<String>? pairs}) async {
    if (code != null) await prefs?.setString('foyer_code', code);
    if (pairs != null) await prefs?.setStringList('foyer_pairs', pairs);
    if (code != null) await declarerMoi();
    notifyListeners();
  }

  /// Quitter le foyer : la liste reste telle quelle sur cet appareil.
  Future<void> quitterFoyer() async {
    await prefs?.remove('foyer_code');
    await prefs?.remove('foyer_pairs');
    await prefs?.remove('foyer_membres');
    await prefs?.remove('propositions');
    notifyListeners();
  }

  /// Identité de cet appareil dans le foyer (identifiant aléatoire, nom modifiable).
  String get foyerId {
    var v = prefs?.getString('foyer_id');
    if (v == null) {
      v = DateTime.now().microsecondsSinceEpoch.toRadixString(36) + Random().nextInt(1 << 20).toRadixString(36);
      prefs?.setString('foyer_id', v);
    }
    return v;
  }

  String get foyerNom => prefs?.getString('foyer_nom') ?? '';
  Future<void> reglerFoyerNom(String n) async {
    await prefs?.setString('foyer_nom', n.trim());
    await declarerMoi();
    notifyListeners();
  }

  /// Thème : « defaut » (ardoise et orange), « sombre », « clair ».
  String get theme => prefs?.getString('theme') ?? 'defaut';
  Future<void> reglerTheme(String t) async {
    await prefs?.setString('theme', t);
    notifyListeners();
  }

  bool get foyerAuto => prefs?.getBool('foyer_auto') ?? true;
  Future<void> reglerFoyerAuto(bool v) async {
    await prefs?.setBool('foyer_auto', v);
    notifyListeners();
  }

  /// Membres connus du foyer (cet appareil compris) : [{id, nom, vu}].
  List<Map<String, dynamic>> get foyerMembres => (jsonDecode(prefs?.getString('foyer_membres') ?? '[]') as List).map((m) => Map<String, dynamic>.from(m)).toList();

  /// Dernier arrivant, pour afficher « X a rejoint le foyer ».
  final ValueNotifier<String?> aRejoint = ValueNotifier(null);

  Future<void> declarerMoi() async {
    if (!dansUnFoyer) return;
    final m = foyerMembres;
    final nom = foyerNom.isEmpty ? 'Appareil ${foyerId.substring(0, 3).toUpperCase()}' : foyerNom;
    m.removeWhere((e) => e['id'] == foyerId);
    m.add({'id': foyerId, 'nom': nom, 'vu': DateTime.now().toIso8601String()});
    await prefs?.setString('foyer_membres', jsonEncode(m));
  }

  /// Fusionne la liste de membres reçue. Retourne true si quelque chose a changé.
  bool fusionnerMembres(List<Map<String, dynamic>> distants) {
    if (!dansUnFoyer || distants.isEmpty) return false;
    final m = foyerMembres;
    var change = false;
    for (final d in distants) {
      final i = m.indexWhere((e) => e['id'] == d['id']);
      if (i < 0) {
        m.add(d);
        change = true;
        if (d['id'] != foyerId) aRejoint.value = '${d['nom']}';
      } else if (d['id'] != foyerId && '${d['vu']}'.compareTo('${m[i]['vu']}') > 0) {
        m[i] = d;
      }
    }
    if (change) prefs?.setString('foyer_membres', jsonEncode(m));
    return change;
  }

  /// Ajoute l'adresse d'un appareil qui vient de nous contacter (sans doublon).
  Future<bool> apprendreAdresse(String pair) async {
    final hote = pair.split(':').first;
    if (foyerPairs.any((p) => p.split(':').first == hote)) return false;
    await prefs?.setStringList('foyer_pairs', [...foyerPairs, pair]);
    notifyListeners();
    return true;
  }

  /// Ce que cet appareil partage : articles, prix et suppressions récentes.
  Map<String, dynamic> etat() => {
        'articles': articles.where((a) => !foyerRetenus.contains(a.cle)).map((a) => a.toJson()).toList(),
        'prix': prix.map((p) => p.toJson()).toList(),
        'supprimes': _supprimes,
        'prix_supprimes': Map<String, String>.from(jsonDecode(prefs?.getString('prix_supprimes') ?? '{}')),
        'panier': panier.toList(),
        'panier_maj': _panierMaj,
        'membres': foyerMembres,
        'auteur': foyerNom.isEmpty ? 'Un appareil du foyer' : foyerNom,
      };

  /// Fusion : la modification la plus récente gagne, une suppression plus récente l'emporte.
  /// Avec [demander], les articles AJOUTÉS ou RETIRÉS par l'autre appareil ne sont pas appliqués d'office : ils deviennent des
  /// propositions à accepter (cocher, quantités, prix et panier restent automatiques). Retourne true si quelque chose a changé ici.
  Future<bool> appliquer(Map<String, dynamic> distant, {bool demander = false}) async {
    var change = false;
    final de = (distant['auteur'] ?? 'Un appareil du foyer').toString();
    final supp = _supprimes;
    final suppDist = Map<String, String>.from(distant['supprimes'] ?? {});
    final retraits = <String, String>{}; // retraits proposés : clé → date de la suppression distante
    suppDist.forEach((k, v) {
      final presents = articles.where((a) => a.cle == k && DateTime.parse(v).isAfter(a.modifie));
      if (demander && presents.isNotEmpty) {
        retraits[k] = v; // l'article existe ici : on demande avant de le retirer
      } else if (supp[k] == null || DateTime.parse(v).isAfter(DateTime.parse(supp[k]!))) {
        supp[k] = v;
      }
    });
    for (final j in (distant['articles'] as List? ?? [])) {
      final r = Article.fromJson(j);
      final t = supp[r.cle] ?? suppDist[r.cle];
      if (t != null && DateTime.parse(t).isAfter(r.modifie)) continue; // supprimé après sa dernière modif
      final i = articles.indexWhere((a) => a.cle == r.cle);
      if (i < 0) {
        if (demander) {
          if (_proposer('ajout', r.cle, r.nom, de, r.modifie, article: r.toJson())) change = true;
        } else {
          articles.add(r);
          change = true;
        }
      } else if (r.modifie.isAfter(articles[i].modifie)) {
        articles[i] = r;
        change = true;
      }
    }
    for (final e in retraits.entries) {
      final a = articles.firstWhere((x) => x.cle == e.key);
      if (_proposer('retrait', e.key, a.nom, de, DateTime.parse(e.value))) change = true;
    }
    final avant = articles.length;
    articles.removeWhere((a) {
      final t = supp[a.cle];
      return t != null && DateTime.parse(t).isAfter(a.modifie);
    });
    if (articles.length != avant) change = true;
    await prefs?.setString('supprimes', jsonEncode(supp));
    // prix : union ; les suppressions de prix l'emportent
    final ps = Map<String, String>.from(jsonDecode(prefs?.getString('prix_supprimes') ?? '{}'))..addAll(Map<String, String>.from(distant['prix_supprimes'] ?? {}));
    final connus = {for (final p in prix) p.cle};
    for (final j in (distant['prix'] as List? ?? [])) {
      final r = Prix.fromJson(j);
      if (!connus.contains(r.cle) && !ps.containsKey(r.cle)) {
        prix.add(r);
        change = true;
      }
    }
    final n = prix.length;
    prix.removeWhere((p) => ps.containsKey(p.cle));
    if (prix.length != n) change = true;
    await prefs?.setString('prix_supprimes', jsonEncode(ps));
    // panier coché : pour chaque ligne, la dernière action (cocher ou décocher) l'emporte
    final distMaj = Map<String, String>.from(distant['panier_maj'] ?? {});
    final distPanier = {...((distant['panier'] as List?) ?? []).cast<String>()};
    final mesMaj = _panierMaj;
    final monPanier = panier;
    var panierChange = false;
    distMaj.forEach((k, v) {
      final mien = mesMaj[k];
      if (mien == null || DateTime.parse(v).isAfter(DateTime.parse(mien))) {
        mesMaj[k] = v;
        final veut = distPanier.contains(k);
        if (veut != monPanier.contains(k)) {
          veut ? monPanier.add(k) : monPanier.remove(k);
          panierChange = true;
        }
      }
    });
    if (panierChange || mesMaj.length != _panierMaj.length) {
      await prefs?.setStringList('panier', monPanier.toList());
      await prefs?.setString('panier_maj', jsonEncode(mesMaj));
      if (panierChange) change = true;
    }
    // membres du foyer : union ; un nouveau membre déclenche « X a rejoint »
    if (fusionnerMembres(((distant['membres'] as List?) ?? []).cast<Map>().map((m) => Map<String, dynamic>.from(m)).toList())) change = true;
    if (change) {
      await _persister();
      await _persisterPrix();
      await _sauvegarder();
      notifyListeners();
    }
    return change;
  }

  // ===== Listes modèles (« semaine type ») : listes toutes faites à ajouter à la Liste en un geste =====
  /// [{id, nom, articles: [{nom, rayon, q, u}]}]
  List<Map<String, dynamic>> get modeles => (jsonDecode(prefs?.getString('modeles') ?? '[]') as List).map((m) => Map<String, dynamic>.from(m)).toList();
  Future<void> _ecrireModeles(List<Map<String, dynamic>> l) async {
    await prefs?.setString('modeles', jsonEncode(l));
    notifyListeners();
  }

  Map<String, dynamic>? modele(String id) => modeles.where((m) => m['id'] == id).firstOrNull;

  /// Crée un modèle (vide, ou avec [depuis] : par exemple la liste de courses en cours). Retourne son identifiant.
  Future<String> creerModele(String nom, {Iterable<Article> depuis = const []}) async {
    final l = modeles;
    final id = 'm${DateTime.now().microsecondsSinceEpoch}';
    final n = nom.trim().isEmpty ? 'Ma liste ${l.length + 1}' : nom.trim();
    l.add({'id': id, 'nom': n, 'articles': [for (final a in depuis) {'nom': a.nom, 'rayon': a.rayon, 'q': a.quantite, 'u': a.unite}]});
    await _ecrireModeles(l);
    return id;
  }

  Future<void> renommerModele(String id, String nom) async {
    if (nom.trim().isEmpty) return;
    final l = modeles;
    for (final m in l) {
      if (m['id'] == id) m['nom'] = nom.trim();
    }
    await _ecrireModeles(l);
  }

  Future<void> supprimerModele(String id) async => _ecrireModeles(modeles..removeWhere((m) => m['id'] == id));

  /// Ajoute un produit au modèle (sans doublon). Le rayon est deviné à partir du nom si on ne le donne pas.
  Future<void> ajouterAuModele(String id, String nom, {String? rayon, double quantite = 1, String unite = 'pièce'}) async {
    final n = nom.trim();
    if (n.isEmpty) return;
    final l = modeles;
    for (final m in l) {
      if (m['id'] != id) continue;
      final a = (m['articles'] as List).cast<Map>();
      if (a.any((x) => normaliser(x['nom'].toString()) == normaliser(n))) return;
      final r = rayon ?? rayonDe(n);
      a.add({'nom': n, 'rayon': rayons.contains(r) ? r : rayons.first, 'q': quantite, 'u': unite});
      m['articles'] = a;
    }
    await _ecrireModeles(l);
  }

  Future<void> retirerDuModele(String id, String nom) async {
    final l = modeles;
    for (final m in l) {
      if (m['id'] == id) m['articles'] = [for (final x in (m['articles'] as List)) if (normaliser(x['nom'].toString()) != normaliser(nom)) x];
    }
    await _ecrireModeles(l);
  }

  /// Ajoute les produits du modèle à la Liste (à acheter) ; ceux qui y sont déjà sont remis à acheter. Retourne le nombre de produits ajoutés ou remis.
  Future<int> appliquerModele(String id) async {
    final m = modele(id);
    if (m == null) return 0;
    var n = 0;
    for (final x in (m['articles'] as List)) {
      final nom = x['nom'].toString();
      final i = articles.indexWhere((a) => a.cle == normaliser(nom));
      if (i < 0) {
        articles.add(Article(nom, rayons.contains(x['rayon']) ? x['rayon'] : rayons.first, quantite: (x['q'] as num?)?.toDouble() ?? 1, unite: (x['u'] ?? 'pièce').toString()));
        n++;
      } else if (!articles[i].coche) {
        articles[i]
          ..coche = true
          ..modifie = DateTime.now();
        n++;
      }
    }
    if (n > 0) await _modifie();
    return n;
  }

  // ===== Propositions du foyer : ajouts / retraits demandés par un autre appareil =====
  /// Par défaut ce que font les autres s'applique tout de suite (liste commune en direct) ; l'option « Demander avant… » reste possible.
  bool get foyerDemander => prefs?.getBool('foyer_demander') ?? false;

  // --- ajouts faits hors connexion : leur auteur décide avant qu'ils partent dans la liste commune ---
  Set<String> get foyerRetenus => (prefs?.getStringList('foyer_retenus') ?? []).toSet();
  Set<String> get _foyerConnus => (prefs?.getStringList('foyer_connus') ?? []).toSet();
  DateTime? get foyerDernierOk => DateTime.tryParse(prefs?.getString('foyer_dernier_ok') ?? '');
  /// Noms des produits ajoutés hors connexion, en attente de la réponse de leur auteur (le shell pose la question).
  final ValueNotifier<List<String>?> ajoutsHorsLigne = ValueNotifier(null);
  List<String> _enAttenteHorsLigne = [];

  /// Avant un échange avec le foyer : si cet appareil était hors connexion (plus de [ecart] depuis la dernière synchro réussie),
  /// les produits qu'il a ajoutés entre-temps sont retenus ici et leur auteur est interrogé. Les modifications des autres, elles, s'appliquent d'office.
  void reperAjoutsHorsLigne({Duration ecart = const Duration(minutes: 5)}) {
    final ok = foyerDernierOk;
    if (ok == null || DateTime.now().difference(ok) <= ecart) return;
    final connus = _foyerConnus, retenus = foyerRetenus;
    final nouveaux = [for (final a in articles) if (!connus.contains(a.cle) && !retenus.contains(a.cle) && a.modifie.isAfter(ok)) a];
    if (nouveaux.isEmpty) return;
    prefs?.setStringList('foyer_retenus', {...retenus, for (final a in nouveaux) a.cle}.toList());
    _enAttenteHorsLigne = [for (final a in nouveaux) a.cle];
    ajoutsHorsLigne.value = [for (final a in nouveaux) a.nom];
  }

  /// Réponse de l'auteur : [envoyer] ajoute ces produits à la liste commune ; sinon ils restent seulement ici.
  Future<void> repondreAjoutsHorsLigne(bool envoyer) async {
    if (envoyer) await prefs?.setStringList('foyer_retenus', (foyerRetenus..removeAll(_enAttenteHorsLigne)).toList());
    _enAttenteHorsLigne = [];
    ajoutsHorsLigne.value = null;
    notifyListeners(); // l'état partagé a changé : la synchro automatique l'envoie aussitôt
  }

  /// Après un échange réussi : tout ce qui est ici est connu du foyer.
  Future<void> noterSynchroReussie() async {
    await prefs?.setStringList('foyer_connus', [for (final a in articles) a.cle]);
    await prefs?.setString('foyer_dernier_ok', DateTime.now().toIso8601String());
  }
  Future<void> reglerFoyerDemander(bool v) async {
    await prefs?.setBool('foyer_demander', v);
    notifyListeners();
  }

  /// [{id, type: ajout|retrait, cle, nom, de, t, article?}] en attente de réponse.
  List<Map<String, dynamic>> get propositions => (jsonDecode(prefs?.getString('propositions') ?? '[]') as List).map((m) => Map<String, dynamic>.from(m)).toList();
  Map<String, String> get _refus => Map<String, String>.from(jsonDecode(prefs?.getString('propositions_refus') ?? '{}'));

  /// Dernier lot de propositions reçues (pour prévenir l'utilisateur).
  final ValueNotifier<String?> aPropose = ValueNotifier(null);

  /// Ajoute une proposition (sans doublon, sans reproposer ce qui a été refusé). Retourne true si elle est nouvelle.
  bool _proposer(String type, String cle, String nom, String de, DateTime t, {Map<String, dynamic>? article}) {
    final id = '$type|$cle';
    final refus = _refus[id];
    if (refus != null && !t.isAfter(DateTime.parse(refus))) return false;
    final l = propositions;
    if (l.any((p) => p['id'] == id)) return false;
    l.add({'id': id, 'type': type, 'cle': cle, 'nom': nom, 'de': de, 't': t.toIso8601String(), if (article != null) 'article': article});
    prefs?.setString('propositions', jsonEncode(l));
    aPropose.value = '$de propose des changements à votre Liste';
    return true;
  }

  Future<void> _retirerProposition(String id, {required bool refuse}) async {
    final l = propositions..removeWhere((p) => p['id'] == id);
    await prefs?.setString('propositions', jsonEncode(l));
    if (refuse) {
      final r = _refus..[id] = DateTime.now().toIso8601String();
      await prefs?.setString('propositions_refus', jsonEncode(r));
    }
  }

  /// Accepte des propositions : ajoute les articles, retire ceux qu'on demandait de retirer.
  Future<void> accepterPropositions(Iterable<String> ids) async {
    for (final id in ids.toList()) {
      final p = propositions.where((x) => x['id'] == id).firstOrNull;
      if (p == null) continue;
      if (p['type'] == 'ajout') {
        final a = Article.fromJson(Map<String, dynamic>.from(p['article']));
        if (!articles.any((x) => x.cle == a.cle)) articles.add(a);
        final m = _supprimes..remove(a.cle);
        await prefs?.setString('supprimes', jsonEncode(m));
      } else {
        articles.removeWhere((x) => x.cle == p['cle']);
        final m = _supprimes..[p['cle'] as String] = p['t'] as String;
        await prefs?.setString('supprimes', jsonEncode(m));
      }
      await _retirerProposition(id, refuse: false);
    }
    await _persister();
    await _sauvegarder();
    notifyListeners();
  }

  /// Refuse des propositions : rien ne change ici, et elles ne sont plus reproposées tant que l'autre ne les modifie pas.
  Future<void> refuserPropositions(Iterable<String> ids) async {
    for (final id in ids.toList()) {
      await _retirerProposition(id, refuse: true);
    }
    notifyListeners();
  }

  /// Rejoindre un foyer. [garderAnciens] : les articles déjà présents sont-ils ajoutés à la liste du foyer ?
  /// Non : ils sont retirés d'ici (une sauvegarde les garde) et on repart de la liste du foyer.
  Future<void> rejoindreFoyer(String code, String pair, {required bool garderAnciens}) async {
    if (!garderAnciens && articles.isNotEmpty) {
      await _sauvegarder();
      articles.clear();
      await _persister();
    }
    await reglerFoyer(code: code.trim().toUpperCase(), pairs: [pair.trim()]);
    await declarerMoi();
  }

  // ===== Panier en magasin et positions =====
  Set<String> get panier => (prefs?.getStringList('panier') ?? []).toSet();
  Map<String, String> get _panierMaj => Map<String, String>.from(jsonDecode(prefs?.getString('panier_maj') ?? '{}'));
  Future<void> _ecrirePanier(Set<String> p, Iterable<String> touches) async {
    final m = _panierMaj;
    final now = DateTime.now().toIso8601String();
    for (final k in touches) {
      m[k] = now;
    }
    await prefs?.setStringList('panier', p.toList());
    await prefs?.setString('panier_maj', jsonEncode(m));
    notifyListeners();
  }

  Future<void> basculerPanier(String magasin, String produit) async {
    final p = panier;
    final k = '$magasin|$produit';
    p.contains(k) ? p.remove(k) : p.add(k);
    await _ecrirePanier(p, [k]);
  }

  Future<void> cocherPanier(Iterable<String> cles) async => _ecrirePanier({...panier, ...cles}, cles);

  /// Distance (km) en dessous de laquelle on marche, en mode « Mixte » ; au-delà on prend la voiture.
  double get seuilMarche => prefs?.getDouble('seuil_marche') ?? 1.0;
  Future<void> reglerSeuilMarche(double v) async {
    await prefs?.setDouble('seuil_marche', v);
    notifyListeners();
  }

  Future<void> viderPanier() async {
    final avant = panier;
    await _ecrirePanier({}, avant);
  }

  /// Magasin le plus proche du domicile pour une enseigne (parmi ceux repérés autour, hors masqués).
  MagasinOsm? magasinOsmDe(String nom) => _memo('mc|$nom', () {
        final dep = depart;
        if (dep == null) return null;
        final fav = favoriDe(nom);
        if (fav != null) return fav;
        // Le plus proche de l'enseigne ; on lui préfère un magasin à adresse complète s'il n'est guère plus loin (+0,5 km ou +50 %).
        MagasinOsm? best, bestAdresse;
        double d(MagasinOsm m) => volDOiseau(dep, Point(m.lat, m.lon));
        for (final m in magasinsProches) {
          if (enseigneDe(m.nom, [nom]) == null) continue;
          if (best == null || d(m) < d(best)) best = m;
          if (_adresseComplete(m.adresse) && (bestAdresse == null || d(m) < d(bestAdresse))) bestAdresse = m;
        }
        if (best != null && bestAdresse != null && d(bestAdresse) <= d(best) * 1.5 + 0.5) return bestAdresse;
        return best;
      });

  static bool _adresseComplete(String a) => RegExp(r'\d').hasMatch(a) && a.contains(',');

  Point? positionMagasin(String nom) {
    final m = magasinOsmDe(nom);
    return m == null ? null : Point(m.lat, m.lon);
  }

  /// Texte d'adresse utilisable par Maps/Waze (« Lidl, 12 rue X, 99000 Villeneuve »), ou null si l'adresse OSM est incomplète.
  String? libelleMagasin(String nom) {
    final m = magasinOsmDe(nom);
    if (m == null || !_adresseComplete(m.adresse)) return null;
    return '$nom, ${m.adresse}';
  }
}

/// Met la base à jour (idempotent, exécutée à chaque ouverture) : tables manquantes et colonnes ajoutées depuis les anciennes versions
/// (1.8.0, 1.8.2…), pour que l'enregistrement ne casse jamais sur une base existante.
Future<void> migrerBase(Database db) async {
  Future<void> colonne(String table, String def) async {
    final nom = def.split(' ').first;
    final cols = (await db.rawQuery('PRAGMA table_info($table)')).map((r) => r['name']).toSet();
    if (!cols.contains(nom)) await db.execute('ALTER TABLE $table ADD COLUMN $def');
  }

  await db.execute('CREATE TABLE IF NOT EXISTS articles(nom TEXT, rayon TEXT, coche INTEGER, quantite REAL, unite TEXT, favori INTEGER, modifie TEXT)');
  await db.execute('CREATE TABLE IF NOT EXISTS sauvegardes(id INTEGER PRIMARY KEY, date TEXT, json TEXT)');
  await db.execute('CREATE TABLE IF NOT EXISTS prix(produit TEXT, magasin TEXT, valeur REAL, date TEXT, offre INTEGER)');
  for (final c in ['quantite REAL', 'unite TEXT', 'favori INTEGER', 'modifie TEXT']) {
    await colonne('articles', c);
  }
  for (final c in ['qte REAL', 'unite TEXT', 'lot TEXT', 'debut TEXT', 'fin TEXT', 'url TEXT']) {
    await colonne('prix', c);
  }
}
