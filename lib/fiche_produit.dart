import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'unites.dart';
import 'plan_page.dart' show eur;
import 'graphe_prix.dart';
import 'icones.dart';
import 'modifier_produit.dart';
import 'store.dart';
import 'texte.dart';
import 'theme.dart';

String ilYa(DateTime d) {
  final j = DateTime.now().difference(d).inDays;
  return j == 0 ? "aujourd'hui" : 'il y a $j j';
}

/// Fiche d'un produit (tous les prix, le moins cher, l'historique) : partagée entre « Prix et produits » et « Liste ».
/// Page de recherche d'un produit sur le site d'une enseigne connue (null si on ne connaît pas le site).
Uri? rechercheSite(String magasin, String produit, {String pays = 'France'}) {
  final be = pays == 'Belgique';
  final q = Uri.encodeQueryComponent(produit);
  final m = normaliser(magasin);
  const sites = {
    'lidl': 'https://www.lidl.fr/q/search?q=',
    'aldi': 'https://www.aldi.fr/recherche.html?query=',
    'leclerc': 'https://www.e.leclerc/recherche?q=',
    'carrefour': 'https://www.carrefour.fr/s?q=',
    'intermarche': 'https://www.intermarche.com/recherche/',
    'auchan': 'https://www.auchan.fr/recherche?text=',
    'super u': 'https://www.coursesu.com/recherche?q=',
    'delhaize': 'https://www.delhaize.be/fr/search?q=',
    'colruyt': 'https://www.colruyt.be/fr/produits?query=',
  };
  const sitesBe = {
    'lidl': 'https://www.lidl.be/q/search?q=',
    'aldi': 'https://www.aldi.be/fr/resultats-de-recherche.html?query=',
    'carrefour': 'https://www.carrefour.be/fr/search?q=',
    'delhaize': 'https://www.delhaize.be/fr/search?q=',
    'colruyt': 'https://www.colruyt.be/fr/produits?query=',
  };
  for (final e in (be ? sitesBe : sites).entries) {
    if (m.contains(e.key)) return Uri.parse('${e.value}$q');
  }
  return null;
}

/// « de Lidl » / « d’Aldi » : élision devant une voyelle ou un h.
String deMagasin(String m) => RegExp(r'^[aeiouyéèêàâîôûh]', caseSensitive: false).hasMatch(m.trim()) ? 'd’${m.trim()}' : 'de ${m.trim()}';

class Fiches {
  final BuildContext context;
  final Store s;
  const Fiches(this.context, this.s);

