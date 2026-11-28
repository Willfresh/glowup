import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/config/app_config.dart';
import '../../core/money/money_formatter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/theme_mode.dart';

/// Écran de validation de la palette (kit : « valider la palette tôt »).
/// Montre les tokens et un échantillon de carte salon en clair et en sombre.
class PalettePreviewScreen extends ConsumerWidget {
  const PalettePreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    final swatches = <(String, Color, Color)>[
      ('Fond (bg)', c.bg, c.ink),
      ('Surface', c.surface, c.ink),
      ('Encre (ink)', c.ink, c.onInk),
      ('Encre douce', c.inkMuted, c.bg),
      ('Café (primary)', c.primary, c.onPrimary),
      ('Café doux', c.primarySoft, c.ink),
      ('Rose décor', c.decor, c.ink),
      ('Rose doux', c.decorSoft, c.ink),
      ('Ligne', c.line, c.ink),
      ('Succès', c.success, c.onPrimary),
      ('Alerte', c.warning, c.onPrimary),
      ('Danger', c.danger, c.onPrimary),
    ];

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CHARTE', style: t.labelSmall?.copyWith(color: c.inkMuted, letterSpacing: 2)),
                      Text(AppConfig.appName, style: t.headlineMedium),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => ref.read(themeModeProvider.notifier).state =
                      dark ? ThemeMode.light : ThemeMode.dark,
                  icon: Icon(dark ? IconsaxPlusLinear.sun_1 : IconsaxPlusLinear.moon),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpacing.xs,
              crossAxisSpacing: AppSpacing.xs,
              childAspectRatio: 1.25,
              children: [
                for (final (name, color, on) in swatches)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: AppRadius.small,
                      border: Border.all(color: c.line),
                    ),
                    alignment: Alignment.bottomLeft,
                    child: Text(name, style: t.labelSmall?.copyWith(color: on)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Exemple de carte salon', style: t.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            const _SalonCardSample(),
            const SizedBox(height: AppSpacing.xl),
            PillButton(label: 'Réserver', trailing: IconsaxPlusLinear.arrow_right, onPressed: () {}),
            const SizedBox(height: AppSpacing.sm),
            PillButton(label: 'Voir les avis', style: PillButtonStyle.secondary, onPressed: () {}),
          ],
        ),
      ),
    );
  }
}

class _SalonCardSample extends StatelessWidget {
  const _SalonCardSample();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final price = MoneyFormatter().format(7500);

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadius.card,
        boxShadow: AppShadows.soft(c),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Container(
                height: 150,
                color: c.photoFallback,
                alignment: Alignment.center,
                child: Icon(IconsaxPlusLinear.scissor, color: c.onPhoto, size: 40),
              ),
              Positioned(
                top: AppSpacing.sm,
                left: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                  decoration: BoxDecoration(color: c.decorSoft, borderRadius: AppRadius.pill),
                  child: Text('-20 % cette semaine', style: t.labelSmall?.copyWith(color: c.ink)),
                ),
              ),
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: CircleAvatar(
                  backgroundColor: c.surface,
                  child: Icon(IconsaxPlusBold.heart, color: c.decor),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('INSTITUT · BÈ, LOMÉ', style: t.labelSmall?.copyWith(color: c.inkMuted, letterSpacing: 1.5)),
                const SizedBox(height: AppSpacing.xxs),
                Text('Maison Akossiwa', style: t.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      Icon(i < 4 ? IconsaxPlusBold.star_1 : IconsaxPlusLinear.star_1, size: 16, color: c.decor),
                    const SizedBox(width: AppSpacing.xs),
                    Text('4,8 · 126 avis', style: t.bodySmall?.copyWith(color: c.inkMuted)),
                    const Spacer(),
                    Text('dès $price', style: t.titleSmall?.copyWith(color: c.primary)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
