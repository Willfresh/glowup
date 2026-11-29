import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../location/area_chooser.dart';
import '../map/salon_map.dart';
import '../location/search_area.dart';
import '../salons/salon_repository.dart';
import '../salons/salon_widgets.dart';

/// Filtres courants de l'onglet Explorer (partagés avec l'accueil).
final exploreQueryProvider = StateProvider<SalonQuery>(
  (_) => const SalonQuery(),
);

/// Résultats en carte plutôt qu'en liste (gardé le temps de la session).
final exploreOnMapProvider = StateProvider<bool>((_) => false);

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late final _search = TextEditingController(
    text: ref.read(exploreQueryProvider).q,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setQuery(SalonQuery q) =>
      ref.read(exploreQueryProvider.notifier).state = q;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final query = ref.watch(exploreQueryProvider);
    final area = ref.watch(searchAreaProvider).valueOrNull;
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    // Les filtres (texte, catégorie) s'appliquent dans la zone choisie.
    final effective = SalonQuery.inArea(
      area,
      q: query.q,
      category: query.category,
    );
    final results = ref.watch(salonsProvider(effective));
    final onMap = ref.watch(exploreOnMapProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlowScreenHeader(
              eyebrow: 'Explorer',
              title: 'Trouver un salon',
              showBack: false,
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.xs,
              ),
              child: AreaPill(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GlowSearchField(
                      controller: _search,
                      hint: 'Salon, prestation, quartier…',
                      onSubmitted: (v) => _setQuery(
                        SalonQuery(
                          q: v.trim(),
                          category: query.category,
                          city: query.city,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  GlowRoundButton(
                    size: 48,
                    icon: onMap
                        ? IconsaxPlusLinear.task_square
                        : IconsaxPlusLinear.map_1,
                    semanticLabel: onMap
                        ? 'Voir en liste'
                        : 'Voir sur la carte',
                    onTap: () =>
                        ref.read(exploreOnMapProvider.notifier).state = !onMap,
                  ),
                ],
              ),
            ),
            GlowChipRow(
              children: [
                GlowChip(
                  label: 'Tout',
                  selected: query.category == null,
                  onTap: () =>
                      _setQuery(SalonQuery(q: query.q, city: query.city)),
                ),
                for (final cat in categories)
                  GlowChip(
                    label: cat.name,
                    icon: categoryIcon(cat.icon),
                    selected: query.category == cat.slug,
                    onTap: () => _setQuery(
                      SalonQuery(
                        q: query.q,
                        category: cat.slug,
                        city: query.city,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: results.when(
                data: (res) => res.isEmpty
                    ? GlowEmptyState(
                        icon: IconsaxPlusLinear.search_normal,
                        title: 'Aucun salon trouvé',
                        subtitle:
                            'Essayez un autre mot, une autre catégorie ou une autre zone.',
                        actionLabel: 'Changer de zone',
                        onAction: () => showAreaSheet(context),
                      )
                    : onMap
                    ? SalonsMapView(
                        salons: res.items,
                        here: area is AreaNear
                            ? LatLng(area.lat, area.lng)
                            : null,
                        bottomInset: glowNavClearance(context),
                        onOpen: (s) => context.push('/salon/${s.slug}'),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.xs,
                          AppSpacing.screen,
                          glowNavClearance(context),
                        ),
                        itemCount: res.items.length + 1,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.gap),
                        itemBuilder: (context, i) => i == 0
                            ? Text(_count(res), style: t.bodySmall)
                            : SalonTile(
                                salon: res.items[i - 1],
                                onTap: () => context.push(
                                  '/salon/${res.items[i - 1].slug}',
                                ),
                              ).entrance(context, i - 1),
                      ),
                loading: () => const SingleChildScrollView(
                  padding: EdgeInsets.only(top: AppSpacing.xs),
                  child: SalonListSkeleton(count: 5),
                ),
                error: (e, _) => GlowErrorState(
                  message: '$e',
                  onRetry: () => ref.invalidate(salonsProvider(effective)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// « 3 salons » ; en proximité élargie : « 3 salons, les plus proches jusqu'à 200 km ».
String _count(SalonResults res) {
  final n = res.items.length;
  final base = '$n salon${n > 1 ? 's' : ''}';
  return res.expanded && res.radiusKm != null
      ? "$base · rien tout près, les plus proches jusqu'à ${res.radiusKm!.round()} km"
      : base;
}
