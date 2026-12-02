import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/api/pro_models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../salons/salon_repository.dart';
import 'pro_repository.dart';
import 'pro_widgets.dart';
import '../../core/widgets/skeletons.dart';

const _durations = [15, 30, 45, 60, 90, 120, 150, 180, 240, 300, 360];

String _durationLabel(int min) => ServiceItem(id: 0, name: '', price: 0, durationMin: min).durationLabel;

/// Prestations du salon : actives puis masquées, ajout et modification.
class ServicesScreen extends ConsumerWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final salon = ref.watch(proSalonProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: salon.when(
          loading: () => const SkeletonPage(leading: SkeletonLeading.none, trailing: true),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proSalonProvider)),
          data: (s) {
            if (s == null) return const NoSalonYet();
            return RefreshIndicator(
              onRefresh: () => ref.refresh(proSalonProvider.future),
              child: ListView(
                padding: EdgeInsets.only(bottom: glowNavClearance(context)),
                children: [
                  GlowScreenHeader(
                    eyebrow: '${s.services.where((x) => x.isActive).length} en ligne',
                    title: 'Prestations',
                    showBack: false,
                    actions: [
                      GlowRoundButton(
                        icon: IconsaxPlusLinear.add,
                        semanticLabel: 'Ajouter une prestation',
                        onTap: () => showServiceEditor(context),
                      ),
                    ],
                  ),
                  if (s.services.isEmpty)
                    GlowEmptyState(
                      icon: IconsaxPlusLinear.scissor,
                      title: 'Aucune prestation',
                      subtitle:
                          'Ajoutez ce que vous proposez, avec le prix et la durée : les clients réservent dessus.',
                      actionLabel: 'Ajouter une prestation',
                      onAction: () => showServiceEditor(context),
                    )
                  else
                    for (final srv in s.services)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.gap),
                        child: Material(
                          color: c.surface,
                          borderRadius: AppRadius.card,
                          child: InkWell(
                            borderRadius: AppRadius.card,
                            onTap: () => showServiceEditor(context, service: srv),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          srv.name,
                                          style: t.titleSmall?.copyWith(color: srv.isActive ? c.ink : c.inkMuted),
                                        ),
                                        const SizedBox(height: AppSpacing.xxs),
                                        Text(
                                          srv.isActive
                                              ? _durationLabel(srv.durationMin)
                                              : '${_durationLabel(srv.durationMin)} · masquée',
                                          style: t.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    MoneyFormatter().format(srv.price),
                                    style: t.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: srv.isActive ? c.ink : c.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Icon(IconsaxPlusLinear.arrow_right_3, size: 18, color: c.inkMuted),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

Future<void> showServiceEditor(BuildContext context, {ProService? service}) => showModalBottomSheet<void>(
  useRootNavigator: true, // au-dessus de la barre de navigation flottante
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: context.colors.surface,
  builder: (_) => _ServiceEditor(service: service),
);

class _ServiceEditor extends ConsumerStatefulWidget {
  const _ServiceEditor({this.service});

  final ProService? service;

  @override
  ConsumerState<_ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends ConsumerState<_ServiceEditor> {
  late final _name = TextEditingController(text: widget.service?.name);
  late final _price = TextEditingController(text: widget.service == null ? '' : '${widget.service!.price}');
  late final _description = TextEditingController(text: widget.service?.description);
  late int _duration = widget.service?.durationMin ?? 60;
  late int? _category = widget.service?.categoryId;
  late bool _active = widget.service?.isActive ?? true;
  Map<String, String> _errors = const {};
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      await ref
          .read(proRepositoryProvider)
          .saveService(
            id: widget.service?.id,
            body: {
              'name': _name.text.trim(),
              'price': int.tryParse(_price.text.replaceAll(RegExp(r'\D'), '')) ?? 0,
              'duration_min': _duration,
              'category_id': _category,
              'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
              'is_active': _active,
            },
          );
      ref.invalidate(proSalonProvider);
      if (!mounted) return;
      Navigator.pop(context);
      GlowSnack.show(context, widget.service == null ? 'Prestation ajoutée.' : 'Prestation enregistrée.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      if (e.fieldErrors.isEmpty) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette prestation ?'),
        content: const Text('Si elle a déjà été réservée, masquez-la plutôt : l\'historique sera conservé.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(proRepositoryProvider).deleteService(widget.service!.id);
      ref.invalidate(proSalonProvider);
      if (!mounted) return;
      Navigator.pop(context);
      GlowSnack.show(context, 'Prestation supprimée.');
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final editing = widget.service != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlowSheetTitle(
              editing ? 'Modifier la prestation' : 'Nouvelle prestation',
              subtitle: editing ? 'Le nouveau prix ne change pas les RDV déjà réservés.' : null,
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
            ),
            ProField(label: 'Nom', controller: _name, hint: 'Ex. : Tresses collées', error: _errors['name']),
            ProField(
              label: 'Prix',
              controller: _price,
              hint: 'Ex. : 7500',
              keyboardType: TextInputType.number,
              error: _errors['price'],
              icon: IconsaxPlusLinear.money_2,
            ),
            const GlowFieldLabel('Durée'),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final d in _durations)
                  GlowChip(
                    label: _durationLabel(d),
                    selected: _duration == d,
                    onTap: () => setState(() => _duration = d),
                  ),
              ],
            ),
            if (_errors['duration_min'] != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(_errors['duration_min']!, style: t.bodySmall?.copyWith(color: context.colors.danger)),
              ),
            const SizedBox(height: AppSpacing.md),
            if (categories.isNotEmpty) ...[
              const GlowFieldLabel('Catégorie'),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final cat in categories)
                    GlowChip(
                      label: cat.name,
                      selected: _category == cat.id,
                      onTap: () => setState(() => _category = _category == cat.id ? null : cat.id),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            ProField(
              label: 'Description (facultatif)',
              controller: _description,
              maxLines: 3,
              error: _errors['description'],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: Text('Visible par les clients', style: t.bodyLarge),
              subtitle: Text(_active ? 'Réservable sur votre fiche' : 'Masquée, non réservable', style: t.bodySmall),
            ),
            const SizedBox(height: AppSpacing.md),
            PillButton(label: _busy ? 'Enregistrement…' : 'Enregistrer', onPressed: _busy ? null : _save),
            if (editing) ...[
              const SizedBox(height: AppSpacing.xs),
              Center(
                child: TextButton(
                  onPressed: _busy ? null : _delete,
                  child: Text('Supprimer', style: t.labelLarge?.copyWith(color: context.colors.danger)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
