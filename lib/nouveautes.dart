import 'package:flutter/material.dart';
import 'nouveautes_texte.dart';
import 'reglages.dart' show versionApp;
import 'store.dart';
import 'theme.dart';

/// Notes de la version embarquée : version + sections (titre → puces).
class NotesVersion {
  final String version;
  final Map<String, List<String>> sections;
  final Map<String, List<Puce>> puces; // mêmes sections, chaque ligne coupée en titre court + texte
  const NotesVersion(this.version, this.sections, [this.puces = const {}]);

  /// Format : « version: X », puis « ### Titre » et des lignes « - texte ». **gras** est retiré.
  static NotesVersion lire(String md) {
    var version = '';
    final s = <String, List<String>>{};
    final pu = <String, List<Puce>>{};
    String? titre;
    for (final l in md.split('\n')) {
      final t = l.trim();
      if (t.startsWith('version:')) {
        version = t.substring(8).trim();
      } else if (t.startsWith('###')) {
        titre = t.substring(3).trim();
        s[titre] = [];
        pu[titre] = [];
      } else if (t.startsWith('- ') && titre != null) {
        s[titre]!.add(t.substring(2).replaceAll('**', ''));
        pu[titre]!.add(Puce.lire(t.substring(2)));
      }
    }
    s.removeWhere((_, v) => v.isEmpty);
    pu.removeWhere((_, v) => v.isEmpty);
    return NotesVersion(version, s, pu);
  }
}

/// Une ligne des notes : titre court (le passage en gras) et texte.
class Puce {
  final String titre, texte;
  const Puce(this.titre, this.texte);
  static Puce lire(String ligne) {
    final m = RegExp(r'^\*\*(.+?)\*\*\s*:?\s*(.*)$').firstMatch(ligne.trim());
    if (m != null) return Puce(m.group(1)!.trim(), m.group(2)!.replaceAll('**', '').trim());
    final t = ligne.replaceAll('**', '').trim();
    final i = t.indexOf(RegExp(r'[.:]\s'));
    return i > 0 && i < 60 ? Puce(t.substring(0, i), t.substring(i + 1).trim()) : Puce(t, '');
  }
}

/// Après une mise à jour : montre une seule fois les corrections et nouveautés de la version installée.
/// Une première installation ne montre rien (elle est notée comme déjà vue).
Future<void> montrerNouveautes(BuildContext context, Store s, {String? md}) async {
  final vue = s.prefs?.getString('nouveautes_vue');
  if (vue == versionApp) return;
  if (!s.premierLancementFait && vue == null) return; // installation neuve : pas de « nouveautés »
  final notes = NotesVersion.lire(md ?? notesVersionInstallee);
  if (notes.version != versionApp || notes.sections.isEmpty) {
    await s.prefs?.setString('nouveautes_vue', versionApp);
    return;
  }
  if (!context.mounted) return;
  // une courte question d'abord : l'utilisateur choisit de voir ou non ce qui a changé
  final voir = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('nouveautes'),
      backgroundColor: C.card,
      title: const Text('Panieco est à jour'),
      content: Text('Panieco a été mis à jour en ${notes.version}. Voir ce qui a changé ?'),
      actions: [
        TextButton(key: const Key('nouveautes-plus-tard'), onPressed: () => Navigator.pop(ctx, false), child: const Text('Plus tard')),
        FilledButton(key: const Key('nouveautes-voir'), style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx, true), child: const Text('Voir')),
      ],
    ),
  );
  await s.prefs?.setString('nouveautes_vue', versionApp);
  if (voir == true && context.mounted) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => NouveautesPage(notes: notes)));
  }
}

/// Les notes de la version, en deux onglets (Nouveautés / Corrections), une carte par élément.
class NouveautesPage extends StatefulWidget {
  final NotesVersion notes;
  const NouveautesPage({super.key, required this.notes});
  @override
  State<NouveautesPage> createState() => _NouveautesPageState();
}

class _NouveautesPageState extends State<NouveautesPage> {
  late String _onglet = widget.notes.puces.containsKey('Nouveautés') ? 'Nouveautés' : widget.notes.puces.keys.first;
  final _ouvertes = <String>{};

  @override
  Widget build(BuildContext context) {
    final onglets = [for (final n in ['Nouveautés', 'Corrections']) if (widget.notes.puces.containsKey(n)) n];
    final liste = widget.notes.puces[_onglet] ?? const <Puce>[];
    final cle = (Puce p) => '$_onglet|${liste.indexOf(p)}';
    return Scaffold(
      key: const Key('nouveautes-page'),
      appBar: AppBar(title: Text('Nouveautés ${widget.notes.version}'), backgroundColor: C.bg),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Row(children: [
                for (final n in onglets)
                  Expanded(child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      key: Key('onglet-$n'),
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => setState(() => _onglet = n),
                      child: Container(
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _onglet == n ? C.orange : null, borderRadius: BorderRadius.circular(22), border: _onglet == n ? null : Border.all(color: C.muted)),
                        child: Text('$n · ${widget.notes.puces[n]!.length}', style: TextStyle(fontSize: T.texte, fontWeight: FontWeight.w700, color: _onglet == n ? C.ink : C.muted)),
                      ),
                    ),
                  )),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: [
                for (final p in liste)
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: p.texte.isEmpty ? null : () => setState(() => _ouvertes.contains(cle(p)) ? _ouvertes.remove(cle(p)) : _ouvertes.add(cle(p))),
                    child: Carte(
                      padding: const EdgeInsets.all(14),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(padding: const EdgeInsets.only(top: 5, right: 12), child: Icon(Icons.circle, size: 10, color: C.orange)),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.titre, style: const TextStyle(fontSize: T.texte, fontWeight: FontWeight.w700)),
                          if (p.texte.isNotEmpty) Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(p.texte, maxLines: _ouvertes.contains(cle(p)) ? null : 2, overflow: _ouvertes.contains(cle(p)) ? null : TextOverflow.ellipsis, style: TextStyle(fontSize: T.petit, color: C.muted)),
                          ),
                        ])),
                      ]),
                    ),
                  ),
                const SizedBox(height: 8),
                Center(child: OutlinedButton(onPressed: () => Navigator.pop(context), style: OutlinedButton.styleFrom(foregroundColor: C.orange, side: BorderSide(color: C.orange), shape: const StadiumBorder()), child: const Text('Fermer'))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Réglages > Nouveautés de cette version : rouvre la page des notes à tout moment.
Widget pageNouveautesInstallee() => NouveautesPage(notes: NotesVersion.lire(notesVersionInstallee));
