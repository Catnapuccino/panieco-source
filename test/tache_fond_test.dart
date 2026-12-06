import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/demarrage.dart';
import 'package:panieco/store.dart';
import 'package:panieco/tache_fond.dart';

Future<Store> magasin([Map<String, Object> p = const {}]) async {
  SharedPreferences.setMockInitialValues({'enseignes': ['Lidl'], ...p});
  final s = Store();
  await s.init(memoire: true);
  return s;
}

const release = '{"tag_name":"v9.9.9","html_url":"https://x","assets":[]}';

void main() {
  test('nouvelle version : une seule notification par version', () async {
    final s = await magasin({'maj_auto': false});
    final vues = <String>[];
    Future<bool> n(String t, String x) async {
      vues.add(t);
      return true;
    }
    expect(await executerTacheFond(s, n, sources: const <Source>[], telecharger: (_) async => release, version: '1.0.0'), 1);
    s.prefs?.remove('maj_appli_verifiee');
    expect(await executerTacheFond(s, n, sources: const <Source>[], telecharger: (_) async => release, version: '1.0.0'), 0);
    expect(vues, ['Nouvelle version de Panieco']);
  });
  test('à jour : aucune notification', () async {
    final s = await magasin({'maj_auto': false});
    expect(await executerTacheFond(s, (t, x) async => true, sources: const <Source>[], telecharger: (_) async => release, version: '9.9.9'), 0);
  });
  test('notification refusée : on réessaiera', () async {
    final s = await magasin({'maj_auto': false});
    expect(await executerTacheFond(s, (t, x) async => false, sources: const <Source>[], telecharger: (_) async => release, version: '1.0.0'), 0);
    expect(s.prefs?.getString('maj_notifiee'), isNull);
  });
  test('réglage : activé par défaut, coupable', () async {
    final s = await magasin();
    expect(s.fondActif, true);
    await s.reglerFond(false);
    expect(s.fondActif, false);
  });
}
