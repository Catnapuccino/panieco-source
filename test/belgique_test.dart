import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/sources/aldi.dart';
import 'package:panieco/sources/lidl.dart';
import 'package:panieco/sources/offre.dart';

// Extraits réels (simplifiés) des pages publiques lidl.be et aldi.be du 07/12/2026.
const pageLidlBE = r'''<html><body><a href="https://www.lidl.be/c/fr-BE/actions-cette-semaine/a10082242">x</a><a href="/c/fr-BE/promotions-cette-semaine/a10082242">y</a><a href="/c/fr-BE/deals-week-end/a10077355">z</a><div data-grid-data="{&quot;productId&quot;: 10033850, &quot;fullTitle&quot;: &quot;Champignons moyens&quot;, &quot;title&quot;: &quot;Champignons moyens&quot;, &quot;store&quot;: true, &quot;storeEndDate&quot;: 1797116399, &quot;price&quot;: {&quot;price&quot;: 1.69, &quot;hasVat&quot;: false, &quot;hasStar&quot;: false, &quot;oldPrice&quot;: 0, &quot;basePrice&quot;: {&quot;text&quot;: &quot;500 g - 3,38 EUR/kg&quot;, &quot;prefix&quot;: false}, &quot;priceTheme&quot;: &quot;white_red&quot;, &quot;currencyCode&quot;: &quot;EUR&quot;, &quot;currencySymbol&quot;: &quot;€&quot;, &quot;variantsHaveDifferentPrices&quot;: false}, &quot;keyfacts&quot;: {&quot;analyticsCategory&quot;: &quot;Fruits &amp; légumes&quot;}}"></div><div data-grid-data="{&quot;productId&quot;: 10033475, &quot;fullTitle&quot;: &quot;Oranges de table&quot;, &quot;title&quot;: &quot;Oranges de table&quot;, &quot;store&quot;: true, &quot;storeEndDate&quot;: 1797116399, &quot;price&quot;: {&quot;hasVat&quot;: false, &quot;hasStar&quot;: false, &quot;currencyCode&quot;: &quot;EUR&quot;, &quot;currencySymbol&quot;: &quot;€&quot;, &quot;variantsHaveDifferentPrices&quot;: false}, &quot;keyfacts&quot;: {&quot;analyticsCategory&quot;: &quot;Fruits &amp; légumes&quot;}}"></div><div data-grid-data="{&quot;productId&quot;: 10033856, &quot;fullTitle&quot;: &quot;Tomates cerises en grappe XXL&quot;, &quot;title&quot;: &quot;Tomates cerises en grappe XXL&quot;, &quot;store&quot;: true, &quot;storeEndDate&quot;: 1797116399, &quot;price&quot;: {&quot;price&quot;: 1.75, &quot;hasVat&quot;: false, &quot;hasStar&quot;: false, &quot;discount&quot;: {&quot;showFrom&quot;: false, &quot;showUpTo&quot;: false, &quot;deletedPrice&quot;: 3.49, &quot;showDiscount&quot;: true, &quot;showPercentage&quot;: true, &quot;bargainHintText&quot;: &quot;Méga bon plan&quot;, &quot;discountHasStar&quot;: false, &quot;hideBargainHint&quot;: false, &quot;absoluteDiscount&quot;: 1.74, &quot;bargainHintEnabled&quot;: false, &quot;percentageDiscount&quot;: 49, &quot;fromRecommendedPrice&quot;: false}, &quot;oldPrice&quot;: 3.49, &quot;basePrice&quot;: {&quot;text&quot;: &quot;650 g - 2,69 EUR/kg&quot;, &quot;prefix&quot;: false}, &quot;priceTheme&quot;: &quot;white_red&quot;, &quot;currencyCode&quot;: &quot;EUR&quot;, &quot;currencySymbol&quot;: &quot;€&quot;, &quot;variantsHaveDifferentPrices&quot;: false}, &quot;keyfacts&quot;: {&quot;analyticsCategory&quot;: &quot;Fruits &amp; légumes&quot;}}"></div><div data-grid-data="{&quot;productId&quot;: 10033916, &quot;fullTitle&quot;: &quot;CHUPA CHUPS, FRUITTELLA Bonbons&quot;, &quot;title&quot;: &quot;Bonbons&quot;, &quot;store&quot;: true, &quot;storeEndDate&quot;: 1797116399, &quot;price&quot;: {&quot;price&quot;: 2.69, &quot;hasVat&quot;: false, &quot;hasStar&quot;: false, &quot;discount&quot;: {&quot;showFrom&quot;: false, &quot;showUpTo&quot;: false, &quot;deletedPrice&quot;: 5.38, &quot;discountText&quot;: &quot;1 + 1 GRATUIT&quot;, &quot;showDiscount&quot;: true, &quot;showPercentage&quot;: true, &quot;bargainHintText&quot;: &quot;Méga bon plan&quot;, &quot;discountHasStar&quot;: false, &quot;hideBargainHint&quot;: false, &quot;absoluteDiscount&quot;: 2.69, &quot;bargainHintEnabled&quot;: false, &quot;percentageDiscount&quot;: 50, &quot;fromRecommendedPrice&quot;: false}, &quot;oldPrice&quot;: 5.38, &quot;basePrice&quot;: {&quot;text&quot;: &quot;2 x 120 g&quot;, &quot;prefix&quot;: false}, &quot;priceTheme&quot;: &quot;white_red&quot;, &quot;currencyCode&quot;: &quot;EUR&quot;, &quot;currencySymbol&quot;: &quot;€&quot;, &quot;variantsHaveDifferentPrices&quot;: false}, &quot;keyfacts&quot;: {&quot;analyticsCategory&quot;: &quot;Promo&quot;}}"></div><div data-grid-data="{&quot;productId&quot;: 10033936, &quot;fullTitle&quot;: &quot;Bitter*&quot;, &quot;title&quot;: &quot;Bitter*&quot;, &quot;store&quot;: false, &quot;storeEndDate&quot;: 1797375599, &quot;price&quot;: {&quot;price&quot;: 17.89, &quot;hasVat&quot;: false, &quot;hasStar&quot;: false, &quot;discount&quot;: {&quot;showFrom&quot;: false, &quot;showUpTo&quot;: false, &quot;deletedPrice&quot;: 19.39, &quot;discountText&quot;: &quot;-1,5 &quot;, &quot;showDiscount&quot;: true, &quot;showPercentage&quot;: false, &quot;bargainHintText&quot;: &quot;Méga bon plan&quot;, &quot;discountHasStar&quot;: false, &quot;hideBargainHint&quot;: false, &quot;absoluteDiscount&quot;: 1.5, &quot;bargainHintEnabled&quot;: false, &quot;percentageDiscount&quot;: 7, &quot;fromRecommendedPrice&quot;: false}, &quot;oldPrice&quot;: 19.39, &quot;basePrice&quot;: {&quot;text&quot;: &quot;70 cl - 25,56 EUR/l&quot;, &quot;prefix&quot;: false}, &quot;priceTheme&quot;: &quot;white_red&quot;, &quot;currencyCode&quot;: &quot;EUR&quot;, &quot;currencySymbol&quot;: &quot;€&quot;, &quot;variantsHaveDifferentPrices&quot;: false}, &quot;keyfacts&quot;: {&quot;analyticsCategory&quot;: &quot;Promo&quot;}}"></div><div data-grid-data="{&quot;productId&quot;: 10033998, &quot;fullTitle&quot;: &quot;Mini-poinsettia&quot;, &quot;title&quot;: &quot;Mini-poinsettia&quot;, &quot;store&quot;: false, &quot;storeEndDate&quot;: 1797375599, &quot;price&quot;: {&quot;price&quot;: 0.99, &quot;hasVat&quot;: false, &quot;hasStar&quot;: false, &quot;oldPrice&quot;: 0, &quot;basePrice&quot;: {&quot;text&quot;: &quot;la pièce&quot;, &quot;prefix&quot;: false}, &quot;priceTheme&quot;: &quot;white_red&quot;, &quot;currencyCode&quot;: &quot;EUR&quot;, &quot;currencySymbol&quot;: &quot;€&quot;, &quot;variantsHaveDifferentPrices&quot;: false}, &quot;keyfacts&quot;: {&quot;analyticsCategory&quot;: &quot;Fleurs &amp; plantes&quot;}}"></div></body></html>''';
const pageAldiBE = r'''<html><body><script id="__NEXT_DATA__" type="application/json">{"props": {"apiData": "[[\"OFFER_x\", {\"res\": {\"algoliaDataMap\": {\"0\": {\"name\": \"Couque aux noix de pécan\", \"brandName\": null, \"salesUnit\": \"2 pcs\", \"currentPrice\": {\"priceValue\": 1.4, \"strikePrice\": {\"strikePriceValue\": 1.7}, \"priceTagLabels\": {\"promoText1\": \"2 pour\"}, \"validFrom\": 1796598000, \"validUntil\": 1797116400}, \"shortDescription\": null}}}}]]"}}</script></body></html>''';

