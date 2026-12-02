import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import 'booking_repository.dart';
import 'booking_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Confirmation après paiement : le seul « moment fort » animé du parcours.
class BookingSuccessScreen extends ConsumerWidget {
  const BookingSuccessScreen({super.key, required this.reference});

  final String reference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final booking = ref.watch(_bookingProvider(reference));
    final animate = !reduceMotion(context);

    Widget check = Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(color: c.success.withValues(alpha: .14), shape: BoxShape.circle),
      child: Icon(IconsaxPlusBold.tick_circle, size: 56, color: c.success),
    );
    if (animate) {
      check = check
          .animate()
          .scaleXY(begin: .6, end: 1, duration: AppDurations.enter, curve: AppCurves.bounce)
          .fadeIn();
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: booking.when(
          data: (b) => ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.huge, AppSpacing.screen, AppSpacing.xxl),
            children: [
              Center(child: check),
              const SizedBox(height: AppSpacing.xl),
              Text('C\'est réservé !', style: t.displaySmall, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${b.salonName} vous attend ${formatDay(b.startsAt)} à ${formatTime(b.startsAt)}.',
                style: t.bodyLarge?.copyWith(color: c.inkMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              ...[BookingSummaryCard(booking: b)].cascade(),
              const SizedBox(height: AppSpacing.xl),
              PillButton(label: 'Voir mes rendez-vous', onPressed: () => context.go('/bookings')),
              const SizedBox(height: AppSpacing.sm),
              PillButton(
                label: 'Retour à l\'accueil',
                style: PillButtonStyle.secondary,
                onPressed: () => context.go('/home'),
              ),
            ],
          ),
          loading: () => const SkeletonPage(back: false, count: 3, leading: SkeletonLeading.none),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(_bookingProvider(reference))),
        ),
      ),
    );
  }
}

final _bookingProvider = FutureProvider.autoDispose.family(
  (ref, String reference) => ref.read(bookingRepositoryProvider).get(reference),
);
