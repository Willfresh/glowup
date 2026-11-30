import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';

/// Modifier son profil (CONCEPTION §16) : nom libre ; téléphone et e-mail
/// demandent le mot de passe actuel (P1).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final _user = ref.read(authProvider).valueOrNull;
  late final _name = TextEditingController(text: _user?.name);
  late final _phone = TextEditingController(text: _user?.phone);
  late final _email = TextEditingController(text: _user?.email);
  final _password = TextEditingController();
  Map<String, String> _errors = const {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_phone, _email]) {
      c.addListener(() => setState(() {})); // le champ mot de passe apparaît dès qu'un identifiant change
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  String _norm(String? v) => (v ?? '').replaceAll(RegExp(r'[\s.\-()]'), '');

  bool get _loginChanged => _norm(_phone.text) != _norm(_user?.phone) || _email.text.trim() != (_user?.email ?? '');

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      await ref
          .read(authProvider.notifier)
          .updateProfile(
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            currentPassword: _loginChanged ? _password.text : null,
          );
      if (!mounted) return;
      GlowSnack.success(context, 'Profil mis à jour.');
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
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    if (_user == null) {
      return const Scaffold(
        body: SafeArea(
          child: GlowEmptyState(icon: IconsaxPlusLinear.user, title: 'Connectez-vous'),
        ),
      );
    }
    InputDecoration deco(String key, String hint, IconData icon) =>
        InputDecoration(hintText: hint, prefixIcon: Icon(icon), errorText: _errors[key]);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
          children: [
            const GlowScreenHeader(
              eyebrow: 'Mon compte',
              title: 'Modifier mon profil',
              showBack: true,
              padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
            ),
            const GlowFieldLabel('Nom'),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: deco('name', 'Prénom et nom', IconsaxPlusLinear.user),
            ),
            const SizedBox(height: AppSpacing.md),
            const GlowFieldLabel('Téléphone'),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: deco('phone', '+228 90 00 00 00', IconsaxPlusLinear.call),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text('Il sert à vous connecter et à recevoir les SMS de vos rendez-vous.', style: t.bodySmall),
            const SizedBox(height: AppSpacing.md),
            const GlowFieldLabel('E-mail (facultatif)'),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: deco('email', 'vous@exemple.tg', IconsaxPlusLinear.sms),
            ),
            if (_loginChanged) ...[
              const SizedBox(height: AppSpacing.lg),
              const GlowFieldLabel('Mot de passe actuel'),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: deco('current_password', 'Pour confirmer ce changement', IconsaxPlusLinear.lock),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Demandé pour changer de téléphone ou d\'e-mail : personne d\'autre ne peut le faire à votre place.',
                style: t.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            PillButton(label: _busy ? 'Enregistrement…' : 'Enregistrer', onPressed: _busy ? null : _save),
          ],
        ),
      ),
    );
  }
}
