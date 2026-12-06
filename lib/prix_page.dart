import 'package:flutter/material.dart';
import 'plan_page.dart' show eur;
import 'fiche_produit.dart';
export 'fiche_produit.dart' show ilYa;
import 'icones.dart';
import 'import_web.dart';
import 'scan.dart';
import 'sources/openfoodfacts.dart';
import 'sources/sources.dart' show messageErreur;
import 'store.dart';
import 'texte.dart';
import 'ticket_page.dart';
import 'theme.dart';


class PrixPage extends StatefulWidget {
  final Store store;
  const PrixPage({super.key, required this.store});
  @override
  State<PrixPage> createState() => _PrixPageState();
}

class _PrixPageState extends State<PrixPage> {
  final _produit = TextEditingController();
  final _valeur = TextEditingController();
  final _contenu = TextEditingController();
  String? _magasin;
  String _q = '';
  String? _erreur;
  String? _info;
  int _afficher = 40;
  final Set<String> _ouverts = {};

  Store get s => widget.store;
  Fiches get _f => Fiches(context, s);

  Future<void> _autreMagasin() async {
    final c = TextEditingController();
    final nom = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Nouveau magasin'),
        content: TextField(key: const Key('autre-magasin'), controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Nom (ex. Spar, Biocoop…)')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Créer'))],
      ),
    );
    if (nom == null || nom.isEmpty) return;
    await s.ajouterEnseigne(nom);
    setState(() => _magasin = nom);
  }

  Future<void> _codeBarres() async {
    final code = await scannerCode(context, titre: 'Code-barres du produit', soloProduit: true);
    if (code == null || code.isEmpty) return;
    try {
      final p = await produitParCode(code);
      if (p == null) return setState(() => _info = 'Ce produit (code $code) n’est pas dans la base ouverte Open Food Facts. Saisissez-le ci-dessous.');
      final c = s.catalogue?.trouver(p.libelle);
      setState(() {
        _produit.text = c != null && c.sur ? c.produit.nom : p.nom;
        _info = 'Produit lu : ${p.libelle}. Choisissez le magasin et le prix.';
      });
    } catch (e) {
      final m = e.toString().toLowerCase();
      final reseau = m.contains('socket') || m.contains('host lookup') || m.contains('timeout') || m.contains('connection') || m.contains('unsupported');
      setState(() => _info = reseau ? 'Pas de connexion : impossible de chercher ce code-barres pour l’instant.' : 'La recherche a échoué (${messageErreur(e)}). Vous pouvez le saisir ci-dessous.');
    }
  }

  Future<void> _enregistrer() async {
    final v = double.tryParse(_valeur.text.replaceAll(',', '.'));
    if (_produit.text.trim().isEmpty || _magasin == null || v == null || v <= 0) {
      setState(() => _erreur = 'Renseignez le produit, le magasin et un prix valide.');
      return;
    }
    final c = contenuDe(_contenu.text.isNotEmpty ? _contenu.text : _produit.text);
    final nomSaisi = _produit.text.trim(), mag = _magasin!;
    await s.ajouterPrix(_produit.text, mag, v, qte: c?.qte ?? 0, unite: c?.unite ?? 'pièce');
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('✓ Prix enregistré : $nomSaisi · $mag · ${eur(v)}'), duration: const Duration(seconds: 3)));
    }
    _contenu.clear();
    // un produit nouveau rejoint le catalogue de la liste s'il n'y est pas
    _produit.clear();
    _valeur.clear();
    setState(() => _erreur = null);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, __) {
          final noms = {for (final p in s.prix) p.produit}.where((n) => n.toLowerCase().contains(_q.toLowerCase())).toList()..sort();
          return ListView(children: [
            const Padding(padding: EdgeInsets.only(top: 6, bottom: 8), child: Text('Prix et produits', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700))),
            // Un seul formulaire : produit + magasin + prix
            Carte(child: Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
              key: const Key('ajout'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              iconColor: C.orange,
              collapsedIconColor: C.orange,
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Text('Ajouter un produit ou un prix', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
              children: [
              const SizedBox(height: 8),
              BoutonPlein('🧾 Scanner un ticket de caisse', key: const Key('scan'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TicketPage(store: s)))),
              const SizedBox(height: 6),
              BoutonPuce('▮▮ Scanner le code-barres d’un produit', onTap: _codeBarres),
              Padding(padding: EdgeInsets.only(left: 4, bottom: 4), child: Text('Celui qui est sur l’emballage du produit, pas celui du ticket de caisse.', style: TextStyle(color: C.muted, fontSize: T.petit))),
              BoutonPuce('🌐 Importer une page web', key: const Key('import-web'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ImportWebPage(store: s)))),
              if (_info != null) Text(_info!, style: TextStyle(color: C.orange, fontSize: T.petit)),
              TextField(key: const Key('prix-produit'), controller: _produit, decoration: const InputDecoration(hintText: 'Produit (ex. Lait 1 L)')),
              const SizedBox(height: 6),
              Wrap(children: [for (final m in s.enseignes) BoutonPuce(m, actif: _magasin == m, onTap: () => setState(() => _magasin = m)), BoutonPuce('+ Autre…', onTap: _autreMagasin)]),
              TextField(key: const Key('prix-valeur'), controller: _valeur, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(hintText: 'Prix en €')),
              TextField(key: const Key('prix-contenu'), controller: _contenu, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Contenu (ex. 500 g, 2x1 L) — facultatif')),
              Builder(builder: (_) {
                final v = double.tryParse(_valeur.text.replaceAll(',', '.'));
                final c = contenuDe(_contenu.text.isNotEmpty ? _contenu.text : _produit.text);
                if (v == null || c == null || c.unite == 'pièce' || c.qte <= 0) return const SizedBox.shrink();
                return Padding(padding: const EdgeInsets.only(top: 4), child: Text('= ${eur(v / c.qte)} / ${c.unite}', style: TextStyle(color: C.orange, fontSize: T.petit)));
              }),
              if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_erreur!, style: TextStyle(color: C.orange, fontSize: T.petit))),
              BoutonPlein('Enregistrer', onTap: _enregistrer),
            ]))),
            ..._bandeaux(),
            TextField(onChanged: (v) => setState(() => _q = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Rechercher un produit…')),
            const SizedBox(height: 8),
            if (noms.isEmpty) Padding(padding: EdgeInsets.all(16), child: Text('Les produits apparaîtront ici dès que des prix, des promos ou des tickets auront été relevés.', textAlign: TextAlign.center, style: TextStyle(color: C.muted))),
            for (final e in _parRayon(noms).entries) ...[
              InkWell(
                onTap: () => setState(() => _ouverts.contains(e.key) ? _ouverts.remove(e.key) : _ouverts.add(e.key)),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 5),
                  child: Row(children: [
                    Expanded(child: Text('${e.key == 'Autres' ? '🛒' : iconeRayon(e.key)} ${e.key.toUpperCase()} · ${e.value.length}', style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700, letterSpacing: .5))),
                    Icon(_q.isNotEmpty || _ouverts.contains(e.key) ? Icons.expand_less : Icons.expand_more, color: C.orange, size: 20),
                  ]),
                ),
              ),
              if (_q.isNotEmpty || _ouverts.contains(e.key))
                for (final n in e.value.take(_afficher))
                  _carteProduit(n, e.key == 'Autres' ? null : e.key),
              if ((_q.isNotEmpty || _ouverts.contains(e.key)) && e.value.length > _afficher) TextButton(onPressed: () => setState(() => _afficher += 60), child: Text('Afficher plus (${e.value.length - _afficher} autres)')),
            ],
          ]);
        },
      );

  /// Produits rangés par rayon (celui de la base de produits, sinon deviné d'après le nom).
  Map<String, List<String>> _parRayon(List<String> noms) {
    final m = <String, List<String>>{};
    for (final n in noms) {
      final r = s.rayonDe(n);
      (m[r] ??= []).add(n);
    }
    final ordre = [...s.rayons, 'Autres'];
    return {for (final r in ordre.where(m.containsKey)) r: m[r]!, for (final r in m.keys.where((k) => !ordre.contains(k))) r: m[r]!};
  }


  List<Widget> _bandeaux() {
    final out = <Widget>[];
    for (final d in s.doublons().take(3)) {
      out.add(Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Doublon possible : « ${d.$1} » et « ${d.$2} »', style: const TextStyle(fontSize: T.texte)),
        Wrap(children: [
          BoutonPuce('Voir les détails', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DoublonPage(store: s, a: d.$1, b: d.$2)))),
          BoutonPuce('Fusionner', actif: true, onTap: () => s.fusionner(d.$1, d.$2)),
          BoutonPuce('Pas un doublon', onTap: () => s.ignorerDoublon(d.$1, d.$2)),
          BoutonPuce('Supprimer…', onTap: () => choisirSuppression(context, s, d.$1, d.$2)),
        ]),
      ])));
    }
    return out;
  }


  /// Carte d'un produit : prix le plus bas, étiquette PROMO, et « N autres magasins » ; un appui ouvre tous les prix.
  Widget _carteProduit(String n, String? rayon) {
    final lignes = [for (final m in _f.magasinsDe(n)) if (s.dernierPrixAncien(n, m) != null) s.dernierPrixAncien(n, m)!]..sort((a, b) => _f.cle(a).compareTo(_f.cle(b)));
    if (lignes.isEmpty) return const SizedBox.shrink();
    final best = lignes.first;
    final promo = lignes.any((p) => p.offre && !_f.expiree(p));
    final autres = lignes.length - 1;
    return InkWell(
      onTap: () => _f.prixParMagasin(n, lignes),
      child: Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Padding(padding: const EdgeInsets.only(right: 8), child: Text(iconePourNom(s, n, rayon), style: const TextStyle(fontSize: T.titre))),
          Expanded(child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
            Text(n, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (promo) _f.etiquettePromo(),
          ])),
          Text(best.auKgL ? '${eur(best.valeur)} · ${eur(best.pu)}/${best.unite}' : eur(best.valeur), style: TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: T.sous)),
        ]),
        const SizedBox(height: 2),
        Text(autres > 0 ? 'Le moins cher : ${best.magasin} · $autres autre${autres > 1 ? 's' : ''} magasin${autres > 1 ? 's' : ''} ›' : '${best.magasin} · ${ilYa(best.date)}', style: TextStyle(color: C.muted, fontSize: T.petit)),
      ])),
    );
  }
}

