import 'package:flutter/material.dart';
import 'catalogue.dart';
import 'icones.dart';
import 'choix_icone.dart';
import 'fiche_produit.dart';
import 'plan_page.dart' show eur;
import 'sauvegardes.dart';
import 'modeles_page.dart';
import 'store.dart';
import 'reglages.dart' show repondrePropositions;
import 'unites.dart';
import 'natif.dart';
import 'dictee.dart';
import 'texte.dart';
import 'theme.dart';

class ListePage extends StatefulWidget {
  final Store store;
  final VoidCallback? voirPlan;
  const ListePage({super.key, required this.store, this.voirPlan});
  @override
  State<ListePage> createState() => _ListePageState();
}

class _ListePageState extends State<ListePage> {
  String _q = '';
  String? _rayon;
  bool _favoris = false;
  String? _info;
  final _champ = TextEditingController();
  final Set<String> _ouverts = {};
  final Set<String> _fermes = {};
  bool? _tout; // null = automatique, true = tout déplié, false = tout replié
  String? _surligne; // produit mis en évidence après « Voir dans le rayon »
  final Map<String, GlobalKey> _cles = {};
  final ScrollController _defile = ScrollController();

  Store get s => widget.store;

  void _dire(String t) => setState(() => _info = t);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (_, __) {
        final visibles = s.articles.where((a) => (_rayon == null || a.rayon == _rayon) && (!_favoris || a.favori) && normaliser(a.nom).contains(normaliser(_q))).toList();
        final base = s.catalogue?.produits ?? [];
        final q = _q.trim();
        final suggestions = q.isEmpty ? <ProduitBase>[] : base.where((p) => normaliser(p.nom).contains(normaliser(q)) || (s.catalogue?.familleNommee(q) == p.famille)).take(8).toList();
        // produits connus seulement par leurs prix (ticket scanné, saisie) : retrouvables aussi depuis la Liste
        final nomsBase = {for (final p in base) normaliser(p.nom)};
        final connus = q.isEmpty
            ? <String>[]
            : ({for (final p in s.prix) p.produit}.where((n) => !nomsBase.contains(normaliser(n)) && normaliser(n).contains(normaliser(q))).toList()..sort()).take(6).toList();
        final faute = q.length > 3 && suggestions.isEmpty && visibles.isEmpty ? corriger(q, base.map((p) => p.nom)) : null;
        final cochees = s.articles.where((a) => a.coche).length;
        final parRayon = <String, List<Article>>{for (final r in s.rayons) r: [], for (final a in visibles) a.rayon: []};
        for (final a in visibles) { parRayon[a.rayon]!.add(a); }
        return ListView(controller: _defile, children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              const Expanded(child: Text('Liste', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700))),
              Text('$cochees à acheter', style: TextStyle(color: C.muted, fontSize: T.petit)),
            ]),
          ),
          if (s.propositions.isNotEmpty)
            InkWell(
              key: const Key('bandeau-propositions'),
              onTap: () => repondrePropositions(context, s),
              child: Carte(color: C.cream, child: Row(children: [
                const Text('👥 '),
                Expanded(child: Text('${s.propositions.first['de']} propose ${s.propositions.length} changement(s) à votre Liste', style: const TextStyle(color: C.ink, fontSize: T.texte))),
                const Text('Voir', style: TextStyle(color: C.ink, fontWeight: FontWeight.w700)),
              ])),
            ),
          TextField(
            key: const Key('recherche'),
            controller: _champ,
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              hintText: 'Ajouter un produit…',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: q.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _champ.clear(); setState(() => _q = ''); }) : Row(mainAxisSize: MainAxisSize.min, children: [if (Natif.dispo) IconButton(key: const Key('micro'), tooltip: 'Dicter des produits', icon: Icon(Icons.mic_rounded, color: C.orange), onPressed: () => dicterProduits(context, s)), _menu(context, cochees, visibles)]),
              filled: true,
              fillColor: C.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          if (q.isNotEmpty) ...[
            for (final p in suggestions)
              InkWell(
                key: Key('sugg-${p.nom}'),
                onTap: () => _fiche(context, p.nom, p.rayon),
                child: Carte(color: C.cream, padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2, right: 2), child: Row(children: [
                  Text(iconeProduit(p.nom, p.rayon)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(p.nom, style: const TextStyle(color: C.ink))),
                  if (s.meilleurPrix(p.nom) != null) Padding(padding: const EdgeInsets.only(right: 4), child: Text('dès ${eur(s.meilleurPrix(p.nom)!.valeur)} ›', style: const TextStyle(color: C.ink, fontSize: T.petit))),
                  s.contient(p.nom)
                      ? const Padding(padding: EdgeInsets.all(12), child: Text('✔ dans la liste', style: TextStyle(color: C.ink, fontSize: T.petit)))
                      : IconButton(key: Key('plus-${p.nom}'), tooltip: 'Ajouter à ma liste', constraints: const BoxConstraints(minWidth: 48, minHeight: 48), padding: EdgeInsets.zero, onPressed: () => s.ajouter(p.nom, p.rayon), icon: Icon(Icons.add_circle, color: C.orange)),
                ])),
              ),
            for (final n in connus)
              InkWell(
                key: Key('sugg-$n'),
                onTap: () => _fiche(context, n, rayonProbable(n)),
                child: Carte(color: C.cream, padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2, right: 2), child: Row(children: [
                  Text(iconePourNom(s, n, rayonProbable(n))),
                  const SizedBox(width: 8),
                  Expanded(child: Text(n, style: const TextStyle(color: C.ink))),
                  const Text('prix connu', style: TextStyle(color: C.ink, fontSize: T.petit)),
                  s.contient(n)
                      ? const Padding(padding: EdgeInsets.all(12), child: Text('✔', style: TextStyle(color: C.ink)))
                      : IconButton(key: Key('plus-$n'), tooltip: 'Ajouter à ma liste', constraints: const BoxConstraints(minWidth: 48, minHeight: 48), padding: EdgeInsets.zero, onPressed: () => s.ajouter(n, s.rayons.contains(rayonProbable(n)) ? rayonProbable(n) : s.rayons.first), icon: Icon(Icons.add_circle, color: C.orange)),
                ])),
              ),
            if (!s.contient(q)) InkWell(onTap: () { s.ajouter(q, s.rayons.contains(rayonProbable(q)) ? rayonProbable(q) : s.rayons.first); _champ.clear(); setState(() => _q = ''); }, child: Carte(child: Text('Ajouter « $q » (hors base)', style: TextStyle(color: C.orange)))),
            if (faute != null) Padding(padding: const EdgeInsets.only(top: 2, bottom: 6), child: InkWell(onTap: () { _champ.text = faute; setState(() => _q = faute); }, child: Text('Vouliez-vous dire « $faute » ?', style: TextStyle(color: C.orange)))),
          ],
          if (_info != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_info!, style: TextStyle(color: C.orange, fontSize: T.petit))),
          if (q.isEmpty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: LayoutBuilder(builder: (ctx, box) => PopupMenuButton<String?>(
                  constraints: BoxConstraints(minWidth: box.maxWidth, maxWidth: box.maxWidth),
                  key: const Key('rayons'),
                  color: C.card,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  offset: const Offset(0, 44),
                  position: PopupMenuPosition.under,
                  onSelected: (v) => setState(() => _rayon = v == '' ? null : v),
                  itemBuilder: (_) => [const PopupMenuItem(value: '', child: Text('Tous les rayons')), for (final r in s.rayons) PopupMenuItem(value: r, child: Text('${iconeRayon(r)} $r'))],
                  child: Container(
                    alignment: Alignment.center,
                    height: 40,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: C.orange, width: 1.5)),
                    child: Text('🗂 ${_rayon ?? 'Tous les rayons'} ▾', style: TextStyle(color: C.orange, fontSize: T.petit)),
                  ),
                )),
              ),
              const SizedBox(width: 8),
              SizedBox(height: 40, child: BoutonPuce(_favoris ? '★ Favoris' : '☆ Favoris', sansMarge: true, actif: _favoris, onTap: () => setState(() => _favoris = !_favoris))),
            ]),
            if (s.aUneDerniereListe && s.articles.isEmpty)
              InkWell(onTap: () async => _dire('${await s.retrouverDerniereListe()} article(s) retrouvé(s).'), child: Carte(color: C.cream, child: const Text('↺ Retrouver ma dernière liste', style: TextStyle(color: C.ink)))),
            Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => setState(() { _tout = !(_tout ?? false); _ouverts.clear(); _fermes.clear(); }), icon: Icon(_tout == true ? Icons.unfold_less_rounded : Icons.unfold_more_rounded, size: 18), label: Text(_tout == true ? 'Tout replier' : 'Tout déplier', style: const TextStyle(fontSize: T.petit)))),
            for (final r in s.rayons.followedBy(parRayon.keys.where((k) => !s.rayons.contains(k))).toSet())
              ..._section(context, r, parRayon[r] ?? const [], base),
            if (visibles.isNotEmpty) Padding(padding: EdgeInsets.only(top: 8), child: Text('Glisser = supprimer · appui long = modifier', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: T.petit))),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Center(child: InkWell(key: const Key('ajouter'), onTap: () => _ajouter(context), child: Text('+ Il manque un produit ? L’ajouter', style: TextStyle(color: C.orange, fontSize: T.texte)))),
            ),
            if (cochees > 0 && widget.voirPlan != null) BoutonPlein('Voir où acheter ($cochees produit${cochees > 1 ? 's' : ''})', onTap: widget.voirPlan),
            const SizedBox(height: 10),
          ],
        ]);
      },
    );
  }

  /// Étoile « favori » directement sur la tuile (un appui, sans ouvrir la fiche).
  Widget _etoile(bool actif, VoidCallback onTap, {Key? key}) => InkWell(
        key: key,
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(6), child: Icon(actif ? Icons.star_rounded : Icons.star_border_rounded, size: ic(24), color: C.orange)),
      );

  /// Accès direct à la fiche du produit (rayon, contenu, prix, lien vers la page du magasin) depuis la Liste.
  Widget _infoFiche(BuildContext context, Article a) => InkWell(
        key: Key('fiche-${a.nom}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => _fiche(context, a.nom, a.rayon),
        child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.open_in_new_rounded, size: ic(20), color: C.muted)),
      );

  Widget _ligne(BuildContext context, Article a) => Dismissible(
        key: ValueKey('${a.nom}${a.rayon}'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => s.retirer(a),
        background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: Icon(Icons.delete_rounded, color: C.orange)),
        // Coché : carte avec quantité et prix. Décoché : petite tuile, comme les produits proposés. Un appui coche / décoche, un appui long ouvre « Modifier ».
        child: a.coche ? _carteCochee(context, a) : _tuile(context, a),
      );

  Widget _carteCochee(BuildContext context, Article a) => InkWell(
        onTap: () => s.basculer(a),
        onLongPress: () => _modifier(context, a),
        child: Container(key: _cles.putIfAbsent(a.nom, GlobalKey.new), decoration: _halo(a.nom), child: Carte(padding: const EdgeInsets.fromLTRB(12, 6, 6, 6), child: Row(children: [
          Text(iconeArticle(s, a), style: TextStyle(fontSize: ic(20))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InkWell(onTap: () => _fiche(context, a.nom, a.rayon), child: Text(a.nom, overflow: TextOverflow.ellipsis)),
            Text('${_meilleur(a)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.muted, fontSize: T.petit)),
          ])),
          _etoile(a.favori, () => s.basculerFavori(a), key: Key('etoile-${a.nom}')),
          _infoFiche(context, a),
          InkWell(
            key: Key('qte-${a.nom}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => _modifier(context, a),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(border: Border.all(color: C.muted.withOpacity(.5)), borderRadius: BorderRadius.circular(12)),
              child: Text('${formaterQuantite(a.quantite)} ${a.unite}', style: const TextStyle(fontSize: T.petit)),
            ),
          ),
          Padding(padding: const EdgeInsets.all(8), child: Icon(Icons.check_circle_rounded, size: ic(24), color: C.orange)),
        ]))),
      );

  /// Petite tuile (produit décoché de la Liste ou produit proposé) : même taille et même style pour tous.
  Widget _tuile(BuildContext context, Article a) => InkWell(
        onTap: () => s.basculer(a),
        onLongPress: () => _modifier(context, a),
        child: Container(
          key: _cles.putIfAbsent(a.nom, GlobalKey.new),
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.fromLTRB(12, 3, 4, 3),
          decoration: _halo(a.nom) ?? BoxDecoration(color: C.card.withOpacity(.5), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Text(iconeArticle(s, a), style: TextStyle(fontSize: ic(16))),
            const SizedBox(width: 10),
            Expanded(child: Text(a.nom, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.muted, fontSize: T.texte))),
            if (s.meilleurPrix(a.nom) != null)
              InkWell(
                key: Key('pastille-${a.nom}'),
                onTap: () => _fiche(context, a.nom, a.rayon),
                borderRadius: BorderRadius.circular(10),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Text('dès ${eur(s.meilleurPrix(a.nom)!.valeur)} ›', style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700))),
              ),
            _etoile(a.favori, () => s.basculerFavori(a), key: Key('etoile-${a.nom}')),
            _infoFiche(context, a),
            Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.add_circle_outline, color: C.orange, size: 20)),
          ]),
        ),
      );

  /// Fiche de prix d'un produit (le moins cher, prix par magasin, historique) depuis la recherche ou un rayon.
  void _fiche(BuildContext context, String nom, String? rayon) {
    Fiches(context, s).ouvrir(
      nom,
      rayon: rayon,
      voirDansRayon: () => _voirDansRayon(nom, rayon ?? rayonProbable(nom)),
      ajouter: () => s.ajouter(nom, s.rayons.contains(rayon) ? rayon! : (s.rayons.contains(rayonProbable(nom)) ? rayonProbable(nom) : s.rayons.first)),
    );
  }

  /// Ferme la recherche, ouvre le rayon du produit, le fait défiler à l'écran et le met en évidence quelques secondes.
  void _voirDansRayon(String nom, String rayon) {
    final r = s.articles.where((a) => a.nom == nom).firstOrNull?.rayon ?? (s.rayons.contains(rayon) ? rayon : s.rayons.first);
    _champ.clear();
    setState(() {
      _q = '';
      _rayon = null;
      _favoris = false;
      _fermes.remove(r);
      _ouverts.add(r);
      _surligne = nom;
    });
    _atteindre(nom, s.rayons.indexOf(r), 0);
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted && _surligne == nom) setState(() => _surligne = null);
    });
  }

  /// La liste ne construit que ce qui est à l'écran : on s'approche du rayon, puis on centre le produit.
  void _atteindre(String nom, int rang, int essai) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _cles[nom]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), alignment: .3);
        return;
      }
      if (essai > 14 || !_defile.hasClients) return;
      final max = _defile.position.maxScrollExtent;
      final cible = essai == 0 && rang >= 0 ? max * rang / (s.rayons.length <= 1 ? 1 : s.rayons.length) : _defile.offset + 300;
      _defile.jumpTo(cible.clamp(0.0, max));
      _atteindre(nom, rang, essai + 1);
    });
  }

  BoxDecoration? _halo(String nom) => _surligne == nom ? BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF00E5FF), width: 2)) : null;

  bool _ouvert(String r, bool aDesCoches) {
    if (_ouverts.contains(r)) return true;
    if (_fermes.contains(r)) return false;
    return _tout ?? false; // rayons fermés à chaque ouverture de la page
  }

  /// Un rayon repliable : mes articles, puis les produits de la base pas encore dans la liste (touchez pour cocher).
  List<Widget> _section(BuildContext context, String r, List<Article> mes, List<ProduitBase> base) {
    final dispo = base.where((p) => s.rayonProduit(p.nom, p.rayon) == r && !s.contient(p.nom) && !_favoris && (_rayon == null || _rayon == r)).toList();
    if (mes.isEmpty && dispo.isEmpty) return const [];
    if (_rayon != null && _rayon != r) return const [];
    final ouvert = _ouvert(r, mes.any((a) => a.coche));
    return [
      InkWell(
        onTap: () => setState(() {
          if (ouvert) { _ouverts.remove(r); _fermes.add(r); } else { _fermes.remove(r); _ouverts.add(r); }
        }),
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 5),
          child: Row(children: [
            Expanded(child: Text('${iconeRayon(r)} ${r.toUpperCase()} · ${mes.where((a) => a.coche).length}/${mes.length + dispo.length}', style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700, letterSpacing: .5))),
            Icon(ouvert ? Icons.expand_less : Icons.expand_more, color: C.orange, size: 20),
          ]),
        ),
      ),
      if (ouvert) ...[
        for (final a in mes) _ligne(context, a),
        for (final p in dispo)
          InkWell(
            onTap: () async { await s.ajouter(p.nom, p.rayon); final a = s.articles.where((x) => x.nom == p.nom).firstOrNull; if (a != null && !a.coche) await s.basculer(a); },
            child: Container(
              key: _cles.putIfAbsent(p.nom, GlobalKey.new),
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: _surligne == p.nom ? BoxDecoration(color: C.card.withOpacity(.5), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF00E5FF), width: 2)) : BoxDecoration(color: C.card.withOpacity(.5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Text(iconeProduit(p.nom, p.rayon), style: TextStyle(fontSize: ic(16))),
                const SizedBox(width: 10),
                Expanded(child: Text(p.nom, style: TextStyle(color: C.muted, fontSize: T.texte))),
                if (s.meilleurPrix(p.nom) != null)
                  InkWell(
                    key: Key('pastille-${p.nom}'),
                    onTap: () => _fiche(context, p.nom, p.rayon),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Text('dès ${eur(s.meilleurPrix(p.nom)!.valeur)} ›', style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700))),
                  ),
                _etoile(false, () async {
                  // favori sur un produit proposé : il est ajouté à la Liste (décoché) et marqué favori
                  await s.ajouter(p.nom, p.rayon);
                  final x = s.articles.where((x) => x.nom == p.nom).firstOrNull;
                  if (x == null) return;
                  if (x.coche) await s.basculer(x);
                  if (!x.favori) await s.basculerFavori(x);
                }, key: Key('etoile-${p.nom}')),
                InkWell(key: Key('fiche-${p.nom}'), borderRadius: BorderRadius.circular(18), onTap: () => _fiche(context, p.nom, p.rayon), child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.open_in_new_rounded, size: ic(20), color: C.muted))),
                Icon(Icons.add_circle_outline, color: C.orange, size: 20),
              ]),
            ),
          ),
      ],
    ];
  }

  /// Prix de l'article dans chaque magasin, avec choix du magasin.
  void _prixAilleurs(BuildContext context, Article a) {
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (_, __) {
            final choisi = s.magasinChoisi(a.nom);
            final lignes = [for (final m in s.enseignes) (m, s.dernierPrix(a.nom, m))];
            final moins = lignes.where((e) => e.$2 != null).fold<(String, Prix)?>(null, (b, e) => b == null || e.$2!.pu < b.$2.pu ? (e.$1, e.$2!) : b);
            return ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
              Text('Où acheter ${a.nom} ?', style: const TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final e in lignes)
                InkWell(
                  onTap: e.$2 == null ? null : () => s.reglerMagasinChoisi(a.nom, e.$1 == moins?.$1 ? null : e.$1),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
                    Icon((choisi ?? moins?.$1) == e.$1 ? Icons.radio_button_checked : Icons.radio_button_off, color: e.$2 == null ? C.muted : C.orange, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${e.$1}${e.$1 == moins?.$1 ? ' · le moins cher' : ''}', style: TextStyle(color: e.$2 == null ? C.muted : null))),
                    Text(e.$2 == null ? 'pas de prix' : (e.$2!.auKgL ? '${eur(e.$2!.valeur)} · ${eur(e.$2!.pu)}/${e.$2!.unite}' : eur(e.$2!.valeur)), style: TextStyle(color: C.orange, fontWeight: FontWeight.w600)),
                  ])),
                ),
              Text('Par défaut le moins cher est utilisé. Choisissez un autre magasin si vous préférez.', style: TextStyle(color: C.muted, fontSize: T.petit)),
              TextButton(onPressed: () { Navigator.pop(ctx); _fiche(context, a.nom, a.rayon); }, child: const Text('Voir la fiche complète (historique, détail)')),
            ]);
          },
        ),
      ),
    );
  }

  String _meilleur(Article a) {
    Prix? m;
    String? n;
    final c = s.magasinChoisi(a.nom);
    for (final e in s.enseignes) {
      if (c != null && e != c && s.dernierPrix(a.nom, c) != null) continue;
      final p = s.dernierPrix(a.nom, e);
      if (p != null && (m == null || p.pu < m.pu)) { m = p; n = e; }
    }
    return m == null ? 'pas de prix' : '$n ${eur(m.valeur)}';
  }

  /// Feuille « Modifier » d'un article : quantité (− / + au pas de l'unité, ou saisie directe), unité, favori, rayon, icône, prix ailleurs.
  void _modifier(BuildContext context, Article a) {
    final q = TextEditingController(text: formaterQuantite(a.quantite));
    var unite = a.unite;
    var rayon = a.rayon;
    var favori = a.favori;
    double lire() => double.tryParse(q.text.replaceAll(',', '.')) ?? a.quantite;
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(iconeArticle(s, a), style: const TextStyle(fontSize: T.grand)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(a.nom, style: const TextStyle(fontSize: T.sous, fontWeight: FontWeight.w700))),
                  IconButton(key: const Key('favori'), onPressed: () => set(() => favori = !favori), icon: Icon(favori ? Icons.star_rounded : Icons.star_border_rounded, color: C.orange)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), key: const Key('qte-moins'), onPressed: () => set(() => q.text = formaterQuantite(changerQuantite(lire(), unite, -1))), icon: const Icon(Icons.remove)),
                  SizedBox(width: 96, child: TextField(key: const Key('quantite'), controller: q, textAlign: TextAlign.center, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(isDense: true))),
                  IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), key: const Key('qte-plus'), onPressed: () => set(() => q.text = formaterQuantite(changerQuantite(lire(), unite, 1))), icon: const Icon(Icons.add)),
                  const SizedBox(width: 10),
                  Expanded(child: Text('pas de ${formaterQuantite(pasUnite(unite))} $unite', style: TextStyle(color: C.muted, fontSize: T.petit))),
                ]),
                const SizedBox(height: 6),
                Text('Unité', style: TextStyle(color: C.muted, fontSize: T.petit)),
                Wrap(children: [for (final u in unitesQuantite) BoutonPuce(u, actif: unite == u, onTap: () => set(() => unite = u))]),
                Text('Rayon', style: TextStyle(color: C.muted, fontSize: T.petit)),
                Wrap(children: [for (final r in s.rayons) BoutonPuce(r, actif: rayon == r, onTap: () => set(() => rayon = r))]),
                Wrap(children: [
                  TextButton.icon(onPressed: () async { await choisirIcone(ctx, s, a.nom); set(() {}); }, icon: Text(iconeArticle(s, a)), label: const Text('Changer l’icône')),
                  TextButton.icon(onPressed: () { Navigator.pop(ctx); _prixAilleurs(context, a); }, icon: Icon(Icons.sell_outlined, color: C.orange, size: 18), label: Text('Prix ailleurs (${_meilleur(a)})', overflow: TextOverflow.ellipsis)),
                ]),
                Row(children: [
                  TextButton(onPressed: () { s.retirer(a); Navigator.pop(ctx); }, child: const Text('Supprimer', style: TextStyle(color: Colors.redAccent))),
                  const Spacer(),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
                  FilledButton(
                    key: const Key('modifier-ok'),
                    style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink),
                    onPressed: () async {
                      await s.reglerArticle(a, quantite: lire(), unite: unite, rayon: rayon);
                      if (favori != a.favori) await s.basculerFavori(a);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Enregistrer'),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, int cochees, List<Article> visibles) => PopupMenuButton<String>(
        key: const Key('menu'),
        color: C.card,
        icon: Icon(Icons.more_horiz, color: C.orange),
        onSelected: (v) async {
          switch (v) {
            case 'tout': s.toutCocher(true, visibles);
            case 'rien': s.toutCocher(false, visibles);
            case 'derniere': _dire('${await s.retrouverDerniereListe()} article(s) retrouvé(s).');
            case 'modeles': if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => ModelesPage(store: s)));
            case 'rayons': if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => GererRayonsPage(store: s)));
            case 'base': if (context.mounted) _parcourir(context);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'rien', child: Text('☐ Tout décocher')),
          if (s.aUneDerniereListe) const PopupMenuItem(value: 'derniere', child: Text('↺ Ma dernière liste')),
          const PopupMenuItem(value: 'modeles', child: Text('📋 Listes modèles')),
          const PopupMenuItem(value: 'rayons', child: Text('🗂 Gérer les rayons')),
          PopupMenuItem(value: 'base', child: Text('📚 Parcourir la base (${s.catalogue?.produits.length ?? 0} produits)')),
        ],
      );

  void _parcourir(BuildContext context) => Navigator.push(context, MaterialPageRoute(builder: (_) => BasePage(store: s)));

  void _ajouter(BuildContext context) {
    final nom = TextEditingController();
    String rayon = s.rayons.first;
    String? faute;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Ajouter un produit', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(key: const Key('nouveau-nom'), controller: nom, autofocus: true, decoration: const InputDecoration(hintText: 'Nom du produit'), onChanged: (v) => set(() => faute = corriger(v, [...(s.catalogue?.produits.map((p) => p.nom) ?? <String>[]), ...s.articles.map((a) => a.nom)]))),
            if (faute != null) InkWell(onTap: () => set(() { nom.text = faute!; faute = null; }), child: Padding(padding: const EdgeInsets.only(top: 6), child: Text('Vouliez-vous dire « $faute » ?', style: TextStyle(color: C.orange)))),
            const SizedBox(height: 10),
            Wrap(children: [for (final r in s.rayons) BoutonPuce(r, actif: rayon == r, onTap: () => set(() => rayon = r))]),
            BoutonPlein('Ajouter à la liste', onTap: () async {
              final n = nom.text.trim();
              await s.ajouter(nom.text, rayon);
              if (ctx.mounted) Navigator.pop(ctx);
              // produit inconnu de l'appli : on laisse choisir son icône
              if (n.isNotEmpty && context.mounted && !iconeConnue(s, n)) await choisirIcone(context, s, n);
            }),
          ]),
        ),
      ),
    );
  }

}

