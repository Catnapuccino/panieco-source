import 'package:flutter/material.dart';
import 'chargement.dart';
import 'icones.dart';
import 'plan_page.dart' show eur;
import 'store.dart';
import 'maj_service.dart';
import 'maj_carte.dart';
import 'texte.dart';
import 'sources/sources.dart';
import 'synchro.dart';
import 'theme.dart';

/// Une source d'offres. Les connecteurs automatiques seront branchés ici
/// (v0.3) ; pour l'instant seul le copier-coller est disponible.
abstract class SourceOffres {
  String get nom;
  Future<int> actualiser(Store s); // nombre d'offres ajoutées
}

/// Format accepté : une ligne par offre « produit ; prix ».
int importerTexte(Store s, String magasin, String texte) {
  var n = 0;
  for (final l in texte.split('\n')) {
    final parts = l.split(RegExp(r'[;\t]'));
    if (parts.length < 2) continue;
    final v = double.tryParse(parts.last.replaceAll(RegExp(r'[^0-9,.]'), '').replaceAll(',', '.'));
    if (v == null || parts.first.trim().isEmpty) continue;
    // un libellé reconnu prend le nom du produit de la base ; sinon on garde le libellé tel quel
    final c = s.catalogue?.trouver(parts.first);
    s.ajouterPrix(c != null && c.sur ? c.produit.nom : parts.first, magasin, v, offre: true);
    n++;
  }
  return n;
}

class OffresPage extends StatefulWidget {
  final Store store;
  final SyncEtat sync;
  final List<SourceOffres>? sources;
  const OffresPage({super.key, required this.store, required this.sync, this.sources});
  @override
  State<OffresPage> createState() => _OffresPageState();
}

class _OffresPageState extends State<OffresPage> {
  bool _enCours = false;
  String? _message;
  bool _seulementListe = false;
  String _q = '';
  String? _rayonFiltre;
  bool _menuRayons = false;

  Store get s => widget.store;
  List<SourceOffres> get _sources => widget.sources ?? sourcesPour(s);

  /// Toutes les mises à jour passent par le service unique : un seul état, une seule notification.
  Future<void> _actualiser(List<SourceOffres> liste) => MajService.pour(s).lancer(raison: 'Manuel', sources: liste);

