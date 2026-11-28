import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/pro_models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../bookings/booking_widgets.dart';
import '../notifications/notifications.dart';
import 'pro_repository.dart';
import 'pro_widgets.dart';

const _agendaDays = 14;

/// Agenda du salon : frise de 14 jours, RDV du jour choisi, actions rapides.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  late final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _day = _today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final salon = ref.watch(proSalonProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: salon.when(
          loading: () => const GlowLoaderCentered(),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proSalonProvider)),
          data: (s) {
            if (s == null) return const NoSalonYet();
            final day = apiDay(_day);
            final bookings = ref.watch(proAgendaProvider(day));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlowScreenHeader(
                  eyebrow: s.name,
                  title: 'Agenda',
                  showBack: false,
                  actions: const [NotificationBell()],
                ),
                if (!s.isApproved)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
                    child: SalonStatusBanner(salon: s),
                  ),
                _DayStrip(
                  first: _today,
                  selected: _day,
                  closed: {for (final cl in s.closures) apiDay(cl.date)},
                  openWeekdays: {for (final h in s.hours) h.weekday},
                  onSelect: (d) => setState(() => _day = d),
                ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref.refresh(proAgendaProvider(day).future),
                    child: bookings.when(
                      loading: () => const GlowLoaderCentered(),
                      error: (e, _) => ListView(
                        children: [
                          GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proAgendaProvider(day))),
                        ],
                      ),
                      data: (list) {
                        if (list.isEmpty) {
                          return ListView(
                            children: [
                              GlowEmptyState(
                                icon: IconsaxPlusLinear.calendar_2,
                                title: 'Aucun rendez-vous',
                                subtitle: 'Les réservations payées apparaissent ici automatiquement.',
                              ),
                            ],
                          );
                        }
                        final revenue = list
                            .where((b) => b.status == 'confirmed' || b.status == 'completed')
                            .fold<int>(0, (sum, b) => sum + b.price);
                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.screen,
                            0,
                            AppSpacing.screen,
                            glowNavClearance(context),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: AppSpacing.xxs, bottom: AppSpacing.sm),
                              child: Text(
                                '${list.length} rendez-vous · ${MoneyFormatter().format(revenue)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            for (final (i, b) in list.indexed) ...[
                              _ProBookingCard(booking: b, onTap: () => _openActions(b, day)).entrance(context, i),
                              const SizedBox(height: AppSpacing.gap),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openActions(ProBooking b, String day) async {
    final now = DateTime.now();
    final action = await showModalBottomSheet<String>(
      useRootNavigator: true, // au-dessus de la barre de navigation flottante
      context: context,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlowSheetTitle(b.clientName, subtitle: '${b.serviceName} · ${formatTime(b.startsAt)} · ${b.statusLabel}'),
            if (b.clientPhone != null)
              GlowSheetOption(
                icon: IconsaxPlusLinear.call,
                label: 'Appeler ${b.clientPhone}',
                onTap: () => Navigator.pop(ctx, 'call'),
              ),
            if (b.canClose(now)) ...[
              GlowSheetOption(
                icon: IconsaxPlusLinear.tick_circle,
                label: 'Marquer terminé',
                onTap: () => Navigator.pop(ctx, 'complete'),
              ),
              GlowSheetOption(
                icon: IconsaxPlusLinear.user_minus,
                label: 'Client absent',
                onTap: () => Navigator.pop(ctx, 'no-show'),
              ),
            ],
            if (b.canCancel(now))
              GlowSheetOption(
                icon: IconsaxPlusLinear.calendar_remove,
                label: 'Annuler le rendez-vous',
                color: context.colors.danger,
                onTap: () => Navigator.pop(ctx, 'cancel'),
              ),
            if (b.isConfirmed && !b.hasStarted(now))
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.md),
                child: Text(
                  'Vous pourrez le marquer terminé ou absent à partir de ${formatTime(b.startsAt)}.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    if (action == 'call') {
      await launchUrl(Uri(scheme: 'tel', path: b.clientPhone));
      return;
    }
    String? reason;
    if (action == 'cancel') {
      reason = await askReason(
        context,
        title: 'Annuler ce rendez-vous ?',
        hint: 'Motif transmis au client (ex. : coiffeuse malade)',
      );
      if (reason == null || !mounted) return;
    }
    try {
      await ref.read(proRepositoryProvider).act(b.reference, action, reason: reason);
      ref.invalidate(proAgendaProvider(day));
      ref.invalidate(proStatsProvider);
      if (!mounted) return;
      GlowSnack.show(context, switch (action) {
        'complete' => 'Rendez-vous terminé.',
        'no-show' => 'Absence enregistrée.',
        _ => b.paymentStatus == 'paid' ? 'Rendez-vous annulé. Le client sera remboursé.' : 'Rendez-vous annulé.',
      });
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    }
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.first,
    required this.selected,
    required this.onSelect,
    required this.closed,
    required this.openWeekdays,
  });

  final DateTime first;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final Set<String> closed;
  final Set<int> openWeekdays;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        itemCount: _agendaDays,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final d = first.add(Duration(days: i));
          final isSel = DateUtils.isSameDay(d, selected);
          final isOff = closed.contains(apiDay(d)) || !openWeekdays.contains(d.weekday);
          final fg = isSel ? c.onInk : (isOff ? c.inkMuted : c.ink);
          return Semantics(
            selected: isSel,
            button: true,
            label: DateFormat('EEEE d MMMM', 'fr').format(d),
            child: InkWell(
              borderRadius: AppRadius.content,
              onTap: () => onSelect(d),
              child: AnimatedContainer(
                duration: AppDurations.micro,
                curve: AppCurves.standard,
                width: 56,
                decoration: BoxDecoration(color: isSel ? c.ink : c.surface, borderRadius: AppRadius.content),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      i == 0 ? 'AUJ.' : DateFormat.E('fr').format(d).replaceAll('.', '').toUpperCase(),
                      style: t.labelSmall?.copyWith(color: fg),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${d.day}',
                      style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: fg),
                    ),
                    if (isOff) Text('fermé', style: t.labelSmall?.copyWith(color: fg)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProBookingCard extends StatelessWidget {
  const _ProBookingCard({required this.booking, required this.onTap});

  final ProBooking booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final inactive = booking.status == 'cancelled' || booking.status == 'no_show';
    return Material(
      color: c.surface,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(formatTime(booking.startsAt), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(formatTime(booking.endsAt), style: t.bodySmall),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: c.line,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleSmall?.copyWith(
                        decoration: inactive ? TextDecoration.lineThrough : null,
                        color: inactive ? c.inkMuted : c.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(booking.serviceName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        ProStatusPill(booking: booking),
                        const Spacer(),
                        Text(MoneyFormatter().format(booking.price), style: t.labelLarge),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
