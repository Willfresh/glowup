import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import 'booking_repository.dart';
import 'booking_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Paiement d'une réservation : récapitulatif, moyen de paiement, attente de
/// validation sur le téléphone (statut vérifié auprès de l'API), puis succès.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, required this.reference});

  final String reference;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

enum _Step { choose, waiting }

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  Booking? _booking;
  Object? _loadError;
  // Mobile money par défaut du profil (§20), sinon T-Money et le numéro du compte.
  late String _method = ref.read(authProvider).valueOrNull?.paymentProvider ?? 'tmoney';
  late final _phone = TextEditingController(
    text: ref.read(authProvider).valueOrNull?.paymentPhone ?? ref.read(authProvider).valueOrNull?.phone ?? '',
  );
  _Step _step = _Step.choose;
  PaymentInfo? _payment;
  bool _busy = false;
  String? _phoneError;
  Timer? _poll;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(kSecondTick, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await ref.read(bookingRepositoryProvider).get(widget.reference);
      if (!mounted) return;
      setState(() => _booking = b);
      if (b.status == 'confirmed') _done();
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  Duration get _remaining {
    final exp = _booking?.expiresAt;
    if (exp == null) return Duration.zero;
    final d = exp.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _phoneError = null;
    });
    try {
      final payment = await ref
          .read(bookingRepositoryProvider)
          .pay(widget.reference, method: _method, phone: _method == 'card' ? null : _phone.text);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _step = _Step.waiting;
      });
      _poll?.cancel();
      _poll = Timer.periodic(kPaymentPollInterval, (_) => _check());
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _phoneError = e.fieldErrors['phone']);
      if (e.isNetwork) {
        // U4 : la demande est peut-être partie. Réessayer ne crée pas de 2e paiement.
        GlowSnack.error(
          context,
          'Connexion instable. Si une demande de paiement est arrivée sur votre téléphone, validez-la ; '
          'sinon réessayez : vous ne paierez pas deux fois.',
        );
      } else if (e.fieldErrors['phone'] == null) {
        GlowSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    try {
      final b = await ref.read(bookingRepositoryProvider).get(widget.reference);
      if (!mounted) return;
      setState(() => _booking = b);
      if (b.status == 'confirmed') {
        _done();
      } else if (b.payment?.status == 'failed') {
        _poll?.cancel();
        setState(() => _step = _Step.choose);
        GlowSnack.error(context, 'Le paiement a échoué ou a été refusé. Vous pouvez réessayer.');
      } else if (b.status != 'pending_payment') {
        _poll?.cancel();
        GlowSnack.error(context, 'Le délai de paiement est dépassé. Refaites une réservation.');
        context.pop();
      }
    } catch (_) {
      // Réseau instable : on réessaiera au prochain tic.
    }
  }

  Future<void> _simulate(bool success) async {
    final id = _payment?.id;
    if (id == null) return;
    try {
      await ref.read(bookingRepositoryProvider).simulate(id, success: success);
      await _check();
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    }
  }

  void _done() {
    _poll?.cancel();
    ref.invalidate(myBookingsProvider);
    context.go('/booking/${widget.reference}/success');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final booking = _booking;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: booking == null
            ? (_loadError != null ? GlowErrorState(message: '$_loadError', onRetry: _load) : const SkeletonPage(count: 3, leading: SkeletonLeading.none, trailing: true))
            : ListView(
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
                      _Countdown(remaining: _remaining),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('PAIEMENT', style: t.labelSmall),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _step == _Step.choose ? 'Confirmez votre rendez-vous' : 'Validez sur votre téléphone',
                    style: t.headlineLarge,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  BookingSummaryCard(booking: booking),
                  const SizedBox(height: AppSpacing.xl),
                  if (_step == _Step.choose) ..._chooser(context) else ..._waiting(context),
                ],
              ),
      ),
    );
  }

  List<Widget> _chooser(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final price = MoneyFormatter().format(_booking!.price);
    return [
      Text('MOYEN DE PAIEMENT', style: t.labelSmall),
      const SizedBox(height: AppSpacing.sm),
      _MethodTile(
        label: 'T-Money',
        subtitle: 'Mobile money Togocom',
        icon: IconsaxPlusLinear.mobile,
        selected: _method == 'tmoney',
        onTap: () => setState(() => _method = 'tmoney'),
      ),
      _MethodTile(
        label: 'Flooz',
        subtitle: 'Mobile money Moov Africa',
        icon: IconsaxPlusLinear.mobile,
        selected: _method == 'flooz',
        onTap: () => setState(() => _method = 'flooz'),
      ),
      _MethodTile(
        label: 'Carte bancaire',
        subtitle: 'Bientôt disponible',
        icon: IconsaxPlusLinear.card,
        selected: false,
        onTap: null,
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          hintText: 'Numéro ${_method == 'flooz' ? 'Flooz' : 'T-Money'} (+228…)',
          prefixIcon: const Icon(IconsaxPlusLinear.call),
          errorText: _phoneError,
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      // Jamais de promesse d'annulation gratuite à moins de 24 h du rendez-vous.
      if (_booking != null)
        Text(cancellationNote(_booking!.startsAt, DateTime.now()), style: t.bodySmall?.copyWith(color: c.inkMuted)),
      const SizedBox(height: AppSpacing.xl),
      PillButton(
        label: _busy ? 'Envoi…' : 'Payer $price',
        trailing: IconsaxPlusLinear.arrow_right,
        onPressed: _busy || _remaining == Duration.zero ? null : _pay,
      ),
    ];
  }

  List<Widget> _waiting(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final payment = _payment!;
    return [
      Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(color: c.primarySoft, borderRadius: AppRadius.card),
        child: Column(
          children: [
            const GlowLoader(),
            const SizedBox(height: AppSpacing.md),
            Text(
              payment.instructions ?? 'Validez le paiement sur votre téléphone.',
              style: t.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Cette page se met à jour automatiquement, même si la connexion coupe un instant. '
              'Ne relancez pas le paiement tant que la demande est sur votre téléphone.',
              style: t.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      if (payment.isDemo) ...[
        const SizedBox(height: AppSpacing.xl),
        Text('MODE DÉMO', style: t.labelSmall),
        const SizedBox(height: AppSpacing.xs),
        PillButton(label: 'Simuler la validation', onPressed: () => _simulate(true)),
        const SizedBox(height: AppSpacing.sm),
        PillButton(label: 'Simuler un refus', style: PillButtonStyle.secondary, onPressed: () => _simulate(false)),
      ],
    ];
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Opacity(
        opacity: enabled ? 1 : .5,
        child: AnimatedContainer(
          duration: AppDurations.micro,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppRadius.content,
            border: Border.all(color: selected ? c.ink : c.surface, width: 1.5),
          ),
          child: ListTile(
            onTap: onTap,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.content),
            leading: Icon(icon, color: c.ink),
            title: Text(label, style: t.titleSmall),
            subtitle: Text(subtitle, style: t.bodySmall),
            trailing: Icon(
              selected ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.record,
              color: selected ? c.ink : c.line,
            ),
          ),
        ),
      ),
    );
  }
}

/// Temps restant avant libération du créneau (blocage de 15 min côté serveur).
class _Countdown extends StatelessWidget {
  const _Countdown({required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final mm = remaining.inMinutes.toString().padLeft(2, '0');
    final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    final urgent = remaining.inMinutes < 3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.pill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(IconsaxPlusLinear.timer_1, size: 16, color: urgent ? c.danger : c.inkMuted),
          const SizedBox(width: AppSpacing.xxs),
          Text('Créneau gardé $mm:$ss', style: t.labelMedium?.copyWith(color: urgent ? c.danger : c.ink)),
        ],
      ),
    );
  }
}
