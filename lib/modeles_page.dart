import 'package:flutter/material.dart';
import 'store.dart';
import 'theme.dart';

/// Listes modèles (« semaine type ») : créer, renommer, modifier, supprimer, et les ajouter à la Liste en un geste.
class ModelesPage extends StatelessWidget {
  final Store store;
  const ModelesPage({super.key, required this.store});

  Future<String?> _nom(BuildContext context, String titre, [String initial = '']) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(titre),
        content: TextField(key: const Key('modele-nom'), controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Nom (ex. Semaine type)')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) {
          final l = store.modeles;
          final enCours = store.articles.where((a) => a.coche).toList();
          return Scaffold(
            backgroundColor: C.bg,
            appBar: AppBar(backgroundColor: C.bg, title: const Text('Listes modèles')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Text('Des listes toutes faites (« semaine type »…) à ajouter à votre Liste en un geste.', style: TextStyle(color: C.muted, fontSize: T.petit)),
              const SizedBox(height: 8),
              if (l.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text('Aucun modèle pour l’instant.', style: TextStyle(color: C.muted))),
              for (final m in l)
                InkWell(
                  key: Key('modele-${m['id']}'),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ModeleDetailPage(store: store, id: m['id'] as String))),
                  child: Carte(child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m['nom'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${(m['articles'] as List).length} produit(s)', style: TextStyle(color: C.muted, fontSize: T.petit)),
                    ])),
                    BoutonPuce('Ajouter à ma Liste', sansMarge: true, onTap: () async {
                      final n = await store.appliquerModele(m['id'] as String);
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? 'Tout est déjà dans votre Liste.' : '$n produit(s) ajouté(s) à votre Liste.')));
                    }),
                  ])),
                ),
              const SizedBox(height: 8),
              BoutonPlein('Nouveau modèle', key: const Key('modele-nouveau'), onTap: () async {
                final n = await _nom(context, 'Nouveau modèle');
                if (n == null || !context.mounted) return;
                final id = await store.creerModele(n);
                if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => ModeleDetailPage(store: store, id: id)));
              }),
              if (enCours.isNotEmpty)
                BoutonPlein('Enregistrer ma Liste actuelle (${enCours.length})', key: const Key('modele-depuis-liste'), contour: true, onTap: () async {
                  final n = await _nom(context, 'Enregistrer ma Liste');
                  if (n != null) await store.creerModele(n, depuis: enCours);
                }),
            ]),
          );
        },
      );
}

class ModeleDetailPage extends StatefulWidget {
  final Store store;
  final String id;
  const ModeleDetailPage({super.key, required this.store, required this.id});
  @override
  State<ModeleDetailPage> createState() => _ModeleDetailPageState();
}

class _ModeleDetailPageState extends State<ModeleDetailPage> {
  final _champ = TextEditingController();
  Store get s => widget.store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, __) {
          final m = s.modele(widget.id);
          if (m == null) return Scaffold(backgroundColor: C.bg, appBar: AppBar(backgroundColor: C.bg), body: const SizedBox());
          final prods = (m['articles'] as List).cast<Map>();
          return Scaffold(
            backgroundColor: C.bg,
            appBar: AppBar(backgroundColor: C.bg, title: Text(m['nom'].toString()), actions: [
              IconButton(key: const Key('modele-renommer'), tooltip: 'Renommer', icon: const Icon(Icons.edit_rounded), onPressed: () async {
                final c = TextEditingController(text: m['nom'].toString());
                final n = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(backgroundColor: C.card, title: const Text('Renommer'), content: TextField(key: const Key('modele-nom'), controller: c, autofocus: true), actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
                    TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK')),
                  ]),
                );
                if (n != null) await s.renommerModele(widget.id, n);
              }),
              IconButton(key: const Key('modele-supprimer'), tooltip: 'Supprimer', icon: const Icon(Icons.delete_rounded), onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(backgroundColor: C.card, title: Text('Supprimer « ${m['nom']} » ?'), content: const Text('Votre Liste n’est pas modifiée.'), actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer', style: TextStyle(color: Colors.redAccent))),
                  ]),
                );
                if (ok == true) {
                  await s.supprimerModele(widget.id);
                  if (context.mounted) Navigator.pop(context);
                }
              }),
            ]),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              TextField(
                key: const Key('modele-ajout'),
                controller: _champ,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(hintText: 'Ajouter un produit au modèle…', suffixIcon: IconButton(icon: Icon(Icons.add_circle_outline, color: C.orange), onPressed: _ajouter)),
                onSubmitted: (_) => _ajouter(),
              ),
              const SizedBox(height: 8),
              if (prods.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('Ce modèle est vide.', style: TextStyle(color: C.muted))),
              for (final p in prods)
                Carte(child: Row(children: [
                  Expanded(child: Text(p['nom'].toString())),
                  Text('${p['rayon']}', style: TextStyle(color: C.muted, fontSize: T.petit)),
                  IconButton(key: Key('retirer-${p['nom']}'), icon: Icon(Icons.close_rounded, color: C.muted), onPressed: () => s.retirerDuModele(widget.id, p['nom'].toString())),
                ])),
              BoutonPlein('Ajouter à ma Liste', key: const Key('modele-appliquer'), onTap: () async {
                final n = await s.appliquerModele(widget.id);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? 'Tout est déjà dans votre Liste.' : '$n produit(s) ajouté(s) à votre Liste.')));
              }),
            ]),
          );
        },
      );

  Future<void> _ajouter() async {
    final t = _champ.text;
    _champ.clear();
    await s.ajouterAuModele(widget.id, t);
  }
}
