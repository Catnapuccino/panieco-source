import 'catalogue.dart';

class LigneTicket {
  String libelle;
  double prix; // prix unitaire (pièce ou kg), remise déduite
  double quantite;
  String unite; // 'pièce' ou 'kg'
  String? produit; // nom du produit de la base
  bool sur;
  bool coche;
  LigneTicket(this.libelle, this.prix, {this.quantite = 1, this.unite = 'pièce', this.produit, this.sur = false, this.coche = true});
}

class TicketLu {
  final String? magasin;
  final DateTime? date;
  final List<LigneTicket> lignes;
  TicketLu(this.magasin, this.date, this.lignes);
}

const enseignesConnues = {
  'lidl': 'Lidl', 'aldi': 'Aldi', 'leclerc': 'Leclerc', 'carrefour': 'Carrefour', 'intermarche': 'Intermarché',
  'auchan': 'Auchan', 'super u': 'Super U', 'hyper u': 'Super U', 'u express': 'Super U', 'colruyt': 'Colruyt', 'delhaize': 'Delhaize',
  'cora': 'Cora', 'casino': 'Casino', 'monoprix': 'Monoprix', 'franprix': 'Franprix', 'picard': 'Picard', 'netto': 'Netto',
};

const _ignores = [
  'total', 'tva', 'carte', 'cb ', 'espece', 'rendu', 'monnaie', 'a payer', 'paye', 'merci', 'ticket', 'siret', 'tel',
  'cagnotte', 'article', 'bancaire', 'sans contact', 'visa', 'mastercard', 'caisse', 'caissier', 'hote', 'montant', 'avoir', 'points',
  'cheque', 'net a payer', 'sous total', 'remboursement', 'www', 'facture', 'bienvenue', 'a bientot',
];

const _flags = r'(?:\s*[A-Za-z]{1,2}){0,3}\s*$';
final _prix = RegExp(r'(-?\d{1,4}[,.]\d{2})\s*(?:€|eur|euros)?' + _flags);
// « Libellé  PU  Qté  Total  A T »
final _ligneComplete = RegExp(r'^(.+?)\s+(\d{1,4}[,.]\d{2})\s+(\d{1,3})\.?\s+(\d{1,4}[,.]\d{2})' + _flags);
// qté collée au prix unitaire : « Fuet extra  2,091  2,09 A T »
final _ligneCollee = RegExp(r'^(.+?)\s+(\d{1,4}[,.]\d{2})(\d)\s+(\d{1,4}[,.]\d{2})' + _flags);
// nom perdu : « 1,30  2  2  2,60 A I »
final _ligneSansNom = RegExp(r'^(\d{1,4}[,.]\d{2})((?:\s+\d{1,3}\.?)+)\s+(\d{1,4}[,.]\d{2})' + _flags);
// total absent : « Canelé  0.69  3 »
final _ligneSansTotal = RegExp(r'^(.+?)\s+(\d{1,4}[,.]\d{2})\s+(\d{1,2})\s*$');
final _lettres = RegExp(r'[A-Za-zÀ-ÿ]{2}');
final _qte = RegExp(r'^\s*(\d+)\s*[xX*]\s*(\d{1,4}[,.]\d{2})');
final _poids = RegExp(r'(\d+[,.]\d+)\s*kg\s*[xX*]\s*(\d{1,4}[,.]\d{2})');
final _date = RegExp(r'(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})');

/// Répare les erreurs de lecture courantes sur les nombres : « 1 ,05 », « 1.O5 », « 2,4S », « 1,05€ »…
String corrigerOcr(String l) {
  var s = l.replaceAll('\t', ' ');
  // espace parasite autour de la virgule d'un prix
  s = s.replaceAllMapped(RegExp(r'(\d)\s+([,.])\s*(\d{2})\b'), (m) => '${m[1]}${m[2]}${m[3]}');
  s = s.replaceAllMapped(RegExp(r'(\d)([,.])\s+(\d{2})\b(?![,.]\d)'), (m) => '${m[1]}${m[2]}${m[3]}');
  // lettres lues à la place de chiffres, seulement à l'intérieur d'un prix (chiffre,lettre/lettre)
  String chiffres(String x) => x.replaceAll(RegExp('[Oo]'), '0').replaceAll(RegExp('[lI|]'), '1').replaceAll('S', '5').replaceAll('B', '8');
  s = s.replaceAllMapped(RegExp(r'(?<=\d[,.])([OoSlI|B\d]{2})(?!\w)'), (m) => chiffres(m[1]!));
  s = s.replaceAllMapped(RegExp(r'\b([OoSlI|B\d]{1,3})(?=[,.]\d{2}\b)'), (m) => RegExp(r'\d').hasMatch(m[1]!) ? chiffres(m[1]!) : m[0]!);
  return s;
}

/// Coupe le libellé au premier nombre isolé (« Huile de truffe 99 1 T.29 1 » → « Huile de truffe »).
String _nomPropre(String lib) {
  final m = RegExp(r'\s+(?:[\d.,]+|[A-Z]\.\d+)(?:\s|$)').firstMatch(lib);
  final cut = m == null ? lib : lib.substring(0, m.start);
  final r = cut.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  return r.length >= 2 ? r : lib.trim();
}

void _ajouterComplet(void Function(String, double, double) ajouter, String lib, double pu, double q, double total) {
  // la quantité lue peut être fausse (« 2. ») : on la recalcule d'après le total
  final calc = pu > 0 ? (total / pu).round() : 1;
  final coherent = (pu * q - total).abs() < 0.02;
  ajouter(lib, pu, coherent ? q : (calc < 1 ? 1 : calc.toDouble()));
}

