import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/data_saver.dart';
import '../../core/theme.dart';
import '../../core/theme_mode.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import 'legal_links.dart';
import 'profile_plus.dart';
import 'profile_plus_screens.dart';

/// Onglet Profil (CONCEPTION §16, §20) : identité, beauté, paiement, préférences, sécurité, aide.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final user = ref.watch(authProvider).valueOrNull;
    final mode = ref.watch(themeModeProvider);

    if (user == null) {
      return Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(bottom: glowNavClearance(context)),
            children: [
              const GlowScreenHeader(eyebrow: 'Mon compte', title: 'Profil', showBack: false),
              const GuestPrompt(from: '/profile'),
              const SizedBox(height: AppSpacing.xl),
              SettingsGroup(
                title: 'Aide',
                children: [
                  SettingsTile(
                    icon: IconsaxPlusLinear.message_question,
                    title: 'Aide et contact',
                    subtitle: 'Questions fréquentes',
                    onTap: () => context.push('/profile/help'),
                  ),
                ],
              ),
              const _Legal(),
            ],
          ),
        ),
      );
    }

    final client = !user.isSalon;
    final completion = profileCompletion(user);
    final lock = ref.watch(appLockProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: glowNavClearance(context)),
          children: [
            const GlowScreenHeader(eyebrow: 'Mon compte', title: 'Profil', showBack: false),
            _IdentityCard(user: user),
            if (client && completion.done < completion.total)
              _CompletionCard(completion: completion).entrance(context, 1),
            if (user.isSalon)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
                child: PillButton(
                  label: 'Mon espace salon',
                  trailing: IconsaxPlusLinear.shop,
                  onPressed: () => context.go('/pro/agenda'),
                ),
              ),
            SettingsGroup(
              title: 'Mon compte',
              children: [
                SettingsTile(
                  icon: IconsaxPlusLinear.user_edit,
                  title: 'Informations personnelles',
                  subtitle: 'Nom, téléphone, e-mail',
                  onTap: () => context.push('/profile/edit'),
                ),
                SettingsTile(
                  icon: IconsaxPlusLinear.camera,
                  title: 'Photo de profil',
                  subtitle: user.photo == null ? 'Ajoutez une photo' : 'Changer ou retirer',
                  onTap: () => editProfilePhoto(context, ref),
                ),
              ],
            ),
            if (client)
              SettingsGroup(
                title: 'Ma beauté',
                children: [
                  SettingsTile(
                    icon: IconsaxPlusLinear.magic_star,
                    title: 'Profil beauté',
                    subtitle: user.beautyProfile.isEmpty
                        ? 'Cheveux, sensibilités, préférences'
                        : user.shareBeautyProfile
                        ? 'Partagé avec vos salons'
                        : 'Rempli · non partagé',
                    onTap: () => context.push('/profile/beauty'),
                  ),
                  SettingsTile(
                    icon: IconsaxPlusLinear.clock,
                    title: 'Historique beauté',
                    subtitle: 'Vos rendez-vous passés, à refaire en un geste',
                    onTap: () => context.go('/bookings'),
                  ),
                  SettingsTile(
                    icon: IconsaxPlusLinear.heart,
                    title: 'Mes favoris',
                    onTap: () => context.push('/favorites'),
                  ),
                  SettingsTile(
                    icon: IconsaxPlusLinear.bag_2,
                    title: 'Mes commandes',
                    subtitle: 'Articles des boutiques des salons',
                    onTap: () => context.push('/orders'),
                  ),
                ],
              ),
            if (client)
              SettingsGroup(
                title: 'Paiement et livraison',
                children: [
                  SettingsTile(
                    icon: IconsaxPlusLinear.mobile,
                    title: 'Mobile money',
                    subtitle: user.paymentPhone == null
                        ? 'Numéro prérempli au paiement'
                        : '${user.paymentProvider == 'flooz' ? 'Flooz' : 'T-Money'} · ${user.paymentPhone}',
                    onTap: () => context.push('/profile/payment'),
                  ),
                  SettingsTile(
                    icon: IconsaxPlusLinear.location,
                    title: 'Mes adresses',
                    subtitle: 'Proposées au moment de la livraison',
                    onTap: () => context.push('/profile/addresses'),
                  ),
                ],
              ),
            SettingsGroup(
              title: 'Préférences',
              children: [
                SettingsTile(
                  icon: IconsaxPlusLinear.notification,
                  title: 'Notifications',
                  subtitle: notificationSummary(user),
                  onTap: () => context.push('/profile/notifications'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const SettingsIcon(icon: IconsaxPlusLinear.brush_2),
                          const SizedBox(width: AppSpacing.sm),
                          Text('Apparence', style: t.titleSmall),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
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
                    ],
                  ),
                ),
                SettingsSwitchTile(
                  icon: IconsaxPlusLinear.data,
                  title: 'Économiseur de données',
                  subtitle: 'Photos allégées, plans chargés à la demande',
                  value: ref.watch(dataSaverProvider),
                  onChanged: (v) => ref.read(dataSaverProvider.notifier).set(v),
                ),
              ],
            ),
            SettingsGroup(
              title: 'Sécurité',
              children: [
                SettingsSwitchTile(
                  icon: IconsaxPlusLinear.finger_scan,
                  title: 'Verrouiller GlowUp',
                  subtitle: 'Empreinte, visage ou code de votre téléphone',
                  value: lock,
                  onChanged: (v) => toggleAppLock(context, ref, v),
                ),
                SettingsTile(
                  icon: IconsaxPlusLinear.password_check,
                  title: 'Mot de passe',
                  subtitle: 'Changer votre mot de passe',
                  onTap: () => context.push('/profile/password'),
                ),
              ],
            ),
            SettingsGroup(
              title: 'Aide',
              children: [
                SettingsTile(
                  icon: IconsaxPlusLinear.message_question,
                  title: 'Aide et contact',
                  subtitle: 'Questions fréquentes, écrire à l\'équipe',
                  onTap: () => context.push('/profile/help'),
                ),
              ],
            ),
            const _Legal(),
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
            // Discret mais toujours accessible (exigence Google Play).
            Center(
              child: TextButton(
                onPressed: () => context.push('/profile/delete'),
                child: Text('Supprimer mon compte', style: t.bodySmall?.copyWith(color: c.inkMuted)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legal extends StatelessWidget {
  const _Legal();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xxs, bottom: AppSpacing.xs),
            child: Text('Informations'.toUpperCase(), style: t.labelSmall),
          ),
          const LegalLinks(),
        ],
      ),
    );
  }
}

