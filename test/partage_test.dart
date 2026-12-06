import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:panieco/store.dart';
import 'package:panieco/partage.dart';

void main() {
  test('texte de partage : par rayon, quantités, sans les articles non cochés', () async {
    SharedPreferences.setMockInitialValues({'enseignes': ['Lidl']});
    final s = Store();
    await s.init(memoire: true);
    await s.ajouter('Pommes', 'Fruits & légumes');
    await s.ajouter('Lait', 'Laitiers & œufs');
    await s.ajouter('Pâtes', 'Épicerie');
    await s.basculer(s.articles.firstWhere((a) => a.nom == 'Pâtes')); // décoché : pas dans le message
    await s.reglerArticle(s.articles.firstWhere((a) => a.nom == 'Pommes'), quantite: 2, unite: 'kg');
    final t = texteListe(s);
    expect(t, startsWith('🛒 Liste de courses (2)'));
    expect(t, contains('Fruits & légumes\n- Pommes ×2 kg'));
    expect(t, contains('- Lait'));
    expect(t, isNot(contains('Pâtes')));
    expect(lienWhatsApp('a b').toString(), 'https://wa.me/?text=a+b');
    expect(lienSms('a b').scheme, 'sms');
  });
}
