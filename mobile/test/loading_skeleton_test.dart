import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/api_client.dart';
import 'package:glowup/core/theme/app_theme.dart';
import 'package:glowup/core/widgets/ui.dart';
import 'package:glowup/router.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Pendant que l'API répond, chaque écran montre la forme de son contenu
/// (skeleton à reflet) et non un simple loader centré : ici, aucune requête
/// n'aboutit jamais, et l'écran ne doit ni déborder ni afficher GlowLoaderCentered.
void main() {
  final fixtures = jsonDecode(File('test/fixtures/api.json').readAsStringSync()) as Map<String, dynamic>;
  final ref = fixtures['ref'] as String;

  setUpAll(() async {
    await initializeDateFormatting('fr');
    for (final (family, files) in [
      ('Poppins', ['Regular', 'Medium', 'SemiBold', 'Bold'].map((w) => 'assets/fonts/Poppins-$w.ttf')),
      ('PlayfairDisplay', ['500', '600', '700'].map((w) => 'assets/fonts/PlayfairDisplay-$w.ttf')),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(Future.value(ByteData.sublistView(File(file).readAsBytesSync())));
      }
      await loader.load();
    }
  });

  /// Dio dont aucune requête ne reçoit de réponse : l'écran reste en chargement.
  Dio pendingDio() {
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {}));
    return dio;
  }

  final client = {
    '/salon/maison-akossiwa',
    '/bookings',
    '/booking/$ref',
    '/booking/$ref/success',
    '/messages',
    '/messages/1',
    '/notifications',
    '/salon/maison-akossiwa/boutique',
    '/product/1',
    '/orders',
    '/profile/addresses',
  };
  final pro = {
    '/pro/agenda',
    '/pro/stats',
    '/pro/reviews',
    '/pro/services',
    '/pro/salon',
    '/pro/products',
    '/pro/orders',
    '/pro/messages',
    '/pro/hours',
  };

  Future<void> check(WidgetTester tester, String route, {required bool isPro}) async {
    final user = ((isPro ? (fixtures['pro'] as Map)['/me'] : fixtures['/me']) as Map)['body']['data'];
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 't',
      'auth_user': jsonEncode(user),
      'onboarding_done': '1',
      'search_area': jsonEncode({'mode': 'city', 'name': 'Lomé', 'slug': 'lome'}),
    });
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (e) => errors.add(e.exceptionAsString().split('\n').first);
    appRouter.go(route);
    try {
      for (final (size, scale) in [(const Size(320, 640), 1.6), (const Size(390, 844), 1.0)]) {
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [dioProvider.overrideWithValue(pendingDio())],
            child: MaterialApp.router(
              theme: buildAppTheme(),
              routerConfig: appRouter,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(find.byType(GlowLoaderCentered), findsNothing, reason: '$route : loader centré au lieu d\'un skeleton');
        expect(find.byType(GlowSkeleton), findsWidgets, reason: '$route : aucun skeleton pendant le chargement');
        expect(find.bySemanticsLabel('Chargement'), findsWidgets, reason: '$route : skeleton non annoncé');
      }
    } finally {
      FlutterError.onError = previous;
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
    tester.view.reset();
    expect(errors, isEmpty, reason: errors.toSet().join('\n'));
  }

  for (final r in client) {
    testWidgets('cliente $r', (t) => check(t, r, isPro: false));
  }
  for (final r in pro) {
    testWidgets('salon $r', (t) => check(t, r, isPro: true));
  }
}
