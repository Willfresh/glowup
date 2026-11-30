import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';
import 'package:glowup/features/auth/auth_controller.dart';

/// Où arriver après la connexion.
void main() {
  const client = AppUser(id: 1, name: 'Ama', role: 'client');
  const salon = AppUser(id: 2, name: 'Akossiwa', role: 'salon');

  test('la cliente revient là où elle était, prestation comprise', () {
    expect(afterLogin('/salon/maison-akossiwa?service=4', client), '/salon/maison-akossiwa?service=4');
    expect(afterLogin(null, client), '/home');
  });

  test('un salon arrive dans son agenda, sauf s\'il venait de son espace', () {
    expect(afterLogin('/profile', salon), '/pro/agenda');
    expect(afterLogin(null, salon), '/pro/agenda');
    expect(afterLogin('/pro/services', salon), '/pro/services');
  });

  test('le lien de connexion garde la page et ses paramètres', () {
    expect(loginPath('/salon/maison-akossiwa?service=4'), '/login?from=%2Fsalon%2Fmaison-akossiwa%3Fservice%3D4');
  });

  test("U2 : session terminée côté serveur → retour à l'accueil", () {
    expect(sessionEnded(salon, null), isTrue);
    expect(sessionEnded(client, null), isTrue);
    expect(sessionEnded(null, null), isFalse); // visiteuse depuis le début
    expect(sessionEnded(null, client), isFalse); // connexion
    expect(sessionEnded(client, client), isFalse);
  });
}
