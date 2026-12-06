import 'geo.dart';
import 'store.dart';
import 'unites.dart';

/// Coût d'un article pour la quantité voulue : au kg/L si le prix est comparable, sinon au paquet.
double coutArticle(Article a, Prix p) {
  final b = enBase(a.unite, a.quantite);
  if (p.auKgL && b.$1 == p.unite) return p.pu * b.$2;
  return p.valeur * (a.unite == 'pièce' ? a.quantite : 1);
}

class LignePlan {
  final String produit;
  final double prix;
  LignePlan(this.produit, this.prix);
}

class ResultatPlan {
  final Map<String, List<LignePlan>> parMagasin;
  final List<String> aCompleter;
  final double total;
  final double economie; // par rapport au magasin unique le moins cher qui a tout
  final double km; // trajet aller-retour estimé (0 si trajet désactivé ou adresse inconnue)
  final double carburant;
  final List<String> ordre; // magasins dans l'ordre du trajet
  final int retiresParGain; // magasins non gardés car ils ne font pas gagner le « gain minimum » (alors que le maximum le permettait)
  ResultatPlan(this.parMagasin, this.aCompleter, this.total, this.economie, {this.km = 0, this.carburant = 0, this.ordre = const [], this.retiresParGain = 0});
  double get totalAvecTrajet => total + carburant;
}

/// Où acheter chaque produit coché au moins cher, avec au plus [maxMagasins] magasins.
/// Un magasin supplémentaire n'est gardé que s'il fait gagner au moins [gainMin] €.
/// Trajet aller-retour estimé (vol d'oiseau × 1,3) passant par les magasins, dans le meilleur ordre.
({double km, List<String> ordre}) tourDe(Store s, Iterable<String> magasins) {
  final dep = s.depart;
  if (dep == null) return (km: 0, ordre: magasins.toList());
  final pos = <String, Point>{};
  var inconnus = 0;
  for (final m in magasins) {
    final p = s.positionMagasin(m);
    p == null ? inconnus++ : pos[m] = p;
  }
  final ordre = ordonner<String>(dep, pos.keys.toList(), (m) => pos[m]!);
  var km = 0.0;
  var cur = dep;
  for (final m in ordre) {
    km += volDOiseau(cur, pos[m]!) * 1.3;
    cur = pos[m]!;
  }
  km += volDOiseau(cur, dep) * 1.3 + inconnus * 6.0; // détour supposé pour une position inconnue
  return (km: km, ordre: [...ordre, ...magasins.where((m) => !pos.containsKey(m))]);
}

/// La voiture est-elle utilisée pour ce tour ? Voiture : oui ; À pied : non ; Mixte : oui seulement si une étape dépasse « Marcher jusqu'à ».
/// Sans voiture, pas de carburant dans le coût du plan.
bool voitureUtilisee(Store s, List<String> ordre) {
  if (s.modeTrajet == 'À pied') return false;
  if (s.modeTrajet != 'Mixte') return true;
  return modeMaps('Mixte', s.seuilMarche, s.depart, [for (final m in ordre) if (s.positionMagasin(m) != null) s.positionMagasin(m)!]) == 'driving';
}

/// Mémorisé jusqu'à la prochaine modification des données : réafficher le plan ne recalcule rien.
ResultatPlan calculerPlan(Store s, {int? maxMagasins}) => s.memoiser('plan|${maxMagasins ?? s.maxMagasins}', () => _calculerPlan(s, maxMagasins: maxMagasins));

