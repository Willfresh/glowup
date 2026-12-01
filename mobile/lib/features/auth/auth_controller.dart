import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';

/// Dernier profil connu, gardé sur le téléphone (U1) : l'appli s'ouvre tout de
/// suite, même hors ligne, puis se met à jour quand le serveur répond.
class UserCache {
  const UserCache(this._storage);

  static const _key = 'auth_user';
  final FlutterSecureStorage _storage;

  Future<AppUser?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      return raw == null ? null : AppUser.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  Future<void> write(AppUser user) => _storage.write(key: _key, value: jsonEncode(user.toJson()));
  Future<void> clear() => _storage.delete(key: _key);
}

final userCacheProvider = Provider<UserCache>((_) => const UserCache(FlutterSecureStorage()));

/// Session : `null` = visiteur (la navigation publique reste possible).
class AuthController extends AsyncNotifier<AppUser?> {
  /// Vrai quand la session vient d'être refusée par le serveur (et pas d'une déconnexion volontaire).
  bool sessionExpired = false;

  @override
  Future<AppUser?> build() async {
    final tokens = ref.read(tokenStoreProvider);
    if (await tokens.load() == null) return null;
    final cached = await ref.read(userCacheProvider).read();
    if (cached != null) {
      // U1 : pas d'attente réseau au démarrage ; vérification en arrière-plan.
      Future(_refresh);
      return cached;
    }
    return _fetchMe();
  }

  /// Profil à jour depuis le serveur. Jeton révoqué (401) : visiteur (U2).
  /// Hors ligne : on garde le jeton (et le profil mémorisé s'il existe).
  Future<AppUser?> _fetchMe() async {
    try {
      final res = await ref.read(dioProvider).get('/me');
      final user = AppUser.fromJson(res.data['data'] as Map<String, dynamic>);
      await ref.read(userCacheProvider).write(user);
      return user;
    } catch (e) {
      if (ApiException.from(e).status == 401) await _forget();
      return null;
    }
  }

  Future<void> _refresh() async {
    try {
      final res = await ref.read(dioProvider).get('/me');
      final user = AppUser.fromJson(res.data['data'] as Map<String, dynamic>);
      await ref.read(userCacheProvider).write(user);
      state = AsyncData(user);
    } catch (e) {
      if (ApiException.from(e).status == 401) {
        await _forget();
        sessionExpired = true;
        state = const AsyncData(null);
      }
    }
  }

  Future<void> _forget() async {
    await ref.read(tokenStoreProvider).clear();
    await ref.read(userCacheProvider).clear();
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

  /// Modifie nom, téléphone, e-mail. Changer un identifiant demande le mot de
  /// passe actuel (P1) ; l'API refuse de retirer les deux (P2).
  Future<void> updateProfile({required String name, String? phone, String? email, String? currentPassword}) async {
    try {
      final res = await ref
          .read(dioProvider)
          .patch(
            '/me',
            data: {
              'name': name.trim(),
              'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
              'email': (email ?? '').trim().isEmpty ? null : email!.trim(),
              if (currentPassword != null && currentPassword.isNotEmpty) 'current_password': currentPassword,
            },
          );
      final user = AppUser.fromJson((res.data['data'] as Map).cast<String, dynamic>());
      await ref.read(userCacheProvider).write(user);
      state = AsyncData(user);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Profil haut de gamme (§20) : préférences, profil beauté, mobile money…
  Future<void> patchMe(Map<String, dynamic> data) async {
    try {
      final res = await ref.read(dioProvider).patch('/me', data: data);
      await _setUser(res.data['data']);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Photo de profil (envoyée réduite par l'appli).
  Future<void> uploadPhoto(String filePath) async {
    try {
      final res = await ref
          .read(dioProvider)
          .post('/me/photo', data: FormData.fromMap({'image': await MultipartFile.fromFile(filePath)}));
      await _setUser(res.data['data']);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<void> removePhoto() async {
    try {
      final res = await ref.read(dioProvider).delete('/me/photo');
      await _setUser(res.data['data']);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Changer son mot de passe : l'actuel est exigé, les autres appareils sont déconnectés (H8).
  Future<void> changePassword(String current, String next) async {
    try {
      await ref
          .read(dioProvider)
          .post('/me/password', data: {'current_password': current, 'password': next, 'password_confirmation': next});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<void> _setUser(Object? data) async {
    final user = AppUser.fromJson((data as Map).cast<String, dynamic>());
    await ref.read(userCacheProvider).write(user);
    state = AsyncData(user);
  }

  /// Supprimer son compte (CONCEPTION §17) : mot de passe exigé (D1) ; l'API
  /// refuse s'il reste un RDV à venir ou un remboursement (D2, D3).
  Future<void> deleteAccount(String password) async {
    try {
      await ref.read(dioProvider).delete('/me', data: {'password': password});
    } catch (e) {
      throw ApiException.from(e);
    }
    await _forget();
    sessionExpired = false;
    state = const AsyncData(null);
  }

  Future<void> logout() async {
    try {
      await ref.read(dioProvider).post('/auth/logout');
    } catch (_) {
      // Déconnexion locale même si le serveur est injoignable.
    }
    await _forget();
    state = const AsyncData(null);
  }

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    try {
      final res = await ref.read(dioProvider).post(path, data: body);
      final data = res.data['data'] as Map<String, dynamic>;
      await ref.read(tokenStoreProvider).save('${data['token']}');
      final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
      await ref.read(userCacheProvider).write(user);
      sessionExpired = false;
      state = AsyncData(user);
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}

/// Message « session expirée » à montrer dès que l'accueil est à l'écran (U2).
final sessionNoticeProvider = StateProvider<bool>((_) => false);

final authProvider = AsyncNotifierProvider<AuthController, AppUser?>(AuthController.new);

/// Page d'accueil selon le compte : l'agenda pour un salon, l'accueil sinon.
String homeFor(AppUser? user) => user != null && user.isSalon ? '/pro/agenda' : '/home';

/// Après connexion : retour à la page d'origine (avec ses paramètres, ex. la
/// prestation choisie). Un salon va dans son espace, sauf s'il en venait.
String afterLogin(String? from, AppUser? user) {
  if (user != null && user.isSalon && (from == null || !from.startsWith('/pro/'))) return '/pro/agenda';
  return from ?? homeFor(user);
}

/// La session vient de se terminer (déconnexion, ou jeton refusé par le serveur, U2) :
/// l'appli doit quitter les écrans réservés aux comptes.
bool sessionEnded(AppUser? before, AppUser? after) => before != null && after == null;

/// Lien vers la connexion qui ramène à [from] (encodé : `?` et `&` survivent).
String loginPath(String from) => '/login?from=${Uri.encodeComponent(from)}';
