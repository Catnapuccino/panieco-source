import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/sources/sources.dart' show messageErreur;
import 'package:panieco/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('migration : une base 1.8.0 / 1.8.2 (sans colonne url) accepte les nouveaux prix, et la migration est idempotente', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE articles(nom TEXT, rayon TEXT, coche INTEGER, quantite REAL, unite TEXT, favori INTEGER, modifie TEXT)');
    await db.execute('CREATE TABLE prix(produit TEXT, magasin TEXT, valeur REAL, date TEXT, offre INTEGER, qte REAL, unite TEXT, lot TEXT, debut TEXT, fin TEXT)');
    await db.insert('prix', {'produit': 'Lait', 'magasin': 'Lidl', 'valeur': 1.0, 'date': '2026-12-01T00:00:00.000', 'offre': 0});
    await migrerBase(db);
    await migrerBase(db); // deuxième passage sans erreur
    await db.insert('prix', {'produit': 'Crémant', 'magasin': 'Aldi', 'valeur': 5.99, 'date': '2026-12-04T00:00:00.000', 'offre': 1, 'url': 'https://www.aldi.fr/x'});
    final lignes = await db.query('prix');
    expect(lignes.length, 2);
    expect(lignes.first['url'], isNull); // les anciens prix sont conservés
    expect(lignes.last['url'], 'https://www.aldi.fr/x');
    await db.close();
    // une base très ancienne (sans table sauvegardes ni colonnes récentes) est aussi complétée
    final vieille = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await vieille.execute('CREATE TABLE articles(nom TEXT, rayon TEXT, coche INTEGER)');
    await migrerBase(vieille);
    await vieille.insert('articles', {'nom': 'Pain', 'rayon': 'Boulangerie', 'coche': 0, 'quantite': 1, 'unite': 'pièce', 'favori': 0, 'modifie': 'x'});
    expect((await vieille.query('sauvegardes')), isEmpty);
  });
  test('message d\'erreur : pas de SQL brut dans la carte de mise à jour', () {
    final m = messageErreur(Exception('DatabaseException(table prix has no column named url (code 1 SQLITE_ERROR)) sql INSERT INTO prix'));
    expect(m.contains('INSERT'), false);
    expect(m.contains('SQLITE'), false);
    expect(messageErreur(Exception('HTTP 500')), 'HTTP 500');
  });
}
