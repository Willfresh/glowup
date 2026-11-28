import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';

/// Session : `null` = visiteur (la navigation publique reste possible).
class AuthController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    final tokens = ref.read(tokenStoreProvider);
    if (await tokens.load() == null) return null;
    try {
      final res = await ref.read(dioProvider).get('/me');
      return AppUser.fromJson(res.data['data'] as Map<String, dynamic>);
    } catch (e) {
      final err = ApiException.from(e);
      // Jeton expiré ou révoqué : on repart en visiteur. Hors ligne : on garde le jeton.
      if (err.status == 401) await tokens.clear();
      return null;
    }
  }

  Future<void> login(String login, String password) =>
      _authenticate('/auth/login', {'login': login.trim(), 'password': password, 'device_name': 'mobile'});

  Future<void> register({
    required String name,
    required String phone,
    String? email,
    required String password,
    bool professional = false,
  }) => _authenticate('/auth/register', {
    'name': name.trim(),
    'phone': phone.trim(),
    if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    'password': password,
    'account_type': professional ? 'salon' : 'client',
    'device_name': 'mobile',
  });

  Future<void> logout() async {
    try {
      await ref.read(dioProvider).post('/auth/logout');
    } catch (_) {
      // Déconnexion locale même si le serveur est injoignable.
    }
    await ref.read(tokenStoreProvider).clear();
    state = const AsyncData(null);
  }

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    try {
      final res = await ref.read(dioProvider).post(path, data: body);
      final data = res.data['data'] as Map<String, dynamic>;
      await ref.read(tokenStoreProvider).save('${data['token']}');
      state = AsyncData(AppUser.fromJson(data['user'] as Map<String, dynamic>));
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}

final authProvider = AsyncNotifierProvider<AuthController, AppUser?>(AuthController.new);

/// Page d'accueil selon le compte : l'agenda pour un salon, l'accueil sinon.
String homeFor(AppUser? user) => user != null && user.isSalon ? '/pro/agenda' : '/home';
