import 'package:flutter/material.dart';
import 'icones.dart';
import 'store.dart';
import 'theme.dart';

/// Propose une grille d'icônes pour un produit que l'appli ne sait pas illustrer. Renvoie true si un choix a été fait.
Future<bool> choisirIcone(BuildContext context, Store s, String nom) async {
  final r = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: C.card,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Quelle icône pour « $nom » ?', style: const TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Flexible(
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 7,
              children: [
                for (final e in choixIcones)
                  InkWell(borderRadius: BorderRadius.circular(12), onTap: () => Navigator.pop(ctx, e), child: Center(child: Text(e, style: const TextStyle(fontSize: 28)))),
              ],
            ),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Plus tard')),
        ]),
      ),
    ),
  );
  if (r == null || r.isEmpty) return false;
  await s.reglerIconePerso(nom, r);
  return true;
}