ResultatPlan _calculerPlan(Store s, {int? maxMagasins}) {
  final maxM = maxMagasins ?? s.maxMagasins;
  final art = {for (final a in s.articles.where((a) => a.coche)) a.nom: a};
  final articles = art.keys.toList();
  final magasins = s.enseignes;
  final aCompleter = <String>[];
  // prix[produit][magasin]
  final tab = <String, Map<String, double>>{};
  for (final a in articles) {
    final m = <String, double>{};
    final choisi = s.magasinChoisi(a);
    for (final g in magasins) {
      if (choisi != null && magasins.contains(choisi) && g != choisi && s.dernierPrix(a, choisi) != null) continue;
      final p = s.dernierPrix(a, g);
      if (p != null) m[g] = coutArticle(art[a]!, p);
    }
    if (m.isEmpty) {
      aCompleter.add(a);
    } else {
      tab[a] = m;
    }
  }
  var actifs = {for (final m in tab.values) ...m.keys};
  Map<String, String> affecter(Set<String> ok) => {
        for (final e in tab.entries) e.key: e.value.entries.where((x) => ok.contains(x.key)).reduce((a, b) => a.value <= b.value ? a : b).key
      };
  bool couvre(Set<String> ok) => tab.values.every((m) => m.keys.any(ok.contains));
  double cout(Set<String> ok) {
    final aff = affecter(ok);
    return aff.entries.fold(0.0, (t, e) => t + tab[e.key]![e.value]!);
  }
  final trajet = s.trajetActif && s.depart != null;
  // le carburant compte dans le gain d'un magasin de plus
  double carb(Set<String> ok) {
    if (!trajet || ok.isEmpty) return 0;
    final t = tourDe(s, ok);
    return voitureUtilisee(s, t.ordre) ? coutCarburant(t.km, prixLitre: s.prixLitre, conso: s.conso) : 0;
  }

  var retiresParGain = 0;
  // on retire le magasin qui coûte le moins cher à retirer tant qu'on dépasse le max ou que le gain est < gainMin
  while (actifs.length > 1) {
    final base = cout(actifs);
    String? meilleur;
    var surcout = double.infinity;
    for (final m in actifs) {
      final reste = {...actifs}..remove(m);
      if (!couvre(reste)) continue;
      final d = cout(reste) + carb(reste) - base - carb(actifs);
      if (d < surcout) {
        surcout = d;
        meilleur = m;
      }
    }
    if (meilleur == null) {
      if (actifs.length <= maxM) break;
      // le maximum est dépassé et aucun magasin ne peut partir sans laisser un produit sans prix : on retire celui qui en
      // laisse le moins ; ces produits passent dans « à compléter » plutôt que de dépasser le nombre de magasins voulu
      String? pire;
      var perdusMin = 1 << 30;
      var coutMin = double.infinity;
      for (final m in actifs) {
        final perdus = tab.entries.where((e) => e.value.keys.where(actifs.contains).every((k) => k == m)).toList();
        final c = perdus.fold(0.0, (t, e) => t + e.value[m]!);
        if (perdus.length < perdusMin || (perdus.length == perdusMin && c < coutMin)) {
          pire = m;
          perdusMin = perdus.length;
          coutMin = c;
        }
      }
      final m = pire!;
      for (final e in tab.entries.where((e) => e.value.keys.where(actifs.contains).every((k) => k == m)).toList()) {
        tab.remove(e.key);
        aCompleter.add(e.key);
      }
      actifs = {...actifs}..remove(m);
      continue;
    }
    if (actifs.length > maxM || surcout < s.gainMin) {
      if (actifs.length <= maxM) retiresParGain++;
      actifs = {...actifs}..remove(meilleur);
    } else {
      break;
    }
  }
  final aff = tab.isEmpty ? <String, String>{} : affecter(actifs);
  final parMagasin = <String, List<LignePlan>>{};
  for (final e in aff.entries) {
    parMagasin.putIfAbsent(e.value, () => []).add(LignePlan(e.key, tab[e.key]![e.value]!));
  }
  final total = cout(actifs.isEmpty ? <String>{} : actifs);
  // référence : un seul magasin qui a tout
  double? ref;
  for (final g in magasins) {
    if (tab.values.every((m) => m.containsKey(g))) {
      final t = tab.values.fold(0.0, (x, m) => x + m[g]!);
      if (ref == null || t < ref) ref = t;
    }
  }
  final t = actifs.isEmpty ? (km: 0.0, ordre: <String>[]) : tourDe(s, actifs);
  return ResultatPlan(parMagasin, aCompleter, total, ref == null ? 0 : (ref - total).clamp(0, double.infinity),
      km: trajet ? t.km : 0, carburant: trajet && voitureUtilisee(s, t.ordre) ? coutCarburant(t.km, prixLitre: s.prixLitre, conso: s.conso) : 0, ordre: t.ordre, retiresParGain: retiresParGain);
}
