import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/choix_theme.dart';
import 'package:panieco/store.dart';
import 'package:panieco/theme.dart';

void main() {
  tearDown(() => C.mode = 'defaut');

  test('trois thèmes : couleurs différentes, texte lisible, valeurs d’origine par défaut', () {
    C.mode = 'defaut';
    expect(C.bg, const Color(0xFF2D3B3F));
    expect(C.orange, const Color(0xFFF4A640));
    final defaut = C.bg;
    C.mode = 'sombre';
    expect(C.bg == defaut, false);
    expect(C.sombre, true);
    C.mode = 'clair';
    expect(C.sombre, false);
    expect(C.texte, isNot(const Color(0xFFFFFFFF))); // texte foncé sur fond clair
    expect(panieThemeData().brightness, Brightness.light);
  });

  testWidgets('choix du thème : la sélection est enregistrée', (t) async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    expect(s.theme, 'defaut');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ChoixTheme(store: s))));
    await t.tap(find.byKey(const Key('theme-clair')));
    await t.pump();
    expect(s.theme, 'clair');
    await t.tap(find.byKey(const Key('theme-sombre')));
    await t.pump();
    expect(s.theme, 'sombre');
  });
}
