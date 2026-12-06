import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/catalogue.dart';
import 'package:panieco/plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('1500 prix : l’affichage de Prix et le plan restent rapides', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi', 'Leclerc']});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = Catalogue.depuisJson(await rootBundle.loadString('assets/produits_base.json'));
    for (var i = 0; i < 1500; i++) {
      s.prix.add(Prix('Produit gourmand n°$i bio ${i % 7}', ['Lidl', 'Aldi', 'Leclerc'][i % 3], 1.0 + i % 9, DateTime.now().subtract(Duration(days: i % 20)), offre: true));
    }
    for (final n in ['Pommes', 'Lait', 'Steak']) { await s.ajouter(n, 'Épicerie'); }
    final t = Stopwatch()..start();
    final noms = {for (final p in s.prix) p.produit};
    for (final n in noms) { for (final m in s.enseignes) { s.dernierPrix(n, m); } }
    s.doublons();
    s.baisses();
    calculerPlan(s);
    // deuxième affichage (même état) : doit être quasi instantané
    final t2 = Stopwatch()..start();
    for (final n in noms) { for (final m in s.enseignes) { s.dernierPrix(n, m); } }
    s.doublons();
    s.baisses();
    // ignore: avoid_print
    print('premier affichage ${t.elapsedMilliseconds} ms, suivant ${t2.elapsedMilliseconds} ms');
    expect(t.elapsedMilliseconds, lessThan(3000));
    expect(t2.elapsedMilliseconds, lessThan(200));
  });

  test('stress : 8000 offres importées (noms bruts), nettoyage + icônes + regroupement', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi', 'Leclerc', 'Carrefour', 'Spar']});
    final s = Store();
    await s.init(memoire: true);
    s.catalogue = Catalogue.depuisJson(await rootBundle.loadString('assets/produits_base.json'));
    final marques = ['Deluxe', 'Gelatelli', 'Milbona', 'RIVER', 'Dolcezza', ''];
    final t = Stopwatch()..start();
    final lot = <Prix>[];
    for (var i = 0; i < 8000; i++) {
      final nom = '${marques[i % 6]} velouté de potiron n°${i % 900} ${marques[i % 6]}'.trim();
      lot.add(Prix(nom.toUpperCase().substring(0, i % 3 == 0 ? nom.length : 0) + (i % 3 == 0 ? '' : nom), ['Lidl', 'Aldi', 'Leclerc', 'Carrefour', 'Spar'][i % 5], 1.0 + (i % 17) / 10, DateTime.now(), offre: true, fin: DateTime.now().add(Duration(days: i % 9 - 3))));
    }
    await s.remplacerOffres('Lidl', lot);
    final g = s.promosGroupees();
    expect(g, isNotEmpty);
    expect(s.prix.every((p) => !p.produit.contains('DELUXE')), isTrue);
    s.expirerOffres();
    // ignore: avoid_print
    print('stress 8000 offres : ${t.elapsedMilliseconds} ms');
    expect(t.elapsedMilliseconds, lessThan(8000));
  });
}
