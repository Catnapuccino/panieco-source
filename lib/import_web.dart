import 'package:flutter/material.dart';
import 'plan_page.dart' show eur;
import 'sources/offre.dart';
import 'sources/page_web.dart';
import 'sources/reseau.dart';
import 'sources/sources.dart' show messageErreur;
import 'store.dart';
import 'theme.dart';

/// Une ligne lue sur la page, modifiable avant l'enregistrement.
class LigneImport {
  String nom;
  double prix;
  bool promo;
  DateTime? debut, fin;
  String? url;
  LigneImport(this.nom, this.prix, {this.promo = false, this.debut, this.fin, this.url});
  factory LigneImport.depuis(Offre o) => LigneImport(o.libelle, o.prix, promo: o.fin != null, debut: o.debut, fin: o.fin, url: o.url);
}

/// Import web : un lien public (https) → lecture de la page → écran de contrôle → prix et promos enregistrés.
/// Lecture « douce » seulement : si le site refuse, on le dit et on propose de coller le texte, sans jamais contourner.
class ImportWebPage extends StatefulWidget {
  final Store store;
  final String? magasin;
  final Telecharger? dl;
  const ImportWebPage({super.key, required this.store, this.magasin, this.dl});
  @override
  State<ImportWebPage> createState() => _ImportWebPageState();
}

class _ImportWebPageState extends State<ImportWebPage> {
  final _url = TextEditingController(), _colle = TextEditingController();
  String? _magasin, _erreur;
  bool _enCours = false, _coller = false;
  List<LigneImport>? _lignes;

  Store get s => widget.store;

  @override
  void initState() {
    super.initState();
    _magasin = widget.magasin ?? (s.enseignes.length == 1 ? s.enseignes.first : null);
  }