void main() {
  final auj = DateTime(2026, 12, 8);
  test('Lidl Belgique : offres en magasin cette semaine, avec prix, dates et paquet', () {
    final o = [for (final a in articlesLidl(pageLidlBE)) offreLidlBE(a, aujourdhui: auj)].whereType<Offre>().toList();
    final noms = o.map((x) => x.libelle).toList();
    final c = o.firstWhere((x) => x.libelle == 'Champignons moyens');
    expect(c.prix, 1.69);
    expect(c.paquet, '500 g - 3,38 EUR/kg');
    expect(c.fin, DateTime(2026, 12, 12));
    expect(noms, isNot(contains('Oranges de table'))); // pas de prix affiché
    expect(noms, isNot(contains('CHUPA CHUPS, FRUITTELLA Bonbons'))); // lot de plusieurs produits
    expect(o.length, 2); // champignons et tomates : ni à venir, ni fleurs, ni sans prix, ni lot
  });
  test('Lidl Belgique : une offre terminée ou à venir est ignorée', () {
    final a = articlesLidl(pageLidlBE).firstWhere((x) => x['fullTitle'] == 'Champignons moyens');
    expect(offreLidlBE(a, aujourdhui: DateTime(2026, 12, 20)), isNull);
    expect(offreLidlBE({...a, 'store': false}, aujourdhui: auj), isNull);
  });
  test('Lidl Belgique : accueil puis une seule lecture par page d’offres', () async {
    final vus = <String>[];
    final o = await offresLidlBE(dl: (u) async {
      vus.add(u);
      return pageLidlBE;
    });
    expect(vus.where((u) => u.contains('a10082242')).length, 1);
    expect(vus.any((u) => u.contains('deals-week-end')), true);
    expect(o, isNotEmpty);
  });
  test('Aldi Belgique : même format de page que la France, adresse belge', () async {
    final urls = <String>[];
    final o = await offresAldi(belgique: true, dl: (u) async {
      urls.add(u);
      return pageAldiBE;
    });
    expect(urls.single, 'https://www.aldi.be/fr/offres.html');
    expect(o.map((x) => x.libelle), contains('Couque aux noix de pécan'));
  });
}
