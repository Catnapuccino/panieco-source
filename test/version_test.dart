import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:panieco/reglages.dart';

void main() {
  test('la version de secours correspond au pubspec (rien à oublier)', () {
    final l = File('pubspec.yaml').readAsLinesSync().firstWhere((x) => x.startsWith('version:'));
    expect(l.split(':')[1].trim().split('+')[0], versionApp);
  });
}
