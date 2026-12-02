import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../location/search_area.dart';
import '../shop/shop.dart';
import 'profile_plus.dart';
import '../../core/widgets/skeletons.dart';

/// Écrans du profil haut de gamme (CONCEPTION §20) et composants de réglages.

// ---------------------------------------------------------------------------
// Composants
// ---------------------------------------------------------------------------

/// Pastille d'icône des lignes de réglages.
class SettingsIcon extends StatelessWidget {
  const SettingsIcon({super.key, required this.icon, this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: c.bg, borderRadius: AppRadius.small),
      child: Icon(icon, size: 18, color: color ?? c.ink),
    );
  }
}

/// Groupe de réglages : titre discret, carte blanche, lignes séparées.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xxs, bottom: AppSpacing.xs),
            child: Text(title.toUpperCase(), style: t.labelSmall),
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, indent: 64, color: c.line),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.danger = false,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;

  /// Couleur de l'icône (logo de marque, par ex. WhatsApp).
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        child: Row(
          children: [
            SettingsIcon(icon: icon, color: danger ? c.danger : iconColor),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall?.copyWith(color: danger ? c.danger : null)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: t.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            trailing ??
                (onTap == null
                    ? const SizedBox.shrink()
                    : Icon(IconsaxPlusLinear.arrow_right_3, size: 18, color: c.inkMuted)),
          ],
        ),
      ),
    );
  }
}

class SettingsSwitchTile extends StatelessWidget {
  const SettingsSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: SettingsTile(
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: () => onChanged(!value),
        trailing: Switch.adaptive(value: value, onChanged: onChanged),
      ),
    );
  }
}

/// Écran de réglage : en-tête, contenu défilant, bouton fixe en bas.
class _SettingsPage extends StatelessWidget {
  const _SettingsPage({
    required this.title,
    this.eyebrow = 'Mon compte',
    this.intro,
    required this.children,
    this.action,
  });

