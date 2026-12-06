import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'theme.dart';

/// Repère du logo de l'en-tête (cible du logo volant à la fin de l'ouverture) et sa visibilité pendant le vol.
final GlobalKey cleLogoEntete = GlobalKey();
final ValueNotifier<bool> logoEnteteVisible = ValueNotifier(true);

/// État partagé d'une synchronisation ou mise à jour en cours (affiché par le logo de l'en-tête).
class SyncEtat extends ChangeNotifier {
  bool enCours = false;
  String message = '';
  int _id = 0;
  /// Dernier état par magasin : 'ok', 'cours' ou 'echec'.
  final Map<String, String> etats = {};

  void signaler(String magasin, String etat) {
    etats[magasin] = etat;
    notifyListeners();
  }

  void debut(String msg) {
    enCours = true;
    message = msg;
    notifyListeners();
  }

  /// Fin : le logo ralentit, la confirmation s'affiche puis disparaît.
  void fin(String msg) {
    enCours = false;
    message = msg;
    final mon = ++_id;
    notifyListeners();
    Future.delayed(const Duration(seconds: 4), () {
      if (_id == mon && !enCours) {
        message = '';
        notifyListeners();
      }
    });
  }

  /// Exécute [travail] en affichant l'indicateur ; renvoie le message final.
  Future<T> pendant<T>(String debutMsg, Future<T> Function() travail, String Function(T) finMsg) async {
    debut(debutMsg);
    try {
      final r = await travail();
      fin(finMsg(r));
      return r;
    } catch (e) {
      fin('Échec : $e');
      rethrow;
    }
  }
}

/// Logo qui tourne tant qu'une synchro est en cours, ralentit doucement à la fin ; message à sa droite.
class LogoSynchro extends StatefulWidget {
  final SyncEtat etat;
  final double hauteur;
  const LogoSynchro({super.key, required this.etat, this.hauteur = 52});
  @override
  State<LogoSynchro> createState() => _LogoSynchroState();
}

class _LogoSynchroState extends State<LogoSynchro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _tourne = false;

  @override
  void initState() {
    super.initState();
    widget.etat.addListener(_maj);
    _c.addListener(() => setState(() {}));
    _maj();
  }

  void _maj() {
    if (widget.etat.enCours && !_tourne) {
      _tourne = true;
      _boucle();
    } else if (!widget.etat.enCours && _tourne) {
      _tourne = false;
    }
    setState(() {});
  }

  Future<void> _boucle() async {
    // tours à vitesse constante tant que ça dure ; à la fin, un dernier tour qui ralentit
    while (_tourne && mounted) {
      _c.duration = const Duration(milliseconds: 1100);
      await _c.forward(from: 0);
    }
    if (!mounted) return;
    _c.duration = const Duration(milliseconds: 1400);
    await _c.animateTo(1, curve: Curves.easeOutCubic, duration: const Duration(milliseconds: 1400));
    // note : animateTo part de la valeur courante (0) → un tour freiné
    _c.value = 0;
  }

  @override
  void dispose() {
    widget.etat.removeListener(_maj);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.etat.message;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ValueListenableBuilder<bool>(
        valueListenable: logoEnteteVisible,
        builder: (_, v, child) => Opacity(opacity: v ? 1 : 0, child: child),
        child: Transform.rotate(key: cleLogoEntete, angle: _c.value * 2 * pi, child: SvgPicture.asset('assets/logo.svg', height: widget.hauteur)),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 400),
          opacity: msg.isEmpty ? 0 : 1,
          child: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.muted, fontSize: T.petit)),
        ),
      ),
    ]);
  }
}
