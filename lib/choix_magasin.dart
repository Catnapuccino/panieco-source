import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'geo.dart';
import 'store.dart';
import 'theme.dart';

/// « Choisir mon magasin » : parmi les magasins d'une enseigne détectés autour du domicile, on en choisit un
/// (le plan, la carte, Maps et Waze iront alors toujours là). Sans choix, c'est le plus proche.
/// Renvoie true si quelque chose a changé.
Future<bool> choisirMagasin(BuildContext context, Store s, String enseigne) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: C.card,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 600),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => _ChoixMagasin(store: s, enseigne: enseigne),
  );
  return r == true;
}

class _ChoixMagasin extends StatefulWidget {
  final Store store;
  final String enseigne;
  const _ChoixMagasin({required this.store, required this.enseigne});
  @override
  State<_ChoixMagasin> createState() => _ChoixMagasinState();
}

class _ChoixMagasinState extends State<_ChoixMagasin> {
  MagasinOsm? _sel;
  late final List<MagasinOsm> _liste = widget.store.magasinsDeEnseigne(widget.enseigne);

  @override
  void initState() {
    super.initState();
    _sel = widget.store.favoriDe(widget.enseigne) ?? (_liste.isEmpty ? null : _liste.first);
  }

  bool _meme(MagasinOsm? a, MagasinOsm b) => a != null && Store.cleDe(a) == Store.cleDe(b);

  @override
  Widget build(BuildContext context) {
    final s = widget.store, e = widget.enseigne, dep = s.depart;
    final fav = s.favoriDe(e);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Choisir mon $e', style: TextStyle(color: C.orange, fontSize: T.titre, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(_liste.isEmpty ? 'Aucun magasin $e détecté dans un rayon de ${s.rayonKm.toStringAsFixed(0)} km. Agrandissez le rayon dans Réglages › Domicile et région.' : 'Magasins $e détectés autour de votre domicile (rayon ${s.rayonKm.toStringAsFixed(0)} km)', style: TextStyle(color: C.muted, fontSize: T.texte)),
          const SizedBox(height: 10),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (var i = 0; i < _liste.length; i++)
                InkWell(
                  key: Key('magasin-$i'),
                  onTap: () => setState(() => _sel = _liste[i]),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: _meme(_sel, _liste[i]) ? C.orange : Colors.transparent, width: 2)),
                    child: Row(children: [
                      Icon(_meme(_sel, _liste[i]) ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: C.orange),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_liste[i].nom, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(_liste[i].adresse.isEmpty ? 'Adresse non renseignée sur OpenStreetMap' : _liste[i].adresse, style: TextStyle(color: C.muted, fontSize: T.petit)),
                        if (i == 0 || (fav != null && _meme(fav, _liste[i]))) Text([if (i == 0) 'le plus proche', if (fav != null && _meme(fav, _liste[i])) '★ mon choix'].join(' · '), style: TextStyle(color: C.orange, fontSize: T.petit)),
                      ])),
                      IconButton(
                        tooltip: 'Vérifier sur Maps',
                        icon: Icon(Icons.map_outlined, color: C.orange, size: ic(24)),
                        onPressed: () => launchUrl(Uri.parse(lienVoirSurMaps(_liste[i])), mode: LaunchMode.externalApplication).catchError((_) => false),
                      ),
                      if (dep != null) Text('${volDOiseau(dep, Point(_liste[i].lat, _liste[i].lon)).toStringAsFixed(1)} km', style: TextStyle(color: C.orange)),
                    ]),
                  ),
                ),
            ]),
          ),
          if (_liste.isNotEmpty) ...[
            BoutonPlein('★ Choisir comme mon $e', key: const Key('choisir-favori'), onTap: _sel == null ? null : () async {
              await s.choisirFavori(e, _sel);
              if (context.mounted) Navigator.pop(context, true);
            }),
            const SizedBox(height: 4),
            Text('Le plan, la carte, Maps et Waze iront toujours dans ce magasin.', style: TextStyle(color: C.muted, fontSize: T.petit)),
          ],
          Row(children: [
            if (fav != null)
              TextButton(key: const Key('retirer-favori'), onPressed: () async {
                await s.choisirFavori(e, null);
                if (context.mounted) Navigator.pop(context, true);
              }, child: const Text('Retirer mon choix (revenir au plus proche)')),
          ]),
          if (_sel != null)
            TextButton(onPressed: () async {
              final m = _sel!;
              await s.masquerMagasin(m);
              if (context.mounted) Navigator.pop(context, true);
            }, child: Text('Ce magasin est faux ou fermé : le masquer', style: TextStyle(color: C.muted, fontSize: T.petit))),
        ]),
      ),
    );
  }
}
