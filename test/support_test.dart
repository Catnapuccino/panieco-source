import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/reglages.dart';
import 'package:panieco/store.dart';

void main() {
  testWidgets('support : aperçu de ce qui sera envoyé (version, données, pas d’adresse)', (t) async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl'], 'adresse': '8 rue Secrète, Paris'});
    final s = Store();
    await s.init(memoire: true);
    await s.ajouter('Lait', 'Laitiers & œufs');
    await t.pumpWidget(MaterialApp(home: SupportPage(store: s)));
    await t.enterText(find.byType(TextField).first, 'Ça plante');
    await t.tap(find.byKey(const Key('support-apercu')));
    await t.pumpAndSettle();
    final texte = (t.widget(find.byKey(const Key('support-texte'))) as Text).data!;
    expect(texte, contains('Ça plante'));
    expect(texte, contains('Panieco $versionApp'));
    expect(texte, contains('1 articles'));
    expect(texte, isNot(contains('Secrète')));
    // « Question » : pas de case d'erreurs
    await t.tap(find.text('Question'));
    await t.pump();
    expect(find.byKey(const Key('support-erreurs')), findsNothing);
  });
}
