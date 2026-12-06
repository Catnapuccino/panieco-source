import 'package:flutter/material.dart';
import 'store.dart';
import 'theme.dart';

String quand(DateTime d) {
  final n = DateTime.now();
  final h = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (d.year == n.year && d.month == n.month && d.day == n.day) return "Aujourd'hui $h";
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $h';
}

class SauvegardesPage extends StatelessWidget {
  final Store store;
  const SauvegardesPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sauvegardes'), backgroundColor: C.bg),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListenableBuilder(
              listenable: store,
              builder: (_, __) => ListView(padding: const EdgeInsets.all(16), children: [
                Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Une sauvegarde est créée à chaque modification de la liste. Les 5 dernières sont gardées.', style: TextStyle(color: C.muted, fontSize: T.texte))),
                if (store.sauvegardes.isEmpty) Text('Aucune sauvegarde pour l’instant.', style: TextStyle(color: C.muted)),
                for (final s in store.sauvegardes)
                  InkWell(
                    onTap: () => apercuRestauration(context, store, s),
                    child: Carte(child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(quand(s.date)), Text('${s.articles.length} articles', style: TextStyle(color: C.muted, fontSize: T.petit))])),
                      Text('Aperçu', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
                    ])),
                  ),
              ]),
            ),
          ),
        ),
      );
}

/// Aperçu des articles avant de valider la restauration.
Future<void> apercuRestauration(BuildContext context, Store store, Sauvegarde s) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: C.card,
      title: Text('Sauvegarde : ${quand(s.date).toLowerCase()}'),
      content: SizedBox(
        width: 360,
        child: s.articles.isEmpty
            ? const Text('Liste vide.')
            : ListView(shrinkWrap: true, children: [for (final a in s.articles) Text('• ${a.nom}  (${a.rayon})', style: const TextStyle(fontSize: T.texte))]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
          onPressed: () async {
            await store.restaurer(s);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Restaurer cette sauvegarde'),
        ),
      ],
    ),
  );
}
