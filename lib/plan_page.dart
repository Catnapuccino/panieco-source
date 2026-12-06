import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'geo.dart';
import 'impression.dart';
import 'liste_page.dart' show restaurerSauvegarde;
import 'partage.dart' show partagerListe;
import 'plan.dart';
import 'reglages.dart' show DomicilePage;
import 'modeles_page.dart';
import 'store.dart';
import 'panier_saute.dart';
import 'texte.dart';
import 'theme.dart';
import 'choix_magasin.dart';

String eur(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} €';

class PlanPage extends StatefulWidget {
  final Store store;
  const PlanPage({super.key, required this.store});
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  String? _exact; // itinéraire exact calculé (OSRM)
  Store get s => widget.store;

  /// Ajoute un prix à un produit « à compléter » : magasin, prix, contenu.
  Future<void> _ajouterPrix(String produit) async {
    final prix = TextEditingController(), contenu = TextEditingController();
    String? mag;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: C.card,
          title: Text('Prix de $produit'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(children: [for (final m in s.enseignes) BoutonPuce(m, actif: mag == m, onTap: () => set(() => mag = m))]),
              TextField(key: const Key('plan-prix'), controller: prix, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(hintText: 'Prix en €')),
              TextField(controller: contenu, decoration: const InputDecoration(hintText: 'Contenu (ex. 500 g) — facultatif')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
              onPressed: () async {
                final v = double.tryParse(prix.text.replaceAll(',', '.'));
                if (mag == null || v == null || v <= 0) return;
                final c = contenuDe(contenu.text.isNotEmpty ? contenu.text : produit);
                await s.ajouterPrix(produit, mag!, v, qte: c?.qte ?? 0, unite: c?.unite ?? 'pièce');
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  /// Coche tout, puis propose de terminer les courses (la liste est alors vidée).
  Future<void> _toutCocher(ResultatPlan r) async {
    await s.cocherPanier([for (final e in r.parMagasin.entries) for (final l in e.value) '${e.key}|${l.produit}']);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Courses terminées ?'),
        content: const Text('Tout est coché. Voulez-vous vider la liste ? Vos favoris restent.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Pas encore')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Terminer'))],
      ),
    );
    if (ok == true) {
      await s.terminerCourses();
      await s.viderPanier();
    }
  }

  Future<void> _ouvrir(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible d’ouvrir le lien. Vérifiez qu’un navigateur ou l’application est installé.')));
  }

  double? _kmExact;
  String _sigTrajet = '';

  /// Calcule la route dès que le plan change : la carte et les chiffres sont toujours à jour sans appuyer sur « Itinéraire ».
  void _autoTrajet(ResultatPlan r) {
    final dep = s.depart;
    final connus = [for (final m in r.ordre) if (s.positionMagasin(m) != null) s.positionMagasin(m)!];
    // Mixte : à pied si chaque étape tient dans « Marcher jusqu'à », sinon en voiture (même règle que le lien Maps et le carburant)
    final mode = s.modeTrajet == 'Mixte' ? (voitureUtilisee(s, r.ordre) ? 'Voiture' : 'À pied') : s.modeTrajet;
    final sig = '${s.domicileActif}|${dep?.lat},${dep?.lon}|${s.trajetActif}|$mode|${r.ordre.join(',')}|${connus.map((p) => p.lat).join(',')}';
    if (dep == null || !s.trajetActif || connus.isEmpty || connus.length < r.ordre.length || sig == _sigTrajet) return;
    _sigTrajet = sig;
    trajetEntre([dep, ...connus, dep], mode: mode).timeout(const Duration(seconds: 25), onTimeout: () => Trajet(tourDe(s, r.ordre).km, (tourDe(s, r.ordre).km / 35 * 60).round(), true)).then((t) {
      if (!mounted) return;
      // Garde-fou : le service public ne sait pas toujours faire « à pied » ; une route bien plus longue que les étapes affichées est ignorée (les étapes restent la référence).
      final pts = [dep, ...connus, dep];
      var vol = 0.0;
      for (var i = 0; i < pts.length - 1; i++) {
        vol += volDOiseau(pts[i], pts[i + 1]);
      }
      if (t.estime || !routePlausible(t.km, vol)) {
        setState(() {
          _kmExact = null;
          _exact = null;
        });
        return;
      }
      setState(() {
        _kmExact = t.km;
        _exact = '${t.km.toStringAsFixed(1)} km aller-retour · environ ${t.minutes} min${t.estime ? ' (estimation : service d’itinéraire injoignable)' : ''}';
      });
    });
  }

  bool _recherche = false; // localisation relancée une seule fois à l'ouverture si elle manque
  void _completerLocalisation() {
    if (_recherche || !s.trajetActif || s.adresse.trim().isEmpty) return;
    if (s.depart != null && s.magasinsProches.isNotEmpty) return;
    _recherche = true;
    localiserAdresseSaisie(s).whenComplete(() => _recherche = false);
  }

  @override
  void initState() {
    super.initState();
  }

  /// Descriptif du parcours (sans carte) : « Étape 1 : Lidl, 1,2 km à pied, environ 15 min », dans l'ordre du plan, retour compris.
  /// Le mode suit le réglage : À pied, Voiture, ou Mixte (même règle que le carburant et le lien Maps).
  Widget _etapes(ResultatPlan r) {
    final dep = s.depart!;
    final mode = s.modeTrajet == 'Mixte' ? (voitureUtilisee(s, r.ordre) ? 'Voiture' : 'À pied') : s.modeTrajet;
    final aPied = mode == 'À pied';
    final lignes = <Widget>[];
    var prec = dep;
    var n = 0;
    var totalKm = 0.0;
    String duree(double km) {
      final min = (km * 1.3 / (aPied ? 5 : 35) * 60).round().clamp(1, 9999);
      return min >= 60 ? '${min ~/ 60} h ${(min % 60).toString().padLeft(2, '0')}' : '$min min';
    }

    Widget ligne(String t, String sous) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(sous, style: TextStyle(color: C.muted, fontSize: T.petit)),
        ]));
    for (final m in r.ordre) {
      final pos = s.positionMagasin(m);
      if (pos == null) {
        n++;
        lignes.add(ligne('Étape $n : $m', 'Magasin non localisé : distance et durée non estimées. Ouvrez-le dans Maps ou Waze.'));
        continue;
      }
      final km = volDOiseau(prec, pos);
      totalKm += km;
      n++;
      lignes.add(ligne('Étape $n : $m', '${s.libelleMagasin(m) == null ? '' : '${s.libelleMagasin(m)!.replaceFirst(m, '').replaceFirst(RegExp(r'^[,\s]+'), '')}\n'}${km.toStringAsFixed(1)} km ${aPied ? 'à pied' : 'en voiture'} · environ ${duree(km)}'));
      prec = pos;
    }
    if (n == 0) return const SizedBox.shrink();
    final retour = volDOiseau(prec, dep);
    totalKm += retour;
    if (prec != dep) lignes.add(ligne('Retour à la maison', '${retour.toStringAsFixed(1)} km ${aPied ? 'à pied' : 'en voiture'} · environ ${duree(retour)}'));
    return Carte(key: const Key('etapes'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Parcours · $mode', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      ...lignes,
      Text(_exact != null ? 'Route réelle : $_exact.' : 'Distances à vol d’oiseau, estimées : environ ${totalKm.toStringAsFixed(1)} km au total, ${duree(totalKm)}. Maps ou Waze donnent la route réelle.', style: TextStyle(color: C.muted, fontSize: T.petit)),
    ]));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, __) {
          final r = calculerPlan(s);
          WidgetsBinding.instance.addPostFrameCallback((_) { _autoTrajet(r); _completerLocalisation(); });
          final panier = s.panier;
          return ListView(children: [
            const Padding(padding: EdgeInsets.only(top: 6, bottom: 8), child: Text('Plan de courses', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700))),
            // Foyers / domiciles : maison, vacances, appartement… chacun avec son adresse, ses magasins et son plan
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              Padding(padding: EdgeInsets.only(right: 8), child: Text('📍 Lieu', style: TextStyle(color: C.muted, fontSize: T.petit))),
              for (final d in s.nomsDomiciles) BoutonPuce(d, actif: d == s.domicileActif, onTap: () async {
                if (d == s.domicileActif) return;
                await s.changerDomicile(d); // les promos du nouveau lieu se mettent à jour automatiquement
              }),
              BoutonPuce('+ Ajouter', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DomicilePage(store: s)))),
            ]),
            // Trajet et magasins : fermé à chaque ouverture de la page
            Carte(bordure: C.orange, child: Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
              key: const Key('trajet-onglet'),
              initiallyExpanded: false, // toujours fermé à l’ouverture de la page
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              iconColor: C.orange,
              collapsedIconColor: C.orange,
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Text('Trajet et magasins', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
              subtitle: Text('${s.modeTrajet} · ${s.maxMagasins} magasin${s.maxMagasins > 1 ? 's' : ''} max${s.trajetActif && s.depart != null ? ' · trajet calculé' : ''}', style: TextStyle(color: C.muted, fontSize: T.petit)),
              children: [
              Wrap(children: [for (final m in ['Voiture', 'À pied', 'Mixte']) BoutonPuce(m, actif: s.modeTrajet == m, onTap: () => s.reglerPlan(mode: m))]),
              SwitchListTile(
                key: const Key('trajet-actif'),
                contentPadding: EdgeInsets.zero,
                activeColor: C.orange,
                title: const Text('Calculer le trajet', style: TextStyle(fontSize: T.texte)),
                subtitle: Text(s.depart == null ? 'Renseignez votre adresse dans Réglages › Domicile et région.' : 'Départ : ${s.adresse}', style: TextStyle(color: C.muted, fontSize: T.petit)),
                value: s.trajetActif && s.depart != null,
                onChanged: s.depart == null ? null : (v) => s.reglerTrajet(actif: v),
              ),
              if (s.modeTrajet == 'Mixte') _reglage('À pied si chaque étape ≤ (km)', s.seuilMarche.toStringAsFixed(1), () => s.reglerSeuilMarche(double.parse((s.seuilMarche - 0.1).clamp(0.1, 20).toStringAsFixed(1))), () => s.reglerSeuilMarche(double.parse((s.seuilMarche + 0.1).toStringAsFixed(1)))),
              _reglage('Magasins maximum', '${s.maxMagasins}', () => s.reglerPlan(maxMagasins: s.maxMagasins > 1 ? s.maxMagasins - 1 : 1), () => s.reglerPlan(maxMagasins: s.maxMagasins + 1)),
              _reglage('Gain minimum par magasin', eur(s.gainMin), () => s.reglerPlan(gainMin: (s.gainMin - 0.5).clamp(0, 50).toDouble()), () => s.reglerPlan(gainMin: s.gainMin + 0.5)),
              if (s.trajetActif && s.depart != null) ...[
                _reglage('Prix du litre', eur(s.prixLitre), () => s.reglerTrajet(prixLitre: double.parse((s.prixLitre - 0.01).clamp(0.5, 5).toStringAsFixed(2))), () => s.reglerTrajet(prixLitre: double.parse((s.prixLitre + 0.01).toStringAsFixed(2)))),
                _reglage('Consommation (L/100 km)', s.conso.toStringAsFixed(1), () => s.reglerTrajet(conso: double.parse((s.conso - 0.1).clamp(1, 30).toStringAsFixed(1))), () => s.reglerTrajet(conso: double.parse((s.conso + 0.1).toStringAsFixed(1)))),
              ],
            ]))),
            if (r.parMagasin.isEmpty)
              Padding(padding: EdgeInsets.all(16), child: Text('Cochez des produits dans « Liste » et ajoutez des prix : le plan s’affichera ici.', textAlign: TextAlign.center, style: TextStyle(color: C.muted)))
            else ...[
              if (r.retiresParGain > 0)
                Padding(key: const Key('limite-gain'), padding: const EdgeInsets.only(bottom: 8), child: Text('${r.retiresParGain} magasin${r.retiresParGain > 1 ? 's' : ''} écarté${r.retiresParGain > 1 ? 's' : ''} : ${r.retiresParGain > 1 ? 'ils font' : 'il fait'} gagner moins de ${eur(s.gainMin)} (réglage « Gain minimum par magasin »). Baissez-le pour utiliser jusqu’à ${s.maxMagasins} magasins.', style: TextStyle(color: C.muted, fontSize: T.petit))),
              for (final nom in (r.ordre.isEmpty ? r.parMagasin.keys.toList() : r.ordre).where(r.parMagasin.containsKey))
                _magasin(nom, r.parMagasin[nom]!, panier),
              _aCompleter(r),
              Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Total ${eur(r.total)}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  if (r.economie > 0) Text('Économie ${eur(r.economie)}', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
                ]),
                if (r.carburant > 0) Text('+ carburant ${eur(_kmExact == null ? r.carburant : coutCarburant(_kmExact!, prixLitre: s.prixLitre, conso: s.conso))} (${(_kmExact ?? r.km).toStringAsFixed(1)} km${_kmExact == null ? ', estimé' : ''}) = ${eur(r.total + (_kmExact == null ? r.carburant : coutCarburant(_kmExact!, prixLitre: s.prixLitre, conso: s.conso)))}', style: TextStyle(color: C.muted, fontSize: T.petit)),
                if (_exact != null) Text(_exact!, style: TextStyle(color: C.muted, fontSize: T.petit)),
              ])),
              Padding(padding: const EdgeInsets.only(bottom: 8), child: SizedBox(width: double.infinity, child: BoutonPlein('🛒 Mode magasin', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ModeMagasinPage(store: s)))))),
              Wrap(children: [
                BoutonPuce('☑ Tout cocher', onTap: () => _toutCocher(r)),
                BoutonPuce('☐ Tout décocher', onTap: s.viderPanier),
                BoutonPuce('🖨 Imprimer', onTap: () => imprimerPlan(s)),
                BoutonPuce('📤 Partager', onTap: () => partagerListe(context, s)),
                BoutonPuce('♻ Sauvegardes', onTap: () => restaurerSauvegarde(context, s)),
                BoutonPuce('📋 Listes modèles', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ModelesPage(store: s)))),
                BoutonPuce('✓ Courses terminées', onTap: _terminerCourses),
              ]),
              Padding(padding: const EdgeInsets.only(top: 10, bottom: 4), child: Text('NAVIGATION', style: TextStyle(color: C.muted, fontSize: T.petit, fontWeight: FontWeight.w700, letterSpacing: 1))),
              Wrap(children: [
                BoutonPuce('🗺 Ouvrir dans Maps', onTap: () {
                  final pts = [for (final m in r.ordre) if (s.positionMagasin(m) != null) s.positionMagasin(m)!];
                  _ouvrir(lienItineraire(s.depart, pts, mode: modeMaps(s.modeTrajet, s.seuilMarche, s.depart, pts), libelles: [for (final m in r.ordre) if (s.positionMagasin(m) != null) s.libelleMagasin(m)]));
                }),
                if (s.modeTrajet != 'À pied')
                  for (final m in r.ordre)
                    if (s.positionMagasin(m) != null) BoutonPuce('🚗 Waze · $m', onTap: () => _ouvrir(lienWaze(s.positionMagasin(m)!, libelle: s.libelleMagasin(m)))),
              ]),
            ],
            if (s.trajetActif && s.depart != null && r.ordre.isNotEmpty) _etapes(r),
            _panierHabituel(r),
          ]);
        },
      );

  /// Retire de la Liste les produits achetés (cochés) ; les favoris restent. Demande confirmation : c'est un retrait.
  Future<void> _terminerCourses() async {
    final msg = ScaffoldMessenger.of(context);
    if (s.articles.where((a) => a.coche).isEmpty) {
      msg.showSnackBar(const SnackBar(content: Text('Cochez d’abord ce que vous avez acheté.')));
      return;
    }
    // 0 = annuler, 1 = terminer, 2 = enregistrer d'abord cette liste comme modèle
    final ok = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Courses terminées ?'),
        content: const Text('Les produits cochés sont retirés de la Liste (vos favoris restent). Vous pouvez d’abord garder cette liste comme modèle pour la reprendre plus tard.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Annuler')),
          TextButton(key: const Key('terminer-modele'), onPressed: () => Navigator.pop(ctx, 2), child: const Text('Garder comme modèle')),
          TextButton(onPressed: () => Navigator.pop(ctx, 1), child: const Text('Terminer')),
        ],
      ),
    );
    if (ok == null || ok == 0) return;
    if (ok == 2) {
      final n = DateTime.now();
      await s.creerModele('Courses du ${n.day.toString().padLeft(2, '0')}/${n.month.toString().padLeft(2, '0')}', depuis: s.articles.where((a) => a.coche));
    }
    await s.terminerCourses();
    msg.showSnackBar(const SnackBar(content: Text('Courses terminées : les produits achetés sont retirés (vos favoris restent).')));
  }

  Future<void> _choisirMagasin(String nom) async {
    final change = await choisirMagasin(context, s, nom);
    if (change) _sigTrajet = '';
  }

  /// « 3 produits sans prix chez Aldi, 5 chez Leclerc » : ce qui fausserait une comparaison entre magasins.
  String _manquants() {
    final aAcheter = s.articles.where((a) => a.coche).toList();
    final parts = <String>[];
    for (final m in s.enseignes) {
      final n = aAcheter.where((a) => s.dernierPrixAncien(a.nom, m) == null).length;
      if (n > 0 && n < aAcheter.length) parts.add('$n sans prix chez $m');
    }
    return parts.join(', ');
  }

  /// Produits sans prix récent : sous les magasins, comme une dernière rubrique.
  Widget _aCompleter(ResultatPlan r) => Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('À compléter', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (r.aCompleter.isEmpty) Text('Tous vos produits ont un prix récent.', style: TextStyle(color: C.muted, fontSize: T.texte)),
              if (_manquants().isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('Prix manquants : ${_manquants()}. Le plan ne peut pas les comparer partout : scannez un ticket pour les compléter.', key: const Key('prix-manquants'), style: TextStyle(color: C.muted, fontSize: T.petit))),
              for (final p in r.aCompleter)
                InkWell(
                  onTap: () => _ajouterPrix(p),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
                    Expanded(child: Text('• $p : pas de prix récent', style: TextStyle(color: C.muted, fontSize: T.texte))),
                    Text('+ prix', style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700)),
                  ])),
                ),
            ]));

  Widget _magasin(String nom, List<LignePlan> lignes, Set<String> panier) {
    final pris = lignes.where((l) => panier.contains('$nom|${l.produit}')).length;
    return Carte(color: C.cream, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(nom, style: const TextStyle(color: C.ink, fontWeight: FontWeight.w800, fontSize: T.sous))),
        Text('$pris/${lignes.length}', style: const TextStyle(color: C.ink, fontWeight: FontWeight.w700)),
      ]),
      if (s.magasinOsmDe(nom) != null)
        Row(children: [
          Expanded(child: Text(s.magasinOsmDe(nom)!.adresse.isEmpty ? 'Adresse non renseignée sur OpenStreetMap' : s.magasinOsmDe(nom)!.adresse, style: const TextStyle(color: C.ink, fontSize: T.petit))),
          TextButton(onPressed: () => _choisirMagasin(nom), style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 28)), child: Text(s.favoriDe(nom) != null ? '★ Mon $nom · changer' : 'Choisir mon magasin', style: TextStyle(color: C.ink, fontSize: T.petit, decoration: TextDecoration.underline))),
        ]),
      for (final l in lignes)
        InkWell(
          onTap: () => s.basculerPanier(nom, l.produit),
          child: Padding(padding: const EdgeInsets.only(top: 8, bottom: 2), child: Row(children: [
            Icon(panier.contains('$nom|${l.produit}') ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 30, color: C.ink),
            const SizedBox(width: 8),
            Expanded(child: Text(l.produit, style: TextStyle(color: C.ink, decoration: panier.contains('$nom|${l.produit}') ? TextDecoration.lineThrough : null))),
            Text(eur(l.prix), style: const TextStyle(color: C.ink, fontWeight: FontWeight.w600)),
          ])),
        ),
    ]));
  }

  /// Panier habituel et coût mensuel estimé.
  Widget _panierHabituel(ResultatPlan r) {
    final h = s.panierHabituel();
    if (h.isEmpty) return const SizedBox.shrink();
    var mensuel = 0.0;
    for (final e in h) {
      Prix? meilleur;
      for (final m in s.enseignes) {
        final p = s.dernierPrix(e.$1, m);
        if (p != null && (meilleur == null || p.pu < meilleur.pu)) meilleur = p;
      }
      if (meilleur != null) mensuel += meilleur.valeur * e.$3;
    }
    return Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Panier habituel', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
      Text('Coût estimé par mois : ${eur(mensuel)}', style: const TextStyle(fontSize: T.texte)),
      const SizedBox(height: 6),
      Wrap(children: [for (final e in h.take(12)) BoutonPuce('+ ${e.$1} · ${e.$3.toStringAsFixed(1)}/mois', onTap: () => s.ajouter(e.$1, e.$2))]),
    ]));
  }

  Widget _reglage(String t, String v, VoidCallback moins, VoidCallback plus) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Expanded(child: Text(t, style: const TextStyle(fontSize: T.texte))),
          IconButton(onPressed: moins, icon: Icon(Icons.remove_circle_outline, color: C.orange)),
          SizedBox(width: 64, child: Text(v, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))), // valeur centrée entre − et +, même largeur pour toutes les lignes
          IconButton(onPressed: plus, icon: Icon(Icons.add_circle_outline, color: C.orange)),
        ]),
      );
}

