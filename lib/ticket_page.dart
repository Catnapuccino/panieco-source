import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:image_picker/image_picker.dart';
import 'ocr.dart';
import 'plan_page.dart' show eur;
import 'store.dart';
import 'theme.dart';
import 'choix_produit.dart';
import 'ticket.dart';

/// Scan d'un ticket : photo → texte (sur l'appareil) → lignes à relire → import.
class TicketPage extends StatefulWidget {
  final Store store;
  /// Pour les tests/aperçus : texte déjà lu, sans photo.
  final String? texteInitial;
  const TicketPage({super.key, required this.store, this.texteInitial});
  @override
  State<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<TicketPage> {
  TicketLu? _ticket;
  String? _magasin;
  DateTime? _date;
  bool _enCours = false;
  String? _erreur;
  String? _resultat;
  String _brut = '';

  @override
  void initState() {
    super.initState();
    if (widget.texteInitial != null) _analyser(widget.texteInitial!);
  }

  void _analyser(String texte) {
    final t = analyserTicket(texte, catalogue: widget.store.catalogue);
    setState(() {
      _brut = texte;
      _ticket = t;
      _date = t.date;
      _magasin = t.magasin != null && widget.store.enseignes.contains(t.magasin) ? t.magasin : (t.magasin);
      _erreur = t.lignes.isEmpty ? 'Aucune ligne reconnue. Photographiez le ticket bien à plat, avec une bonne lumière, puis réessayez.' : null;
    });
  }

  Future<void> _choisir(bool photo) async {
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      String? chemin;
      if (camera) {
        // scanner de document : recadrage + redressement + contraste ; sinon, repli sur l'appareil photo classique
        try {
          chemin = await scannerTicket(galerie: !photo);
        } catch (_) {
          chemin = (await ImagePicker().pickImage(source: photo ? ImageSource.camera : ImageSource.gallery))?.path;
        }
      } else {
        chemin = (await FilePicker.pickFiles(type: FileType.image))?.first.path;
      }
      if (chemin != null) _analyser(await lireImage(chemin));
    } catch (e) {
      _erreur = 'Lecture impossible : $e';
    }
    if (mounted) setState(() => _enCours = false);
  }

