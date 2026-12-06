import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/main.dart';
import 'package:panieco/store.dart';

void main() {
  testWidgets('barre de navigation en bas : le contenu reste au-dessus (bouton « Quitter le foyer » atteignable)', (t) async {
    SharedPreferences.setMockInitialValues({'onboarding': true, 'enseignes': ['Lidl'], 'nouveautes_vue': '1.8.0'});
    final s = Store();
    await s.init(memoire: true);
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    t.view.viewPadding = const FakeViewPadding(bottom: 96); // 48 px logiques de barre
    t.view.padding = const FakeViewPadding(bottom: 96);
    addTearDown(t.view.reset);
    await t.pumpWidget(PaniecoApp(store: s, ouverture: const Duration(milliseconds: 10), sources: const []));
    await t.pump(const Duration(seconds: 1));
    final bas = t.getBottomLeft(find.byType(Scaffold).first).dy;
    await t.pump(const Duration(seconds: 5));
    expect(bas <= 800 - 48 + 0.5, true, reason: 'le contenu doit finir au-dessus de la barre ($bas)');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
