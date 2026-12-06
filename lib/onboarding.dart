import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'store.dart';
import 'choix_theme.dart';
import 'theme.dart';

const enseignesParPays = {
  'France': ['Lidl', 'Aldi', 'Leclerc', 'Carrefour', 'Intermarché', 'Auchan', 'Super U'],
  'Belgique': ['Colruyt', 'Delhaize', 'Lidl', 'Aldi', 'Carrefour'],
};

class Onboarding extends StatefulWidget {
  final Store store;
  final VoidCallback onFini;
  const Onboarding({super.key, required this.store, required this.onFini});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int _etape = 0;
  String _pays = 'France';
  final _rue = TextEditingController(), _cp = TextEditingController(), _ville = TextEditingController();
  final Set<String> _enseignes = {};
  final Set<String> _cartes = {};
  String? _erreur;

  List<String> get _liste => enseignesParPays[_pays]!;

  void _suivant() {
    if (_etape == 1 && (_rue.text.trim().isEmpty || _cp.text.trim().isEmpty || _ville.text.trim().isEmpty)) {
      setState(() => _erreur = 'Renseignez la rue, le code postal et la ville.');
      return;
    }
    setState(() {
      _erreur = null;
      if (_etape == 1) _enseignes..clear()..addAll(_liste);
      _etape++;
    });
    if (_etape == 6) {
      widget.store.terminerOnboarding(pays: _pays, adresse: '${_rue.text}, ${_cp.text} ${_ville.text}', enseignes: _enseignes.toList()).then((_) => widget.onFini());
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _etape.clamp(0, 5);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < 6; i++) Padding(padding: const EdgeInsets.all(4), child: Icon(i <= e ? Icons.circle : Icons.circle_outlined, size: 10, color: C.orange))]),
                const SizedBox(height: 16),
                Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: SingleChildScrollView(key: ValueKey(e), child: ListenableBuilder(listenable: widget.store, builder: (_, __) => _contenu(e))))),
                if (_erreur != null) Text(_erreur!, style: TextStyle(color: C.orange)),
                BoutonPlein(e == 5 ? 'Commencer' : 'Continuer', onTap: _suivant),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _champ(String t, TextEditingController c) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(controller: c, decoration: InputDecoration(hintText: t, filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
      );

  Widget _titre(String t, [String? sous]) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: T.grand, fontWeight: FontWeight.w700)),
        if (sous != null) Padding(padding: const EdgeInsets.only(top: 6, bottom: 12), child: Text(sous, style: TextStyle(color: C.muted))),
      ]);

  Widget _contenu(int e) {
    switch (e) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Padding(padding: const EdgeInsets.only(bottom: 16), child: SvgPicture.asset('assets/logo.svg', width: 120))),
          _titre('Bienvenue sur Panieco', 'Trouvez où acheter chaque produit au meilleur prix.'),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _titre('Votre adresse', 'Elle sert à trouver les magasins proches. Elle reste sur votre appareil.'),
          Wrap(children: [for (final p in enseignesParPays.keys) BoutonPuce(p, actif: _pays == p, onTap: () => setState(() => _pays = p))]),
          const SizedBox(height: 6),
          _champ('Rue', _rue),
          _champ('Code postal', _cp),
          _champ('Ville', _ville),
        ]);
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _titre('Vos enseignes', 'Choisissez celles où vous faites vos courses.'),
          Wrap(children: [
            BoutonPuce('Tout sélectionner', actif: true, onTap: () => setState(() => _enseignes.addAll(_liste))),
            BoutonPuce('Tout désélectionner', onTap: () => setState(() => _enseignes.clear())),
          ]),
          Wrap(children: [for (final n in _liste) BoutonPuce(n, actif: _enseignes.contains(n), onTap: () => setState(() => _enseignes.contains(n) ? _enseignes.remove(n) : _enseignes.add(n)))]),
        ]);
      case 3:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _titre('Vos cartes de fidélité', 'Facultatif : on tiendra compte de vos avantages.'),
          Wrap(children: [for (final n in _enseignes) BoutonPuce('Carte $n', actif: _cartes.contains(n), onTap: () => setState(() => _cartes.contains(n) ? _cartes.remove(n) : _cartes.add(n)))]),
        ]);
      case 4:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _titre('Confort de lecture', 'Choisissez le thème, la taille du texte et des boutons. Vous pourrez tout changer dans Réglages.'),
          Text('Thème', style: TextStyle(color: C.muted, fontSize: T.petit)),
          ChoixTheme(store: widget.store),
          const SizedBox(height: 8),
          Text('Taille du texte', style: TextStyle(color: C.muted, fontSize: T.petit)),
          Wrap(children: [for (final e in {'Petit': 0.9, 'Moyen': 1.0, 'Grand': 1.2}.entries) BoutonPuce(e.key, actif: widget.store.echelleTexte == e.value, onTap: () => widget.store.reglerEchelleTexte(e.value))]),
          const SizedBox(height: 8),
          Text('Taille des icônes', style: TextStyle(color: C.muted, fontSize: T.petit)),
          Wrap(children: [for (final e in {'Petit': 0.9, 'Moyen': 1.2, 'Grand': 1.5}.entries) BoutonPuce(e.key, actif: widget.store.echelleIcones_ == e.value, onTap: () => widget.store.reglerEchelleIcones(e.value))]),
          const SizedBox(height: 12),
          Carte(child: Row(children: [
            const Expanded(child: Text('Pommes · 1 kg · Lidl 1,89 €')),
            Icon(Icons.star_border_rounded, size: ic(22), color: C.orange),
            SizedBox(width: ic(8)),
            Icon(Icons.edit_rounded, size: ic(22), color: C.muted),
            SizedBox(width: ic(8)),
            Icon(Icons.check_circle_rounded, size: ic(22), color: C.orange),
          ])),
        ]);
      default:
        return _titre('Prêt !', 'Panieco va charger les prix et les promotions, puis vous pourrez choisir vos produits. Le foyer et la synchronisation se règlent plus tard, dans Réglages.');
    }
  }
}
