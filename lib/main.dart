import 'package:flutter/material.dart';
import 'reglages.dart' show versionApp;
import 'package:flutter/services.dart' show rootBundle;
import 'catalogue.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'chargement.dart';
import 'demarrage.dart';
import 'onboarding.dart';
import 'reglages.dart' show chargerVersion;
import 'tuto.dart';
import 'miseajour.dart';
import 'plantage.dart';
import 'foyer.dart';
import 'geo.dart';
import 'shell.dart';
import 'synchro.dart';
import 'maj_service.dart';
import 'logo_volant.dart';
import 'store.dart';
import 'theme.dart';
import 'natif.dart';
import 'tache_fond.dart' show tacheFond;

// garde le point d'entrée de la tâche de fond dans l'application compilée
// ignore: unused_element
final _fond = tacheFond;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await chargerVersion();
  surveillerPlantages();
  final store = Store();
  try {
    // base de données et catalogue se chargent en même temps : démarrage plus court
    final json = rootBundle.loadString('assets/produits_base.json');
    await store.init();
    store.catalogue = Catalogue.depuisJson(await json);
  } catch (e, st) {
    // jamais d'écran noir : on affiche la cause pour pouvoir la corriger
    runApp(ErreurDemarrage('$e\n\n$st'));
    return;
  }
  if (store.premierLancementFait) Natif.planifier(store.fondActif);
  runApp(PaniecoApp(store: store));
}

/// Message hors ligne : dit clairement que tout marche, et de quand datent les prix affichés.
String messageHorsLigne(DateTime? derniere) {
  if (derniere == null) return 'Hors ligne : les prix ne sont pas encore à jour. Tout le reste fonctionne.';
  final j = DateTime.now().difference(derniere).inDays;
  final quand = j == 0 ? 'd’aujourd’hui' : j == 1 ? 'd’hier' : 'd’il y a $j jours';
  return 'Hors ligne : prix $quand. Tout fonctionne, la mise à jour reprendra avec Internet.';
}

/// Écran affiché si le démarrage échoue : montre la cause au lieu de rester bloqué.
class ErreurDemarrage extends StatelessWidget {
  final String detail;
  const ErreurDemarrage(this.detail, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: panieThemeData(),
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ListView(children: [
                Text('Panieco n’a pas pu démarrer', style: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700, color: C.orange)),
                const SizedBox(height: 10),
                Text('Vos données ne sont pas effacées. Envoyez une capture de cet écran à panieco.support@gmail.com.', style: TextStyle(color: C.muted)),
                const SizedBox(height: 14),
                SelectableText(detail, style: const TextStyle(fontSize: T.petit)),
              ]),
            ),
          ),
        ),
      );
}

enum Phase { ouverture, onboarding, developpement, maj, app }

class PaniecoApp extends StatefulWidget {
  final Store store;
  final List<Source>? sources; // pour les tests ; sinon sources réelles du pays
  final Future<bool> Function()? testLigne;
  final Duration ouverture;
  final int onglet;
  final bool forcerMaj;
  final VersionDispo? dispoDemo;
  const PaniecoApp({super.key, required this.store, this.sources, this.testLigne, this.ouverture = const Duration(milliseconds: 2400), this.onglet = 0, this.forcerMaj = false, this.dispoDemo});
  @override
  State<PaniecoApp> createState() => _PaniecoAppState();
}

class _PaniecoAppState extends State<PaniecoApp> {
  Phase _phase = Phase.ouverture;
  bool _vol = false;
  bool _tutoVu = false;
  bool _horsLigne = false;
  late final MajService _maj = MajService.pour(widget.store);
  SyncEtat get sync => _maj.sync;