/// Créer, renommer, fusionner, supprimer un rayon vide, déplacer les produits cochés.
class GererRayonsPage extends StatelessWidget {
  final Store store;
  const GererRayonsPage({super.key, required this.store});

  Future<String?> _demander(BuildContext context, String titre, {String valeur = ''}) {
    final c = TextEditingController(text: valeur);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(titre),
        content: TextField(key: const Key('nom-rayon'), controller: c, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')), FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gérer les rayons'), backgroundColor: C.bg),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListenableBuilder(
              listenable: store,
              builder: (_, __) => ListView(padding: const EdgeInsets.all(16), children: [
                BoutonPlein('+ Nouveau rayon', onTap: () async {
                  final n = await _demander(context, 'Nouveau rayon');
                  if (n != null) await store.ajouterRayon(n);
                }),
                const SizedBox(height: 10),
                for (final r in store.rayons)
                  Carte(child: Row(children: [
                    Text(iconeRayon(r), style: const TextStyle(fontSize: T.titre)),
                    const SizedBox(width: 10),
                    Expanded(child: Text('$r\n${store.articles.where((a) => a.rayon == r).length} produit(s)')),
                    IconButton(tooltip: 'Renommer', onPressed: () async { final n = await _demander(context, 'Renommer', valeur: r); if (n != null) await store.renommerRayon(r, n); }, icon: Icon(Icons.edit, color: C.orange, size: 18)),
                    PopupMenuButton<String>(
                      tooltip: 'Fusionner dans…',
                      icon: Icon(Icons.merge_type_rounded, color: C.orange),
                      onSelected: (cible) => store.fusionnerRayons(cible, r),
                      itemBuilder: (_) => [for (final o in store.rayons.where((x) => x != r)) PopupMenuItem(value: o, child: Text('Fusionner dans $o'))],
                    ),
                    IconButton(
                      tooltip: 'Supprimer (rayon vide)',
                      onPressed: () async {
                        final ok = await store.supprimerRayon(r);
                        if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ce rayon n’est pas vide : déplacez ses produits d’abord.')));
                      },
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    ),
                  ])),
                const SizedBox(height: 10),
                Text('Déplacer les produits cochés vers…', style: TextStyle(color: C.muted, fontSize: T.petit)),
                Wrap(children: [for (final r in store.rayons) BoutonPuce(r, onTap: () async { for (final a in store.articles.where((a) => a.coche)) { await store.reglerArticle(a, rayon: r); } })]),
              ]),
            ),
          ),
        ),
      );
}