/// Supprimer l'un des deux produits (ou les deux) : leurs prix disparaissent et ils ne reviennent pas avec les mises à jour.
Future<bool> choisirSuppression(BuildContext context, Store s, String a, String b) async {
  final r = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: C.card,
      title: const Text('Supprimer quel produit ?'),
      content: const Text('Ses prix sont supprimés et il ne reviendra pas avec les mises à jour. Vous pourrez toujours le rajouter à la main.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, 1), child: Text('« $a »')),
        TextButton(onPressed: () => Navigator.pop(ctx, 2), child: Text('« $b »')),
        TextButton(onPressed: () => Navigator.pop(ctx, 3), child: const Text('Les deux')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
      ],
    ),
  );
  if (r == null) return false;
  if (r == 1 || r == 3) await s.supprimerProduit(a);
  if (r == 2 || r == 3) await s.supprimerProduit(b);
  return true;
}

/// Détails de deux produits proches : prix, magasins et dates, pour décider s'il s'agit du même produit.
class DoublonPage extends StatelessWidget {
  final Store store;
  final String a, b;
  const DoublonPage({super.key, required this.store, required this.a, required this.b});

  Widget _colonne(String nom) {
    final lignes = store.prix.where((p) => p.produit == nom).toList()..sort((x, y) => y.date.compareTo(x.date));
    final c = store.catalogue?.trouver(nom);
    return Expanded(
      child: Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(nom, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(c == null ? 'Hors base' : 'Base : ${c.produit.nom}${c.sur ? '' : ' (à confirmer)'}', style: TextStyle(color: C.muted, fontSize: T.petit)),
        const SizedBox(height: 6),
        for (final p in lignes.take(8)) Text('${p.magasin} · ${ilYa(p.date)} · ${p.auKgL ? '${eur(p.pu)}/${p.unite}' : eur(p.valeur)}', style: const TextStyle(fontSize: T.petit)),
        if (lignes.isEmpty) Text('Aucun prix', style: TextStyle(color: C.muted, fontSize: T.petit)),
      ])),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Doublon possible'), backgroundColor: C.bg),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          const Text('Est-ce le même produit ?', style: TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_colonne(a), _colonne(b)]),
          BoutonPlein('Fusionner (garder « $a »)', onTap: () async { await store.fusionner(a, b); if (context.mounted) Navigator.pop(context); }),
          const SizedBox(height: 8),
          BoutonPlein('Pas un doublon', contour: true, onTap: () async { await store.ignorerDoublon(a, b); if (context.mounted) Navigator.pop(context); }),
          const SizedBox(height: 8),
          BoutonPlein('Supprimer…', contour: true, onTap: () async { if (await choisirSuppression(context, store, a, b) && context.mounted) Navigator.pop(context); }),
        ]),
      );
}
