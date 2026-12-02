import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../reviews/review_widgets.dart';
import 'pro_repository.dart';
import '../../core/widgets/skeletons.dart';

/// Avis reçus par le salon. Le salon répond publiquement ; il ne peut pas supprimer un avis.
class ProReviewsScreen extends ConsumerWidget {
  const ProReviewsScreen({super.key});

  Future<void> _reply(BuildContext context, WidgetRef ref, ReviewItem review) async {
    final ctrl = TextEditingController(text: review.reply);
    final text = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlowSheetTitle(
              review.reply == null ? 'Répondre à ${review.author}' : 'Modifier votre réponse',
              subtitle: 'Votre réponse est publique, sous l\'avis.',
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
            ),
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLines: 4,
              minLines: 2,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Merci pour votre visite…'),
            ),
            const SizedBox(height: AppSpacing.sm),
            PillButton(label: 'Publier la réponse', onPressed: () => Navigator.pop(ctx, ctrl.text.trim())),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (text == null || text.length < 2 || !context.mounted) return;
    try {
      await ref.read(proRepositoryProvider).replyToReview(review.id, text);
      ref.invalidate(proReviewsProvider);
      if (context.mounted) GlowSnack.success(context, 'Réponse publiée.');
    } catch (e) {
      if (context.mounted) GlowSnack.error(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final reviews = ref.watch(proReviewsProvider);
    final salon = ref.watch(proSalonProvider).valueOrNull;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlowScreenHeader(
              eyebrow: salon == null || salon.ratingCount == 0
                  ? 'Mon salon'
                  : '${salon.ratingAvg.toStringAsFixed(1).replaceAll('.', ',')} sur 5 · ${salon.ratingCount} avis',
              title: 'Avis clients',
              showBack: true,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(proReviewsProvider.future),
                child: reviews.when(
                  loading: () => const SkeletonList(lines: 3),
                  error: (e, _) => ListView(
                    children: [GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proReviewsProvider))],
                  ),
                  data: (list) => list.isEmpty
                      ? ListView(
                          children: const [
                            GlowEmptyState(
                              icon: IconsaxPlusLinear.star_1,
                              title: 'Pas encore d\'avis',
                              subtitle:
                                  'Marquez vos rendez-vous « terminé » : vos clientes seront invitées à donner leur avis.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                          itemBuilder: (context, i) {
                            final r = list[i];
                            return Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
                              child: ReviewTile(
                                review: r,
                                trailing: Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => _reply(context, ref, r),
                                    icon: Icon(
                                      r.reply == null ? IconsaxPlusLinear.message : IconsaxPlusLinear.edit_2,
                                      size: 18,
                                    ),
                                    label: Text(
                                      r.reply == null ? 'Répondre' : 'Modifier la réponse',
                                      style: t.labelLarge,
                                    ),
                                  ),
                                ),
                              ),
                            ).entrance(context, i);
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
