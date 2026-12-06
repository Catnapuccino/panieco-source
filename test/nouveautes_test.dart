import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/nouveautes.dart';
import 'package:panieco/nouveautes_texte.dart';
import 'package:panieco/reglages.dart' show versionApp;
import 'package:panieco/store.dart';

String md(String v) => 'version: $v\n### Corrections\n- **Un** correctif\n### Nouveautés\n- Une chose\n';

Future<Store> magasin(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final s = Store();
  await s.init(memoire: true);
  return s;
}

Future<void> ouvre(WidgetTester t, Store s, String texte) async {
  await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => montrerNouveautes(c, s, md: texte), child: const Text('go')))));
  await t.tap(find.text('go'));
  await t.pumpAndSettle();
}

void main() {
  testNotesEmbarquees();
  test('lecture des notes', () {
    final n = NotesVersion.lire(md('1.8.0'));
    expect(n.version, '1.8.0');
    expect(n.sections['Corrections'], ['Un correctif']);
    expect(n.sections.keys, ['Corrections', 'Nouveautés']);
  });

  testWidgets('après une mise à jour : fenêtre une seule fois', (t) async {
    final s = await magasin({'onboarding': true, 'nouveautes_vue': '1.7.2'});
    await ouvre(t, s, md(versionApp));
    expect(find.byKey(const Key('nouveautes')), findsOneWidget);
    expect(find.textContaining('Voir ce qui a changé'), findsOneWidget);
    await t.tap(find.byKey(const Key('nouveautes-plus-tard')));
    await t.pumpAndSettle();
    expect(s.prefs?.getString('nouveautes_vue'), versionApp); // « Plus tard » : plus reproposé, la page reste dans Réglages
    expect(find.byKey(const Key('nouveautes-page')), findsNothing);
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('nouveautes')), findsNothing);
  });

  testWidgets('« Voir » ouvre deux onglets, une carte par élément', (t) async {
    final s = await magasin({'onboarding': true, 'nouveautes_vue': '1.7.2'});
    await ouvre(t, s, md(versionApp));
    await t.tap(find.byKey(const Key('nouveautes-voir')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('nouveautes-page')), findsOneWidget);
    expect(find.text('Nouveautés · 1'), findsOneWidget);
    expect(find.text('Corrections · 1'), findsOneWidget);
    expect(find.text('Une chose'), findsOneWidget);
    await t.tap(find.byKey(const Key('onglet-Corrections')));
    await t.pumpAndSettle();
    expect(find.text('Un'), findsOneWidget);
    expect(find.text('correctif'), findsOneWidget);
  });

  testWidgets('installation neuve : rien', (t) async {
    final s = await magasin({});
    await ouvre(t, s, md(versionApp));
    expect(find.byKey(const Key('nouveautes')), findsNothing);
  });

  testWidgets('ancienne version sans note à jour : pas de fenêtre vide', (t) async {
    final s = await magasin({'onboarding': true});
    await ouvre(t, s, md('0.0.1'));
    expect(find.byKey(const Key('nouveautes')), findsNothing);
    expect(s.prefs?.getString('nouveautes_vue'), versionApp);
  });
}

void testNotesEmbarquees() {
  test('les notes embarquées correspondent à la version de l’application', () {
    final n = NotesVersion.lire(notesVersionInstallee);
    expect(n.version, versionApp, reason: 'mettre à jour lib/nouveautes_texte.dart à chaque version');
    expect(n.sections, isNotEmpty);
  });
}
