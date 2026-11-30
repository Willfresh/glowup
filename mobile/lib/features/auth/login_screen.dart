import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.from});

  /// Écran à rouvrir après connexion.
  final String? from;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      await ref.read(authProvider.notifier).login(_login.text, _password.text);
      if (mounted) context.go(afterLogin(widget.from, ref.read(authProvider).valueOrNull));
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
            Row(
              children: [
                GlowRoundButton(
                  icon: IconsaxPlusLinear.arrow_left,
                  semanticLabel: 'Retour',
                  onTap: () => context.canPop() ? context.pop() : context.go('/home'),
                ),
                Expanded(child: const Center(child: GlowLockup(size: 30))),
                const SizedBox(width: 42),
              ],
            ),
            const SizedBox(height: AppSpacing.huge),
            Text('Bon retour', style: t.displayMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Connectez-vous pour réserver et retrouver vos rendez-vous.',
              style: t.bodyMedium?.copyWith(color: c.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            TextField(
              controller: _login,
              // Le message d'erreur s'efface dès qu'on corrige.
              onChanged: (_) => _errors.isEmpty ? null : setState(() => _errors = const {}),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email, AutofillHints.telephoneNumber],
              decoration: InputDecoration(
                hintText: 'Téléphone ou e-mail',
                prefixIcon: const Icon(IconsaxPlusLinear.sms),
                errorText: _errors['login'],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _password,
              onChanged: (_) => _errors.isEmpty ? null : setState(() => _errors = const {}),
              obscureText: _hidden,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                hintText: 'Mot de passe',
                prefixIcon: const Icon(IconsaxPlusLinear.lock),
                errorText: _errors['password'],
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Afficher' : 'Masquer',
                  icon: Icon(_hidden ? IconsaxPlusLinear.eye : IconsaxPlusLinear.eye_slash),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => GlowSnack.show(context, 'Réinitialisation du mot de passe : bientôt disponible.'),
                child: const Text('Mot de passe oublié ?'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PillButton(label: _busy ? 'Connexion…' : 'Se connecter', onPressed: _busy ? null : _submit),
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Pas encore de compte ?', style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                TextButton(
                  onPressed: () => context.push(
                    '/register${widget.from == null ? '' : '?from=${Uri.encodeComponent(widget.from!)}'}',
                  ),
                  child: const Text('Créer un compte'),
                ),
              ],
            ),
            Center(
              child: TextButton(
                onPressed: () => context.go('/home'),
                child: Text('Continuer sans compte', style: t.labelLarge?.copyWith(color: c.inkMuted)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
