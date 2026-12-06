import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/miseajour.dart';
import 'package:panieco/reglages.dart';
import 'package:panieco/store.dart';

Future<Store> magasin() async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

Future<void> lance(WidgetTester t, Store s, ResultatVerif r) async {
  await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => verifierMajManuelle(c, s, verif: () async => r), child: const Text('go')))));
  await t.tap(find.text('go'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('à jour', (t) async {
    await lance(t, await magasin(), const ResultatVerif(null, false));
    expect(find.byKey(const Key('maj-a-jour')), findsOneWidget);
  });
  testWidgets('mise à jour proposée', (t) async {
    await lance(t, await magasin(), const ResultatVerif(VersionDispo('9.9.9', 'https://x', ''), false));
    expect(find.byKey(const Key('maj-dispo')), findsOneWidget);
    expect(find.byKey(const Key('maj-installer')), findsOneWidget);
  });
  testWidgets('impossible de vérifier', (t) async {
    await lance(t, await magasin(), const ResultatVerif(null, true));
    expect(find.byKey(const Key('maj-erreur')), findsOneWidget);
  });
  test('vérification manuelle : ignore le délai de 20 h, distingue erreur et à jour', () async {
    final s = await magasin();
    await s.prefs?.setString('maj_appli_verifiee', DateTime.now().toIso8601String());
    final json = '{"tag_name":"v9.9.9","html_url":"https://x","assets":[]}';
    final dispo = await verifierMaintenant(s, '1.0.0', depot: 'a/b', telecharger: (_) async => json);
    expect(dispo.dispo?.version, '9.9.9');
    final aJour = await verifierMaintenant(s, '9.9.9', depot: 'a/b', telecharger: (_) async => json);
    expect(aJour.dispo, isNull);
    expect(aJour.erreur, false);
    final hors = await verifierMaintenant(s, '1.0.0', depot: 'a/b', telecharger: (_) async => throw Exception('hors ligne'));
    expect(hors.erreur, true);
  });
}