/// Parcourir la base de produits (catégorie > famille > produit) : toucher = ajouter à la liste.
class BasePage extends StatefulWidget {
  final Store store;
  const BasePage({super.key, required this.store});
  @override
  State<BasePage> createState() => _BasePageState();
}

class _BasePageState extends State<BasePage> {
  String _q = '';
  String? _rayon;
  Store get s => widget.store;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('La base de produits'), backgroundColor: C.bg),
        body: ListenableBuilder(
          listenable: s,
          builder: (_, __) {
            final base = (s.catalogue?.produits ?? []).where((p) => (_rayon == null || p.rayon == _rayon) && normaliser(p.nom).contains(normaliser(_q))).toList();
            final familles = <String, List<ProduitBase>>{};
            for (final p in base) { (familles['${p.categorie} · ${p.famille}'] ??= []).add(p); }
            return ListView(padding: const EdgeInsets.all(14), children: [
              TextField(onChanged: (v) => setState(() => _q = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Rechercher dans la base…')),
              const SizedBox(height: 8),
              Wrap(children: [
                BoutonPuce('Tous', actif: _rayon == null, onTap: () => setState(() => _rayon = null)),
                for (final r in s.rayons) BoutonPuce('${iconeRayon(r)} $r', actif: _rayon == r, onTap: () => setState(() => _rayon = r)),
              ]),
              for (final e in familles.entries) ...[
                Padding(padding: const EdgeInsets.only(top: 10, bottom: 5), child: Text(e.key.toUpperCase(), style: TextStyle(color: C.orange, fontSize: T.petit, fontWeight: FontWeight.w700))),
                Wrap(children: [for (final p in e.value) BoutonPuce(s.contient(p.nom) ? '✔ ${p.nom}' : p.nom, actif: s.contient(p.nom), onTap: () { if (!s.contient(p.nom)) s.ajouter(p.nom, p.rayon); })]),
              ],
              Padding(padding: EdgeInsets.only(top: 14), child: Text('Les prix des promos et des tickets scannés se rattachent automatiquement à ces produits.', style: TextStyle(color: C.muted, fontSize: T.petit))),
            ]);
          },
        ),
      );
}

/// Fenêtre « Restaurer une sauvegarde » (utilisée depuis le Plan de courses).
void restaurerSauvegarde(BuildContext context, Store s) {
  showModalBottomSheet(
    context: context,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => ListenableBuilder(
      listenable: s,
      builder: (_, __) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
        const Text('Restaurer une sauvegarde', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (s.sauvegardes.isEmpty) Text('Aucune sauvegarde.', style: TextStyle(color: C.muted)),
        for (final b in s.sauvegardes)
          InkWell(
            onTap: () => apercuRestauration(ctx, s, b),
            child: Carte(color: C.bg, child: Row(children: [Expanded(child: Text('${quand(b.date)} · ${b.articles.length} articles')), Text('Aperçu', style: TextStyle(color: C.orange))])),
          ),
      ]),
    ),
  );
}