/// Carte d'identité : photo (touchable, badge appareil photo), nom, contact.
class _IdentityCard extends ConsumerWidget {
  const _IdentityCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Changer la photo de profil',
              child: GestureDetector(
                onTap: () => editProfilePhoto(context, ref),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GlowAvatar(name: user.name, url: user.photoThumb ?? user.photo, size: 72, ring: true),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c.ink,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.surface, width: 2),
                        ),
                        child: Icon(IconsaxPlusBold.camera, size: 14, color: c.onInk),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: t.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(user.phone ?? user.email ?? '', style: t.bodySmall),
                  if (user.phone != null && user.email != null) Text(user.email!, style: t.bodySmall),
                  if (user.isSalon) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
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
    );
  }
}

/// « Complétez votre profil » : ce qui reste, en vrai (photo, e-mail, profil beauté, mobile money).
class _CompletionCard extends ConsumerWidget {
  const _CompletionCard({required this.completion});

  final ProfileCompletion completion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final next = completion.next!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
      child: Material(
        color: c.ink,
        borderRadius: AppRadius.card,
        child: InkWell(
          borderRadius: AppRadius.card,
          onTap: () => next.path == '/profile/photo' ? editProfilePhoto(context, ref) : context.push(next.path),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: completion.done / completion.total,
                        strokeWidth: 4,
                        backgroundColor: c.onInk.withValues(alpha: .15),
                        valueColor: AlwaysStoppedAnimation(c.decorSoft),
                      ),
                      Text('${completion.done}/${completion.total}', style: t.labelMedium?.copyWith(color: c.onInk)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Complétez votre profil', style: t.titleSmall?.copyWith(color: c.onInk)),
                      const SizedBox(height: 2),
                      Text(next.label, style: t.bodySmall?.copyWith(color: c.onInk.withValues(alpha: .75))),
                    ],
                  ),
                ),
                Icon(IconsaxPlusLinear.arrow_right_3, color: c.onInk, size: 18),
              ],
            ),
          ),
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
      onAction: () => context.push(loginPath(from)),
    );
  }
}
