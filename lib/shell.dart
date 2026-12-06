import 'dart:async';
import 'chargement.dart';
import 'package:flutter/material.dart';
import 'store.dart';
import 'natif.dart';
import 'nouveautes.dart';
import 'synchro.dart';
import 'theme.dart';
import 'liste_page.dart';
import 'plan_page.dart';
import 'prix_page.dart';
import 'offres_page.dart';
import 'alertes.dart';
import 'maj_service.dart';
import 'reglages.dart';
import 'miseajour.dart';
import 'maj_ecran.dart';

class Shell extends StatefulWidget {
  final Store store;
  final String? bandeau;
  final int onglet;
  final SyncEtat sync;
  final VersionDispo? dispoDemo; // aperçus/tests : affiche le bandeau « Mettre à jour » sans réseau
  const Shell({super.key, required this.store, required this.sync, this.bandeau, this.onglet = 0, this.dispoDemo});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int _i = widget.onglet;
  static const icones = [Icons.shopping_basket_rounded, Icons.map_rounded, Icons.sell_rounded, Icons.star_rounded];
  static const noms = ['Liste', 'Plan de courses', 'Prix et produits', 'Offres de la semaine'];

  VersionDispo? _dispo;

  @override
  void initState() {
    super.initState();
    _dispo = widget.dispoDemo;
    widget.store.aRejoint.addListener(_quelquunRejoint);
    widget.store.aPropose.addListener(_proposition);
    widget.store.ajoutsHorsLigne.addListener(_ajoutsHorsLigne);
    widget.store.addListener(_changement);
    MajService.pour(widget.store).baisses.addListener(_baisseDuService);
    MajService.pour(widget.store).addListener(_suivreMaj);
    _changement();
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) montrerNouveautes(context, widget.store); });
    verifierMiseAJour(widget.store, versionApp).then((v) {
      if (mounted && v != null) setState(() => _dispo = v);
    });
    if (widget.bandeau != null) {
      // la confirmation s'affiche à côté du logo puis disparaît
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.sync.fin(widget.bandeau!));
    }
  }

  Timer? _delai;

  // Mise à jour demandée à la main : animation du panier 15 s au plus, puis la carte « Mise à jour en cours » de l'onglet Offres prend le relais
  // (le logo en haut tourne tant que ça continue, sur toutes les pages).
  bool _animation = false;
  bool _animationFaite = false;
  Timer? _finAnimation;
  static const dureeAnimation = Duration(seconds: 15);

  void _suivreMaj() {
    final m = MajService.pour(widget.store);
    if (!m.enCours) {
      _finAnimation?.cancel();
      _animationFaite = false;
      if (_animation && mounted) setState(() => _animation = false);
      return;
    }
    if (m.raison == 'Manuel' && !_animation && !_animationFaite) {
      setState(() => _animation = true);
      _finAnimation = Timer(dureeAnimation, _allerAuxOffres);
    }
  }

  void _allerAuxOffres() {
    if (!mounted) return;
    _animationFaite = true;
    setState(() {
      _animation = false;
      _i = 3;
    });
  }

  /// Après un changement (calme depuis 1,5 s) : met à jour le widget Android et cherche les baisses de prix.
  void _changement() {
    _delai?.cancel();
    _delai = Timer(const Duration(milliseconds: 1500), () async {
      if (!mounted) return;
      final s = widget.store;
      final tri = [for (final r in s.rayons) ...s.articles.where((a) => a.rayon == r)];
      final tous = [...tri, ...s.articles.where((a) => !s.rayons.contains(a.rayon))];
      Natif.majWidget(lignesWidget([for (final a in tous) (a.rayon, a.nom, a.coche)]), s.articles.where((a) => a.coche).length);
      // pendant une mise à jour, la notification est envoyée UNE fois à la fin (jamais en cours de route)
      if (MajService.pour(s).enCours) return;
      final texte = await notifierBaisses(s, seulementDansApp: true);
      if (texte != null && mounted) _afficherBaisse(texte);
    });
  }

  void _afficherBaisse(String texte) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(key: const Key('baisse-prix'), duration: const Duration(seconds: 6), content: Text('📉 $texte')));

  void _baisseDuService() {
    final svc = MajService.pour(widget.store);
    final t = svc.baisses.value;
    if (t == null || !mounted) return;
    svc.baisses.value = null;
    _afficherBaisse(t);
  }

  void _proposition() {
    final m = widget.store.aPropose.value;
    if (m == null || !mounted) return;
    widget.store.aPropose.value = null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(key: const Key('a-propose'), content: Text(m)));
  }

  /// Produits ajoutés hors connexion : on demande à leur auteur s'ils rejoignent la liste commune.
  Future<void> _ajoutsHorsLigne() async {
    final noms = widget.store.ajoutsHorsLigne.value;
    if (noms == null || !mounted) return;
    final oui = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        key: const Key('ajouts-hors-ligne'),
        backgroundColor: C.card,
        title: const Text('Ajouter à la liste commune ?'),
        content: Text('Pendant que vous étiez hors connexion, vous avez ajouté ${noms.length} produit${noms.length > 1 ? 's' : ''} :\n${noms.take(8).join(', ')}${noms.length > 8 ? '…' : ''}\n\nLes changements des autres ont déjà été appliqués.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Non, garder pour moi')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Oui, ajouter')),
        ],
      ),
    );
    await widget.store.repondreAjoutsHorsLigne(oui ?? false);
  }

  void _quelquunRejoint() {
    final nom = widget.store.aRejoint.value;
    if (nom == null || !mounted) return;
    widget.store.aRejoint.value = null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(key: const Key('a-rejoint'), content: Text('$nom a rejoint le foyer')));
  }

  @override
  void dispose() {
    widget.store.aRejoint.removeListener(_quelquunRejoint);
    widget.store.aPropose.removeListener(_proposition);
    widget.store.ajoutsHorsLigne.removeListener(_ajoutsHorsLigne);
    widget.store.removeListener(_changement);
    MajService.pour(widget.store).baisses.removeListener(_baisseDuService);
    MajService.pour(widget.store).removeListener(_suivreMaj);
    _delai?.cancel();
    _finAnimation?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ecran = Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(children: [
              _entete(context),
              if (_dispo != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Material(
                    color: C.card,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                      child: Row(children: [
                        Expanded(child: Text('Version ${_dispo!.version} disponible', style: const TextStyle(fontSize: T.texte))),
                        TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranMiseAJour(v: _dispo!))), child: const Text('Mettre à jour')),
                        IconButton(onPressed: () => setState(() => _dispo = null), icon: Icon(Icons.close_rounded, size: ic(20), color: C.muted)),
                      ]),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: KeyedSubtree(key: ValueKey(_i), child: [ListePage(store: widget.store, voirPlan: () => setState(() => _i = 1)), PlanPage(store: widget.store), PrixPage(store: widget.store), OffresPage(store: widget.store, sync: widget.sync)][_i])),
                ),
              ),
              _barre(),
            ]),
          ),
        ),
      ),
    );
    if (!_animation) return ecran;
    return Stack(children: [
      ecran,
      Positioned.fill(child: Material(color: C.bg, child: GestureDetector(key: const Key('animation-maj'), behavior: HitTestBehavior.opaque, onTap: _allerAuxOffres, child: const ChargementPanier()))),
    ]);
  }

  Widget _entete(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(children: [
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => _etatDonnees(context), child: LogoSynchro(etat: widget.sync))),
          ),
          _btn(Icons.support_agent_rounded, 'Support', () => _support(context)),
          const SizedBox(width: 8),
          _btn(Icons.settings_rounded, null, () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReglagesPage(store: widget.store)))),
        ]),
      );

  void _etatDonnees(BuildContext context) => showModalBottomSheet(
        context: context,
        backgroundColor: C.card,
        showDragHandle: true,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => _EtatDonnees(store: widget.store, sync: widget.sync),
      );

  void _support(BuildContext context) => Navigator.push(context, MaterialPageRoute(builder: (_) => SupportPage(store: widget.store)));

  Widget _btn(IconData i, String? t, VoidCallback f) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: f,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Icon(i, size: ic(20), color: C.orange),
            if (t != null) ...[const SizedBox(width: 6), Text(t, style: TextStyle(color: C.orange, fontSize: T.texte))],
          ]),
        ),
      );

  Widget _barre() => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: C.bar, borderRadius: BorderRadius.circular(32)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var k = 0; k < icones.length; k++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Semantics(
                  label: noms[k],
                  child: InkWell(
                    key: Key('nav$k'),
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _i = k),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: _i == k ? C.pastel : const Color(0xFF3A4A4E)),
                      child: Icon(icones[k], color: _i == k ? C.orange : C.muted),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Panneau « État des données » : ouvert par un appui sur le logo.
