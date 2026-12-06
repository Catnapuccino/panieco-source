// Extrait les supermarchés de France et de Belgique (OpenStreetMap, via Geofabrik) vers assets/magasins_fr_be.tsv.
//
// À lancer une fois par version, depuis le dossier du projet, avec le Dart de Flutter (rien à installer) :
//
//   B:\flutter\bin\dart run tools/extraire_magasins.dart --telecharger
//   B:\flutter\bin\dart run tools/extraire_magasins.dart fichier1.shp.zip https://…/autre.shp.zip
//
// Entrée : les « shapefiles gratuits » de Geofabrik : la France par régions (22 fichiers, europe/france/<région>/<région>-latest-free.shp.zip)
// et la Belgique (europe/belgium/belgium-latest-free.shp.zip). Chaque argument est un fichier local ou une adresse https.
// Pour une adresse, seules les parties utiles de l'archive sont lues (requêtes HTTP par plages : environ 190 Mo au total
// au lieu de plusieurs Go) : couches gis_osm_pois_free_1 (points) et gis_osm_pois_a_free_1 (surfaces : centre du rectangle).
// Sortie : assets/magasins_fr_be.tsv « nom<TAB>latitude<TAB>longitude<TAB>adresse » (adresse vide : ces couches n'en ont pas), trié, sans doublon,
// et assets/localites_fr_be.tsv « nom<TAB>latitude<TAB>longitude » (villes, bourgs, villages, quartiers : l'application en tire « Près de <lieu> »).
// Le rapprochement des enseignes reste fait par l'application (règle stricte, enseigneDe).
//
// Données © contributeurs OpenStreetMap, licence ODbL (https://www.openstreetmap.org/copyright), à citer dans Crédits.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const regionsFrance = [
  'alsace', 'aquitaine', 'auvergne', 'basse-normandie', 'bourgogne', 'bretagne', 'centre', 'champagne-ardenne', 'corse', 'franche-comte',
  'haute-normandie', 'ile-de-france', 'languedoc-roussillon', 'limousin', 'lorraine', 'midi-pyrenees', 'nord-pas-de-calais',
  'pays-de-la-loire', 'picardie', 'poitou-charentes', 'provence-alpes-cote-d-azur', 'rhone-alpes',
];
final urls = [
  for (final r in regionsFrance) 'https://download.geofabrik.de/europe/france/$r/$r-latest-free.shp.zip',
  'https://download.geofabrik.de/europe/belgium/belgium-latest-free.shp.zip',
];
const couches = ['gis_osm_pois_free_1', 'gis_osm_pois_a_free_1'];
// localités (villes, bourgs, villages, quartiers) : servent à afficher « Près de <lieu> » quand un magasin n'a pas d'adresse
const coucheLocalites = 'gis_osm_places_free_1';
const classesLocalites = {'city', 'town', 'village', 'suburb'};
// toujours gardés
const classesSupermarche = {'supermarket', 'department_store'};
// gardés seulement si le nom est celui d'une enseigne de courses connue (sinon : tabacs, boulangeries, etc.)
const classesProximite = {'convenience', 'general', 'greengrocer', 'food'};
final enseignes = RegExp(
    r'\b(lidl|aldi|leclerc|carrefour|intermarch|auchan|super ?u|hyper ?u|u express|march[eé] u|casino|spar|vival|proxi|'
    r'monoprix|franprix|netto|cora|match|g20|colruyt|delhaize|okay|louis delhaize|ad delhaize|biocoop|naturalia|picard|'
    r'grand frais|bi1|leader price|simply market|e\.?leclerc)',
    caseSensitive: false);

/// Accès aux octets d'une archive, locale ou distante (plages HTTP).
abstract class Lecteur {
  Future<int> taille();
  Future<Uint8List> lire(int debut, int n);
  Future<void> fermer();
}

class LecteurFichier implements Lecteur {
  final RandomAccessFile f;
  LecteurFichier(String chemin) : f = File(chemin).openSync();
  @override
  Future<int> taille() async => f.lengthSync();
  @override
  Future<Uint8List> lire(int debut, int n) async {
    f.setPositionSync(debut);
    return f.readSync(n);
  }

