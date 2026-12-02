import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../messages/messages_screens.dart';
import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../profile/profile_screen.dart';
import '../salons/salon_widgets.dart';
import 'booking_repository.dart';
import 'booking_widgets.dart';
import '../reviews/review_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Mes rendez-vous : à venir / passés.
class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen> {
  bool _upcoming = true;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).valueOrNull;
    final bookings = ref.watch(myBookingsProvider);

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlowScreenHeader(eyebrow: 'Agenda', title: 'Mes rendez-vous', showBack: false),
            if (user == null)
              const Expanded(
                child: GuestPrompt(from: '/bookings', icon: IconsaxPlusLinear.calendar_2),
              )
            else ...[
              GlowChipRow(
                children: [
                  GlowChip(label: 'À venir', selected: _upcoming, onTap: () => setState(() => _upcoming = true)),
                  GlowChip(label: 'Historique', selected: !_upcoming, onTap: () => setState(() => _upcoming = false)),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => ref.refresh(myBookingsProvider.future),
                  child: bookings.when(
                    data: (all) {
                      final list = all.where((b) => b.isUpcoming == _upcoming).toList();
                      // À venir : le plus proche d'abord. Historique (passés et annulés) : le plus récent d'abord.
                      _upcoming
                          ? list.sort((a, b) => a.startsAt.compareTo(b.startsAt))
                          : list.sort((a, b) => b.startsAt.compareTo(a.startsAt));
                      if (list.isEmpty) {
                        return ListView(
                          children: [
                            GlowEmptyState(
                              icon: IconsaxPlusLinear.calendar_2,
                              title: _upcoming ? 'Aucun rendez-vous à venir' : "Aucun rendez-vous dans l'historique",
                              subtitle: _upcoming ? 'Réservez un soin en quelques secondes.' : null,
                              actionLabel: _upcoming ? 'Trouver un salon' : null,
                              onAction: _upcoming ? () => context.go('/explore') : null,
                            ),
                          ],
                        );
                      }
                      return ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.xs,
                          AppSpacing.screen,
                          glowNavClearance(context),
                        ),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                        itemBuilder: (context, i) => BookingCard(
                          booking: list[i],
                          onTap: () => context.push('/booking/${list[i].reference}'),
                          onRebook: list[i].canRebook ? () => context.push(list[i].rebookPath) : null,
                        ).entrance(context, i),
                      );
                    },
                    loading: () => const SkeletonList(leading: SkeletonLeading.square, lines: 3),
                    error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(myBookingsProvider)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Favoris synchronisés avec le compte.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).valueOrNull;
    final favorites = ref.watch(myFavoritesProvider);

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const GlowScreenHeader(eyebrow: 'Coups de cœur', title: 'Favoris'),
            Expanded(
              child: user == null
                  ? const GuestPrompt(from: '/favorites', icon: IconsaxPlusLinear.heart)
                  : RefreshIndicator(
                      onRefresh: () => ref.refresh(myFavoritesProvider.future),
                      child: favorites.when(
                        data: (list) => list.isEmpty
                            ? ListView(
                                children: [
                                  GlowEmptyState(
                                    icon: IconsaxPlusLinear.heart,
                                    title: 'Pas encore de favoris',
                                    subtitle: 'Touchez le cœur sur la fiche d\'un salon pour le retrouver ici.',
                                    color: context.colors.decor,
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: EdgeInsets.fromLTRB(
                                  AppSpacing.screen,
                                  AppSpacing.xs,
                                  AppSpacing.screen,
                                  glowNavClearance(context),
                                ),
                                itemCount: list.length,
                                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                                itemBuilder: (context, i) => SalonTile(
                                  salon: list[i],
                                  onTap: () => context.push('/salon/${list[i].slug}'),
                                ).entrance(context, i),
                              ),
                        loading: () => const SalonListSkeleton(count: 3),
                        error: (e, _) =>
                            GlowErrorState(message: '$e', onRetry: () => ref.invalidate(myFavoritesProvider)),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Détail d'un rendez-vous : statut, infos pratiques, payer / annuler.
class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({super.key, required this.reference});

  final String reference;

  @override
  ConsumerState<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  late Future<Booking> _future = ref.read(bookingRepositoryProvider).get(widget.reference);
  bool _busy = false;

  /// Recharge le RDV. Le corps entre accolades évite que la closure de setState
  /// renvoie le Future (assertion levée en debug : l'écran ne se mettait plus à jour).
  void _reload() {
    setState(() {
      _future = ref.read(bookingRepositoryProvider).get(widget.reference);
    });
  }

  Future<void> _review(Booking b) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (_) => _ReviewSheet(booking: b),
    );
    if (sent != true || !mounted) return;
    _reload();
    ref.invalidate(myBookingsProvider);
    GlowSnack.success(context, 'Merci ! Votre avis aide les autres clientes.');
  }

  Future<void> _cancel(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler ce rendez-vous ?'),
        content: Text(
          b.paymentStatus == 'paid'
              ? 'Votre paiement sera remboursé par GlowUp.'
              : 'Le créneau sera libéré pour d\'autres clients.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Annuler le RDV')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(bookingRepositoryProvider).cancel(b.reference);
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      setState(() {
        _future = Future.value(updated);
      });
      GlowSnack.show(context, 'Rendez-vous annulé.');
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: FutureBuilder<Booking>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return GlowErrorState(message: '${snap.error}', onRetry: _reload);
            }
            final b = snap.data;
            if (b == null) {
              return SkeletonPage(
                count: 3,
                leading: SkeletonLeading.none,
                trailing: true,
                top: [GlowSkeleton(height: 150, radius: AppRadius.card), const SizedBox(height: AppSpacing.gap)],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, AppSpacing.xxl),
              children: [
                Row(
                  children: [
                    GlowRoundButton(
                      icon: IconsaxPlusLinear.arrow_left,
                      semanticLabel: 'Retour',
                      onTap: () => context.canPop() ? context.pop() : context.go('/bookings'),
                    ),
                    const Spacer(),
                    BookingStatusPill(booking: b),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('RENDEZ-VOUS', style: t.labelSmall),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${formatDay(b.startsAt)[0].toUpperCase()}${formatDay(b.startsAt).substring(1)}',
                  style: t.headlineLarge,
                ),
                Text(
                  'à ${formatTime(b.startsAt)}',
                  style: t.titleMedium?.copyWith(color: c.inkMuted),
                ), // heure en Poppins
                const SizedBox(height: AppSpacing.lg),
                BookingSummaryCard(booking: b),
                // Avis : invitation sur un RDV honoré, ou rappel de l'avis donné.
                if (b.canReview) ...[
                  const SizedBox(height: AppSpacing.md),
                  _ReviewPrompt(onTap: () => _review(b)),
                ] else if (b.myRating != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('Votre avis', style: t.titleSmall)),
                            RatingStars(rating: b.myRating!.toDouble()),
                          ],
                        ),
                        if (b.myComment != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(b.myComment!, style: t.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                ],
                if (b.paymentStatus == 'refund_due') ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Remboursement en cours de traitement par GlowUp.',
                    style: t.bodyMedium?.copyWith(color: c.warning),
                  ),
                ],
                if (b.salonAddress != null || b.salonPhone != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
                    child: Column(
                      children: [
                        if (b.salonAddress != null)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(IconsaxPlusLinear.location, color: c.ink),
                            title: Text(b.salonAddress!, style: t.bodyMedium),
                          ),
                        if (b.salonPhone != null)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(IconsaxPlusLinear.call, color: c.ink),
                            title: Text(b.salonPhone!, style: t.bodyMedium),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                if (b.status == 'pending_payment')
                  PillButton(
                    label: 'Payer ${MoneyFormatter().format(b.price)}',
                    trailing: IconsaxPlusLinear.arrow_right,
                    onPressed: () => context.push('/booking/${b.reference}/checkout'),
                  ),
                if (b.canCancel) ...[
                  const SizedBox(height: AppSpacing.sm),
                  PillButton(
                    label: _busy ? 'Annulation…' : 'Annuler le rendez-vous',
                    style: PillButtonStyle.secondary,
                    onPressed: _busy ? null : () => _cancel(b),
                  ),
                ] else if (b.status == 'confirmed') ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Moins de 24 h avant le rendez-vous : pour annuler, contactez directement le salon.',
                    style: t.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
                if (b.canRebook)
                  PillButton(
                    label: 'Reprendre ce rendez-vous',
                    trailing: IconsaxPlusLinear.repeat,
                    onPressed: () => context.push(b.rebookPath),
                  ),
                const SizedBox(height: AppSpacing.sm),
                if (b.note != null) ...[
                  Text('Votre note au salon : « ${b.note} »', style: t.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                ],
                ContactSalonRow(slug: b.salonSlug, salonName: b.salonName, phone: b.salonPhone, booking: b.reference),
                const SizedBox(height: AppSpacing.xs),
                TextButton(onPressed: () => context.push('/salon/${b.salonSlug}'), child: const Text('Voir le salon')),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Invitation à noter un rendez-vous honoré.
class _ReviewPrompt extends StatelessWidget {
  const _ReviewPrompt({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Material(
      color: c.decorSoft,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(IconsaxPlusBold.star_1, color: c.decor),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Comment ça s’est passé ?', style: t.titleSmall),
                    Text('Donnez votre avis en 10 secondes.', style: t.bodySmall?.copyWith(color: c.ink)),
                  ],
                ),
              ),
              Icon(IconsaxPlusLinear.arrow_right_3, color: c.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// Feuille de notation : étoiles + commentaire facultatif.
class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.booking});

  final Booking booking;

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  final _comment = TextEditingController();
  int _rating = 0;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final text = _comment.text.trim();
      await ref
          .read(bookingRepositoryProvider)
          .review(widget.booking.reference, rating: _rating, comment: text.isEmpty ? null : text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Votre avis', style: t.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '${widget.booking.serviceName} chez ${widget.booking.salonName}',
              style: t.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            StarPicker(value: _rating, onChanged: (v) => setState(() => _rating = v)),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _comment,
              maxLines: 4,
              minLines: 2,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ce que vous avez aimé, ce qui pourrait être mieux… (facultatif)',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            PillButton(label: _busy ? 'Envoi…' : 'Publier mon avis', onPressed: _rating == 0 || _busy ? null : _send),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Publié avec votre prénom et l’initiale de votre nom.',
              style: t.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
