import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/natif.dart';
import 'package:panieco/alertes.dart';

Future<Store> magasin() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

void main() {
  test('alerte : première vérification muette, puis vraie baisse signalée une seule fois', () async {
    final s = await magasin();
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouterPrix('Lait', 'Lidl', 1.10, date: DateTime.now().subtract(const Duration(days: 5)));
    expect(s.nouvellesBaisses(), isEmpty); // on note seulement les prix
    await s.ajouterPrix('Lait', 'Aldi', 0.95);
    final b = s.nouvellesBaisses();
    expect(b.length, 1);
    expect(b.first.$1, 'Lait');
    expect(b.first.$2, 'Aldi');
    expect(b.first.$3, 1.10);
    expect(b.first.$4, 0.95);
    expect(s.nouvellesBaisses(), isEmpty); // pas de répétition
  });

  test('alerte : petite variation ignorée, hausse ignorée, produit suivi à la main, réglage coupé', () async {
    final s = await magasin();
    await s.ajouterPrix('Beurre', 'Lidl', 2.00, date: DateTime.now().subtract(const Duration(days: 5)));
    await s.basculerSuivi('Beurre');
    expect(s.estSuivi('beurre'), true);
    s.nouvellesBaisses();
    await s.ajouterPrix('Beurre', 'Lidl', 1.97); // -1,5 % : trop petit
    expect(s.nouvellesBaisses(), isEmpty);
    await s.ajouterPrix('Beurre', 'Lidl', 2.40); // hausse
    expect(s.nouvellesBaisses(), isEmpty);
    await s.ajouterPrix('Beurre', 'Aldi', 1.80);
    await s.reglerAlertesPrix(false);
    expect(s.nouvellesBaisses(), isEmpty); // alertes coupées
    await s.reglerAlertesPrix(true);
    await s.ajouterPrix('Beurre', 'Aldi', 1.50);
    expect(s.nouvellesBaisses().length, 1);
  });

  test('widget : articles à acheter par rayon, limité', () {
    final l = lignesWidget([('Fruits', 'Pommes', true), ('Fruits', 'Poires', false), ('Épicerie', 'Pâtes', true)]);
    expect(l, ['— Fruits', '• Pommes', '— Épicerie', '• Pâtes']);
    final beaucoup = lignesWidget([for (var i = 0; i < 30; i++) ('Épicerie', 'P$i', true)], max: 5);
    expect(beaucoup.last, '…');
    expect(beaucoup.length, 6);
  });

  test('alerte : un prix qui remonte puis redescend au même niveau n\'est pas annoncé deux fois', () async {
    final s = await magasin();
    await s.ajouter('Café', 'Épicerie');
    await s.ajouterPrix('Café', 'Lidl', 4.00, date: DateTime.now().subtract(const Duration(days: 9)));
    s.nouvellesBaisses();
    await s.ajouterPrix('Café', 'Lidl', 3.00, date: DateTime.now().subtract(const Duration(days: 6)));
    expect(s.nouvellesBaisses().length, 1);
    await s.ajouterPrix('Café', 'Lidl', 4.00, date: DateTime.now().subtract(const Duration(days: 3)));
    expect(s.nouvellesBaisses(), isEmpty);
    await s.ajouterPrix('Café', 'Lidl', 3.00);
    expect(s.nouvellesBaisses(), isEmpty); // retour à 3,00 déjà annoncé
    await s.ajouterPrix('Café', 'Lidl', 2.50);
    expect(s.nouvellesBaisses().length, 1);
  });

  test('application ouverte : aucune notification Android, seulement le texte du bandeau', () async {
    final s = await magasin();
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouterPrix('Lait', 'Lidl', 1.10, date: DateTime.now().subtract(const Duration(days: 5)));
    s.nouvellesBaisses();
    await s.ajouterPrix('Lait', 'Aldi', 0.95);
    var envoyees = 0;
    final t = await notifierBaisses(s, notifier: (a, b) async { envoyees++; return true; }, seulementDansApp: true);
    expect(t, contains('Lait'));
    expect(envoyees, 0);
  });
}
