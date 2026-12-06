import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/miseajour.dart';

const _rel = '{"tag_name":"v1.4.0","html_url":"https://github.com/x/y/releases/tag/v1.4.0","body":"Notes","assets":[{"name":"Panieco-v1.4.apk","browser_download_url":"https://dl/apk"},{"name":"Panieco-v1.4-windows.zip","browser_download_url":"https://dl/zip"}]}';

void main() {
  test('comparaison numérique', () {
    expect(comparerVersions('1.10.0', '1.9.2'), 1);
    expect(comparerVersions('v1.3.0', '1.3.0+3'), 0);
    expect(comparerVersions('1.2.9', '1.3.0'), -1);
  });
  test('choix du fichier selon la plateforme', () {
    expect(lireRelease(_rel, '1.3.0', 'android')!.lien, 'https://dl/apk');
    expect(lireRelease(_rel, '1.3.0', 'windows')!.lien, 'https://dl/zip');
    expect(lireRelease(_rel, '1.4.0', 'android'), isNull);
  });
  test('JSON invalide ou sans tag', () {
    expect(lireRelease('{}', '1.3.0', 'android'), isNull);
    expect(lireRelease('[]', '1.3.0', 'android'), isNull);
  });
}