  /// Thème choisi : appliqué aux couleurs, puis tout l'écran est reconstruit (les couleurs ne sont pas des constantes).
  void _theme() {
    if (C.mode == widget.store.theme) return;
    setState(() => C.mode = widget.store.theme);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }
      WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
    });
  }

  @override
  void dispose() {
    widget.store.removeListener(_theme);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    C.mode = widget.store.theme;
    widget.store.addListener(_theme);
    Future.delayed(widget.ouverture, () {
      if (!mounted) return;
      if (!widget.store.premierLancementFait) {
        widget.store.prefs?.setString('nouveautes_vue', versionApp); // installation neuve : rien à annoncer
        setState(() => _phase = Phase.onboarding);
      } else if (widget.forcerMaj || (widget.store.majAuto && widget.store.majDue) || widget.sources != null) {
        _lancerMaj();
      } else {
        localiserAdresseSaisie(widget.store);
        setState(() => _phase = Phase.app); // l'ouverture disparaît en fondu, le logo est déjà en haut à gauche
      }
    });
    widget.store.expirerOffres();
    if (widget.store.dansUnFoyer) {
      demarrerServeurFoyer(widget.store);
      lancerSynchroAuto(widget.store);
    }
  }

  /// Mise à jour automatique : au démarrage, au plus une fois par jour (ou à la demande). Les sources lentes continuent ensuite
  /// en arrière-plan : l'état affiché reste exact tant que du travail tourne vraiment.
  Future<void> _lancerMaj() async {
    localiserAdresseSaisie(widget.store);
    setState(() => _phase = Phase.maj);
    if (widget.sources != null) {
      _maj.sources = (_) => const []; // tests : seules les sources données comptent
      _maj.magasins = (_) async => 0;
    }
    if (widget.testLigne != null) _maj.enLigne = widget.testLigne!;
    await _maj.lancer(
      raison: 'Ouverture',
      extra: widget.sources ?? [if (widget.store.dansUnFoyer) Source('Foyer', () => synchroniser(widget.store))],
      attendreMax: Demarrage.limite,
    );
    if (!mounted) return;
    setState(() {
      _horsLigne = _maj.horsLigne;
      _phase = Phase.app;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget ecran;
    switch (_phase) {
      case Phase.ouverture:
        ecran = const Ouverture(key: ValueKey('ouverture'));
      case Phase.onboarding:
        ecran = !_tutoVu
            ? Tuto(key: const ValueKey('tuto'), intro: true, onFini: () => setState(() => _tutoVu = true))
            : Onboarding(key: const ValueKey('onb'), store: widget.store, onFini: () => setState(() => _phase = Phase.developpement));
      case Phase.developpement:
        ecran = EcranDeveloppement(key: const ValueKey('dev'), onFini: _lancerMaj);
      case Phase.maj:
        ecran = const Scaffold(key: ValueKey('maj'), body: ChargementPanier());
      case Phase.app:
        ecran = Shell(key: const ValueKey('app'), store: widget.store, sync: sync, bandeau: _horsLigne ? messageHorsLigne(widget.store.derniereMaj) : null, onglet: widget.onglet, dispoDemo: widget.dispoDemo);
    }
    return MaterialApp(
      title: 'Panieco',
      debugShowCheckedModeBanner: false,
      theme: panieThemeData(),
      builder: (context, child) => ListenableBuilder(
        listenable: widget.store,
        builder: (_, __) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(widget.store.echelleTexte)),
          child: BandeauPlantage(
            enfant: Stack(children: [
              // zone sûre en bas : la barre de navigation (parfois transparente) ne cache plus les boutons du bas
              Positioned.fill(child: ColoredBox(color: C.bg, child: SafeArea(top: false, left: false, right: false, child: child ?? const SizedBox.shrink()))),
              if (_vol) Positioned.fill(child: IgnorePointer(child: LogoVolant(onFini: () { if (mounted) setState(() => _vol = false); }))),
            ]),
          ),
        ),
      ),
      home: AnimatedSwitcher(duration: const Duration(milliseconds: 600), child: ecran),
    );
  }
}

/// Ouverture : le logo et le nom apparaissent en fondu, avec un léger zoom.
class Ouverture extends StatelessWidget {
  const Ouverture({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeOutCubic,
            builder: (_, v, child) => Opacity(opacity: v, child: Transform.scale(scale: 0.85 + 0.15 * v, child: child)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SvgPicture.asset('assets/logo.svg', width: 170),
              const SizedBox(height: 14),
              Text('Panieco', style: TextStyle(fontSize: T.grand, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: C.orange)),
              const SizedBox(height: 4),
              Text('Vos courses au meilleur prix', style: TextStyle(color: C.muted, fontSize: T.texte)),
            ]),
          ),
        ),
      );
}
