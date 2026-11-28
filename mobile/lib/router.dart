import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'core/widgets/ui.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/bookings/booking_success_screen.dart';
import 'features/bookings/bookings_screen.dart';
import 'features/bookings/checkout_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/design_preview/palette_preview_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/salons/salon_detail_screen.dart';
import 'features/splash/splash_screen.dart';

/// Navigation : visiteurs autorisés partout (découverte), la connexion est
/// demandée au moment de réserver ou dans les onglets personnels.
final appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
    GoRoute(path: '/design', builder: (_, _) => const PalettePreviewScreen()), // planche de la charte
    GoRoute(path: '/login', builder: (_, s) => LoginScreen(from: s.uri.queryParameters['from'])),
    GoRoute(path: '/register', builder: (_, s) => RegisterScreen(from: s.uri.queryParameters['from'])),
    GoRoute(path: '/salon/:slug', builder: (_, s) => SalonDetailScreen(slug: s.pathParameters['slug']!)),
    GoRoute(path: '/booking/:ref', builder: (_, s) => BookingDetailScreen(reference: s.pathParameters['ref']!)),
    GoRoute(path: '/booking/:ref/checkout', builder: (_, s) => CheckoutScreen(reference: s.pathParameters['ref']!)),
    GoRoute(path: '/booking/:ref/success', builder: (_, s) => BookingSuccessScreen(reference: s.pathParameters['ref']!)),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/explore', builder: (_, _) => const ExploreScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/bookings', builder: (_, _) => const BookingsScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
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
