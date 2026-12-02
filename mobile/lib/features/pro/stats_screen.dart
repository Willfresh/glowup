import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/pro_models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../salons/salon_widgets.dart';
import 'pro_repository.dart';
import 'pro_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Revenus : RDV payés confirmés ou honorés (annulés et absents exclus).
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final salon = ref.watch(proSalonProvider).valueOrNull;
    final stats = ref.watch(proStatsProvider);
    final money = MoneyFormatter();

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: ref.watch(proSalonProvider).isLoading
            ? const SkeletonStats(header: true)
            : salon == null
            ? const NoSalonYet()
            : RefreshIndicator(
                onRefresh: () => ref.refresh(proStatsProvider.future),
                child: stats.when(
                  loading: () => const SkeletonStats(),
                  error: (e, _) => ListView(
                    children: [GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proStatsProvider))],
                  ),
                  data: (s) => ListView(
                    padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, glowNavClearance(context)),
                    children: [
                      const GlowScreenHeader(
                        eyebrow: 'Ce mois-ci',
                        title: 'Revenus',
                        showBack: false,
                        padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
                      ),
                      // Carte héros : CA du mois sur fond encre.
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(color: c.ink, borderRadius: AppRadius.card),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CHIFFRE D\'AFFAIRES DU MOIS', style: t.labelSmall?.copyWith(color: c.onInk)),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              money.format(s.month.revenue),
                              style: t.headlineLarge?.copyWith(
                                fontFamily: t.bodyMedium?.fontFamily, // chiffres alignés (Poppins)
                                fontWeight: FontWeight.w600,
                                color: c.onInk,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text('${s.month.bookings} rendez-vous payés', style: t.bodySmall?.copyWith(color: c.onInk)),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap),
                      Row(
                        children: [
                          Expanded(
                            child: _Tile(
                              label: 'Aujourd\'hui',
                              value: '${s.today.bookings} RDV',
                              sub: money.format(s.today.revenue),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.gap),
                          Expanded(
                            child: _Tile(
                              label: 'Cette semaine',
                              value: money.format(s.week.revenue),
                              sub: '${s.week.bookings} RDV',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.gap),
                      Row(
                        children: [
                          Expanded(
                            child: _Tile(
                              label: 'Absences',
                              value: '${s.month.noShow}',
                              sub: 'ce mois-ci',
                              accent: s.month.noShow > 0 ? c.danger : null,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.gap),
                          Expanded(
                            child: _Tile(
                              label: 'Note',
                              value: s.ratingCount == 0 ? '—' : s.ratingAvg.toStringAsFixed(1).replaceAll('.', ','),
                              sub: s.ratingCount == 0 ? 'pas encore d\'avis' : '${s.ratingCount} avis',
                              trailing: s.ratingCount == 0 ? null : RatingStars(rating: s.ratingAvg),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ProSection(
                        title: 'Prestations les plus demandées',
                        child: s.topServices.isEmpty
                            ? Text('Elles apparaîtront après vos premiers rendez-vous.', style: t.bodySmall)
                            : Column(
                                children: [
                                  for (final (i, top) in s.topServices.indexed)
                                    _TopRow(rank: i + 1, top: top, max: s.topServices.first.count),
                                ],
                              ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Icon(IconsaxPlusLinear.info_circle, size: 18, color: c.inkMuted),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text('Seuls les rendez-vous payés et non annulés sont comptés.', style: t.bodySmall),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.sub, this.accent, this.trailing});

  final String label;
  final String value;
  final String sub;
  final Color? accent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: t.labelSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.titleLarge?.copyWith(
              fontFamily: t.bodyMedium?.fontFamily,
              fontWeight: FontWeight.w600,
              color: accent ?? c.ink,
            ),
          ),
          if (trailing != null) ...[const SizedBox(height: AppSpacing.xxs), trailing!],
          const SizedBox(height: AppSpacing.xxs),
          Text(sub, style: t.bodySmall),
        ],
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({required this.rank, required this.top, required this.max});

  final int rank;
  final TopService top;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('$rank.', style: t.labelLarge?.copyWith(color: c.inkMuted)),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(top.name, style: t.bodyLarge)),
              Text('${top.count} RDV', style: t.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: AppRadius.pill,
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : top.count / max,
              minHeight: 6,
              backgroundColor: c.bg,
              color: c.primary,
            ),
          ),
        ],
      ),
    );
  }
}
