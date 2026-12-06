import 'package:flutter/material.dart';
import 'catalogue.dart';
import 'store.dart';
import 'texte.dart';
import 'theme.dart';

class ChoixProduit {
  final String? nom; // null = aucun produit de base (garder le libellé)
  const ChoixProduit(this.nom);
}

/// Choisir un produit de base avec une barre de recherche ; s'il n'existe pas, on peut le créer (nom + rayon).
Future<ChoixProduit?> choisirProduitBase(BuildContext context, Store s, {String? actuel, String libelle = ''}) {
  return showModalBottomSheet<ChoixProduit>(
    context: context,
    backgroundColor: C.card,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 600),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => _ChoixProduit(store: s, actuel: actuel, libelle: libelle),
  );
}

class _ChoixProduit extends StatefulWidget {
  final Store store;
  final String? actuel;
  final String libelle; // libellé de la ligne : proposé comme nom si on crée un produit
  const _ChoixProduit({required this.store, this.actuel, this.libelle = ''});
  @override
  State<_ChoixProduit> createState() => _ChoixProduitState();
}

class _ChoixProduitState extends State<_ChoixProduit> {
  final TextEditingController _c = TextEditingController();
  late final TextEditingController _nomCreation = TextEditingController();
  bool _creation = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final q = _c.text.trim();
    final tous = s.catalogue?.produits ?? [];
    final nq = normaliser(q);
    final trouves = (q.isEmpty ? tous : tous.where((p) => normaliser(p.nom).contains(nq) || p.synonymes.any((x) => normaliser(x).contains(nq)))).toList()
      ..sort((a, b) => a.nom.compareTo(b.nom));
    final exact = tous.any((p) => normaliser(p.nom) == nq);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .8,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: _creation ? _creer() : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Produit de base', style: TextStyle(color: C.orange, fontSize: T.titre, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              TextField(
                key: const Key('recherche-base'),
                controller: _c,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: 'Rechercher un produit de base…',
                  suffixIcon: q.isEmpty ? null : IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(_c.clear)),
                ),
              ),
              const SizedBox(height: 6),
              Text(q.isEmpty ? '${tous.length} produits' : '${trouves.length} produit(s) trouvé(s)', style: TextStyle(color: C.muted, fontSize: T.petit)),
              Expanded(
                child: ListView(children: [
                  if (!exact)
                    InkWell(
                      key: const Key('creer-produit'),
                      onTap: () => setState(() {
                        _nomCreation.text = q.isNotEmpty ? q : widget.libelle;
                        _creation = true;
                      }),
                      child: Carte(bordure: C.orange, child: Row(children: [Icon(Icons.add_circle, color: C.orange), const SizedBox(width: 10), Expanded(child: Text(q.isEmpty ? 'Créer un nouveau produit de base' : 'Créer « $q » comme nouveau produit de base'))])),
                    ),
                  InkWell(
                    onTap: () => Navigator.pop(context, const ChoixProduit(null)),
                    child: Carte(color: C.bg, child: Text('Aucun (garder le libellé tel quel)', style: TextStyle(color: C.muted))),
                  ),
                  for (final p in trouves.take(80))
                    InkWell(
                      onTap: () => Navigator.pop(context, ChoixProduit(p.nom)),
                      child: Carte(color: p.nom == widget.actuel ? C.cream : C.bg, child: Row(children: [
                        Expanded(child: Text(p.nom, style: TextStyle(color: p.nom == widget.actuel ? C.ink : null))),
                        Text(p.rayon, style: TextStyle(color: p.nom == widget.actuel ? C.ink : C.muted, fontSize: T.petit)),
                      ])),
                    ),
                  if (trouves.length > 80) Padding(padding: EdgeInsets.all(8), child: Text('Précisez la recherche pour voir la suite.', style: TextStyle(color: C.muted, fontSize: T.petit))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Création : nom (modifiable) puis rayon.
  Widget _creer() {
    final s = widget.store;
    final nom = _nomCreation.text.trim();
    final probable = s.rayons.contains(rayonProbable(nom)) ? rayonProbable(nom) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [IconButton(onPressed: () => setState(() => _creation = false), icon: const Icon(Icons.arrow_back)), Expanded(child: Text('Nouveau produit de base', style: TextStyle(color: C.orange, fontSize: T.titre, fontWeight: FontWeight.w800)))]),
      TextField(key: const Key('nom-creation'), controller: _nomCreation, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Nom du produit (ex. Jus ACE)')),
      const SizedBox(height: 10),
      Text('Dans quel rayon le ranger ?', style: TextStyle(color: C.muted)),
      const SizedBox(height: 8),
      Expanded(
        child: ListView(children: [
          for (final r in s.rayons)
            InkWell(
              key: Key('rayon-creation-$r'),
              onTap: nom.isEmpty ? null : () async {
                final n = await s.creerProduitBase(nom, r);
                if (context.mounted) Navigator.pop(context, ChoixProduit(n));
              },
              child: Carte(color: r == probable ? C.cream : C.bg, child: Row(children: [
                Expanded(child: Text(r, style: TextStyle(color: r == probable ? C.ink : null))),
                if (r == probable) const Text('suggéré', style: TextStyle(color: C.ink, fontSize: T.petit)),
              ])),
            ),
        ]),
      ),
    ]);
  }
}
