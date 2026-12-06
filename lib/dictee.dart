import 'package:flutter/material.dart';
import 'natif.dart';
import 'store.dart';
import 'theme.dart';

/// « lait, pain et œufs » → [Lait, Pain, Œufs]. Coupe sur virgules, « et », « puis », retours à la ligne.
List<String> decouperDictee(String texte) {
  final morceaux = texte.split(RegExp(r'[,;\n]+|\s+(?:et|puis|plus|ensuite)\s+', caseSensitive: false));
  final out = <String>[];
  for (var m in morceaux) {
    m = m.trim().replaceAll(RegExp(r'^(?:du|de la|de l’|de l\x27|des|un|une|le|la|les|l’|l\x27)\s+', caseSensitive: false), '').trim();
    if (m.isEmpty) continue;
    final n = m[0].toUpperCase() + m.substring(1);
    if (!out.any((x) => x.toLowerCase() == n.toLowerCase())) out.add(n);
  }
  return out;
}

/// Dictée vocale (Android) : l'utilisateur parle, vérifie la liste de produits reconnus, puis valide.
Future<void> dicterProduits(BuildContext context, Store s) async {
  final texte = await Natif.dicter();
  if (!context.mounted) return;
  if (texte == null || texte.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rien compris. Réessayez en parlant près du micro.')));
    return;
  }
  final noms = decouperDictee(texte);
  final choisis = {...noms};
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Ajouter à la Liste ?'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('J’ai compris : « $texte »', key: const Key('dictee-texte'), style: TextStyle(color: C.muted, fontSize: T.petit)),
            for (final n in noms)
              CheckboxListTile(
                key: Key('dictee-$n'),
                value: choisis.contains(n),
                activeColor: C.orange,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(n),
                onChanged: (v) => set(() => v == true ? choisis.add(n) : choisis.remove(n)),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(key: const Key('dictee-ok'), style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx, true), child: const Text('Ajouter')),
        ],
      ),
    ),
  );
  if (ok == true) await ajouterDictee(s, [for (final n in noms) if (choisis.contains(n)) n]);
}

Future<void> ajouterDictee(Store s, List<String> noms) async {
  for (final n in noms) {
    final r = s.rayonDe(n);
    await s.ajouter(n, s.rayons.contains(r) ? r : s.rayons.first);
    final a = s.articles.where((x) => x.nom.toLowerCase() == n.toLowerCase()).firstOrNull;
    if (a != null && !a.coche) await s.basculer(a); // déjà dans la liste mais décoché : on le remet à acheter
  }
}
