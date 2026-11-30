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
final exploreQueryProvider = StateProvider<SalonQuery>((_) => const SalonQuery());

/// Résultats en carte plutôt qu'en liste (gardé le temps de la session).
final exploreOnMapProvider = StateProvider<bool>((_) => false);

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late final _search = TextEditingController(text: ref.read(exploreQueryProvider).q);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setQuery(SalonQuery q) => ref.read(exploreQueryProvider.notifier).state = q;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final query = ref.watch(exploreQueryProvider);
    final area = ref.watch(searchAreaProvider).valueOrNull;
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    // Les filtres s'appliquent dans la zone choisie.
    final effective = SalonQuery.inArea(area, filters: query);
    final results = ref.watch(salonsProvider(effective));
    final onMap = ref.watch(exploreOnMapProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlowScreenHeader(eyebrow: 'Explorer', title: 'Trouver un salon', showBack: false),
            const Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
              child: AreaPill(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: GlowSearchField(
                      controller: _search,
                      hint: 'Salon, prestation, quartier…',
                      onSubmitted: (v) => _setQuery(query.copyWith(q: v.trim())),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  GlowRoundButton(
                    size: 48,
                    icon: onMap ? IconsaxPlusLinear.task_square : IconsaxPlusLinear.map_1,
                    semanticLabel: onMap ? 'Voir en liste' : 'Voir sur la carte',
                    onTap: () => ref.read(exploreOnMapProvider.notifier).state = !onMap,
                  ),
                ],
              ),
            ),
            GlowChipRow(
              children: [
                GlowChip(
                  label: 'Tout',
                  selected: query.category == null,
                  onTap: () => _setQuery(query.copyWith(category: null)),
                ),
                for (final cat in categories)
                  GlowChip(
                    label: cat.name,
                    icon: categoryIcon(cat.icon),
                    selected: query.category == cat.slug,
                    onTap: () => _setQuery(query.copyWith(category: cat.slug)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            // Filtres de réservation : quand, ouvert, budget (CONCEPTION §15).
            GlowChipRow(
              children: [
                // Interrupteurs : simples puces (la flèche est réservée aux filtres qui ouvrent un choix).
                for (final a in Availability.values)
                  GlowChip(
                    icon: IconsaxPlusLinear.calendar_tick,
                    label: a.label,
                    selected: query.available == a,
                    onTap: () => _setQuery(query.copyWith(available: query.available == a ? null : a)),
                  ),
                GlowChip(
                  icon: IconsaxPlusLinear.clock,
                  label: 'Ouvert maintenant',
                  selected: query.openNow,
                  onTap: () => _setQuery(query.copyWith(openNow: !query.openNow)),
                ),
                GlowFilterPill(
                  icon: IconsaxPlusLinear.wallet_2,
                  label: query.maxPrice == null ? 'Budget' : "Jusqu'à ${MoneyFormatter().format(query.maxPrice!)}",
                  active: query.maxPrice != null,
                  onTap: () async {
                    final picked = await _pickBudget(context, query.maxPrice);
                    if (picked != null) _setQuery(query.copyWith(maxPrice: picked == 0 ? null : picked));
                  },
                  onClear: query.maxPrice == null ? null : () => _setQuery(query.copyWith(maxPrice: null)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: results.when(
                data: (res) => res.isEmpty
                    // En haut de la zone (comme les autres listes), pas au milieu d'un grand vide.
                    ? ListView(
                        padding: const EdgeInsets.only(top: AppSpacing.xl),
                        children: [
                          GlowEmptyState(
                            icon: IconsaxPlusLinear.search_normal,
                            title: 'Aucun salon trouvé',
                            subtitle: query.activeFilters > 0
                                ? 'Aucun salon ne correspond à tous ces filtres. Retirez-en un ou changez de zone.'
                                : 'Essayez un autre mot, une autre catégorie ou une autre zone.',
                            actionLabel: query.activeFilters > 0 ? 'Retirer les filtres' : 'Changer de zone',
                            onAction: query.activeFilters > 0
                                ? () => _setQuery(query.copyWith(available: null, openNow: false, maxPrice: null))
                                : () => showAreaSheet(context),
                          ),
                        ],
                      )
                    : onMap
                    ? SalonsMapView(
                        salons: res.items,
                        here: area is AreaNear ? LatLng(area.lat, area.lng) : null,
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
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                        itemBuilder: (context, i) => i == 0
                            ? Text(_count(res), style: t.bodySmall)
                            : SalonTile(
                                salon: res.items[i - 1],
                                onTap: () => context.push('/salon/${res.items[i - 1].slug}'),
                              ).entrance(context, i - 1),
                      ),
                loading: () => const SingleChildScrollView(
                  padding: EdgeInsets.only(top: AppSpacing.xs),
                  child: SalonListSkeleton(count: 5),
                ),
                error: (e, _) =>
                    GlowErrorState(message: '$e', onRetry: () => ref.invalidate(salonsProvider(effective))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Budgets proposés (en unités de la devise). 0 = sans limite.
const _budgets = [3000, 5000, 10000, 20000];

Future<int?> _pickBudget(BuildContext context, int? current) => showModalBottomSheet<int>(
  useRootNavigator: true,
  context: context,
  showDragHandle: true,
  backgroundColor: context.colors.surface,
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Votre budget', style: Theme.of(ctx).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text('Salons qui ont au moins une prestation à ce prix ou moins.', style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final b in _budgets)
                GlowChip(
                  label: "Jusqu'à ${MoneyFormatter().format(b)}",
                  selected: current == b,
                  onTap: () => Navigator.of(ctx).pop(b),
                ),
              GlowChip(label: 'Sans limite', selected: current == null, onTap: () => Navigator.of(ctx).pop(0)),
            ],
          ),
        ],
      ),
    ),
  ),
);

/// « 3 salons » ; en proximité élargie : « 3 salons, les plus proches jusqu'à 200 km ».
String _count(SalonResults res) {
  final n = res.items.length;
  final base = '$n salon${n > 1 ? 's' : ''}';
  return res.expanded && res.radiusKm != null
      ? "$base · rien tout près, les plus proches jusqu'à ${res.radiusKm!.round()} km"
      : base;
}
