import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../salons/salon_widgets.dart';

/// « samedi 29 novembre » / « 10:30 ».
String formatDay(DateTime d) => DateFormat('EEEE d MMMM', 'fr').format(d.toLocal());
String formatTime(DateTime d) => DateFormat('HH:mm', 'fr').format(d.toLocal());

/// Pastille de statut : couleurs sémantiques de la palette, jamais en dur.
class BookingStatusPill extends StatelessWidget {
  const BookingStatusPill({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final color = switch (booking.status) {
      'confirmed' => c.success,
      'pending_payment' => c.warning,
      'cancelled' || 'no_show' || 'expired' => c.danger,
      _ => c.inkMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: AppRadius.pill),
      child: Text(booking.statusLabel, style: t.labelMedium?.copyWith(color: color)),
    );
  }
}

/// Carte de rendez-vous : bloc date + salon + prestation.
class BookingCard extends StatelessWidget {
  const BookingCard({super.key, required this.booking, required this.onTap, this.onRebook});

  final Booking booking;
  final VoidCallback onTap;

  /// Rendez-vous passé : raccourci « Reprendre » (même salon, même prestation).
  final VoidCallback? onRebook;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final local = booking.startsAt.toLocal();

    return Material(
      color: c.surface,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              Container(
                width: 68,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                decoration: BoxDecoration(color: booking.isUpcoming ? c.ink : c.bg, borderRadius: AppRadius.content),
                child: Column(
                  children: [
                    Text(
                      DateFormat.MMM('fr').format(local).replaceAll('.', '').toUpperCase(),
                      style: t.labelSmall?.copyWith(color: booking.isUpcoming ? c.onInk : c.inkMuted),
                    ),
                    Text(
                      '${local.day}',
                      style: t.headlineSmall?.copyWith(
                        fontFamily: t.bodyMedium?.fontFamily,
                        fontWeight: FontWeight.w600,
                        color: booking.isUpcoming ? c.onInk : c.ink,
                      ),
                    ),
                    Text(
                      formatTime(local),
                      style: t.labelMedium?.copyWith(color: booking.isUpcoming ? c.onInk : c.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.salonName, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(booking.serviceName, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        BookingStatusPill(booking: booking),
                        Text(MoneyFormatter().format(booking.price), style: t.labelLarge?.copyWith(color: c.primary)),
                      ],
                    ),
                    if (onRebook != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: onRebook,
                          style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                          icon: const Icon(IconsaxPlusLinear.repeat, size: 16),
                          label: const Text('Reprendre ce rendez-vous'),
                        ),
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

/// Récapitulatif compact (salon, prestation, date, prix) des écrans de paiement.
class BookingSummaryCard extends StatelessWidget {
  const BookingSummaryCard({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          Text(label, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(value, style: t.bodyMedium, textAlign: TextAlign.end),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.small,
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: SalonImage(name: booking.salonName, url: booking.salonCover, monogramStyle: t.headlineSmall),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.salonPlace.toUpperCase(), style: t.labelSmall),
                    Text(booking.salonName, style: t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: AppSpacing.xl, color: c.line),
          line('Prestation', booking.serviceName),
          line('Date', formatDay(booking.startsAt)),
          line('Heure', '${formatTime(booking.startsAt)} – ${formatTime(booking.endsAt)}'),
          line('Référence', booking.reference),
          Divider(height: AppSpacing.xl, color: c.line),
          Row(
            children: [
              Text('Total', style: t.titleMedium),
              const Spacer(),
              Text(MoneyFormatter().format(booking.price), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}
