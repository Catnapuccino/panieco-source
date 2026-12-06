import 'package:flutter/material.dart';

/// Taille des icônes choisie par l'utilisateur (1 = moyen). Les écrans multiplient leurs icônes par cette valeur.
double echelleIcones = 1.2;
double ic(double base) => base * echelleIcones;

/// Couleurs de l'application. Trois thèmes : « defaut » (ardoise et orange, d'origine), « sombre » (presque noir), « clair ».
class C {
  static String mode = 'defaut';
  static bool get sombre => mode != 'clair';
  static Color _c(int defaut, int sombre, int clair) => Color(mode == 'clair' ? clair : mode == 'sombre' ? sombre : defaut);
  static Color get bg => _c(0xFF2D3B3F, 0xFF121819, 0xFFEFEBE2);
  static Color get card => _c(0xFF43555A, 0xFF222D30, 0xFFFFFFFF);
  static Color get bar => _c(0xFF263235, 0xFF0A0F10, 0xFFDDD6C8);
  static Color get orange => _c(0xFFF4A640, 0xFFF4A640, 0xFFD97706);
  static Color get muted => _c(0xFFB9C4C6, 0xFFA3AFB1, 0xFF5F6E72);
  /// Texte principal (blanc en sombre, encre en clair).
  static Color get texte => _c(0xFFFFFFFF, 0xFFFFFFFF, 0xFF1F2A2D);
  // identiques dans les trois thèmes : fonds crème / pastel et texte foncé posé dessus ou sur l'orange
  static const pastel = Color(0xFFF9D9A8);
  static const cream = Color(0xFFFFF3E2);
  static const ink = Color(0xFF2D3B3F);
}

ThemeData panieThemeData() => ThemeData(
      brightness: C.sombre ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: C.bg,
      colorScheme: C.sombre ? ColorScheme.dark(primary: C.orange, surface: C.card) : ColorScheme.light(primary: C.orange, surface: C.card),
      fontFamily: 'Roboto',
      fontFamilyFallback: const ['Segoe UI Emoji', 'Noto Color Emoji', 'Apple Color Emoji'],
      useMaterial3: true,
      iconTheme: IconThemeData(size: ic(24)),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      }),
      // bandeaux (baisse de prix, confirmations) : aux couleurs du thème, flottants, bords arrondis
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.card, contentTextStyle: TextStyle(color: C.texte, fontSize: T.texte), actionTextColor: C.orange, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: C.orange.withOpacity(.6))), insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16)),
      popupMenuTheme: PopupMenuThemeData(color: C.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
      // échelle unique : petit 12 · texte 14 · sous-titre 16 · titre 20 · grand 26
      textTheme: TextTheme(
        displaySmall: TextStyle(fontSize: T.grand, fontWeight: FontWeight.w700, color: C.texte),
        headlineSmall: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700, color: C.texte),
        titleLarge: const TextStyle(fontSize: T.titre),
        titleMedium: const TextStyle(fontSize: T.sous),
        titleSmall: const TextStyle(fontSize: T.texte),
        bodyLarge: const TextStyle(fontSize: T.sous),
        bodyMedium: const TextStyle(fontSize: T.texte),
        bodySmall: const TextStyle(fontSize: T.petit),
        labelLarge: const TextStyle(fontSize: T.texte),
        labelMedium: const TextStyle(fontSize: T.petit),
        labelSmall: const TextStyle(fontSize: T.petit),
      ),
      appBarTheme: AppBarTheme(titleTextStyle: TextStyle(fontSize: T.titre, fontWeight: FontWeight.w700, color: C.texte)),
    );

class Carte extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? couleur;
  final Color? bordure;
  Color get color => couleur ?? C.card;
  const Carte({super.key, required this.child, this.padding = const EdgeInsets.all(12), Color? color, this.bordure}) : couleur = color;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: bordure == null ? null : Border.all(color: bordure!, width: 1.5),
        ),
        child: child,
      );
}

class BoutonPuce extends StatelessWidget {
  final String texte;
  final bool actif;
  final VoidCallback onTap;
  /// Dans une rangée avec un autre bouton : pas de marge extérieure, même hauteur que son voisin.
  final bool sansMarge;
  const BoutonPuce(this.texte, {super.key, this.actif = false, required this.onTap, this.sansMarge = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: sansMarge ? EdgeInsets.zero : const EdgeInsets.only(right: 6, bottom: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            alignment: sansMarge ? Alignment.center : null,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: actif ? C.orange : Colors.transparent,
              border: Border.all(color: C.orange, width: 1.5),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(texte, style: TextStyle(fontSize: T.petit, color: actif ? C.ink : C.orange, fontWeight: actif ? FontWeight.w600 : FontWeight.w400)),
          ),
        ),
      );
}

class BoutonPlein extends StatelessWidget {
  final String texte;
  final VoidCallback? onTap;
  final bool contour;
  const BoutonPlein(this.texte, {super.key, this.onTap, this.contour = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: contour ? Colors.transparent : C.orange,
              border: contour ? Border.all(color: C.orange, width: 1.5) : null,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(texte, style: TextStyle(fontWeight: FontWeight.w700, color: contour ? C.orange : C.ink)),
          ),
        ),
      );
}

/// Échelle de texte unique de l'application (taille « Moyen »). Le réglage « Taille du texte et des icônes » multiplie toutes ces tailles.
class T {
  static const double petit = 12; // détails, heures, légendes
  static const double texte = 14; // corps, listes, boutons
  static const double sous = 16; // noms importants, sous-titres
  static const double titre = 20; // titres d'écran et de fenêtre
  static const double grand = 26; // accueil, félicitations
}