  @override
  Future<void> fermer() async => f.closeSync();
}

class LecteurHttp implements Lecteur {
  final Uri url;
  final HttpClient _c = HttpClient();
  int? _taille;
  LecteurHttp(this.url);

  Future<Uint8List> _plage(int a, int b) async {
    final req = await _c.getUrl(url);
    req.headers.set('Range', 'bytes=$a-$b');
    final rep = await req.close();
    if (rep.statusCode == 200) {
      await rep.drain<void>();
      throw HttpException('Le serveur ne gère pas les requêtes par plages', uri: url);
    }
    if (rep.statusCode != 206) {
      await rep.drain<void>();
      throw HttpException('HTTP ${rep.statusCode}', uri: url);
    }
    final total = RegExp(r'/(\d+)\s*$').firstMatch(rep.headers.value('content-range') ?? '')?.group(1);
    if (total != null) _taille = int.parse(total);
    final tampon = BytesBuilder(copy: false);
    await for (final x in rep) {
      tampon.add(x);
    }
    return tampon.takeBytes();
  }

  @override
  Future<int> taille() async {
    if (_taille == null) await _plage(0, 0);
    return _taille!;
  }

  @override
  Future<Uint8List> lire(int debut, int n) => _plage(debut, debut + n - 1);
  @override
  Future<void> fermer() async => _c.close();
}

class EntreeZip {
  final String nom;
  final int methode, tailleCompressee, decalage;
  EntreeZip(this.nom, this.methode, this.tailleCompressee, this.decalage);
}

/// Liste les fichiers d'une archive .zip (y compris Zip64, nécessaire pour les gros fichiers Geofabrik).
Future<List<EntreeZip>> lireRepertoire(Lecteur f) async {
  final taille = await f.taille();
  final queue = taille < 70000 ? taille : 70000;
  final fin = await f.lire(taille - queue, queue);
  var pos = -1;
  for (var i = fin.length - 22; i >= 0; i--) {
    if (fin[i] == 0x50 && fin[i + 1] == 0x4b && fin[i + 2] == 5 && fin[i + 3] == 6) {
      pos = i;
      break;
    }
  }
  if (pos < 0) throw const FormatException('Ce fichier n\'est pas une archive zip.');
  var bd = ByteData.sublistView(fin);
  var nb = bd.getUint16(pos + 10, Endian.little);
  var tailleRep = bd.getUint32(pos + 12, Endian.little);
  var debutRep = bd.getUint32(pos + 16, Endian.little);
  if (nb == 0xFFFF || tailleRep == 0xFFFFFFFF || debutRep == 0xFFFFFFFF) {
    // Zip64 : le « localisateur » est juste avant la fin de répertoire, il indique où lire l'enregistrement Zip64
    final loc = ByteData.sublistView(fin, pos - 20, pos);
    final off64 = loc.getUint64(8, Endian.little);
    final z = ByteData.sublistView(await f.lire(off64, 56));
    nb = z.getUint64(32, Endian.little);
    tailleRep = z.getUint64(40, Endian.little);
    debutRep = z.getUint64(48, Endian.little);
  }
  final rep = await f.lire(debutRep, tailleRep);
  bd = ByteData.sublistView(rep);
  final out = <EntreeZip>[];
  var p = 0;
  for (var i = 0; i < nb && p + 46 <= rep.length; i++) {
    final methode = bd.getUint16(p + 10, Endian.little);
    var comp = bd.getUint32(p + 20, Endian.little);
    var reel = bd.getUint32(p + 24, Endian.little);
    final ln = bd.getUint16(p + 28, Endian.little), le = bd.getUint16(p + 30, Endian.little), lc = bd.getUint16(p + 32, Endian.little);
    var local = bd.getUint32(p + 42, Endian.little);
    final nom = utf8.decode(rep.sublist(p + 46, p + 46 + ln), allowMalformed: true);
    var e = p + 46 + ln;
    final finExtra = e + le;
    while (e + 4 <= finExtra) {
      final id = bd.getUint16(e, Endian.little), taille = bd.getUint16(e + 2, Endian.little);
      if (id == 1) {
        var q = e + 4;
        if (reel == 0xFFFFFFFF) { reel = bd.getUint64(q, Endian.little); q += 8; }
        if (comp == 0xFFFFFFFF) { comp = bd.getUint64(q, Endian.little); q += 8; }
        if (local == 0xFFFFFFFF) { local = bd.getUint64(q, Endian.little); q += 8; }
      }
      e += 4 + taille;
    }
    out.add(EntreeZip(nom, methode, comp, local));
    p += 46 + ln + le + lc;
  }
  return out;
}

