import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/api_client.dart';
import 'package:glowup/features/auth/auth_controller.dart';

/// Démarrage rapide et hors ligne (docs/CONCEPTION.md §15, risques U1 et U2).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const user = {'id': 3, 'name': 'Akossiwa Ahadji', 'role': 'salon', 'phone': '+22890000002'};

  /// Dio dont chaque requête `/me` répond par [reply] (ou échoue sans réseau si `null`).
  Dio fakeDio(Response<dynamic> Function(RequestOptions o)? reply, {List<String>? calls}) {
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          calls?.add(o.path);
          if (reply == null) {
            h.reject(DioException(requestOptions: o, type: DioExceptionType.connectionError));
          } else {
            final r = reply(o);
            (r.statusCode ?? 200) >= 400
                ? h.reject(DioException(requestOptions: o, response: r, type: DioExceptionType.badResponse))
                : h.resolve(r);
          }
        },
      ),
    );
    return dio;
  }

  ProviderContainer container(Dio dio) {
    final c = ProviderContainer(overrides: [dioProvider.overrideWithValue(dio)]);
    addTearDown(c.dispose);
    return c;
  }

  test('U1 : profil mémorisé → ouverture immédiate, même sans réseau', () async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't', 'auth_user': jsonEncode(user)});
    final c = container(fakeDio(null));

    final u = await c.read(authProvider.future);
    expect(u?.name, 'Akossiwa Ahadji');
    expect(u?.isSalon, isTrue); // un salon hors ligne reste un salon
    await Future<void>.delayed(Duration.zero);
    expect(c.read(authProvider).valueOrNull?.id, 3); // l'échec réseau ne déconnecte pas
  });

  test('U2 : jeton révoqué → déconnexion après la vérification en arrière-plan', () async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't', 'auth_user': jsonEncode(user)});
    final c = container(fakeDio((o) => Response(requestOptions: o, statusCode: 401, data: {'message': 'Unauthenticated.'})));

    expect((await c.read(authProvider.future))?.id, 3);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(authProvider).valueOrNull, isNull);
    expect(await const FlutterSecureStorage().read(key: 'auth_user'), isNull);
    expect(await const FlutterSecureStorage().read(key: 'auth_token'), isNull);
  });

  test('sans profil mémorisé : on le demande au serveur puis on le garde', () async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't'});
    final calls = <String>[];
    final c = container(
      fakeDio((o) => Response(requestOptions: o, statusCode: 200, data: {'data': user}), calls: calls),
    );

    expect((await c.read(authProvider.future))?.name, 'Akossiwa Ahadji');
    expect(calls, ['/me']);
    expect(jsonDecode((await const FlutterSecureStorage().read(key: 'auth_user'))!)['id'], 3);
  });

  test('profil mis à jour en arrière-plan quand le serveur répond', () async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't', 'auth_user': jsonEncode(user)});
    final c = container(
      fakeDio((o) => Response(requestOptions: o, statusCode: 200, data: {'data': {...user, 'name': 'Akossiwa A.'}})),
    );

    expect((await c.read(authProvider.future))?.name, 'Akossiwa Ahadji');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(authProvider).valueOrNull?.name, 'Akossiwa A.');
  });
}
