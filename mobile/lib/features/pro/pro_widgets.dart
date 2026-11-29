import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';

import '../../core/api/pro_models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';

/// « 2026-12-07 » (jour local), format attendu par l'API.
String apiDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// Carte de section : surface arrondie, titre en capitales espacées.
class ProSection extends StatelessWidget {
  const ProSection({super.key, this.title, required this.child, this.trailing, this.padding});

  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xxs, 0, AppSpacing.xxs, AppSpacing.xs),
            child: Row(
              children: [
                Expanded(child: Text(title!.toUpperCase(), style: t.labelSmall)),
                ?trailing,
              ],
            ),
          ),
        Container(
          width: double.infinity,
          padding: padding ?? const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
          child: child,
        ),
      ],
    );
  }
}

/// Bandeau d'état du salon (validation en cours, refus, suspension).
class SalonStatusBanner extends StatelessWidget {
  const SalonStatusBanner({super.key, required this.salon});

  final ProSalon salon;

  @override
  Widget build(BuildContext context) {
    if (salon.isApproved) return const SizedBox.shrink();
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final (color, icon, text) = switch (salon.status) {
      'rejected' => (
        c.danger,
        IconsaxPlusLinear.close_circle,
        'Fiche refusée${salon.rejectionReason == null ? '' : ' : ${salon.rejectionReason}'}. Corrigez-la : elle repartira en validation.',
      ),
      'suspended' => (c.danger, IconsaxPlusLinear.danger, 'Salon suspendu. Contactez GlowUp.'),
      _ => (
        c.warning,
        IconsaxPlusLinear.timer_1,
        'Votre salon est en cours de validation. Il sera visible des clients dès qu\'il sera approuvé.',
      ),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: AppRadius.content),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: t.bodyMedium?.copyWith(color: c.ink)),
          ),
        ],
      ),
    );
  }
}

/// Pastille de statut d'un RDV côté salon.
class ProStatusPill extends StatelessWidget {
  const ProStatusPill({super.key, required this.booking});

  final ProBooking booking;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (booking.status) {
      'confirmed' => c.success,
      'pending_payment' => c.warning,
      'completed' => c.inkMuted,
      _ => c.danger,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: AppRadius.pill),
      child: Text(booking.statusLabel, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
    );
  }
}

/// Écran affiché tant que le compte pro n'a pas de salon.
class NoSalonYet extends StatelessWidget {
  const NoSalonYet({super.key});

  @override
  Widget build(BuildContext context) => GlowEmptyState(
    icon: IconsaxPlusLinear.shop_add,
    title: 'Créez votre salon',
    subtitle: 'Quelques informations suffisent. Vous ajouterez prestations, horaires et photos ensuite.',
    actionLabel: 'Commencer',
    onAction: () => context.push('/pro/setup'),
  );
}

/// Champ texte avec libellé au-dessus (formulaires pro).
class ProField extends StatelessWidget {
  const ProField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.keyboardType,
    this.maxLines = 1,
    this.icon,
    this.onTap,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final TextInputType? keyboardType;
  final int maxLines;
  final IconData? icon;

  /// Champ de choix (non saisissable) : ouvre un sélecteur au toucher.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlowFieldLabel(label),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            readOnly: onTap != null,
            onTap: onTap,
            maxLines: maxLines,
            minLines: 1,
            textInputAction: maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
            decoration: InputDecoration(
              hintText: hint,
              errorText: error,
              errorMaxLines: 3,
              prefixIcon: icon == null ? null : Icon(icon),
              suffixIcon: onTap == null ? null : const Icon(IconsaxPlusLinear.arrow_down_1),
            ),
          ),
        ],
      ),
    );
  }
}

/// Saisie d'un motif (annulation par le salon). `null` si abandon.
Future<String?> askReason(BuildContext context, {required String title, required String hint}) async {
  final ctrl = TextEditingController();
  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Retour')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Confirmer')),
      ],
    ),
  );
  ctrl.dispose();
  return (res == null || res.isEmpty) ? null : res;
}
