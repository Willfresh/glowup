import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../explore/explore_screen.dart';
import '../location/area_chooser.dart';
import '../location/search_area.dart';
import '../notifications/notifications.dart';
import '../salons/salon_repository.dart';
import '../salons/salon_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final user = ref.watch(authProvider).valueOrNull;
    final categories = ref.watch(categoriesProvider);
    final area = ref.watch(searchAreaProvider).valueOrNull;
    final featured = SalonQuery.inArea(area);
    final salons = ref.watch(salonsProvider(featured));
    final byDistance = featured.lat != null;
    final where = switch (area) {
      AreaCity(:final name, center: null) => 'À $name',
      AreaCity(:final name) => 'Près de $name',
      AreaNear() => 'Autour de vous',
      null => 'Tout le Togo',
    };

    void openExplore({String? category}) {
      ref.read(exploreQueryProvider.notifier).state = ref.read(exploreQueryProvider).copyWith(category: category);
      context.go('/explore');
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(categoriesProvider);
          ref.invalidate(salonsProvider(featured));
          await ref.read(salonsProvider(featured).future).catchError((_) => const SalonResults([]));
        },
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (user == null ? 'Bienvenue' : 'Bonjour ${user.firstName}').toUpperCase(),
                              style: t.labelSmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text('Prenez soin de vous', style: t.headlineLarge),
                            const SizedBox(height: AppSpacing.xxs),
                            const AreaPill(),
                          ],
                        ),
                      ),
                      if (user != null) ...[const NotificationBell(), const SizedBox(width: AppSpacing.xs)],
                      GestureDetector(
                        onTap: () => context.go(user == null ? '/login' : '/profile'),
                        child: GlowAvatar(
                          name: user?.name ?? '',
                          url: user?.photo,
                          size: 44,
                          icon: user == null ? IconsaxPlusLinear.user : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, AppSpacing.md),
                child: GlowSearchField(
                  hint: 'Salon, prestation, quartier…',
                  readOnly: true,
                  onTap: () => openExplore(),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 150,
                child: categories.when(
                  data: (list) => ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (context, i) => CategoryPhotoCard(
                      label: list[i].name,
                      asset: GlowImages.category(list[i].slug),
                      onTap: () => openExplore(category: list[i].slug),
                    ).entrance(context, i),
                  ),
                  loading: () => ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, _) => const GlowSkeleton(width: 120),
                  ),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            ...salons.when(
              data: (results) => results.isEmpty
                  ? [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xl),
                          child: GlowEmptyState(
                            icon: IconsaxPlusLinear.location_cross,
                            title: 'Aucun salon dans cette zone',
                            subtitle: 'GlowUp arrive bientôt près de chez vous. Choisissez une ville en attendant.',
                            actionLabel: 'Choisir une ville',
                            onAction: () => showAreaSheet(context),
                          ),
                        ),
                      ),
                    ]
                  : _sections(context, results, where: where, byDistance: byDistance, openExplore: openExplore),
              loading: () => [
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xl),
                    child: SalonListSkeleton(),
                  ),
                ),
              ],
              error: (e, _) => [
                SliverToBoxAdapter(
                  child: GlowErrorState(message: '$e', onRetry: () => ref.invalidate(salonsProvider(featured))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    SalonResults results, {
    required String where,
    required bool byDistance,
    required void Function({String? category}) openExplore,
  }) {
    final t = Theme.of(context).textTheme;
    final list = results.items;
    final top = byDistance ? list : ([...list]..sort((a, b) => b.ratingAvg.compareTo(a.ratingAvg)));
    return [
      _SectionTitle(
        eyebrow: byDistance ? where : (where == 'Tout le Togo' ? 'À la une' : where),
        title: byDistance ? 'Les plus proches' : 'Les mieux notés',
        onMore: () => openExplore(),
      ),
      if (results.expanded && results.radiusKm != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
            child: Text(
              "Pas de salon tout près : voici les plus proches, jusqu'à ${results.radiusKm!.round()} km.",
              style: t.bodySmall,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 340,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            itemCount: top.take(5).length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.gap),
            itemBuilder: (context, i) => SalonFeatureCard(
              salon: top[i],
              onTap: () => context.push('/salon/${top[i].slug}'),
            ).entrance(context, i),
          ),
        ),
      ),
      const _SectionTitle(eyebrow: 'Inspirations', title: "Envie d'un nouveau style ?"),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        sliver: SliverToBoxAdapter(
          child: PinterestGrid(
            items: GlowImages.inspirations.take(8).toList(),
            onTap: (it) => openExplore(category: it.category),
          ),
        ),
      ),
      _SectionTitle(eyebrow: where, title: 'Tous les salons'),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, glowNavClearance(context)),
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
          itemBuilder: (context, i) =>
              SalonTile(salon: list[i], onTap: () => context.push('/salon/${list[i].slug}')).entrance(context, i),
        ),
      ),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.eyebrow, required this.title, this.onMore});

  final String eyebrow;
  final String title;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.xs, AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(eyebrow.toUpperCase(), style: t.labelSmall),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(title, style: t.headlineSmall),
                ],
              ),
            ),
            if (onMore != null)
              TextButton.icon(
                onPressed: onMore,
                iconAlignment: IconAlignment.end,
                icon: const Icon(IconsaxPlusLinear.arrow_right, size: 16),
                label: const Text('Tout voir'),
              ),
          ],
        ),
      ),
    );
  }
}
