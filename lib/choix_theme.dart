import 'package:flutter/material.dart';
import 'store.dart';
import 'theme.dart';

/// Les trois thèmes : nom, couleurs de l'aperçu (fond, carte, orange, texte).
const _themes = [
  ('defaut', 'Par défaut', 'Ardoise et orange', Color(0xFF2D3B3F), Color(0xFF43555A), Color(0xFFF4A640), Color(0xFFFFFFFF)),
  ('sombre', 'Sombre', 'Presque noir', Color(0xFF121819), Color(0xFF222D30), Color(0xFFF4A640), Color(0xFFFFFFFF)),
  ('clair', 'Clair', 'Fond clair', Color(0xFFEFEBE2), Color(0xFFFFFFFF), Color(0xFFD97706), Color(0xFF1F2A2D)),
];

String nomTheme(String t) => _themes.firstWhere((x) => x.$1 == t, orElse: () => _themes.first).$2;

/// Choix du thème : trois lignes larges (aperçu des couleurs, nom, description), la sélection s'applique tout de suite.
/// Utilisé au démarrage et dans la fenêtre de Réglages.
class ChoixTheme extends StatelessWidget {
  final Store store;
  const ChoixTheme({super.key, required this.store});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
          for (final t in _themes)
            GestureDetector(
              key: Key('theme-${t.$1}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => store.reglerTheme(t.$1),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: store.theme == t.$1 ? C.orange : const Color(0x33888888), width: store.theme == t.$1 ? 2.5 : 1)),
                child: Row(children: [
                  // mini écran : fond, carte, pastille orange
                  Container(
                    width: 74,
                    height: 46,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: t.$4, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x33888888))),
                    child: Container(
                      decoration: BoxDecoration(color: t.$5, borderRadius: BorderRadius.circular(6)),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Row(children: [
                        Container(width: 9, height: 9, decoration: BoxDecoration(color: t.$6, shape: BoxShape.circle)),
                        const SizedBox(width: 4),
                        Expanded(child: Container(height: 4, decoration: BoxDecoration(color: t.$7.withOpacity(.6), borderRadius: BorderRadius.circular(2)))),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.$2, style: TextStyle(color: C.texte, fontWeight: FontWeight.w700, fontSize: T.texte)),
                    Text(t.$3, style: TextStyle(color: C.muted, fontSize: T.petit)),
                  ])),
                  Icon(store.theme == t.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: C.orange),
                ]),
              ),
            ),
        ]),
      );
}
