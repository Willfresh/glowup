import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/api_client.dart';

/// Audit de sécurité du 01/12/2026 (CONCEPTION §21, risques M1 et M2).
void main() {
  group('M1 : adresse du serveur', () {
    test('en version publiée, seul HTTPS est accepté', () {
      expect(isSafeServerUrl('https://api.glowup.tg/api/v1', release: true), isTrue);
      expect(isSafeServerUrl('http://api.glowup.tg/api/v1', release: true), isFalse);
      expect(isSafeServerUrl('http://10.0.2.2:8010/api/v1', release: true), isFalse);
      expect(isSafeServerUrl('ftp://api.glowup.tg', release: true), isFalse);
      expect(isSafeServerUrl('pas une adresse', release: true), isFalse);
    });

    test('en développement, HTTP local reste possible', () {
      expect(isSafeServerUrl('http://10.0.2.2:8010/api/v1', release: false), isTrue);
      expect(isSafeServerUrl('https://api.glowup.tg/api/v1', release: false), isTrue);
    });
  });

  group('M2 : le jeton ne part que vers l\'API GlowUp', () {
    final api = Uri.parse('https://api.glowup.tg/api/v1');

    test('même schéma, même hôte, même port', () {
      expect(sendsTokenTo(Uri.parse('https://api.glowup.tg/api/v1/me'), api), isTrue);
      expect(sendsTokenTo(Uri.parse('https://pirate.tg/api/v1/me'), api), isFalse);
      expect(sendsTokenTo(Uri.parse('http://api.glowup.tg/api/v1/me'), api), isFalse);
      expect(sendsTokenTo(Uri.parse('https://api.glowup.tg:8443/api/v1/me'), api), isFalse);
      expect(sendsTokenTo(Uri.parse('https://api.glowup.tg.pirate.tg/api/v1/me'), api), isFalse);
    });
  });
}
