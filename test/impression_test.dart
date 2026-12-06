import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/impression.dart';
import 'package:panieco/geo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('la feuille de courses se génère (police avec €, icônes)', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi']});
    final s = Store();
    await s.init(memoire: true);
    await s.ajouter('Pommes', 'Fruits & légumes');
    await s.ajouter('Palets bretons', 'Biscuits & gâteaux');
    await s.ajouter('Pain de mie', 'Boulangerie');
    await s.ajouterPrix('Pommes', 'Lidl', 1.89);
    await s.ajouterPrix('Palets bretons', 'Aldi', 1.58);
    await s.reglerDepart(Point(45.19, 1.72));
    await s.enregistrerMagasins([MagasinOsm('Lidl', 'x', 45.20, 1.74), MagasinOsm('Aldi', 'y', 45.17, 1.70)]);
    await s.reglerTrajet(actif: true);
    final pdf = await feuillePlan(s);
    expect(pdf.length, greaterThan(2000));
    final liste = await feuilleListe(s);
    expect(liste.length, greaterThan(2000));
    final dossier = Directory.systemTemp.createTempSync('feuille');
    File('${dossier.path}/feuille.pdf').writeAsBytesSync(pdf);
    addTearDown(() => dossier.deleteSync(recursive: true));
  });
}