  Future<void> _importer(String magasin, String texte) async {
    final nb = texte.split('\n').where((l) => l.contains(';') || l.contains('\t')).length;
    if (nb > 40) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: C.card,
          title: Text('Importer $nb offres ?'),
          content: const Text('Beaucoup de nouveaux produits vont être ajoutés. Vous pourrez annuler cet import ensuite.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Importer'))],
        ),
      );
      if (ok != true) return;
    }
    await s.nouveauLot();
    final n = importerTexte(s, magasin, texte);
    if (mounted) setState(() => _message = '$n offre(s) importée(s) pour $magasin.');
  }

  bool _touche(Prix p) {
    final n = p.produit.toLowerCase();
    return s.articles.any((a) => n.contains(a.nom.toLowerCase()) || a.nom.toLowerCase().contains(n));
  }

  /// Un magasin n'apparaît comme carte que s'il a au moins une offre en cours ; les autres sont regroupés en une ligne.
  List<String> get _avecOffres => [for (final m in s.enseignes) if (s.prix.any((p) => p.magasin == m && p.offre)) m];
  List<String> get _sansOffre => [for (final m in s.enseignes) if (!_avecOffres.contains(m)) m];

  List<String> _rayonsAvecOffres() {
    final r = <String>{};
    for (final g in s.promosGroupees().values) {
      r.addAll(g.keys);
    }
    return [...s.rayons.where(r.contains), ...r.where((x) => !s.rayons.contains(x))];
  }

  /// Résultats de la recherche : produits en promo de tous les magasins, du moins cher au plus cher.
  List<Widget> _resultats() {
    final q = normaliser(_q);
    final out = <(Prix, String)>[];
    for (final g in s.promosGroupees().entries) {
      for (final r in g.value.entries) {
        if (_rayonFiltre != null && r.key != _rayonFiltre) continue;
        for (final p in r.value) {
          if (q.isNotEmpty && !normaliser(p.produit).contains(q)) continue;
          if (_seulementListe && !_touche(p)) continue;
          out.add((p, r.key));
        }
      }
    }
    out.sort((a, b) => a.$1.magasin == b.$1.magasin ? a.$1.produit.compareTo(b.$1.produit) : a.$1.magasin.compareTo(b.$1.magasin));
    final widgets = <Widget>[Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Text('${out.length} résultat(s)', style: TextStyle(color: C.muted, fontSize: T.petit)))];
    String? courant;
    for (final e in out.take(120)) {
      if (e.$1.magasin != courant) {
        courant = e.$1.magasin;
        widgets.add(Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Text(courant.toUpperCase(), style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700, letterSpacing: .5))));
      }
      widgets.add(InkWell(onTap: () => _fiche(e.$1), child: Carte(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Row(children: [
        Text(iconePourNom(s, e.$1.produit, e.$2), style: const TextStyle(fontSize: T.titre)),
        const SizedBox(width: 8),
        Expanded(child: Text(e.$1.produit, style: const TextStyle(fontSize: T.texte))),
        Text(eur(e.$1.valeur), style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
      ]))));
    }
    if (out.isEmpty) widgets.add(Padding(padding: EdgeInsets.all(12), child: Text('Aucune promotion ne correspond.', style: TextStyle(color: C.muted))));
    return widgets;
  }

  /// Crée un magasin inconnu de l'appli (Spar, Biocoop…) : il rejoint les offres et toutes les listes de magasins.
  Future<void> _autreMagasin() async {
    final c = TextEditingController();
    final nom = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Nouveau magasin'),
        content: TextField(key: const Key('nouveau-magasin'), controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Nom (ex. Spar)')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Créer'))],
      ),
    );
    if (nom == null || nom.isEmpty) return;
    await s.ajouterEnseigne(nom);
    if (mounted) setState(() => _message = '$nom ajouté. Utilisez « Ajouter » ou « Import web » pour ses offres.');
  }

  /// Fiche d'une offre : tout ce qui a été récupéré sur le produit.
  void _fiche(Prix p) {
    final base = s.catalogue?.trouver(p.produit);
    final ailleurs = [for (final m in s.enseignes) if (m != p.magasin) (m, s.dernierPrix(p.produit, m))].where((e) => e.$2 != null).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
          Text(p.produit, style: const TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _ligneFiche('Magasin', p.magasin),
          _ligneFiche('Prix', eur(p.valeur)),
          if (p.auKgL) _ligneFiche('Prix au ${p.unite}', eur(p.pu)),
          if (p.qte > 0) _ligneFiche('Contenu', '${p.qte.toString().replaceAll(RegExp(r'\.0$'), '')} ${p.unite}'),
          _ligneFiche('Relevé', '${p.date.day.toString().padLeft(2, '0')}/${p.date.month.toString().padLeft(2, '0')}/${p.date.year}'),
          _ligneFiche('Type', p.offre ? 'Promotion' : 'Prix habituel'),
          if (p.debut != null) _ligneFiche('Début', _jour(p.debut!)),
          if (p.fin != null) _ligneFiche('Fin', _jour(p.fin!)),
          _ligneFiche('Produit de la base', base == null ? 'Aucun (hors base)' : '${base.produit.nom}${base.sur ? '' : ' (à confirmer)'}'),
          if (base != null) _ligneFiche('Rayon', '${iconeRayon(base.produit.rayon)} ${base.produit.rayon}'),
          if (ailleurs.isNotEmpty) ...[
            Padding(padding: EdgeInsets.only(top: 10, bottom: 4), child: Text('Ailleurs', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700))),
            for (final e in ailleurs) _ligneFiche(e.$1, eur(e.$2!.valeur)),
          ],
        ]),
      ),
    );
  }

  String _jour(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _ligneFiche(String a, String b) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Expanded(child: Text(a, style: TextStyle(color: C.muted, fontSize: T.texte))), Text(b, style: const TextStyle(fontSize: T.texte, fontWeight: FontWeight.w600))]));

  /// Offres d'un magasin rangées par rayon, dans des onglets dépliables.
  List<Widget> _offresDe(String m) {
    final g = s.promosGroupees()[m];
    if (g == null) return const [];
    return [
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          iconColor: C.orange,
          collapsedIconColor: C.orange,
          title: Text('Voir les offres', style: TextStyle(color: C.orange, fontSize: T.texte)),
          children: [
            for (final r in g.keys)
              if (g[r]!.where((p) => !_seulementListe || _touche(p)).isNotEmpty)
                ExpansionTile(
                  tilePadding: const EdgeInsets.only(left: 12),
                  title: Text('${r == 'Autres' ? '🛒' : iconeRayon(r)} $r · ${g[r]!.where((p) => !_seulementListe || _touche(p)).length}', style: const TextStyle(fontSize: T.texte)),
                  children: [for (final p in g[r]!.where((p) => !_seulementListe || _touche(p))) InkWell(onTap: () => _fiche(p), child: Padding(padding: const EdgeInsets.fromLTRB(24, 6, 8, 6), child: Row(children: [Text(iconePourNom(s, p.produit, r)), const SizedBox(width: 8), Expanded(child: Text(p.produit, style: const TextStyle(fontSize: T.texte))), Text(eur(p.valeur), style: TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: T.texte))])))],
                ),
          ],
        ),
      ),
    ];
  }

  /// Ajout manuel d'une promotion : produit, prix, contenu, début et fin.
  Future<void> _formulaire(String magasin) async {
    final nom = TextEditingController(), prix = TextEditingController(), contenu = TextEditingController();
    var debut = DateTime.now();
    var fin = DateTime.now().add(const Duration(days: 7));
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Future<void> choisir(bool d) async {
            final r = await showDatePicker(context: ctx, initialDate: d ? debut : fin, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (r != null) set(() => d ? debut = r : fin = r);
          }

          return AlertDialog(
            backgroundColor: C.card,
            title: Text('Ajouter une promo · $magasin'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(key: const Key('promo-produit'), controller: nom, decoration: const InputDecoration(hintText: 'Produit (ex. Lait 1 L)')),
                TextField(key: const Key('promo-prix'), controller: prix, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(hintText: 'Prix en €')),
                TextField(controller: contenu, decoration: const InputDecoration(hintText: 'Contenu (ex. 500 g) — facultatif')),
                TextButton.icon(onPressed: () => choisir(true), icon: Icon(Icons.event, color: C.orange), label: Text('Début : ${_jour(debut)}')),
                TextButton.icon(onPressed: () => choisir(false), icon: Icon(Icons.event_available, color: C.orange), label: Text('Fin : ${_jour(fin)}')),
                TextButton(onPressed: () { Navigator.pop(ctx); _coller(magasin); }, child: const Text('Coller plusieurs lignes à la place…', style: TextStyle(fontSize: T.petit))),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
                onPressed: () async {
                  final v = double.tryParse(prix.text.replaceAll(',', '.'));
                  if (nom.text.trim().isEmpty || v == null || v <= 0) return;
                  final c = contenuDe(contenu.text.isNotEmpty ? contenu.text : nom.text);
                  final cb = s.catalogue?.trouver(nom.text);
                  await s.nouveauLot();
                  await s.ajouterPrix(cb != null && cb.sur ? cb.produit.nom : nom.text, magasin, v, offre: true, qte: c?.qte ?? 0, unite: c?.unite ?? 'pièce', debut: debut, fin: fin);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) setState(() => _message = 'Promo ajoutée pour $magasin (du ${_jour(debut)} au ${_jour(fin)}).');
                },
                child: const Text('Ajouter'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _coller(String magasin) async {
    final c = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Coller les offres $magasin', style: const TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Une ligne par offre : produit ; prix', style: TextStyle(color: C.muted, fontSize: T.petit)),
          TextField(key: const Key('coller'), controller: c, maxLines: 6, decoration: const InputDecoration(hintText: 'Lait 1 L ; 0,99')),
          BoutonPlein('Importer', onTap: () {
            Navigator.pop(ctx);
            _importer(magasin, c.text);
          }),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        ListenableBuilder(
          listenable: s,
          builder: (_, __) => ListView(children: [
            const Padding(padding: EdgeInsets.only(top: 6, bottom: 8), child: Text('Offres de la semaine', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700))),
            CarteMaj(store: s, service: MajService.pour(s), surActualiser: widget.sources == null ? null : () => _actualiser(_sources)),
            if (_sources.isEmpty) Padding(padding: EdgeInsets.only(top: 6), child: Text('Actualisation automatique : bientôt. En attendant, collez les offres de chaque magasin.', style: TextStyle(color: C.muted, fontSize: T.petit))),
            if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Carte(color: C.cream, child: Text(_message!, style: const TextStyle(color: C.ink, fontSize: T.texte)))),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Offres à jour (${s.prix.where((p) => p.offre).length})', style: TextStyle(color: C.muted, fontSize: T.petit)),
            ),
            TextField(
              key: const Key('recherche-offres'),
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Chercher un produit en promo…'),
            ),
            const SizedBox(height: 6),
            InkWell(
              key: const Key('rayons-offres'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _menuRayons = !_menuRayons),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: C.orange, width: 1.5)),
                child: Text('🗂 Rayons : ${_rayonFiltre ?? 'Tous'} ${_menuRayons ? '▴' : '▾'}', style: TextStyle(color: C.orange, fontSize: T.petit)),
              ),
            ),
            // liste déroulante sous le bouton (et non par-dessus) : on la referme en touchant le bouton ou un rayon
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: !_menuRayons
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      margin: const EdgeInsets.only(top: 6),
                      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        for (final r in ['', ..._rayonsAvecOffres()])
                          ListTile(
                            dense: true,
                            title: Text(r.isEmpty ? 'Tous les rayons' : '${r == 'Autres' ? '🛒' : iconeRayon(r)} $r', style: TextStyle(fontSize: T.texte, color: (_rayonFiltre ?? '') == r ? C.orange : C.texte)),
                            onTap: () => setState(() {
                              _rayonFiltre = r.isEmpty ? null : r;
                              _menuRayons = false;
                            }),
                          ),
                      ]),
                    ),
            ),
            if (_q.trim().isNotEmpty || _rayonFiltre != null) ..._resultats(),
            SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: C.orange, title: const Text('Seulement celles qui touchent ma Liste', style: TextStyle(fontSize: T.texte)), value: _seulementListe, onChanged: (v) => setState(() => _seulementListe = v)),
            if (s.dernierLot != null)
              Wrap(children: [
                BoutonPuce('Annuler cet import', onTap: () async {
                  final n = await s.annulerImport(s.dernierLot!);
                  if (mounted) setState(() => _message = '$n offre(s) retirée(s).');
                }),
              ]),
            if (_q.trim().isEmpty && _rayonFiltre == null)
            for (final m in _avecOffres)
              Carte(child: Column(children: [Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${s.prix.where((p) => p.magasin == m && p.offre && (!_seulementListe || _touche(p))).length} offre(s)', style: TextStyle(color: C.muted, fontSize: T.petit)),
                ])),
                TextButton(onPressed: () => _formulaire(m), child: const Text('Ajouter')),
                for (final src in _sources.where((x) => x.nom == m)) IconButton(onPressed: () => _actualiser([src]), icon: Icon(Icons.refresh_rounded, color: C.orange)),
              ]), ..._offresDe(m)])),
            if (_q.trim().isEmpty && _rayonFiltre == null && _sansOffre.isNotEmpty)
              Padding(key: const Key('sans-offre'), padding: const EdgeInsets.only(top: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sans offre cette semaine', style: TextStyle(color: C.muted, fontSize: T.petit)),
                const SizedBox(height: 4),
                Wrap(spacing: 6, children: [for (final m in _sansOffre) BoutonPuce('$m · Ajouter', onTap: () => _formulaire(m))]),
              ])),
            if (_q.trim().isEmpty && _rayonFiltre == null) Wrap(children: [BoutonPuce('+ Autre magasin…', onTap: _autreMagasin)]),
          ]),
        ),
        if (_enCours)
          Positioned.fill(
            child: AbsorbPointer(
              child: Container(color: C.bg, child: const ChargementPanier(texte: 'Mise à jour en cours…')),
            ),
          ),
      ]);
}