double _num(String s) => double.parse(s.replaceAll(',', '.'));

/// Analyse le texte brut d'un ticket (sortie d'OCR) : magasin, date, lignes d'articles.
TicketLu analyserTicket(String texte, {Catalogue? catalogue}) {
  final lignes = texte.split(RegExp(r'\r?\n')).map((l) => corrigerOcr(l.trim())).where((l) => l.isNotEmpty).toList();
  String? magasin;
  DateTime? date;
  for (final l in lignes.take(12)) {
    final n = normaliser(l);
    for (final e in enseignesConnues.entries) {
      if (magasin == null && n.contains(e.key)) magasin = e.value;
    }
  }
  for (final l in lignes) {
    final m = _date.firstMatch(l);
    if (m != null && date == null) {
      var a = int.parse(m.group(3)!);
      if (a < 100) a += 2000;
      final j = int.parse(m.group(1)!), mo = int.parse(m.group(2)!);
      if (mo >= 1 && mo <= 12 && j >= 1 && j <= 31 && a >= 2000 && a <= 2100) date = DateTime(a, mo, j);
    }
  }

  final out = <LigneTicket>[];
  String? attente; // libellé vu sans prix
  String? remiseNom; // article vu avec une remise, dont le prix suit (« Prix en baisse »)
  double remise = 0;
  void ajouter(String lib, double pu, double q) {
    out.add(LigneTicket(_nomPropre(lib), pu, quantite: q <= 0 ? 1 : q));
    attente = null;
  }

  for (var idx = 0; idx < lignes.length; idx++) {
    var l = lignes[idx];
    l = l.replaceFirst(RegExp(r'^article\s+', caseSensitive: false), '');
    final n = normaliser(l);
    if (_ignores.any((k) => ' $n'.contains(' ${k.trim()}')) && !_qte.hasMatch(l)) {
      attente = null;
      continue;
    }
    final pq = _qte.firstMatch(l);
    final pp = _poids.firstMatch(l);
    if (pq != null || pp != null) {
      final nom = attente ?? (out.isNotEmpty ? out.last.libelle : null);
      if (nom == null) continue;
      LigneTicket cible;
      if (attente != null) {
        cible = LigneTicket(nom, 0);
        out.add(cible);
      } else {
        cible = out.last;
      }
      if (pq != null) {
        cible.quantite = double.parse(pq.group(1)!);
        cible.prix = _num(pq.group(2)!);
      } else {
        cible.quantite = _num(pp!.group(1)!);
        cible.unite = 'kg';
        cible.prix = _num(pp.group(2)!);
      }
      attente = null;
      continue;
    }
    final lc = _ligneComplete.firstMatch(l);
    if (lc != null && _lettres.hasMatch(lc.group(1)!)) {
      _ajouterComplet(ajouter, lc.group(1)!, _num(lc.group(2)!), double.parse(lc.group(3)!), _num(lc.group(4)!));
      continue;
    }
    final lg = _ligneCollee.firstMatch(l);
    if (lg != null && _lettres.hasMatch(lg.group(1)!)) {
      _ajouterComplet(ajouter, lg.group(1)!, _num(lg.group(2)!), double.parse(lg.group(3)!), _num(lg.group(4)!));
      continue;
    }
    final ls = _ligneSansNom.firstMatch(l);
    if (ls != null) {
      final pu = _num(ls.group(1)!), tot = _num(ls.group(3)!);
      final q = (tot / pu).round();
      out.add(LigneTicket('Article sans nom', pu, quantite: q < 1 ? 1 : q.toDouble(), coche: false));
      attente = null;
      continue;
    }
    final lt = _ligneSansTotal.firstMatch(l);
    if (lt != null && _lettres.hasMatch(lt.group(1)!) && !n.contains('kg')) {
      ajouter(lt.group(1)!, _num(lt.group(2)!), double.parse(lt.group(3)!));
      continue;
    }
    final mp = _prix.firstMatch(l);
    if (mp != null) {
      final v = _num(mp.group(1)!);
      var lib = l.substring(0, mp.start).replaceAll(RegExp(r'\s{2,}'), ' ').trim();
      if (remiseNom != null && (n.startsWith('prix en baisse') || n.startsWith('remise')) && v > 0) {
        out.add(LigneTicket(_nomPropre(remiseNom!), (v + remise).clamp(0, double.infinity).toDouble()));
        remiseNom = null;
        attente = null;
        continue;
      }
      if (v < 0 && _lettres.hasMatch(_nomPropre(lib)) && idx + 1 < lignes.length && normaliser(lignes[idx + 1]).startsWith('prix en baisse')) {
        // « Chips à l'ancienne  -0,20 » : article dont le prix suit sur la ligne « Prix en baisse »
        remiseNom = lib;
        remise = v;
        continue;
      }
      if (v < 0) {
        // remise : s'applique à la ligne précédente
        if (out.isNotEmpty) out.last.prix = (out.last.prix + v / out.last.quantite).clamp(0, double.infinity).toDouble();
        continue;
      }
      lib = _nomPropre(lib);
      if (lib.length < 2 || !_lettres.hasMatch(lib)) continue;
      out.add(LigneTicket(lib, v));
      attente = null;
    } else if (RegExp(r'[A-Za-zÀ-ÿ]{3}').hasMatch(l) && l.length < 60) {
      attente = l;
    }
  }
  if (catalogue != null) {
    for (final l in out) {
      final c = catalogue.trouver(l.libelle);
      if (c != null) {
        l.produit = c.produit.nom;
        l.sur = c.sur;
      }
    }
  }
  return TicketLu(magasin, date, out);
}