  final String title;
  final String eyebrow;
  final String? intro;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlowScreenHeader(eyebrow: eyebrow, title: title, showBack: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: [
                  if (intro != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: Text(intro!, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                    ),
                  ...children,
                ],
              ),
            ),
            if (action != null)
              Container(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.md),
                decoration: BoxDecoration(
                  color: c.bg,
                  border: Border(top: BorderSide(color: c.line)),
                ),
                child: action,
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Photo de profil et verrouillage
// ---------------------------------------------------------------------------

/// Photo de profil : galerie, appareil photo, retrait. Réduite sur le téléphone (H1).
Future<void> editProfilePhoto(BuildContext context, WidgetRef ref) async {
  final user = ref.read(authProvider).valueOrNull;
  if (user == null) return;
  final choice = await showGlowSheet<String>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const GlowSheetTitle(
          'Photo de profil',
          subtitle: 'Visible des salons où vous réservez et de vos conversations.',
        ),
        GlowSheetOption(
          icon: IconsaxPlusLinear.gallery,
          label: 'Choisir dans la galerie',
          onTap: () => Navigator.pop(ctx, 'gallery'),
        ),
        GlowSheetOption(
          icon: IconsaxPlusLinear.camera,
          label: 'Prendre une photo',
          onTap: () => Navigator.pop(ctx, 'camera'),
        ),
        if (user.photo != null)
          GlowSheetOption(
            icon: IconsaxPlusLinear.trash,
            label: 'Retirer la photo',
            color: ctx.colors.danger,
            onTap: () => Navigator.pop(ctx, 'remove'),
          ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  final auth = ref.read(authProvider.notifier);
  try {
    if (choice == 'remove') {
      await auth.removePhoto();
      if (context.mounted) GlowSnack.success(context, 'Photo retirée.');
      return;
    }
    final file = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 82,
      preferredCameraDevice: CameraDevice.front,
    );
    if (file == null) return;
    await auth.uploadPhoto(file.path);
    if (context.mounted) GlowSnack.success(context, 'Photo de profil mise à jour.');
  } on ApiException catch (e) {
    if (context.mounted) GlowSnack.error(context, e.message);
  }
}

/// Activer demande une première vérification (H11) ; un appareil sans verrou ne peut pas l'activer.
Future<void> toggleAppLock(BuildContext context, WidgetRef ref, bool on) async {
  final lock = ref.read(appLockProvider.notifier);
  if (on && !await lock.available()) {
    if (context.mounted) {
      GlowSnack.error(context, "Activez d'abord un code, une empreinte ou le visage dans les réglages du téléphone.");
    }
    return;
  }
  final ok = await lock.set(on);
  if (!context.mounted) return;
  if (ok) {
    GlowSnack.success(
      context,
      on ? 'GlowUp se verrouillera après une minute en arrière-plan.' : 'Verrouillage désactivé.',
    );
  } else {
    GlowSnack.error(context, 'Vérification annulée : le verrouillage reste désactivé.');
  }
}

/// Écran de verrou posé au-dessus de l'appli (MaterialApp.builder).
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> with WidgetsBindingObserver {
  bool _locked = false;
  bool _checkedAtStart = false;
  bool _asking = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Le dialogue système d'empreinte met l'appli en pause : on ne compte pas ce moment.
    if (_asking) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final relock = shouldRelock(
        enabled: ref.read(appLockProvider) && ref.read(authProvider).valueOrNull != null,
        pausedAt: _pausedAt,
        now: DateTime.now(),
      );
      _pausedAt = null;
      if (relock) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await ref.read(appLockProvider.notifier).unlock();
    _asking = false;
    if (mounted && ok) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    // Au démarrage : verrouillé si le réglage est actif et qu'une session existe.
    ref.listen(appLockProvider, (_, on) {
      if (!_checkedAtStart && on && ref.read(authProvider).valueOrNull != null) {
        _checkedAtStart = true;
        setState(() => _locked = true);
        _unlock();
      }
    });
    if (!_locked) return widget.child;
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            color: c.bg,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                      child: Icon(IconsaxPlusLinear.lock_1, size: 36, color: c.ink),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('GlowUp est verrouillé', style: t.headlineSmall, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Déverrouillez avec votre empreinte, votre visage ou le code du téléphone.',
                      style: t.bodyMedium?.copyWith(color: c.inkMuted),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    PillButton(label: 'Déverrouiller', trailing: IconsaxPlusLinear.finger_scan, onPressed: _unlock),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Notifications
// ---------------------------------------------------------------------------

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends ConsumerState<NotificationSettingsScreen> {
  String? _saving;

  Future<void> _set(String key, bool on) async {
    setState(() => _saving = key);
    try {
      await ref.read(authProvider.notifier).patchMe({
        'notification_prefs': {key: on},
      });
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).valueOrNull;
    const icons = {
      'bookings': IconsaxPlusLinear.calendar_2,
      'messages': IconsaxPlusLinear.message,
      'orders': IconsaxPlusLinear.bag_2,
      'reviews': IconsaxPlusLinear.star,
    };
    return _SettingsPage(
      title: 'Notifications',
      intro:
          'Choisissez ce qui vous est envoyé sur le téléphone, par e-mail et par SMS. '
          'Tout reste visible dans la liste des notifications de l\'appli.',
      children: [
        SettingsGroup(
          title: 'Me prévenir pour',
          children: [
            for (final (key, label, hint) in notificationCategories)
              SettingsSwitchTile(
                icon: icons[key]!,
                title: label,
                subtitle: hint,
                value: user?.wants(key) ?? true,
                onChanged: _saving != null ? (_) {} : (v) => _set(key, v),
              ),
          ],
        ),
        const _InfoNote(
          icon: IconsaxPlusLinear.shield_tick,
          text: 'Les remboursements et la validation de votre compte vous sont toujours envoyés.',
        ),
      ],
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: c.inkMuted),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mot de passe
// ---------------------------------------------------------------------------

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _show = false;
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void initState() {
    super.initState();
    for (final c in [_current, _next, _confirm]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _localError {
    if (_next.text.isNotEmpty && _next.text.length < 8) return '8 caractères au moins.';
    if (_confirm.text.isNotEmpty && _confirm.text != _next.text) {
      return 'Les deux mots de passe ne sont pas identiques.';
    }
    return null;
  }

  bool get _ready => _current.text.isNotEmpty && _next.text.length >= 8 && _confirm.text == _next.text;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      await ref.read(authProvider.notifier).changePassword(_current.text, _next.text);
      if (!mounted) return;
      GlowSnack.success(context, 'Mot de passe changé. Vos autres appareils ont été déconnectés.');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      if (e.fieldErrors.isEmpty) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    InputDecoration deco(String hint, String? error) => InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(IconsaxPlusLinear.lock),
      errorText: error,
      suffixIcon: IconButton(
        tooltip: _show ? 'Masquer' : 'Afficher',
        icon: Icon(_show ? IconsaxPlusLinear.eye_slash : IconsaxPlusLinear.eye),
        onPressed: () => setState(() => _show = !_show),
      ),
    );
    return _SettingsPage(
      title: 'Mot de passe',
      eyebrow: 'Sécurité',
      action: PillButton(
        label: _busy ? 'Enregistrement…' : 'Changer le mot de passe',
        onPressed: _busy || !_ready ? null : _save,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlowFieldLabel('Mot de passe actuel'),
              TextField(
                controller: _current,
                obscureText: !_show,
                autofillHints: const [AutofillHints.password],
                decoration: deco('Votre mot de passe actuel', _errors['current_password']),
              ),
              const SizedBox(height: AppSpacing.md),
              const GlowFieldLabel('Nouveau mot de passe'),
              TextField(
                controller: _next,
                obscureText: !_show,
                autofillHints: const [AutofillHints.newPassword],
                decoration: deco('8 caractères au moins', _errors['password']),
              ),
              const SizedBox(height: AppSpacing.xs),
              _StrengthBar(password: _next.text),
              const SizedBox(height: AppSpacing.md),
              const GlowFieldLabel('Confirmer'),
              TextField(
                controller: _confirm,
                obscureText: !_show,
                decoration: deco('Le même, une deuxième fois', _localError),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Par sécurité, vos autres téléphones et ordinateurs seront déconnectés. Celui-ci reste connecté.',
                style: t.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Indication de solidité (longueur, chiffres, lettres, symboles).
class _StrengthBar extends StatelessWidget {
  const _StrengthBar({required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final score = passwordStrength(password);
    final colors = [c.line, c.danger, c.warning, c.success, c.success];
    final labels = ['', 'Faible', 'Moyen', 'Solide', 'Très solide'];
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: AppDurations.micro,
              height: 4,
              decoration: BoxDecoration(color: i < score ? colors[score] : c.line, borderRadius: AppRadius.pill),
            ),
          ),
          if (i < 3) const SizedBox(width: 4),
        ],
        const SizedBox(width: AppSpacing.sm),
        SizedBox(width: 76, child: Text(labels[score], style: Theme.of(context).textTheme.labelSmall)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Mobile money
// ---------------------------------------------------------------------------

class PaymentPrefsScreen extends ConsumerStatefulWidget {
  const PaymentPrefsScreen({super.key});

  @override
  ConsumerState<PaymentPrefsScreen> createState() => _PaymentPrefsScreenState();
}

class _PaymentPrefsScreenState extends ConsumerState<PaymentPrefsScreen> {
  late final _user = ref.read(authProvider).valueOrNull;
  late String _provider = _user?.paymentProvider ?? 'tmoney';
  late final _phone = TextEditingController(text: _user?.paymentPhone ?? _user?.phone ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save({bool clear = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .patchMe(
            clear
                ? {'payment_provider': null, 'payment_phone': null}
                : {'payment_provider': _provider, 'payment_phone': _phone.text.trim()},
          );
      if (!mounted) return;
      GlowSnack.success(context, clear ? 'Numéro retiré.' : 'Numéro enregistré : il sera prérempli au paiement.');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.fieldErrors['payment_phone'] ?? e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    Widget option(String key, String label, String hint) {
      final selected = _provider == key;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            onTap: () => setState(() => _provider = key),
            child: AnimatedContainer(
              duration: AppDurations.micro,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: AppRadius.content,
                border: Border.all(color: selected ? c.ink : c.line, width: selected ? 2 : 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(IconsaxPlusLinear.mobile, color: c.ink),
                      const Spacer(),
                      Icon(
                        selected ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.record,
                        color: selected ? c.ink : c.line,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(label, style: t.titleSmall),
                  Text(hint, style: t.bodySmall),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _SettingsPage(
      title: 'Mobile money',
      eyebrow: 'Paiement',
      intro:
          'Votre numéro est prérempli quand vous payez un rendez-vous ou une commande. Vous pouvez toujours le changer au moment de payer.',
      action: PillButton(label: _busy ? 'Enregistrement…' : 'Enregistrer', onPressed: _busy ? null : () => _save()),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  option('tmoney', 'T-Money', 'Togocom'),
                  const SizedBox(width: AppSpacing.sm),
                  option('flooz', 'Flooz', 'Moov Africa'),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const GlowFieldLabel('Numéro du compte'),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: '90 00 00 00',
                  prefixIcon: const Icon(IconsaxPlusLinear.call),
                  errorText: _error,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('GlowUp ne débite jamais sans votre validation sur le téléphone.', style: t.bodySmall),
              if (_user?.paymentPhone != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _busy ? null : () => _save(clear: true),
                    child: Text('Retirer ce numéro', style: t.bodyMedium?.copyWith(color: c.danger)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Profil beauté
// ---------------------------------------------------------------------------

class BeautyProfileScreen extends ConsumerStatefulWidget {
  const BeautyProfileScreen({super.key});

  @override
  ConsumerState<BeautyProfileScreen> createState() => _BeautyProfileScreenState();
}

class _BeautyProfileScreenState extends ConsumerState<BeautyProfileScreen> {
  late final _user = ref.read(authProvider).valueOrNull;
  late final Map<String, TextEditingController> _fields = {
    for (final (key, _, _) in beautyFields) key: TextEditingController(text: _user?.beautyProfile[key] ?? ''),
  };
  late bool _share = _user?.shareBeautyProfile ?? false;
  bool _busy = false;

  /// Suggestions rapides pour les deux premiers champs (on peut aussi écrire librement).
  static const _suggestions = {
    'hair_type': ['Crépus', 'Frisés', 'Bouclés', 'Défrisés', 'Locks', 'Lisses'],
    'hair_length': ['Très courts', 'Courts', 'Mi-longs', 'Longs'],
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).patchMe({
        'beauty_profile': {for (final e in _fields.entries) e.key: e.value.text.trim()},
        'share_beauty_profile': _share,
      });
      if (!mounted) return;
      GlowSnack.success(context, 'Profil beauté enregistré.');
      context.pop();
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return _SettingsPage(
      title: 'Profil beauté',
      eyebrow: 'Ma beauté',
      intro: 'Le salon prépare mieux votre rendez-vous : moins de questions, le bon temps prévu, les bons produits.',
      action: PillButton(label: _busy ? 'Enregistrement…' : 'Enregistrer', onPressed: _busy ? null : _save),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (key, label, hint) in beautyFields) ...[
                GlowFieldLabel(label),
                if (_suggestions[key] case final options?) ...[
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final o in options)
                        GlowChip(
                          label: o,
                          selected: _fields[key]!.text.trim().toLowerCase() == o.toLowerCase(),
                          onTap: () => setState(() => _fields[key]!.text = o),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                TextField(
                  controller: _fields[key],
                  maxLength: 280,
                  minLines: 1,
                  maxLines: key == 'sensitivities' || key == 'preferences' ? 3 : 1,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: hint, counterText: ''),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          ),
        ),
        SettingsGroup(
          title: 'Confidentialité',
          children: [
            SettingsSwitchTile(
              icon: IconsaxPlusLinear.shield_tick,
              title: 'Partager avec mes salons',
              subtitle: 'Seuls les salons où vous avez rendez-vous le voient, dans leur agenda.',
              value: _share,
              onChanged: (v) => setState(() => _share = v),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
          child: Text(
            "Jamais dans une notification, jamais visible d'un salon où vous n'avez pas réservé. Vous pouvez arrêter le partage à tout moment.",
            style: t.bodySmall?.copyWith(color: c.inkMuted),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Adresses
// ---------------------------------------------------------------------------

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [SavedAddress? address]) async {
    final saved = await showAddressEditor(context, address: address);
    if (saved != null) ref.invalidate(savedAddressesProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, SavedAddress a) async {
    try {
      await ref.read(profileRepositoryProvider).deleteAddress(a.id);
      ref.invalidate(savedAddressesProvider);
      if (context.mounted) GlowSnack.success(context, 'Adresse « ${a.label} » supprimée.');
    } on ApiException catch (e) {
      if (context.mounted) GlowSnack.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final list = ref.watch(savedAddressesProvider);
    final count = list.valueOrNull?.length ?? 0;
    return _SettingsPage(
      title: 'Mes adresses',
      eyebrow: 'Livraison',
      intro: 'Proposées quand vous vous faites livrer une commande. Dix adresses au plus.',
      action: count >= 10
          ? null
          : PillButton(
              label: 'Ajouter une adresse',
              trailing: IconsaxPlusLinear.add,
              onPressed: () => _edit(context, ref),
            ),
      children: [
        const SizedBox(height: AppSpacing.md),
        list.when(
          loading: () => const SkeletonList(count: 3, leading: SkeletonLeading.square, padding: EdgeInsets.zero, shrinkWrap: true),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(savedAddressesProvider)),
          data: (items) => items.isEmpty
              ? const GlowEmptyState(
                  icon: IconsaxPlusLinear.location,
                  title: 'Aucune adresse',
                  subtitle: 'Ajoutez la maison, le bureau… pour vous faire livrer en un geste.',
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                  child: Column(
                    children: [
                      for (final a in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Material(
                            color: c.surface,
                            borderRadius: AppRadius.content,
                            child: InkWell(
                              borderRadius: AppRadius.content,
                              onTap: () => _edit(context, ref, a),
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Row(
                                  children: [
                                    SettingsIcon(
                                      icon: a.label.toLowerCase().contains('bureau')
                                          ? IconsaxPlusLinear.building
                                          : IconsaxPlusLinear.home_2,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(child: Text(a.label, style: t.titleSmall)),
                                              if (a.hasPosition) ...[
                                                const SizedBox(width: AppSpacing.xxs),
                                                Icon(
                                                  IconsaxPlusBold.location_tick,
                                                  size: 14,
                                                  color: c.success,
                                                  semanticLabel: 'Position enregistrée',
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            a.address,
                                            style: t.bodySmall,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Supprimer',
                                      icon: Icon(IconsaxPlusLinear.trash, color: c.inkMuted, size: 20),
                                      onPressed: () => _delete(context, ref, a),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Ajout / modification d'une adresse (libellé, description, position facultative).
Future<SavedAddress?> showAddressEditor(BuildContext context, {SavedAddress? address}) =>
    showGlowSheet<SavedAddress>(context, builder: (_) => _AddressEditor(address: address));

class _AddressEditor extends ConsumerStatefulWidget {
  const _AddressEditor({this.address});

  final SavedAddress? address;

  @override
  ConsumerState<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends ConsumerState<_AddressEditor> {
  late final _label = TextEditingController(text: widget.address?.label ?? '');
  late final _text = TextEditingController(text: widget.address?.address ?? '');
  late (double, double)? _position = widget.address?.hasPosition == true
      ? (widget.address!.lat!, widget.address!.lng!)
      : null;
  bool _locating = false;
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    _label.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await locateForDelivery();
      if (mounted) setState(() => _position = p);
    } on LocateException catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      final saved = await ref
          .read(profileRepositoryProvider)
          .saveAddress(
            id: widget.address?.id,
            label: _label.text,
            address: _text.text,
            lat: _position?.$1,
            lng: _position?.$2,
          );
      if (mounted) Navigator.pop(context, saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      if (e.fieldErrors.isEmpty) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlowSheetTitle(widget.address == null ? 'Nouvelle adresse' : 'Modifier l\'adresse', padding: EdgeInsets.zero),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final l in ['Maison', 'Bureau', 'Famille'])
                GlowChip(label: l, selected: _label.text == l, onTap: () => setState(() => _label.text = l)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _label,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Nom (Maison, Bureau…)',
              counterText: '',
              errorText: _errors['label'],
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _text,
            maxLength: 255,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Quartier, rue, repère, couleur du portail…',
              counterText: '',
              errorText: _errors['address'],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                _position == null ? IconsaxPlusLinear.location : IconsaxPlusBold.location_tick,
                color: _position == null ? c.inkMuted : c.success,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  _position == null ? 'Position facultative : utile au livreur' : 'Position enregistrée',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: _locating ? null : _locate,
                child: Text(_locating ? 'Localisation…' : (_position == null ? 'Je suis ici' : 'Mettre à jour')),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          PillButton(label: _busy ? 'Enregistrement…' : 'Enregistrer', onPressed: _busy ? null : _save),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aide et contact
// ---------------------------------------------------------------------------

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final config = ref.watch(appConfigProvider).valueOrNull;
    final whatsapp = config?.whatsapp;
    final email = config?.email;
    return _SettingsPage(
      title: 'Aide et contact',
      eyebrow: 'Aide',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 0),
          child: Text('Questions fréquentes', style: t.titleMedium),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: Column(
                children: [
                  for (var i = 0; i < faq.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: c.line),
                    ExpansionTile(
                      title: Text(faq[i].$1, style: t.titleSmall),
                      childrenPadding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      iconColor: c.ink,
                      collapsedIconColor: c.inkMuted,
                      children: [Text(faq[i].$2, style: t.bodyMedium?.copyWith(color: c.inkMuted))],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (whatsapp != null || email != null)
          SettingsGroup(
            title: "Écrire à l'équipe GlowUp",
            children: [
              if (whatsapp != null)
                SettingsTile(
                  icon: FontAwesomeIcons.whatsapp.data,
                  iconColor: AppBrandColors.whatsapp,
                  title: 'WhatsApp',
                  subtitle: '+$whatsapp',
                  onTap: () => launchUrl(
                    Uri.parse('https://wa.me/$whatsapp?text=${Uri.encodeComponent('Bonjour GlowUp, ')}'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              if (email != null)
                SettingsTile(
                  icon: IconsaxPlusLinear.sms,
                  title: 'E-mail',
                  subtitle: email,
                  onTap: () => launchUrl(Uri(scheme: 'mailto', path: email, query: 'subject=GlowUp')),
                ),
            ],
          ),
        const _InfoNote(
          icon: IconsaxPlusLinear.message_question,
          text:
              'Pour une question sur un rendez-vous ou une commande, le plus rapide est d\'écrire au salon depuis le rendez-vous.',
        ),
      ],
    );
  }
}
