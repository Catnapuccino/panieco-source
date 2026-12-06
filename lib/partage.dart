import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'store.dart';
import 'theme.dart';

/// Liste à acheter en texte simple, par rayon : « Ma liste de courses (3) / Fruits & légumes : - Pommes ×2 ».
String texteListe(Store s) {
  final a = s.articles.where((x) => x.coche).toList();
  if (a.isEmpty) return '';
  final b = StringBuffer('🛒 Liste de courses (${a.length})');
  for (final r in {...s.rayons, ...a.map((x) => x.rayon)}) {
    final mes = a.where((x) => x.rayon == r).toList();
    if (mes.isEmpty) continue;
    b.write('\n\n$r');
    for (final x in mes) {
      final q = x.quantite == 1 && x.unite == 'pièce' ? '' : ' ×${x.quantite.toString().replaceAll(RegExp(r'\.0$'), '')}${x.unite == 'pièce' ? '' : ' ${x.unite}'}';
      b.write('\n- ${x.nom}$q');
    }
  }
  return b.toString();
}

Uri lienSms(String texte) => Uri(scheme: 'sms', queryParameters: {'body': texte});
Uri lienWhatsApp(String texte) => Uri.https('wa.me', '/', {'text': texte});

/// Feuille « Partager la Liste » : SMS (téléphone), WhatsApp, ou copier le texte.
Future<void> partagerListe(BuildContext context, Store s) {
  final t = texteListe(s);
  final mobile = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return showModalBottomSheet(
    context: context,
    backgroundColor: C.card,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Partager la Liste', style: TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (t.isEmpty)
            Text('Rien à acheter pour l’instant : cochez d’abord des articles.', key: Key('partage-vide'), style: TextStyle(color: C.muted))
          else ...[
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
              child: SingleChildScrollView(child: Text(t, key: const Key('partage-texte'), style: TextStyle(fontSize: T.petit, color: C.muted))),
            ),
            const SizedBox(height: 8),
            if (mobile) TextButton.icon(key: const Key('partage-sms'), onPressed: () { Navigator.pop(ctx); launchUrl(lienSms(t)); }, icon: Icon(Icons.sms_rounded, color: C.orange), label: const Text('Envoyer par SMS')),
            TextButton.icon(key: const Key('partage-wa'), onPressed: () { Navigator.pop(ctx); launchUrl(lienWhatsApp(t), mode: LaunchMode.externalApplication); }, icon: Icon(Icons.chat_rounded, color: C.orange), label: const Text('Envoyer par WhatsApp')),
            TextButton.icon(
              key: const Key('partage-copier'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: t));
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Liste copiée : collez-la où vous voulez.')));
              },
              icon: Icon(Icons.copy_rounded, color: C.orange),
              label: const Text('Copier le texte'),
            ),
          ],
        ]),
      ),
    ),
  );
}