  void _dire(String m) {
    setState(() => _erreur = m);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _lire() async {
    final texte = _coller ? _colle.text : _url.text.trim();
    if (_magasin == null) return _dire('Choisissez d’abord le magasin.');
    if (!_coller && !(texte.startsWith('https://'))) return _dire('Collez un lien public qui commence par https://');
    if (_coller && texte.trim().isEmpty) return _dire('Collez d’abord le texte de la page.');
    setState(() { _enCours = true; _erreur = null; });
    try {
      final contenu = _coller ? texte : await (widget.dl ?? telechargerTexte)(texte);
      final offres = _analyser((_coller ? '' : texte, contenu));
      if (!mounted) return;
      setState(() {
        if (offres.isEmpty) {
          _erreur = 'Aucun produit avec un prix n’a été reconnu sur cette page.${_coller ? '' : ' Vous pouvez aussi copier le texte de la page et le coller ici.'}';
        } else {
          _lignes = [for (final o in offres) LigneImport.depuis(o)];
        }
      });
    } catch (e) {
      if (mounted) setState(() => _erreur = 'Page illisible : ${messageErreur(e)}. Le site refuse peut-être la lecture automatique : copiez le texte de la page, puis collez-le ici.');
    }
    if (mounted) {
      setState(() => _enCours = false);
      if (_erreur != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_erreur!)));
    }
  }

  Future<void> _modifier(int i) async {
    final l = _lignes![i];
    final nom = TextEditingController(text: l.nom), prix = TextEditingController(text: l.prix.toString().replaceAll('.', ','));
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Modifier la ligne'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(key: const Key('ligne-nom'), controller: nom, decoration: const InputDecoration(hintText: 'Produit')),
          TextField(key: const Key('ligne-prix'), controller: prix, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(hintText: 'Prix en €')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              final v = double.tryParse(prix.text.replaceAll(',', '.'));
              if (nom.text.trim().isNotEmpty && v != null && v > 0) setState(() { l.nom = nom.text.trim(); l.prix = v; });
              Navigator.pop(ctx);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _date(LigneImport l, bool debut) async {
    final r = await showDatePicker(context: context, initialDate: (debut ? l.debut : l.fin) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (r != null) setState(() => debut ? l.debut = r : l.fin = r);
  }

  String _jour(DateTime? d) => d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  Future<void> _enregistrer() async {
    final (promos, simples) = await s.importerLignes(_magasin!, [for (final l in _lignes!) (nom: l.nom, prix: l.prix, promo: l.promo, debut: l.debut, fin: l.fin, url: l.url)]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$_magasin : ${promos > 0 ? '$promos promo(s) ajoutée(s) dans Offres de la semaine' : ''}${promos > 0 && simples > 0 ? ' et ' : ''}${simples > 0 ? '$simples prix enregistré(s)' : ''}.')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        appBar: AppBar(backgroundColor: C.bg, title: Text(_lignes == null ? 'Importer une page web' : 'Contrôler avant d’enregistrer')),
        body: SafeArea(child: _lignes == null ? _saisie() : _controle()),
      );

  Widget _saisie() => ListView(padding: const EdgeInsets.all(16), children: [
        Text('Lien d’une page publique (https) qui montre des produits et des prix. Panieco lit la page une seule fois, sans rien contourner.', style: TextStyle(color: C.muted, fontSize: T.petit)),
        const SizedBox(height: 10),
        Wrap(children: [for (final m in s.enseignes) BoutonPuce(m, actif: _magasin == m, onTap: () => setState(() => _magasin = m))]),
        const SizedBox(height: 6),
        if (!_coller) TextField(key: const Key('url'), controller: _url, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://…')),
        if (_coller) TextField(key: const Key('texte-colle'), controller: _colle, maxLines: 6, decoration: const InputDecoration(hintText: 'Collez ici le texte copié sur la page')),
        TextButton(onPressed: () => setState(() { _coller = !_coller; _erreur = null; }), child: Text(_coller ? 'Utiliser un lien à la place' : 'Le site refuse ? Coller le texte de la page')),
        if (_erreur != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_erreur!, key: const Key('import-erreur'), style: TextStyle(color: C.orange, fontSize: T.petit))),
        _enCours ? const Center(child: CircularProgressIndicator()) : BoutonPlein('Lire la page', key: const Key('import-lire'), onTap: _lire),
      ]);

  Widget _controle() {
    final l = _lignes!;
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 6), child: Text('${l.length} ligne(s) lues pour $_magasin. Touchez une ligne pour la corriger, la croix pour la retirer. Une promo apparaît dans Offres de la semaine ; l’ancien prix reste dans l’historique.', style: TextStyle(color: C.muted, fontSize: T.petit))),
      Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        for (var i = 0; i < l.length; i++)
          Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: InkWell(key: Key('ligne-$i'), onTap: () => _modifier(i), child: Text(l[i].nom, maxLines: 2, overflow: TextOverflow.ellipsis))),
              Text(eur(l[i].prix), style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
              IconButton(key: Key('retirer-$i'), icon: Icon(Icons.close_rounded, color: C.muted), onPressed: () => setState(() => l.removeAt(i))),
            ]),
            Row(children: [
              Text('Promo', style: TextStyle(color: C.muted, fontSize: T.petit)),
              Switch(value: l[i].promo, activeColor: C.orange, onChanged: (v) => setState(() { l[i].promo = v; l[i].fin ??= v ? DateTime.now().add(const Duration(days: 7)) : null; })),
              if (l[i].promo) ...[
                TextButton(onPressed: () => _date(l[i], true), child: Text('du ${_jour(l[i].debut ?? DateTime.now())}')),
                TextButton(onPressed: () => _date(l[i], false), child: Text('au ${_jour(l[i].fin)}')),
              ],
            ]),
          ])),
      ])),
      Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() => _lignes = null), child: const Text('Retour'))),
        Expanded(flex: 2, child: BoutonPlein('Enregistrer ${l.length}', key: const Key('import-enregistrer'), onTap: l.isEmpty ? null : _enregistrer)),
      ])),
    ]);
  }
}

/// Analyse d'une page : lecteur dédié Lidl / Aldi selon le site, sinon lecture générique.
List<Offre> _analyser((String, String) e) => e.$1.isEmpty ? offresDepuisPage(e.$2) : offresDepuisSite(e.$1, e.$2);
