import 'package:flutter/material.dart';

import 'choix_icone.dart';
import 'icones.dart';
import 'store.dart';
import 'texte.dart';
import 'theme.dart';

/// « Modifier le produit » depuis Prix et produits : nom, rayon, icône, fusion avec un autre produit, suppression des prix.
/// Même fenêtre que dans la Liste, avec en plus le nom et la fusion. Renvoie le nom final si quelque chose a changé.
Future<String?> modifierProduit(BuildContext context, Store s, String nom) async {
  final champ = TextEditingController(text: nom);
  var rayon = s.rayonDe(nom);
  String? fusion; // produit avec lequel on fusionne (garde son nom)
  final rayonDepart = rayon;
  String? resultat;
  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Modifier le produit'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(key: const Key('produit-nom'), controller: champ, decoration: const InputDecoration(labelText: 'Nom')),
            const SizedBox(height: 10),
            Text('Rayon', style: TextStyle(color: C.muted, fontSize: T.petit)),
            Wrap(children: [for (final r in s.rayons) BoutonPuce(r, actif: rayon == r, onTap: () => set(() => rayon = r))]),
            TextButton.icon(
              key: const Key('produit-icone'),
              onPressed: () async {
                await choisirIcone(ctx, s, champ.text.trim().isEmpty ? nom : champ.text.trim());
                set(() {});
              },
              icon: Text(iconePourNom(s, champ.text.trim().isEmpty ? nom : champ.text.trim(), rayon)),
              label: const Text('Changer l’icône'),
            ),
            const SizedBox(height: 4),
            Text('Même produit sous un autre nom ?', style: TextStyle(color: C.muted, fontSize: T.petit)),
            TextButton.icon(
              key: const Key('produit-fusion'),
              onPressed: () async {
                final autre = await _choisirAutre(ctx, s, nom);
                if (autre != null) set(() => fusion = autre);
              },
              icon: Icon(Icons.merge_rounded, color: C.orange),
              label: Text(fusion == null ? 'Fusionner avec…' : 'Fusionné avec « $fusion »', overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
        actions: [
          TextButton(
            key: const Key('produit-supprimer'),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: ctx,
                builder: (c2) => AlertDialog(
                  backgroundColor: C.card,
                  title: const Text('Supprimer les prix ?'),
                  content: Text('Tous les prix de « $nom » seront supprimés. La base de produits n’est pas touchée.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c2, false), child: const Text('Annuler')),
                    TextButton(key: const Key('produit-supprimer-ok'), onPressed: () => Navigator.pop(c2, true), child: const Text('Supprimer', style: TextStyle(color: Colors.redAccent))),
                  ],
                ),
              );
              if (ok == true) {
                await s.supprimerPrixDuProduit(nom);
                resultat = nom;
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Supprimer les prix', style: TextStyle(color: Colors.redAccent)),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            key: const Key('produit-enregistrer'),
            style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
            onPressed: () async {
              var courant = nom;
              if (fusion != null) {
                await s.fusionner(fusion!, courant);
                courant = fusion!;
              } else if (champ.text.trim().isNotEmpty && champ.text.trim() != nom) {
                courant = await s.renommerProduit(nom, champ.text.trim());
              }
              if (rayon != rayonDepart) await s.reglerRayonProduit(courant, rayon);
              resultat = courant;
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    ),
  );
  return resultat;
}

/// Liste cherchable des autres produits connus (ceux qui ont des prix ou sont dans la Liste).
Future<String?> _choisirAutre(BuildContext context, Store s, String sauf) {
  final noms = <String>{for (final p in s.prix) p.produit, for (final a in s.articles) a.nom}.where((n) => normaliser(n) != normaliser(sauf)).toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  var q = '';
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: C.card,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final vus = noms.where((n) => normaliser(n).contains(normaliser(q))).take(40).toList();
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Fusionner « $sauf » avec…', style: const TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700)),
              TextField(key: const Key('fusion-recherche'), onChanged: (v) => set(() => q = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Rechercher un produit…')),
              const SizedBox(height: 6),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final n in vus) ListTile(key: Key('fusion-$n'), dense: true, title: Text(n), onTap: () => Navigator.pop(ctx, n)),
                  if (vus.isEmpty) Padding(padding: EdgeInsets.all(16), child: Text('Aucun autre produit trouvé.', style: TextStyle(color: C.muted))),
                ]),
              ),
              Text('Les prix et l’article de la Liste sont repris sous le nom choisi.', style: TextStyle(color: C.muted, fontSize: T.petit)),
            ]),
          ),
        );
      },
    ),
  );
}