/// Mode magasin : plein écran, gros caractères, un magasin par page, cases à cocher en rayonnant.
class ModeMagasinPage extends StatelessWidget {
  final Store store;
  const ModeMagasinPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) {
          final r = calculerPlan(store);
          // magasins du plan, puis « Autre » : produits à compléter (sans prix), à cocher quand même
          final lignes = <String, List<LignePlan>>{
            for (final m in (r.ordre.isEmpty ? r.parMagasin.keys.toList() : r.ordre).where(r.parMagasin.containsKey)) m: r.parMagasin[m]!,
            if (r.aCompleter.isNotEmpty) 'Autre': [for (final p in r.aCompleter) LignePlan(p, 0)],
          };
          final noms = lignes.keys.toList();
          final panier = store.panier;
          final fini = noms.isNotEmpty && noms.every((n) => lignes[n]!.every((l) => panier.contains('$n|${l.produit}')));
          return DefaultTabController(
            length: noms.isEmpty ? 1 : noms.length,
            child: Scaffold(
              appBar: AppBar(
                backgroundColor: C.bg,
                title: const Text('Mode magasin'),
                actions: [
                  IconButton(tooltip: 'Tout cocher', onPressed: () => store.cocherPanier([for (final e in lignes.entries) for (final l in e.value) '${e.key}|${l.produit}']), icon: Icon(Icons.done_all_rounded, size: ic(24), color: C.orange)),
                  IconButton(tooltip: 'Tout décocher', onPressed: store.viderPanier, icon: Icon(Icons.remove_done_rounded, size: ic(24), color: C.muted)),
                ],
                bottom: noms.isEmpty ? null : TabBar(isScrollable: true, labelColor: C.orange, indicatorColor: C.orange, tabs: [for (final n in noms) Tab(text: '$n ${lignes[n]!.where((l) => panier.contains('$n|${l.produit}')).length}/${lignes[n]!.length}')]),
              ),
              body: fini ? const _Felicitations() : noms.isEmpty
                  ? Center(child: Text('Aucun plan : cochez des produits dans Liste.', style: TextStyle(color: C.muted)))
                  : TabBarView(children: [
                      for (final n in noms)
                        ListView(padding: const EdgeInsets.all(12), children: [
                          for (final l in lignes[n]!)
                            InkWell(
                              onTap: () => store.basculerPanier(n, l.produit),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                                decoration: BoxDecoration(color: panier.contains('$n|${l.produit}') ? C.bar : C.card, borderRadius: BorderRadius.circular(16)),
                                child: Row(children: [
                                  Icon(panier.contains('$n|${l.produit}') ? Icons.check_circle_rounded : Icons.circle_outlined, size: 32, color: C.orange),
                                  const SizedBox(width: 14),
                                  Expanded(child: Text(l.produit, style: TextStyle(fontSize: T.titre, decoration: panier.contains('$n|${l.produit}') ? TextDecoration.lineThrough : null, color: panier.contains('$n|${l.produit}') ? C.muted : C.texte))),
                                  if (l.prix > 0) Text(eur(l.prix), style: TextStyle(fontSize: T.titre, color: C.orange, fontWeight: FontWeight.w700)),
                                ]),
                              ),
                            ),
                        ]),
                    ]),
            ),
          );
        },
      );
}

/// Fin de courses : le panier danse.
class _Felicitations extends StatelessWidget {
  const _Felicitations();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const PanierSauteur(largeur: 220),
          const SizedBox(height: 10),
          Text('Félicitations !', style: TextStyle(fontSize: T.grand, fontWeight: FontWeight.w800, color: C.orange)),
          const SizedBox(height: 6),
          Text('Toutes vos courses sont faites.', style: TextStyle(color: C.muted)),
        ]),
      );
}
