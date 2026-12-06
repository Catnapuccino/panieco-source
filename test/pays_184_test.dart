import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/alertes.dart';
import 'package:panieco/fiche_produit.dart';
import 'package:panieco/store.dart';
import 'package:panieco/geo.dart';

/// Règle de Jimmy : chaque modification est contrôlée avec le pays France ET avec le pays Belgique.
void main() {
  _tests();
  for (final pays in ['France', 'Belgique']) {
    Future<Store> neuf() async {
      SharedPreferences.setMockInitialValues({'enseignes': ['Lidl', 'Aldi', 'Carrefour'], 'pays': pays});
      final s = Store();
      await s.init(memoire: true);
      return s;
    }

    test('1.8.4 ($pays) : modèles, alertes sans doublon, ajouts hors connexion, liens des sites', () async {
      final s = await neuf();
      expect(s.pays, pays);
      // listes modèles
      final id = await s.creerModele('Semaine type');
      await s.ajouterAuModele(id, 'Lait', rayon: 'Laitiers & œufs');
      expect(await s.appliquerModele(id), 1);
      // alertes : bandeau seulement quand l'application est ouverte
      await s.ajouterPrix('Lait', 'Lidl', 1.10, date: DateTime.now().subtract(const Duration(days: 5)));
      s.nouvellesBaisses();
      await s.ajouterPrix('Lait', 'Aldi', 0.90);
      var envoyees = 0;
      expect(await notifierBaisses(s, notifier: (a, b) async { envoyees++; return true; }, seulementDansApp: true), contains('Lait'));
      expect(envoyees, 0);
      // foyer : ajouts hors connexion retenus puis libérés
      await s.noterSynchroReussie();
      await s.prefs?.setString('foyer_dernier_ok', DateTime.now().subtract(const Duration(hours: 2)).toIso8601String());
      await s.ajouter('Beurre', 'Laitiers & œufs');
      s.reperAjoutsHorsLigne();
      expect(s.ajoutsHorsLigne.value, ['Beurre']);
      await s.repondreAjoutsHorsLigne(true);
      expect(s.foyerRetenus, isEmpty);
      // liens vers les sites du pays
      final host = rechercheSite('Lidl', 'lait', pays: s.pays)!.host;
      expect(host, pays == 'Belgique' ? 'www.lidl.be' : 'www.lidl.fr');
      expect(rechercheSite('Aldi', 'lait', pays: s.pays)!.host, pays == 'Belgique' ? 'www.aldi.be' : 'www.aldi.fr');
    });
  }

  for (final pays in ['France', 'Belgique']) {
    test('route réelle incohérente écartée ($pays)', () {
      expect(routePlausible(2.6, 0.5), isFalse); // cas vu sur téléphone : étapes 0,5 km, route 2,6 km
      expect(routePlausible(0.7, 0.5), isTrue);
      expect(routePlausible(12, 8), isTrue);
    });
  }
}

void _tests() {
  for (final pays in ['France', 'Belgique']) {
    test('magasin choisi : adresse complète préférée si guère plus loin ($pays)', () async {
      SharedPreferences.setMockInitialValues({'enseignes': ['Aldi'], 'pays': pays});
      final s = Store();
      await s.init(memoire: true);
      await s.reglerDepart(Point(45.19, 1.72));
      await s.enregistrerMagasins([MagasinOsm('Aldi', 'Près de X', 45.1905, 1.7205), MagasinOsm('Aldi', '3 rue A, 99000 X', 45.193, 1.723), MagasinOsm('Aldi', '9 rue B, 99000 Y', 45.3, 1.9)]);
      expect(s.magasinOsmDe('Aldi')!.adresse, '3 rue A, 99000 X');
      expect(s.libelleMagasin('Aldi'), startsWith('Aldi, 3 rue A'));
    });
  }
}