  /// Détail d'un produit : tous les magasins, historique, variation.
  Future<void> details(String n) => showModalBottomSheet(
        context: context,
        backgroundColor: C.card,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
            Text(n, style: const TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            GraphePrix(serie: GraphePrix.depuis(s, n, magasinsDe(n))),
            for (final m in magasinsDe(n))
              if (s.historique(n, m).isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Text(m, style: TextStyle(color: C.orange, fontWeight: FontWeight.w700))),
                  if (s.variation(n, m) != null) Text('${s.variation(n, m)!.toStringAsFixed(0)} %', style: TextStyle(color: C.muted, fontSize: T.petit)),
                ]),
                for (final p in s.historique(n, m).reversed)
                  InkWell(
                    onTap: () { Navigator.pop(ctx); modifierPrix(p); },
                    child: Padding(padding: const EdgeInsets.only(top: 4), child: Row(children: [
                      Expanded(child: Text('${p.date.day.toString().padLeft(2, '0')}/${p.date.month.toString().padLeft(2, '0')}/${p.date.year}${p.offre ? ' · offre' : ''}', style: TextStyle(color: C.muted, fontSize: T.petit))),
                      Text(p.auKgL ? '${eur(p.pu)}/${p.unite}' : eur(p.valeur), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ])),
                  ),
              ],
          ]),
        ),
      );

  Future<void> modifierPrix(Prix p) async {
    final nom = TextEditingController(text: p.produit);
    final val = TextEditingController(text: p.valeur.toStringAsFixed(2).replaceAll('.', ','));
    var mag = p.magasin;
    var date = p.date;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: C.card,
          title: const Text('Modifier ce prix'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: nom, decoration: const InputDecoration(hintText: 'Produit')),
              TextField(controller: val, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(hintText: 'Prix en €')),
              const SizedBox(height: 8),
              Wrap(children: [for (final m in {...s.enseignes, p.magasin}) BoutonPuce(m, actif: mag == m, onTap: () => set(() => mag = m))]),
              TextButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) set(() => date = d);
                },
                icon: Icon(Icons.event, color: C.orange),
                label: Text('Date : ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () async { await s.supprimerPrix(p); if (ctx.mounted) Navigator.pop(ctx); }, child: const Text('Supprimer', style: TextStyle(color: Colors.redAccent))),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
              onPressed: () async {
                await s.modifierPrix(p, produit: nom.text, magasin: mag, valeur: double.tryParse(val.text.replaceAll(',', '.')), date: date);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }


  /// Prix à comparer : au kg/L si connu, sinon le prix affiché.
  double cle(Prix p) => p.auKgL ? p.pu : p.valeur;

  /// Magasins où ce produit a un prix (même un magasin pas encore dans la liste des enseignes).
  List<String> magasinsDe(String n) => {for (final p in s.prix) if (normaliser(p.produit) == normaliser(n)) p.magasin}.toList()..sort();

  bool expiree(Prix p) => p.fin != null && p.fin!.isBefore(DateTime.now().subtract(const Duration(days: 1)));

  /// Page du produit chez ce magasin si on la connaît, sinon recherche sur son site.
  Uri? _lienDe(String n, Prix p) => p.url != null ? Uri.tryParse(p.url!) : rechercheSite(p.magasin, n, pays: s.pays);

  /// Rayon, contenu et dernier relevé du produit.
  Widget _infos(String n, List<Prix> lignes) {
    final recent = [...lignes]..sort((a, b) => b.date.compareTo(a.date));
    final avecContenu = recent.where((p) => p.qte > 0).firstOrNull;
    final contenu = avecContenu == null ? null : '${formaterQuantite(avecContenu.qte)} ${avecContenu.unite}';
    Widget ligne(String t, String v) => Padding(padding: const EdgeInsets.only(bottom: 2), child: Row(children: [
          SizedBox(width: 110, child: Text(t, style: TextStyle(color: C.muted, fontSize: T.petit))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: T.petit))),
        ]));
    return Padding(key: const Key('fiche-infos'), padding: const EdgeInsets.only(top: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ligne('Rayon', s.rayonDe(n)),
      if (contenu != null) ligne('Contenu', contenu),
      ligne('Dernier relevé', '${ilYa(recent.first.date)} · ${recent.first.magasin}'),
    ]));
  }

  /// Lien vers la page du produit chez le magasin le moins cher quand elle est connue (Lidl, Aldi, pages importées), sinon recherche sur le site du magasin.
  Widget _lienSite(String n, List<Prix> lignes) {
    final avecUrl = lignes.where((p) => p.url != null).firstOrNull;
    final Uri? lien = avecUrl != null ? Uri.tryParse(avecUrl.url!) : (lignes.isEmpty ? null : rechercheSite(lignes.first.magasin, n, pays: s.pays));
    if (lien == null) return const SizedBox.shrink();
    final mag = avecUrl?.magasin ?? lignes.first.magasin;
    return TextButton.icon(
      key: const Key('fiche-site'),
      onPressed: () => launchUrl(lien, mode: LaunchMode.externalApplication).catchError((_) => false),
      icon: Icon(Icons.open_in_new_rounded, color: C.orange),
      label: Text(avecUrl != null ? 'Voir la page chez $mag' : 'Chercher sur le site ${deMagasin(mag)}'),
    );
  }

  Widget etiquettePromo() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(8)),
        child: const Text('PROMO', style: TextStyle(color: C.ink, fontSize: T.petit, fontWeight: FontWeight.w800)),
      );

  /// Tous les prix du produit, du moins cher au plus cher, avec les promos marquées et leur date de fin.
  Future<void> prixParMagasin(String n, List<Prix> lignes, {VoidCallback? voirDansRayon, VoidCallback? ajouter}) => showModalBottomSheet(
        context: context,
        backgroundColor: C.card,
        isScrollControlled: true,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
            Row(children: [
              Text(iconePourNom(s, n), style: const TextStyle(fontSize: T.grand)),
              const SizedBox(width: 8),
              Expanded(child: Text(n, style: const TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700))),
            ]),
            _infos(n, lignes),
            Padding(padding: EdgeInsets.only(top: 6, bottom: 10), child: Text('Prix par magasin, du moins cher au plus cher', style: TextStyle(color: C.muted, fontSize: T.petit))),
            for (final p in lignes)
              InkWell(
                onTap: () { Navigator.pop(ctx); modifierPrix(p); },
                child: Carte(child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [Text(p.magasin, style: const TextStyle(fontWeight: FontWeight.w700)), if (p.offre && !expiree(p)) etiquettePromo()]),
                    Text(p.offre && p.fin != null ? 'jusqu’au ${p.fin!.day.toString().padLeft(2, '0')}/${p.fin!.month.toString().padLeft(2, '0')}' : 'relevé ${ilYa(p.date)}${DateTime.now().difference(p.date).inDays > 14 ? ' · estimation' : ''}', style: TextStyle(color: C.muted, fontSize: T.petit)),
                  ])),
                  Text(p.auKgL ? '${eur(p.valeur)} · ${eur(p.pu)}/${p.unite}' : eur(p.valeur), style: TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: T.sous)),
                  if (_lienDe(n, p) != null)
                    IconButton(key: Key('site-${p.magasin}'), tooltip: 'Voir sur le site de ${p.magasin}', icon: Icon(Icons.open_in_new_rounded, color: C.muted, size: 20), onPressed: () => launchUrl(_lienDe(n, p)!, mode: LaunchMode.externalApplication).catchError((_) => false)),
                ])),
              ),
            _lienSite(n, lignes),
            TextButton(onPressed: () { Navigator.pop(ctx); details(n); }, child: const Text('Voir l’historique des prix')),
            SwitchListTile(
              key: const Key('fiche-suivre'),
              value: s.estSuivi(n) || s.contient(n),
              activeColor: C.orange,
              contentPadding: EdgeInsets.zero,
              title: const Text('Me prévenir si le prix baisse', style: TextStyle(fontSize: T.texte)),
              subtitle: Text(s.contient(n) ? 'Déjà suivi : ce produit est dans votre Liste.' : 'Une notification quand un magasin le vend moins cher.', style: const TextStyle(fontSize: T.petit)),
              onChanged: s.contient(n) ? null : (_) { s.basculerSuivi(n); Navigator.pop(ctx); },
            ),
            TextButton.icon(key: const Key('fiche-modifier'), onPressed: () { Navigator.pop(ctx); modifierProduit(context, s, n); }, icon: Icon(Icons.edit_rounded, color: C.orange), label: const Text('Modifier le produit')),
            if (ajouter != null && !s.contient(n)) TextButton.icon(key: const Key('fiche-ajouter'), onPressed: () { Navigator.pop(ctx); ajouter(); }, icon: Icon(Icons.add_circle_outline, color: C.orange), label: const Text('Ajouter à ma liste')),
            if (voirDansRayon != null) TextButton.icon(key: const Key('fiche-rayon'), onPressed: () { Navigator.pop(ctx); voirDansRayon(); }, icon: Icon(Icons.folder_open_rounded, color: C.orange), label: const Text('Voir dans le rayon')),
          ]),
        ),
      );

  /// Ouvre la fiche d'un produit : prix par magasin (le moins cher en premier), ou un message s'il n'a encore aucun prix.
  Future<void> ouvrir(String n, {String? rayon, VoidCallback? voirDansRayon, VoidCallback? ajouter}) {
    final lignes = [for (final m in magasinsDe(n)) if (s.dernierPrixAncien(n, m) != null) s.dernierPrixAncien(n, m)!]..sort((a, b) => cle(a).compareTo(cle(b)));
    if (lignes.isNotEmpty) return prixParMagasin(n, lignes, voirDansRayon: voirDansRayon, ajouter: ajouter);
    return showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
          Row(children: [
            Text(iconePourNom(s, n, rayon), style: const TextStyle(fontSize: T.grand)),
            const SizedBox(width: 8),
            Expanded(child: Text(n, style: const TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700))),
          ]),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('Rayon : ${s.rayonDe(n)}', style: TextStyle(color: C.muted, fontSize: T.petit))),
          Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Aucun prix relevé pour l’instant. Scannez un ticket ou saisissez un prix dans « Prix et produits ».', key: Key('fiche-sans-prix'), style: TextStyle(color: C.muted))),
          for (final m in s.enseignes)
            if (rechercheSite(m, n, pays: s.pays) != null)
              TextButton.icon(key: Key('chercher-$m'), onPressed: () => launchUrl(rechercheSite(m, n, pays: s.pays)!, mode: LaunchMode.externalApplication).catchError((_) => false), icon: Icon(Icons.open_in_new_rounded, color: C.orange), label: Text('Chercher sur le site ${deMagasin(m)}')),
          if (ajouter != null && !s.contient(n)) TextButton.icon(key: const Key('fiche-ajouter'), onPressed: () { Navigator.pop(ctx); ajouter(); }, icon: Icon(Icons.add_circle_outline, color: C.orange), label: const Text('Ajouter à ma liste')),
          if (voirDansRayon != null) TextButton.icon(key: const Key('fiche-rayon'), onPressed: () { Navigator.pop(ctx); voirDansRayon(); }, icon: Icon(Icons.folder_open_rounded, color: C.orange), label: const Text('Voir dans le rayon')),
        ]),
      ),
    );
  }
}
