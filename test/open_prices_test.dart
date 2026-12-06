import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/geo.dart';
import 'package:panieco/sources/open_prices.dart';
import 'package:panieco/store.dart';

String lieux() => jsonEncode({'pages': 1, 'items': [
      {'id': 1, 'price_count': 40, 'osm_address_country_code': 'BE', 'osm_tag_key': 'shop', 'osm_brand': 'Delhaize', 'osm_name': 'Delhaize Test', 'osm_lat': 50.85, 'osm_lon': 4.35},
      {'id': 2, 'price_count': 30, 'osm_address_country_code': 'BE', 'osm_tag_key': 'shop', 'osm_brand': 'Colruyt', 'osm_lat': 50.86, 'osm_lon': 4.36},
      {'id': 3, 'price_count': 20, 'osm_address_country_code': 'FR', 'osm_tag_key': 'shop', 'osm_brand': 'Lidl', 'osm_lat': 50.85, 'osm_lon': 4.35}, // autre pays
      {'id': 4, 'price_count': 20, 'osm_address_country_code': 'BE', 'osm_tag_key': 'shop', 'osm_brand': 'Delhaize', 'osm_lat': 51.5, 'osm_lon': 5.5}, // trop loin
      {'id': 5, 'price_count': 20, 'osm_address_country_code': 'BE', 'osm_tag_key': 'shop', 'osm_brand': 'Super U', 'osm_lat': 50.85, 'osm_lon': 4.35}, // pas dans mes enseignes
      {'id': 6, 'price_count': 1, 'osm_address_country_code': 'BE', 'osm_tag_key': 'shop', 'osm_brand': 'Delhaize', 'osm_lat': 50.85, 'osm_lon': 4.35}, // trop peu de prix
    ]});

String prix() => jsonEncode({'pages': 1, 'items': [
      {'price': 1.29, 'currency': 'EUR', 'date': '2026-12-01', 'product_code': '111', 'product': {'product_name': 'Spaghetti 500 g', 'product_quantity': '500', 'product_quantity_unit': 'g'}},
      {'price': 0.99, 'currency': 'EUR', 'date': '2026-12-02', 'product_code': '222', 'product': {'product_name': 'Lait demi-écrémé', 'product_quantity': '1000', 'product_quantity_unit': 'ml'}},
      {'price': 2.0, 'currency': 'CHF', 'date': '2026-12-02', 'product_code': '333', 'product': {'product_name': 'Autre devise'}},
      {'price': 3.0, 'currency': 'EUR', 'date': '2026-12-02', 'product_code': null, 'product_name': 'Vrac sans code'},
      {'price': 2.5, 'currency': 'EUR', 'date': '2026-12-02', 'product_code': '444', 'duplicate_of': 9, 'product': {'product_name': 'Doublon'}},
      {'price': 0, 'currency': 'EUR', 'date': '2026-12-02', 'product_code': '555', 'product': {'product_name': 'Gratuit'}},
    ]});

Future<String> faux(String url) async => url.contains('/locations') ? lieux() : prix();

void main() {
  test('prixDeReponse : ignore devise étrangère, vrac, doublons, prix nuls ; convertit les contenus', () {
    final l = prixDeReponse(prix(), 'Delhaize');
    expect(l.map((p) => p.produit), ['Spaghetti 500 g', 'Lait demi-écrémé']);
    expect(l[0].qte, 0.5);
    expect(l[0].unite, 'kg');
    expect(l[0].pu, closeTo(2.58, 0.001));
    expect(l[1].unite, 'L');
    expect(l[1].qte, 1.0);
  });
  test('magasins : le pays et le nombre de prix sont filtrés par le serveur, une seule page suffit', () async {
    final urls = <String>[];
    final m = await magasinsOpenPrices((u) async {
      urls.add(u);
      return lieux();
    }, pays: 'BE', centre: Point(50.85, 4.35), rayonKm: 20, enseignes: ['Delhaize', 'Colruyt']);
    expect(urls.length, 1);
    expect(urls.single, allOf(contains('osm_address_country_code=BE'), contains('price_count__gte=3')));
    expect(m.map((x) => x.id), [1, 2]);
  });
  test('source Open Prices : prix belges ajoutés une seule fois', () async {
    SharedPreferences.setMockInitialValues({'pays': 'Belgique', 'enseignes': ['Delhaize', 'Colruyt', 'Lidl']});
    final s = Store();
    await s.init(memoire: true);
    await s.reglerDepart(Point(50.85, 4.35));
    final src = SourceOpenPrices(dl: faux);
    final n = await src.actualiser(s);
    expect(n, 4); // 2 prix dans chacun des 2 magasins retenus (Delhaize et Colruyt)
    expect(s.prix.map((p) => p.magasin).toSet(), {'Delhaize', 'Colruyt'});
    expect(await src.actualiser(s), 0); // pas de doublon à la mise à jour suivante
    expect(s.prix.length, 4);
  });
  test('sans adresse, rien n’est cherché', () async {
    SharedPreferences.setMockInitialValues({'pays': 'Belgique', 'enseignes': ['Delhaize']});
    final s = Store();
    await s.init(memoire: true);
    expect(await SourceOpenPrices(dl: faux).actualiser(s), 0);
  });
}
