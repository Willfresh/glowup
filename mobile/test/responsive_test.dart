import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/api_client.dart';
import 'package:glowup/core/theme/app_theme.dart';
import 'package:glowup/core/widgets/pill_button.dart';
import 'package:glowup/router.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Affichage sur petits écrans et texte agrandi : chaque écran principal est
/// affiché avec de vraies réponses de l'API (test/fixtures/api.json, images
/// retirées) et le test échoue au moindre débordement (bandes jaunes et noires).
void main() {
  final fixtures = jsonDecode(File('test/fixtures/api.json').readAsStringSync()) as Map<String, dynamic>;
  final ref = fixtures['ref'] as String;

  setUpAll(() async {
    await initializeDateFormatting('fr');
    // Vraies polices : la police de test par défaut, bien plus large, signalerait de faux débordements.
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

  /// Réponse enregistrée pour [path] (sans paramètres), sinon une liste vide.
  Map<String, dynamic> reply(String path, {required bool pro}) {
    final table = pro ? fixtures['pro'] as Map<String, dynamic> : fixtures;
    path = path.replaceFirst(ref, 'REF');
    if (pro && path == '/pro/bookings') {
      return (table.entries.firstWhere((e) => e.key.startsWith('/pro/bookings')).value as Map)['body'];
    }
    final hit = table[path] as Map<String, dynamic>?;
    if (hit != null && hit['status'] == 200) return hit['body'] as Map<String, dynamic>;
    return {'data': <Object>[]};
  }

  Dio fakeDio({required bool pro}) {
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) => h.resolve(
          Response(
            requestOptions: o,
            statusCode: 200,
            data: reply(o.path, pro: pro),
          ),
        ),
      ),
    );
    return dio;
  }

  const sizes = [Size(320, 640), Size(360, 720)];
  const scales = [1.0, 1.3, 1.6];

  final client = {
    '/home',
    '/explore',
    '/salon/maison-akossiwa',
    '/bookings',
    '/booking/$ref',
    '/messages',
    '/messages/1',
    '/profile',
    '/profile/edit',
    '/profile/delete',
    '/profile/notifications',
    '/profile/password',
    '/profile/payment',
    '/profile/beauty',
    '/profile/addresses',
    '/profile/help',
    '/favorites',
    '/notifications',
    '/login',
    '/register',
    '/location',
    // Boutique (CONCEPTION §18)
    '/salon/maison-akossiwa/boutique',
    '/product/1',
    '/salon/maison-akossiwa/commande',
    '/orders',
    '/orders/GCDEMO01',
  };
  final pro = {
    '/pro/products',
    '/pro/orders',
    '/pro/orders/GCDEMO01',
    '/pro/agenda',
    '/pro/messages',
    '/pro/messages/1',
    '/pro/services',
    '/pro/stats',
    '/pro/salon',
    '/pro/reviews',
    '/pro/quick-replies',
    '/pro/hours',
    '/pro/salon/edit',
  };

  Future<void> check(WidgetTester tester, String route, {required bool isPro}) async {
    final user = ((isPro ? (fixtures['pro'] as Map)['/me'] : fixtures['/me']) as Map)['body']['data'];
    final failures = <String>[];
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 't',
      'auth_user': jsonEncode(user),
      'onboarding_done': '1',
      'search_area': jsonEncode({'mode': 'city', 'name': 'Lomé', 'slug': 'lome'}),
    });
    // Une seule appli par écran : seuls la taille et le texte changent ensuite (le routeur
    // est global ; deux arbres successifs se disputeraient ses clés de navigation).
    final textScale = ValueNotifier<double>(1);
    appRouter.go(route);
    for (final size in sizes) {
      for (final scale in scales) {
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        textScale.value = scale;
        final previous = FlutterError.onError;
        // Chaque débordement est décrit par les textes de la ligne fautive, pour savoir où corriger.
        FlutterError.onError = (e) {
          final texts = <String>[];
          for (final d in e.informationCollector?.call() ?? const <DiagnosticsNode>[]) {
            if (d is! DiagnosticsDebugCreator) continue;
            void visit(Element el) {
              final w = el.widget;
              if (w is RichText) texts.add(w.text.toPlainText());
              el.visitChildren(visit);
            }

            (d.value as DebugCreator).element.visitChildren(visit);
          }
          failures.add(
            '${size.width.toInt()}×${size.height.toInt()} ×$scale : '
            '${e.exceptionAsString().split('\n').first} [${texts.where((t) => t.trim().isNotEmpty).join(' / ')}]',
          );
        };
        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [dioProvider.overrideWithValue(fakeDio(pro: isPro))],
              child: MaterialApp.router(
                theme: buildAppTheme(),
                routerConfig: appRouter,
                builder: (context, child) => ValueListenableBuilder<double>(
                  valueListenable: textScale,
                  builder: (context, s, _) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(s)),
                    child: child!,
                  ),
                ),
              ),
            ),
          );
          // Haut de page d'abord, puis bas de page.
          for (final s in find.byType(Scrollable).evaluate().take(3).toList()) {
            final st = (s as StatefulElement).state as ScrollableState;
            if (st.position.hasContentDimensions) st.position.jumpTo(0);
          }
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
          // Bas de page aussi : on fait défiler les listes.
          for (final s in find.byType(Scrollable).evaluate().take(3).toList()) {
            final st = (s as StatefulElement).state as ScrollableState;
            if (st.position.hasContentDimensions) st.position.jumpTo(st.position.maxScrollExtent);
          }
          await tester.pump(const Duration(milliseconds: 250));
          // Bouton étiré (ce n'est pas un débordement, mais ça se voit) : 2 lignes de libellé au plus.
          for (final b in find.byType(PillButton).evaluate()) {
            final h = tester.getSize(find.byWidget(b.widget)).height;
            if (h > 120) failures.add('${size.width.toInt()}×${size.height.toInt()} ×$scale : bouton haut de ${h.round()} px');
          }
        } finally {
          FlutterError.onError = previous;
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31)); // minuteries (non-lus toutes les 30 s)
    tester.view.reset();
    if (failures.isNotEmpty) {
      File(
        'build/responsive_report.txt',
      ).writeAsStringSync('\n## $route\n${failures.toSet().join('\n')}\n', mode: FileMode.append);
    }
    expect(failures, isEmpty, reason: failures.toSet().join('\n'));
  }

  for (final r in client) {
    testWidgets('cliente $r', (t) => check(t, r, isPro: false));
  }
  for (final r in pro) {
    testWidgets('salon $r', (t) => check(t, r, isPro: true));
  }
}
