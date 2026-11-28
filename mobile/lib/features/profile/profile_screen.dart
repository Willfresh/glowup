import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/theme.dart';
import '../../core/theme_mode.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final user = ref.watch(authProvider).valueOrNull;
    final mode = ref.watch(themeModeProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: glowNavClearance(context)),
          children: [
            const GlowScreenHeader(eyebrow: 'Mon compte', title: 'Profil', showBack: false),
            if (user == null)
              GuestPrompt(from: '/profile')
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
                  child: Row(
                    children: [
                      GlowAvatar(name: user.name, url: user.photo, size: 56),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name, style: t.titleLarge),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(user.phone ?? user.email ?? '', style: t.bodySmall),
                            if (user.isSalon) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xxs,
                                ),
                                decoration: BoxDecoration(color: c.decorSoft, borderRadius: AppRadius.pill),
                                child: Text('Compte professionnel', style: t.labelMedium),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (user != null && user.isSalon)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
                child: PillButton(
                  label: 'Mon espace salon',
                  trailing: IconsaxPlusLinear.shop,
                  onPressed: () => context.go('/pro/agenda'),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, AppSpacing.xs),
              child: Text('Apparence'.toUpperCase(), style: t.labelSmall),
            ),
            GlowChipRow(
              children: [
                for (final (m, label, icon) in [
                  (ThemeMode.system, 'Système', IconsaxPlusLinear.mobile),
                  (ThemeMode.light, 'Clair', IconsaxPlusLinear.sun_1),
                  (ThemeMode.dark, 'Sombre', IconsaxPlusLinear.moon),
                ])
                  GlowChip(
                    label: label,
                    icon: icon,
                    selected: mode == m,
                    onTap: () => ref.read(themeModeProvider.notifier).state = m,
                  ),
              ],
            ),
            if (user != null) ...[
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                child: PillButton(
                  label: 'Se déconnecter',
                  style: PillButtonStyle.secondary,
                  trailing: IconsaxPlusLinear.logout,
                  onPressed: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) GlowSnack.show(context, 'Vous êtes déconnecté.');
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Invitation à se connecter, pour les onglets réservés aux comptes.
class GuestPrompt extends StatelessWidget {
  const GuestPrompt({super.key, required this.from, this.icon = IconsaxPlusLinear.user, this.title});

  final String from;
  final IconData icon;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return GlowEmptyState(
      icon: icon,
      title: title ?? 'Connectez-vous',
      subtitle: 'Créez un compte ou connectez-vous pour réserver et suivre vos rendez-vous.',
      actionLabel: 'Se connecter',
      onAction: () => context.push('/login?from=$from'),
    );
  }
}
