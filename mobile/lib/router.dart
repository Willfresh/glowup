import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'core/api/pro_models.dart';
import 'core/widgets/ui.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/bookings/booking_success_screen.dart';
import 'features/bookings/bookings_screen.dart';
import 'features/bookings/checkout_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/design_preview/palette_preview_screen.dart';
import 'features/home/home_screen.dart';
import 'features/notifications/notifications.dart';
import 'features/location/area_chooser.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/pro/agenda_screen.dart';
import 'features/pro/pro_repository.dart';
import 'features/pro/reviews_screen.dart';
import 'features/pro/salon_screens.dart';
import 'features/pro/services_screen.dart';
import 'features/pro/stats_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/salons/salon_detail_screen.dart';
import 'features/splash/splash_screen.dart';

/// Navigation : visiteurs autorisés partout (découverte), la connexion est
/// demandée au moment de réserver ou dans les onglets personnels.
final appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
    GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
    GoRoute(path: '/location', builder: (_, _) => const LocationChoiceScreen()),
    GoRoute(path: '/design', builder: (_, _) => const PalettePreviewScreen()), // planche de la charte
    GoRoute(
      path: '/login',
      builder: (_, s) => LoginScreen(from: s.uri.queryParameters['from']),
    ),
    GoRoute(
      path: '/register',
      builder: (_, s) => RegisterScreen(from: s.uri.queryParameters['from']),
    ),
    GoRoute(
      path: '/salon/:slug',
      builder: (_, s) => SalonDetailScreen(
        slug: s.pathParameters['slug']!,
        serviceId: int.tryParse(s.uri.queryParameters['service'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/booking/:ref',
      builder: (_, s) => BookingDetailScreen(reference: s.pathParameters['ref']!),
    ),
    GoRoute(
      path: '/booking/:ref/checkout',
      builder: (_, s) => CheckoutScreen(reference: s.pathParameters['ref']!),
    ),
    GoRoute(
      path: '/booking/:ref/success',
      builder: (_, s) => BookingSuccessScreen(reference: s.pathParameters['ref']!),
    ),
    // Espace salon
    GoRoute(path: '/pro/reviews', builder: (_, _) => const ProReviewsScreen()),
    GoRoute(path: '/pro/setup', builder: (_, _) => const SalonFormScreen()),
    GoRoute(
      path: '/pro/salon/edit',
      builder: (_, _) => _WithSalon(builder: (s) => SalonFormScreen(initial: s)),
    ),
    GoRoute(
      path: '/pro/hours',
      builder: (_, _) => _WithSalon(builder: (s) => HoursScreen(salon: s)),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _ProShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/pro/agenda', builder: (_, _) => const AgendaScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/pro/services', builder: (_, _) => const ServicesScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/pro/stats', builder: (_, _) => const StatsScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/pro/salon', builder: (_, _) => const MySalonScreen())],
        ),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/explore', builder: (_, _) => const ExploreScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/bookings', builder: (_, _) => const BookingsScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())],
        ),
      ],
    ),
  ],
);

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingNavBar(
        icons: const [
          IconsaxPlusLinear.home_2,
          IconsaxPlusLinear.search_normal,
          IconsaxPlusLinear.calendar_2,
          IconsaxPlusLinear.heart,
          IconsaxPlusLinear.user,
        ],
        labels: const ['Accueil', 'Explorer', 'Rendez-vous', 'Favoris', 'Profil'],
        index: shell.currentIndex,
        onChanged: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

/// Navigation de l'espace salon.
class _ProShell extends StatelessWidget {
  const _ProShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingNavBar(
        icons: const [
          IconsaxPlusLinear.calendar_2,
          IconsaxPlusLinear.scissor,
          IconsaxPlusLinear.chart_2,
          IconsaxPlusLinear.shop,
        ],
        labels: const ['Agenda', 'Prestations', 'Revenus', 'Mon salon'],
        index: shell.currentIndex,
        onChanged: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

/// Écran qui a besoin du salon chargé (édition, horaires).
class _WithSalon extends ConsumerWidget {
  const _WithSalon({required this.builder});

  final Widget Function(ProSalon salon) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(proSalonProvider)
        .when(
          data: (s) => s == null ? const SalonFormScreen() : builder(s),
          loading: () => const Scaffold(body: GlowLoaderCentered()),
          error: (e, _) => Scaffold(
            body: GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proSalonProvider)),
          ),
        );
  }
}
