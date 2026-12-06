import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/tuto.dart';

void main() {
  testWidgets('tuto : accueil, 13 diapos, fin', (t) async {
    var fini = 0;
    await t.pumpWidget(MaterialApp(home: Tuto(intro: true, onFini: () => fini++)));
    expect(find.text('Faire la visite'), findsOneWidget);
    await t.tap(find.text('Faire la visite'));
    await t.pump();
    expect(find.text('Votre liste de courses'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await t.tap(find.text('Suivant'));
      await t.pump();
    }
    expect(find.text('Mettre Panieco à jour'), findsOneWidget);
    await t.tap(find.text('Terminer'));
    expect(fini, 1);
  });
  testWidgets('tuto : passer depuis l’accueil', (t) async {
    var fini = 0;
    await t.pumpWidget(MaterialApp(home: Tuto(intro: true, onFini: () => fini++)));
    await t.tap(find.text('Passer et configurer'));
    expect(fini, 1);
  });
  testWidgets('écran « en développement » : mentionne le bouton Support', (t) async {
    var fini = 0;
    await t.pumpWidget(MaterialApp(home: EcranDeveloppement(onFini: () => fini++)));
    expect(find.textContaining('bouton Support'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('dev-ok')));
    await t.tap(find.byKey(const Key('dev-ok')));
    expect(fini, 1);
  });
}
