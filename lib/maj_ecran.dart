import 'package:flutter/material.dart';

import 'installer.dart';
import 'miseajour.dart';
import 'travaux.dart';

/// Écran de mise à jour : télécharge et installe la version [v] pendant que le panier « est en travaux ».
/// [installer] est injectable pour les tests.
class EcranMiseAJour extends StatefulWidget {
  final VersionDispo v;
  final Future<void> Function(VersionDispo, EtatMaj) installer;
  final Future<void> Function() ouvrirParametres;
  const EcranMiseAJour({super.key, required this.v, this.installer = installerMiseAJour, this.ouvrirParametres = ouvrirAutorisationInstallation});
  @override
  State<EcranMiseAJour> createState() => _EcranMiseAJourState();
}

class _EcranMiseAJourState extends State<EcranMiseAJour> with WidgetsBindingObserver {
  double? _p;
  String _texte = 'Préparation…';
  String? _erreur;
  bool _fini = false;
  bool _autorisation = false; // l'utilisateur doit autoriser l'installation dans les paramètres Android

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _lancer());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // au retour des paramètres Android, on reprend tout seul
  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed && _autorisation && mounted) _lancer();
  }

  Future<void> _lancer() async {
    setState(() {
      _autorisation = false;
      _erreur = null;
      _p = null;
      _texte = 'Préparation…';
    });
    try {
      await widget.installer(widget.v, (p, t) {
        if (mounted) setState(() {
          _p = p;
          _texte = t;
        });
      });
      if (mounted) setState(() => _fini = true);
    } on ErreurMaj catch (e) {
      if (mounted) setState(() {
        _erreur = e.message;
        _autorisation = e.autorisation;
      });
    } catch (e) {
      if (mounted) setState(() => _erreur = 'La mise à jour a échoué : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bas = (_erreur != null || _fini)
        ? Column(mainAxisSize: MainAxisSize.min, children: [
            if (_erreur != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Text(_erreur!, key: const Key('maj-erreur'), textAlign: TextAlign.center),
                ),
              ),
            Wrap(spacing: 8, children: [
              if (_autorisation) FilledButton(key: const Key('maj-parametres'), onPressed: widget.ouvrirParametres, child: const Text('Ouvrir les paramètres')),
              if (_erreur != null && !_autorisation) FilledButton(key: const Key('maj-reessayer'), onPressed: _lancer, child: const Text('Réessayer')),
              if (_erreur != null && !_autorisation) TextButton(onPressed: () => ouvrirMiseAJour(widget.v), child: const Text('Ouvrir la page')),
              TextButton(key: const Key('maj-fermer'), onPressed: () => Navigator.pop(context), child: Text(_fini ? 'Fermer' : 'Annuler')),
            ]),
          ])
        : null;
    return PopScope(
      canPop: _erreur != null || _fini,
      child: EcranTravaux(
        progres: _erreur != null ? 0 : (_p ?? -1),
        texte: _autorisation ? 'Une autorisation est nécessaire' : _erreur != null ? 'La mise à jour n\'a pas abouti' : (_fini ? 'Terminé : suivez la fenêtre Android' : 'Mise à jour ${widget.v.version} : $_texte'),
        animer: _erreur == null && !_fini,
        bas: bas,
      ),
    );
  }
}
