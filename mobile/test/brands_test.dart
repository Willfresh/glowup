import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Mobile money : T-Money s'appelle Mixx et Togocom s'appelle Yas (changement de marque de 2024).
void main() {
  test("aucun texte de l'appli n'utilise encore T-Money ou Togocom", () {
    final old = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => RegExp(r'T-Money|Togocom').hasMatch(f.readAsStringSync()))
        .map((f) => f.path)
        .toList();
    expect(old, isEmpty);
  });
}