class _EtatDonnees extends StatelessWidget {
  final Store store;
  final SyncEtat sync;
  const _EtatDonnees({required this.store, required this.sync});

  String _quand(DateTime? d) {
    if (d == null) return 'jamais';
    final j = DateTime.now().difference(d);
    final h = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (j.inHours < 24 && d.day == DateTime.now().day) return 'aujourd’hui à $h';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} à $h';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([store, sync]),
      builder: (_, __) {
        final groupes = store.promosGroupees();
        final noms = <String>{...groupes.keys, ...sync.etats.keys}.toList()..sort();
        final total = groupes.values.fold<int>(0, (a, g) => a + g.values.fold<int>(0, (b, l) => b + l.length));
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('État des données', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('Dernière mise à jour : ${_quand(store.derniereMaj)}', style: TextStyle(color: C.muted)),
              Text('$total offre${total > 1 ? 's' : ''} en cours', style: TextStyle(color: C.muted)),
              const SizedBox(height: 10),
              if (noms.isEmpty) Text('Aucun magasin pour l’instant.', style: TextStyle(color: C.muted)),
              for (final m in noms)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    switch (sync.etats[m]) {
                      'cours' => SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.orange)),
                      'echec' => const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                      _ => const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
                    },
                    const SizedBox(width: 10),
                    Expanded(child: Text(m)),
                    Text('${groupes[m]?.values.fold<int>(0, (a, l) => a + l.length) ?? 0} offres', style: TextStyle(color: C.muted, fontSize: T.texte)),
                  ]),
                ),
              const SizedBox(height: 12),
              BoutonPlein(sync.enCours ? 'Mise à jour en cours…' : 'Actualiser maintenant', onTap: sync.enCours
                  ? null
                  : () => MajService.pour(store).lancer(raison: 'Manuel')),
            ]),
          ),
        );
      },
    );
  }
}