/// Contenu décompressé d'un fichier de l'archive.
Future<Uint8List> lireEntree(Lecteur f, EntreeZip e) async {
  final h = ByteData.sublistView(await f.lire(e.decalage, 30));
  final debut = e.decalage + 30 + h.getUint16(26, Endian.little) + h.getUint16(28, Endian.little);
  final brut = await f.lire(debut, e.tailleCompressee);
  if (e.methode == 0) return brut;
  if (e.methode == 8) return Uint8List.fromList(ZLibDecoder(raw: true).convert(brut));
  throw FormatException('Compression zip non gérée (${e.methode}).');
}

/// Formes d'un .shp : (latitude, longitude) du point, ou du centre du rectangle englobant ; null si vide.
Iterable<(double, double)?> lireShp(Uint8List d) sync* {
  final bd = ByteData.sublistView(d);
  var p = 100;
  while (p + 8 <= d.length) {
    final mots = bd.getInt32(p + 4, Endian.big);
    final c = p + 8;
    final t = bd.getInt32(c, Endian.little);
    if (t == 1) {
      yield (bd.getFloat64(c + 12, Endian.little), bd.getFloat64(c + 4, Endian.little));
    } else if ({3, 5, 8, 13, 15, 18, 23, 25, 28}.contains(t)) {
      final x1 = bd.getFloat64(c + 4, Endian.little), y1 = bd.getFloat64(c + 12, Endian.little);
      final x2 = bd.getFloat64(c + 20, Endian.little), y2 = bd.getFloat64(c + 28, Endian.little);
      yield ((y1 + y2) / 2, (x1 + x2) / 2);
    } else {
      yield null;
    }
    p = c + mots * 2;
  }
}

/// Enregistrements d'un .dbf : {champ: texte}, null si supprimé.
Iterable<Map<String, String>?> lireDbf(Uint8List d) sync* {
  final bd = ByteData.sublistView(d);
  final n = bd.getUint32(4, Endian.little);
  final longEntete = bd.getUint16(8, Endian.little), longEnr = bd.getUint16(10, Endian.little);
  final champs = <(String, int)>[];
  for (var p = 32; p < longEntete && d[p] != 0x0D; p += 32) {
    var fin = p;
    while (fin < p + 11 && d[fin] != 0) { fin++; }
    champs.add((ascii.decode(d.sublist(p, fin)), d[p + 16]));
  }
  for (var i = 0; i < n; i++) {
    final debut = longEntete + i * longEnr;
    if (debut + longEnr > d.length) return;
    if (d[debut] == 0x2A) {
      yield null;
      continue;
    }
    var p = debut + 1;
    final out = <String, String>{};
    for (final (nom, ln) in champs) {
      out[nom] = utf8.decode(d.sublist(p, p + ln), allowMalformed: true).trim();
      p += ln;
    }
    yield out;
  }
}

