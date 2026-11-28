import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../explore/explore_screen.dart';
import '../salons/salon_repository.dart';
import '../salons/salon_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _featured = SalonQuery();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final user = ref.watch(authProvider).valueOrNull;
    final categories = ref.watch(categoriesProvider);
    final salons = ref.watch(salonsProvider(_featured));

    void openExplore({String? category}) {
      ref.read(exploreQueryProvider.notifier).state = SalonQuery(category: category);
      context.go('/explore');
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(categoriesProvider);
          ref.invalidate(salonsProvider(_featured));
          await ref.read(salonsProvider(_featured).future).catchError((_) => <SalonSummary>[]);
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
                          ],
                        ),
                      ),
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
              child: categories.when(
                data: (list) => GlowChipRow(
                  children: [
                    for (final cat in list)
                      GlowChip(
                        label: cat.name,
                        icon: categoryIcon(cat.icon),
                        selected: false,
                        onTap: () => openExplore(category: cat.slug),
                      ),
                  ],
                ),
                loading: () => const SizedBox(height: 48),
                error: (_, _) => const SizedBox.shrink(),
              ),
            ),
            ...salons.when(
              data: (list) => [
                _SectionTitle(eyebrow: 'À la une', title: 'Les mieux notés', onMore: () => openExplore()),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 340,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      itemCount: list.take(5).length,
                      separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.gap),
                      itemBuilder: (_, i) => SalonFeatureCard(
                        salon: list[i],
                        onTap: () => context.push('/salon/${list[i].slug}'),
                      ),
                    ),
                  ),
                ),
                const _SectionTitle(eyebrow: 'Près de chez vous', title: 'Tous les salons'),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, glowNavClearance(context)),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                    itemBuilder: (_, i) => SalonTile(
                      salon: list[i],
                      onTap: () => context.push('/salon/${list[i].slug}'),
                    ),
                  ),
                ),
              ],
              loading: () => [const SliverToBoxAdapter(child: GlowLoaderCentered(padding: EdgeInsets.all(AppSpacing.huge)))],
              error: (e, _) => [
                SliverToBoxAdapter(
                  child: GlowErrorState(message: '$e', onRetry: () => ref.invalidate(salonsProvider(_featured))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
