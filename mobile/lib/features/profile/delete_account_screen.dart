import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';

/// Supprimer son compte (CONCEPTION §17, exigence Google Play) : explication
/// claire de ce qui est effacé et gardé, mot de passe, confirmation explicite.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _confirmed = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).deleteAccount(_password.text);
      if (!mounted) return;
      context.go('/home');
      GlowSnack.show(context, 'Votre compte a été supprimé. À bientôt sur GlowUp.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fieldErrors['password'] ?? e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final user = ref.watch(authProvider).valueOrNull;
    Widget bullet(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('•  ', style: t.bodyMedium),
          Expanded(child: Text(text, style: t.bodyMedium)),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
          children: [
            const GlowScreenHeader(
              eyebrow: 'Mon compte',
              title: 'Supprimer mon compte',
              showBack: true,
              padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
            ),
            Text('Ce qui est effacé', style: t.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            bullet('Votre nom, votre téléphone, votre e-mail, votre mot de passe et votre photo.'),
            bullet('Vos favoris, vos conversations, vos notifications.'),
            const SizedBox(height: AppSpacing.md),
            Text('Ce qui est gardé, sans votre nom', style: t.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            bullet('L\'historique de vos rendez-vous passés : le salon en a besoin pour ses comptes.'),
            bullet('Vos avis, signés « Ancienne cliente ».'),
            if (user?.isSalon ?? false) bullet('Votre salon est retiré de GlowUp.'),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
              child: Text(
                'Pas encore possible si vous avez un rendez-vous à venir (annulez-le d\'abord) '
                'ou un remboursement en cours. La suppression est définitive ; '
                'vous pourrez recréer un compte plus tard avec le même numéro.',
                style: t.bodySmall,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const GlowFieldLabel('Mot de passe'),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Pour confirmer que c\'est bien vous',
                prefixIcon: const Icon(IconsaxPlusLinear.lock),
                errorText: _error,
                errorMaxLines: 4,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            CheckboxListTile(
              value: _confirmed,
              onChanged: (v) => setState(() => _confirmed = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text('Je comprends que la suppression est définitive.', style: t.bodyMedium),
            ),
            const SizedBox(height: AppSpacing.md),
            PillButton(
              label: _busy ? 'Suppression…' : 'Supprimer définitivement',
              onPressed: _busy || !_confirmed || _password.text.isEmpty ? null : _delete,
            ),
          ],
        ),
      ),
    );
  }
}