/// Ajoute à [sortie] les lignes « nom\tlat\tlon\t » des supermarchés d'une archive Geofabrik.
Future<void> extraire(String source, Set<String> sortie, [Set<String>? localites]) async {
  final f = source.startsWith('http') ? LecteurHttp(Uri.parse(source)) : LecteurFichier(source);
  try {
    final entrees = await lireRepertoire(f);
    for (final couche in couches) {
      final shp = entrees.where((e) => e.nom.endsWith('$couche.shp')).firstOrNull;
      final dbf = entrees.where((e) => e.nom.endsWith('$couche.dbf')).firstOrNull;
      if (shp == null || dbf == null) {
        stderr.writeln('  couche absente : $couche');
        continue;
      }
      final formes = lireShp(await lireEntree(f, shp)).iterator;
      final attributs = lireDbf(await lireEntree(f, dbf)).iterator;
      while (formes.moveNext() && attributs.moveNext()) {
        final pos = formes.current, attr = attributs.current;
        if (pos == null || attr == null) continue;
        var nom = (attr['name'] ?? '').replaceAll(RegExp(r'[\t\n\r]'), ' ').trim();
        final cl = attr['fclass'] ?? '';
        if (nom.isEmpty) continue;
        if (nom.length > 60) nom = nom.substring(0, 60);
        if (classesSupermarche.contains(cl) || (classesProximite.contains(cl) && enseignes.hasMatch(nom))) {
          sortie.add('$nom\t${double.parse(pos.$1.toStringAsFixed(5))}\t${double.parse(pos.$2.toStringAsFixed(5))}\t');
        }
      }
    }
    final pl = entrees.where((e) => e.nom.endsWith('$coucheLocalites.shp')).firstOrNull;
    final plDbf = entrees.where((e) => e.nom.endsWith('$coucheLocalites.dbf')).firstOrNull;
    if (localites != null && pl != null && plDbf != null) {
      final formes = lireShp(await lireEntree(f, pl)).iterator;
      final attributs = lireDbf(await lireEntree(f, plDbf)).iterator;
      while (formes.moveNext() && attributs.moveNext()) {
        final pos = formes.current, attr = attributs.current;
        if (pos == null || attr == null) continue;
        final nom = (attr['name'] ?? '').replaceAll(RegExp(r'[\t\n\r]'), ' ').trim();
        if (nom.isEmpty || !classesLocalites.contains(attr['fclass'] ?? '')) continue;
        localites.add('${nom.length > 50 ? nom.substring(0, 50) : nom}\t${double.parse(pos.$1.toStringAsFixed(4))}\t${double.parse(pos.$2.toStringAsFixed(4))}');
      }
    }
  } finally {
    await f.fermer();
  }
}

String contenuFichier(Set<String> lignes) =>
    '# Supermarchés France + Belgique, © contributeurs OpenStreetMap (ODbL). Généré par tools/extraire_magasins.dart\n${(lignes.toList()..sort()).join('\n')}\n';

Future<void> main(List<String> args) async {
  final zips = <String>[];
  var sortie = 'assets/magasins_fr_be.tsv';
  var sortieLocalites = 'assets/localites_fr_be.tsv';
  var dl = false;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--telecharger') {
      dl = true;
    } else if (args[i] == '--sortie' && i + 1 < args.length) {
      sortie = args[++i];
    } else if (args[i] == '--sortie-localites' && i + 1 < args.length) {
      sortieLocalites = args[++i];
    } else {
      zips.add(args[i]);
    }
  }
  if (dl) zips.addAll(urls);
  if (zips.isEmpty) {
    stderr.writeln('Indiquez des fichiers ou adresses .shp.zip (Geofabrik) ou --telecharger. Voir l\'en-tête de ce fichier.');
    exit(2);
  }
  final lignes = <String>{}, localites = <String>{};
  for (final z in zips) {
    stdout.writeln('Lecture $z');
    try {
      await extraire(z, lignes, localites);
    } catch (e) {
      stderr.writeln('  échec pour $z : $e');
      exit(1); // un fichier manquant donnerait une liste incomplète : on s'arrête plutôt que d'écrire un résultat tronqué
    }
  }
  File(sortie).writeAsStringSync(contenuFichier(lignes));
  File(sortieLocalites).writeAsStringSync('# Localités France + Belgique, © contributeurs OpenStreetMap (ODbL). Généré par tools/extraire_magasins.dart\n${(localites.toList()..sort()).join('\n')}\n');
  stdout.writeln('${localites.length} localités écrites dans $sortieLocalites');
  stdout.writeln('${lignes.length} magasins écrits dans $sortie (${File(sortie).lengthSync() ~/ 1024} Ko)');
}
