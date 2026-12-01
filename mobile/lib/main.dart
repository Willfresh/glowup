import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/api/api_client.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme_mode.dart';
import 'features/profile/profile_plus_screens.dart';
import 'features/auth/auth_controller.dart';
import 'router.dart';

Future<void> main() async {
  // M1 : une version publiée compilée sans adresse HTTPS ne démarre pas (erreur de compilation à corriger).
  for (final url in [kApiBaseUrl, kWebUrl]) {
    if (!isSafeServerUrl(url, release: kReleaseMode)) {
      throw StateError('Adresse non sécurisée pour une version publiée : $url. '
          'Compilez avec --dart-define=API_URL=https://… et WEB_URL=https://…');
    }
  }
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  runApp(const ProviderScope(child: GlowUpApp()));
}

class GlowUpApp extends ConsumerWidget {
  const GlowUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // U2 : session terminée (déconnexion, jeton révoqué ou expiré) → accueil.
    ref.listen(authProvider, (prev, next) {
      if (!sessionEnded(prev?.valueOrNull, next.valueOrNull)) return;
      final here = appRouter.routerDelegate.currentConfiguration.uri.path;
      if (here.startsWith('/pro') || here.startsWith('/booking') || here.startsWith('/messages')) {
        appRouter.go('/home');
      }
      // Le message attend que l'accueil soit affiché (l'expiration arrive souvent pendant le splash).
      if (ref.read(authProvider.notifier).sessionExpired) ref.read(sessionNoticeProvider.notifier).state = true;
    });
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      // Mesure de fluidité : --dart-define=PERF_OVERLAY=true (graphes des temps d'image).
      showPerformanceOverlay: const bool.fromEnvironment('PERF_OVERLAY'),
      theme: buildAppTheme(),
      darkTheme: buildAppTheme(brightness: Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: appRouter,
      // Verrouillage empreinte / visage, si activé dans le profil (CONCEPTION §20).
      builder: (context, child) => AppLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
