import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../profile/legal_links.dart';
import 'auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.from});

  final String? from;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;
  bool _pro = false;
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      await ref
          .read(authProvider.notifier)
          .register(
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            password: _password.text,
            professional: _pro,
          );
      if (!mounted) return;
      GlowSnack.success(context, 'Bienvenue sur ${AppConfig.appName} !');
      context.go(afterLogin(widget.from, ref.read(authProvider).valueOrNull));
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

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          children: [
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: GlowRoundButton(
                icon: IconsaxPlusLinear.arrow_left,
                semanticLabel: 'Retour',
                onTap: () => context.canPop() ? context.pop() : context.go('/login'),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Créer un compte', style: t.displayMedium),
            const SizedBox(height: AppSpacing.xs),
            Text('Réservez vos soins en quelques secondes.', style: t.bodyMedium?.copyWith(color: c.inkMuted)),
            const SizedBox(height: AppSpacing.xl),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'Nom complet',
                prefixIcon: const Icon(IconsaxPlusLinear.user),
                errorText: _errors['name'],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'Téléphone (+228…)',
                prefixIcon: const Icon(IconsaxPlusLinear.mobile),
                errorText: _errors['phone'],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'E-mail (facultatif)',
                prefixIcon: const Icon(IconsaxPlusLinear.sms),
                errorText: _errors['email'],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _password,
              obscureText: _hidden,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: 'Mot de passe (8 caractères min.)',
                prefixIcon: const Icon(IconsaxPlusLinear.lock),
                errorText: _errors['password'],
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Afficher' : 'Masquer',
                  icon: Icon(_hidden ? IconsaxPlusLinear.eye : IconsaxPlusLinear.eye_slash),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
              child: SwitchListTile(
                value: _pro,
                onChanged: (v) => setState(() => _pro = v),
                shape: RoundedRectangleBorder(borderRadius: AppRadius.content),
                title: Text('Je suis un professionnel', style: t.titleSmall),
                subtitle: Text('Salon, institut, barbier ou indépendant', style: t.bodySmall),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // Consentement : liens vers les textes complets (CONCEPTION §17).
            Wrap(
              children: [
                Text('En créant un compte, vous acceptez les ', style: t.bodySmall),
                GestureDetector(
                  onTap: () => openLegal('/cgu'),
                  child: Text(
                    "conditions d'utilisation",
                    style: t.bodySmall?.copyWith(decoration: TextDecoration.underline),
                  ),
                ),
                Text(' et la ', style: t.bodySmall),
                GestureDetector(
                  onTap: () => openLegal('/confidentialite'),
                  child: Text(
                    'politique de confidentialité',
                    style: t.bodySmall?.copyWith(decoration: TextDecoration.underline),
                  ),
                ),
                Text('.', style: t.bodySmall),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            PillButton(label: _busy ? 'Création…' : 'Créer mon compte', onPressed: _busy ? null : _submit),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