  /// Corriger ou créer une ligne : libellé, produit rapproché, prix, quantité, suppression.
  Future<void> _modifier(LigneTicket l, {bool nouvelle = false}) async {
    final nom = TextEditingController(text: l.libelle);
    final prix = TextEditingController(text: l.prix == 0 ? '' : l.prix.toStringAsFixed(2).replaceAll('.', ','));
    final qte = TextEditingController(text: l.quantite.toString().replaceAll(RegExp(r'\.0$'), ''));
    String? produit = l.produit;
    var sur = l.sur;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: C.card,
          title: Text(nouvelle ? 'Ajouter une ligne' : 'Corriger la ligne'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(key: const Key('ligne-libelle'), controller: nom, decoration: const InputDecoration(labelText: 'Libellé')),
              TextField(controller: prix, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: l.unite == 'kg' ? 'Prix au kg en €' : 'Prix unitaire en €')),
              TextField(controller: qte, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: l.unite == 'kg' ? 'Poids en kg' : 'Quantité')),
              const SizedBox(height: 8),
              Text('Produit de base', style: TextStyle(color: C.muted, fontSize: T.petit)),
              InkWell(
                key: const Key('produit-base'),
                onTap: () async {
                  final r = await choisirProduitBase(ctx, widget.store, actuel: produit, libelle: nom.text.trim());
                  if (r == null) return;
                  set(() {
                    produit = r.nom;
                    sur = true; // choisi à la main : fiable
                  });
                },
                child: Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Icon(Icons.search, size: ic(20), color: C.orange),
                    const SizedBox(width: 8),
                    Expanded(child: Text(produit ?? 'Aucun (garder le libellé) · toucher pour chercher ou créer', style: TextStyle(color: produit == null ? C.muted : C.texte))),
                    Icon(Icons.chevron_right, color: C.muted),
                  ]),
                ),
              ),
            ]),
          ),
          actions: [
            if (!nouvelle) TextButton(onPressed: () { setState(() => _ticket!.lignes.remove(l)); Navigator.pop(ctx); }, child: const Text('Supprimer', style: TextStyle(color: Colors.redAccent))),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
              onPressed: () {
                setState(() {
                  final libelleChange = nom.text != l.libelle;
                  l.libelle = nom.text.trim();
                  l.prix = double.tryParse(prix.text.replaceAll(',', '.')) ?? l.prix;
                  l.quantite = double.tryParse(qte.text.replaceAll(',', '.')) ?? l.quantite;
                  if (produit != l.produit) {
                    l.produit = produit;
                    l.sur = sur;
                  } else if (libelleChange) {
                    final c = widget.store.catalogue?.trouver(l.libelle);
                    l.produit = c?.produit.nom;
                    l.sur = c?.sur ?? false;
                  }
                  if (nouvelle && l.libelle.isNotEmpty && l.prix > 0) _ticket!.lignes.add(l);
                });
                Navigator.pop(ctx);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _autreMagasin() async {
    final c = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Autre magasin'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Nom du magasin')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () { if (c.text.trim().isNotEmpty) { widget.store.ajouterEnseigne(c.text); setState(() => _magasin = c.text.trim()); } Navigator.pop(ctx); }, child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _changerDate() async {
    final t = _ticket!;
    final d = await showDatePicker(context: context, initialDate: t.date ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
    if (d != null) setState(() => _date = d);
  }

  Future<void> _importer() async {
    final t = _ticket!;
    final mag = _magasin;
    if (mag == null) {
      setState(() => _erreur = 'Choisissez le magasin du ticket.');
      return;
    }
    var n = 0;
    for (final l in t.lignes.where((l) => l.coche)) {
      // produit sûr de la base → son nom ; douteux ou inconnu → libellé tel quel
      await widget.store.ajouterPrix(l.produit != null && l.sur ? l.produit! : l.libelle, mag, l.prix, date: _date);
      n++;
    }
    setState(() {
      _resultat = '$n prix importé(s) pour $mag.';
      _ticket = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = _ticket;
    final magasins = {...widget.store.enseignes, if (t?.magasin != null) t!.magasin!, if (_magasin != null) _magasin!}.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner un ticket'), backgroundColor: C.bg),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (t == null) ...[
              Text('La photo est lue sur votre appareil, sans connexion, puis supprimée. Rien n’est enregistré sans votre validation.', style: TextStyle(color: C.muted, fontSize: T.texte)),
              if (camera) BoutonPlein('📷 Photographier le ticket', onTap: _enCours ? null : () => _choisir(true)),
              BoutonPlein(camera ? 'Choisir une photo' : 'Choisir une image du ticket', contour: camera, onTap: _enCours ? null : () => _choisir(false)),
              if (_enCours) Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: C.orange))),
              if (_resultat != null) Padding(padding: const EdgeInsets.only(top: 12), child: Carte(color: C.cream, child: Text(_resultat!, style: const TextStyle(color: C.ink)))),
            ] else ...[
              const Text('Vérifiez les lignes', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
              if (_brut.trim().isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: C.card,
                        title: const Text('Texte lu sur le ticket'),
                        content: SingleChildScrollView(child: SelectableText(_brut, style: const TextStyle(fontSize: T.petit, fontFamily: 'monospace'))),
                        actions: [
                          TextButton(onPressed: () => Clipboard.setData(ClipboardData(text: _brut)), child: const Text('Copier')),
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
                        ],
                      ),
                    ),
                    icon: Icon(Icons.text_snippet_outlined, size: ic(20), color: C.orange),
                    label: const Text('Voir le texte lu', style: TextStyle(fontSize: T.petit)),
                  ),
                ),
              const SizedBox(height: 6),
              Text('Magasin (touchez pour corriger)', style: TextStyle(color: C.muted, fontSize: T.petit)),
              Wrap(children: [for (final m in magasins) BoutonPuce(m, actif: _magasin == m, onTap: () => setState(() => _magasin = m)), BoutonPuce('+ Autre', onTap: _autreMagasin)]),
              TextButton.icon(
                key: const Key('date-ticket'),
                onPressed: _changerDate,
                icon: Icon(Icons.event, color: C.orange, size: 18),
                label: Text(_date == null ? 'Date inconnue : choisir' : 'Date du ticket : ${_date!.day.toString().padLeft(2, '0')}/${_date!.month.toString().padLeft(2, '0')}/${_date!.year}'),
              ),
              const SizedBox(height: 8),
              for (final l in t.lignes)
                InkWell(
                  onTap: () => _modifier(l),
                  child: Carte(child: Row(children: [
                    Checkbox(value: l.coche, activeColor: C.orange, onChanged: (v) => setState(() => l.coche = v ?? false)),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.libelle),
                      Text(
                        l.produit == null ? 'Produit inconnu : gardé tel quel' : (l.sur ? '→ ${l.produit}' : '→ ${l.produit} ? à confirmer'),
                        style: TextStyle(color: l.produit != null && l.sur ? C.muted : C.orange, fontSize: T.petit),
                      ),
                    ])),
                    Text(l.quantite > 1 ? '${l.quantite.toStringAsFixed(l.unite == 'kg' ? 3 : 0)} × ${eur(l.prix)}' : eur(l.prix), style: TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
                  ])),
                ),
              TextButton(key: const Key('ajouter-ligne'), onPressed: () => _modifier(LigneTicket('', 0), nouvelle: true), child: const Text('+ Ajouter une ligne oubliée')),
              if (_erreur != null) Text(_erreur!, style: TextStyle(color: C.orange)),
              BoutonPlein('Importer ${t.lignes.where((l) => l.coche).length} prix', onTap: _importer),
              BoutonPlein('Annuler', contour: true, onTap: () => setState(() => _ticket = null)),
            ],
            if (t == null && _erreur != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_erreur!, style: TextStyle(color: C.orange))),
          ]),
        ),
      ),
    );
  }
}
