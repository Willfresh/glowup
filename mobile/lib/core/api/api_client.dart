import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_config.dart';

/// URL de l'API. Émulateur Android → machine hôte = 10.0.2.2.
/// Surcharge : `flutter run --dart-define=API_URL=https://api.glowup.tg/api/v1`.
const String kApiBaseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8010/api/v1');

/// M1 (audit du 01/12/2026) : en version publiée, le serveur n'est joint qu'en HTTPS
/// (mot de passe et jeton ne circulent jamais en clair). HTTP n'est permis qu'en développement.
bool isSafeServerUrl(String url, {required bool release}) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return false;
  return uri.scheme == 'https' || (!release && uri.scheme == 'http');
}

/// M2 : le jeton de connexion ne part que vers l'API GlowUp (même schéma, hôte et port),
/// jamais vers une adresse absolue d'un tiers passée par erreur au client HTTP.
bool sendsTokenTo(Uri request, Uri api) =>
    request.scheme == api.scheme && request.host == api.host && request.port == api.port;

/// Erreur API lisible par l'interface (message français + erreurs par champ).
class ApiException implements Exception {
  ApiException(this.message, {this.status, this.fieldErrors = const {}});

  final String message;
  final int? status;
  final Map<String, String> fieldErrors;

  /// Pas de réponse du serveur (réseau coupé, délai dépassé) : l'action a pu
  /// aboutir quand même ; c'est à l'écran de le dire (U4).
  bool get isNetwork => status == null;

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final res = error.response;
      if (res == null) {
        return ApiException('Connexion impossible. Vérifiez votre réseau et réessayez.');
      }
      final data = res.data;
      final fields = <String, String>{};
      if (data is Map && data['errors'] is Map) {
        (data['errors'] as Map).forEach((k, v) {
          if (v is List && v.isNotEmpty) fields['$k'] = '${v.first}';
        });
      }
      final msg = fields.isNotEmpty
          ? fields.values.first
          : (data is Map && data['message'] is String && (data['message'] as String).isNotEmpty)
          ? data['message'] as String
          : 'Une erreur est survenue (${res.statusCode}).';
      return ApiException(msg, status: res.statusCode, fieldErrors: fields);
    }
    return ApiException('Une erreur inattendue est survenue.');
  }

  @override
  String toString() => message;
}

/// Jeton Sanctum : stockage chiffré + copie en mémoire pour l'intercepteur.
class TokenStore {
  TokenStore(this._storage);

  static const _key = 'auth_token';
  final FlutterSecureStorage _storage;
  String? _token;

  String? get token => _token;

  Future<String?> load() async => _token = await _storage.read(key: _key);

  Future<void> save(String token) async {
    _token = token;
    await _storage.write(key: _key, value: token);
  }

  Future<void> clear() async {
    _token = null;
    await _storage.delete(key: _key);
  }
}

final tokenStoreProvider = Provider<TokenStore>((_) => TokenStore(const FlutterSecureStorage()));

final dioProvider = Provider<Dio>((ref) {
  final tokens = ref.watch(tokenStoreProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: kApiBaseUrl,
      connectTimeout: kApiConnectTimeout,
      receiveTimeout: kApiReceiveTimeout,
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = tokens.token;
        if (token != null && sendsTokenTo(options.uri, Uri.parse(kApiBaseUrl))) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ),
  );
  return dio;
});
