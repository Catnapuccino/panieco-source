import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/store.dart';
import 'package:panieco/ticket_page.dart';

const texte = 'LIDL\n03/12/2026\nLait demi-écrémé UHT 1L  1,05 B\nSpaghetti 500g  0,89 B\n';

Future<Store> magasin() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
  final s = Store();
  await s.init(memoire: true);
  s.catalogue = Catalogue.depuisJson(File('assets/produits_base.json').readAsStringSync());
  return s;
}

void main() {
  testWidgets('corriger prix et libellé d\'une ligne scannée, puis importer', (t) async {
    final s = await magasin();
    await t.pumpWidget(MaterialApp(home: TicketPage(store: s, texteInitial: texte)));
    await t.tap(find.text('Spaghetti 500g'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('ligne-libelle')), 'Penne 500g');
    await t.enterText(find.widgetWithText(TextField, 'Prix unitaire en €'), '0,99');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.text('Penne 500g'), findsOneWidget);
    await t.tap(find.textContaining('Importer'));
    await t.pumpAndSettle();
    expect(s.prix.length, 2);
    expect(s.dernierPrix('Pâtes', 'Lidl')!.valeur, 0.99);
  });

  testWidgets('changer le magasin et supprimer une ligne', (t) async {
    final s = await magasin();
    await t.pumpWidget(MaterialApp(home: TicketPage(store: s, texteInitial: texte)));
    await t.tap(find.text('Aldi'));
    await t.pump();
    await t.tap(find.text('Lait demi-écrémé UHT 1L'));
    await t.pumpAndSettle();
    await t.tap(find.text('Supprimer'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Importer'));
    await t.pumpAndSettle();
    expect(s.prix.length, 1);
    expect(s.prix.first.magasin, 'Aldi');
  });

  testWidgets('ajouter une ligne oubliée', (t) async {
    final s = await magasin();
    await t.pumpWidget(MaterialApp(home: TicketPage(store: s, texteInitial: texte)));
    await t.ensureVisible(find.byKey(const Key('ajouter-ligne')));
    await t.tap(find.byKey(const Key('ajouter-ligne')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('ligne-libelle')), 'Beurre doux');
    await t.enterText(find.widgetWithText(TextField, 'Prix unitaire en €'), '2,10');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Importer 3'));
    await t.pumpAndSettle();
    expect(s.prix.length, 3);
  });

  test('modifier et supprimer un prix après import', () async {
    final s = await magasin();
    await s.ajouterPrix('Lait', 'Lidl', 1.05);
    final p = s.prix.first;
    await s.modifierPrix(p, valeur: 0.95, magasin: 'Aldi', date: DateTime(2026, 11, 1));
    expect(s.prix.first.valeur, 0.95);
    expect(s.prix.first.magasin, 'Aldi');
    expect(s.prix.first.date, DateTime(2026, 11, 1));
    await s.supprimerPrix(p);
    expect(s.prix, isEmpty);
  });
}
