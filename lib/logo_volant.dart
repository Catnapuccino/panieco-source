import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'synchro.dart';

/// À la fin de l'écran d'ouverture : le logo du milieu glisse et rétrécit jusqu'à sa place dans l'en-tête.
class LogoVolant extends StatefulWidget {
  final VoidCallback onFini;
  const LogoVolant({super.key, required this.onFini});
  @override
  State<LogoVolant> createState() => _LogoVolantState();
}

class _LogoVolantState extends State<LogoVolant> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Rect? _cible;

  @override
  void initState() {
    super.initState();
    logoEnteteVisible.value = false;
    // on attend que l'application soit dessinée pour connaître l'emplacement exact du logo de l'en-tête
    WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.addPostFrameCallback((_) async {
          final rb = cleLogoEntete.currentContext?.findRenderObject() as RenderBox?;
          if (rb == null || !rb.attached || !mounted) return _fin();
          final o = rb.localToGlobal(Offset.zero);
          setState(() => _cible = o & rb.size);
          await _c.forward();
          _fin();
        }));
  }

  void _fin() {
    logoEnteteVisible.value = true;
    widget.onFini();
  }

  @override
  void dispose() {
    logoEnteteVisible.value = true;
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cible = _cible;
    if (cible == null) return const SizedBox.shrink();
    final taille = MediaQuery.of(context).size;
    // départ : logo de l'ouverture (170 px de large, au milieu, légèrement au-dessus du centre)
    const l0 = 170.0;
    final depart = Rect.fromCenter(center: Offset(taille.width / 2, taille.height / 2 - 30), width: l0, height: l0);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final v = Curves.easeInOutCubic.transform(_c.value);
        final r = Rect.lerp(depart, cible, v)!;
        return Stack(children: [Positioned.fromRect(rect: r, child: SvgPicture.asset('assets/logo.svg', fit: BoxFit.contain))]);
      },
    );
  }
}
