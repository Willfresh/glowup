import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'core/api/pro_models.dart';
import 'core/widgets/ui.dart';
import 'features/auth/auth_controller.dart';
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
import 'features/messages/messages.dart';
import 'features/messages/chat_attachments.dart';
import 'features/messages/messages_screens.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/pro/agenda_screen.dart';
import 'features/pro/pro_repository.dart';
import 'features/pro/reviews_screen.dart';
import 'features/pro/salon_screens.dart';
import 'features/pro/services_screen.dart';
import 'features/pro/stats_screen.dart';
import 'features/profile/profile_plus_screens.dart';
import 'features/profile/delete_account_screen.dart';
import 'features/profile/edit_profile_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/salons/salon_detail_screen.dart';
import 'features/shop/pro_shop_screens.dart';
import 'features/shop/shop_screens.dart';
import 'features/splash/splash_screen.dart';
import 'core/widgets/skeletons.dart';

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
        // Créneau proposé dans la messagerie (§20) : la réservation s'ouvre dessus.
        at: DateTime.tryParse(s.uri.queryParameters['at'] ?? ''),
      ),
    ),
    // Boutique des salons (CONCEPTION §18).
    GoRoute(
      path: '/salon/:slug/boutique',
      builder: (_, s) => SalonShopScreen(slug: s.pathParameters['slug']!),
    ),
    GoRoute(
      path: '/salon/:slug/commande',
      builder: (_, s) => OrderCheckoutScreen(slug: s.pathParameters['slug']!),
    ),
    GoRoute(
      path: '/product/:id',
      builder: (_, s) => ProductDetailScreen(id: int.tryParse(s.pathParameters['id']!) ?? 0),
    ),
    GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
    GoRoute(
      path: '/orders/:ref',
      builder: (_, s) => OrderDetailScreen(reference: s.pathParameters['ref']!),
    ),
    GoRoute(path: '/pro/products', builder: (_, _) => const ProProductsScreen()),
    GoRoute(path: '/pro/orders', builder: (_, _) => const ProOrdersScreen()),
    GoRoute(
      path: '/pro/orders/:ref',
      builder: (_, s) => ProOrderDetailScreen(reference: s.pathParameters['ref']!),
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
    // Messagerie (CONCEPTION §16) : `extra` = (en-tête connu, RDV dont on parle).
    GoRoute(path: '/messages/:id', builder: (_, s) => _chat(s, pro: false)),
    GoRoute(path: '/pro/messages/:id', builder: (_, s) => _chat(s, pro: true)),
    // Favoris : hors de la barre (la place est prise par Messages), ouverts depuis le profil.
    GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen()),
    GoRoute(path: '/profile/edit', builder: (_, _) => const EditProfileScreen()),
    GoRoute(path: '/profile/delete', builder: (_, _) => const DeleteAccountScreen()),
    // Profil haut de gamme (CONCEPTION §20).
    GoRoute(path: '/profile/notifications', builder: (_, _) => const NotificationSettingsScreen()),
    GoRoute(path: '/profile/password', builder: (_, _) => const ChangePasswordScreen()),
    GoRoute(path: '/profile/payment', builder: (_, _) => const PaymentPrefsScreen()),
    GoRoute(path: '/profile/beauty', builder: (_, _) => const BeautyProfileScreen()),
    GoRoute(path: '/profile/addresses', builder: (_, _) => const AddressesScreen()),
    GoRoute(path: '/profile/help', builder: (_, _) => const HelpScreen()),
    GoRoute(path: '/pro/reviews', builder: (_, _) => const ProReviewsScreen()),
    GoRoute(path: '/pro/quick-replies', builder: (_, _) => const QuickRepliesScreen()),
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
          routes: [GoRoute(path: '/pro/messages', builder: (_, _) => const ConversationsScreen(pro: true))],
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
          routes: [GoRoute(path: '/messages', builder: (_, _) => const ConversationsScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())],
        ),
      ],
    ),
  ],
);

ChatScreen _chat(GoRouterState s, {required bool pro}) {
  final extra = s.extra is (Conversation?, String?) ? s.extra! as (Conversation?, String?) : (null, null);
  return ChatScreen(
    id: int.tryParse(s.pathParameters['id']!) ?? 0,
    pro: pro,
    initial: extra.$1,
    booking: extra.$2,
    draft: s.uri.queryParameters['draft'],
  );
}

class _Shell extends ConsumerWidget {
  const _Shell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider(false)).valueOrNull ?? 0;
    if (ref.watch(sessionNoticeProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(sessionNoticeProvider.notifier).state = false;
        GlowSnack.show(context, 'Votre session a expiré. Reconnectez-vous pour retrouver votre compte.');
      });
    }
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingNavBar(
        icons: const [
          IconsaxPlusLinear.home_2,
          IconsaxPlusLinear.search_normal,
          IconsaxPlusLinear.calendar_2,
          IconsaxPlusLinear.message,
          IconsaxPlusLinear.user,
        ],
        labels: const ['Accueil', 'Explorer', 'Rendez-vous', 'Messages', 'Profil'],
        badges: [0, 0, 0, unread, 0],
        index: shell.currentIndex,
        onChanged: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

/// Navigation de l'espace salon.
class _ProShell extends ConsumerWidget {
  const _ProShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider(true)).valueOrNull ?? 0;
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingNavBar(
        icons: const [
          IconsaxPlusLinear.calendar_2,
          IconsaxPlusLinear.message,
          IconsaxPlusLinear.scissor,
          IconsaxPlusLinear.chart_2,
          IconsaxPlusLinear.shop,
        ],
        labels: const ['Agenda', 'Messages', 'Prestations', 'Revenus', 'Mon salon'],
        badges: [0, unread, 0, 0, 0],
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
          loading: () => const Scaffold(body: SafeArea(child: SkeletonPage(leading: SkeletonLeading.none))),
          error: (e, _) => Scaffold(
            body: GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proSalonProvider)),
          ),
        );
  }
}
