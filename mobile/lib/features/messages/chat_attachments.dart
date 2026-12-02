import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../pro/pro_repository.dart';
import '../salons/salon_repository.dart';
import '../shop/shop.dart';
import 'messages.dart';
import '../../core/widgets/skeletons.dart';

/// Pièces jointes de la messagerie (CONCEPTION §20) : photo, prestation, article,
/// créneau proposé (salon), réponses rapides (salon).

/// Photos réduites sur le téléphone avant l'envoi (réseau mobile, H1).
const _maxImageSide = 1600.0;
const _imageQuality = 80;

enum _Attach { gallery, camera, service, product, slot }

/// Menu « + » du champ de saisie. Renvoie le message à envoyer, ou null.
Future<OutgoingMessage?> pickAttachment(BuildContext context, {required bool pro, String? salonSlug}) async {
  final choice = await showGlowSheet<_Attach>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const GlowSheetTitle('Joindre'),
        GlowSheetOption(icon: IconsaxPlusLinear.gallery, label: 'Photo de la galerie', onTap: () => Navigator.pop(ctx, _Attach.gallery)),
        GlowSheetOption(icon: IconsaxPlusLinear.camera, label: 'Prendre une photo', onTap: () => Navigator.pop(ctx, _Attach.camera)),
        if (pro || salonSlug != null) ...[
          GlowSheetOption(icon: IconsaxPlusLinear.scissor, label: 'Une prestation', onTap: () => Navigator.pop(ctx, _Attach.service)),
          GlowSheetOption(icon: IconsaxPlusLinear.bag_2, label: 'Un article de la boutique', onTap: () => Navigator.pop(ctx, _Attach.product)),
        ],
        if (pro)
          GlowSheetOption(icon: IconsaxPlusLinear.calendar_add, label: 'Proposer un créneau', onTap: () => Navigator.pop(ctx, _Attach.slot)),
      ],
    ),
  );
  if (choice == null || !context.mounted) return null;
  switch (choice) {
    case _Attach.gallery:
    case _Attach.camera:
      final file = await ImagePicker().pickImage(
        source: choice == _Attach.camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: _maxImageSide,
        maxHeight: _maxImageSide,
        imageQuality: _imageQuality,
      );
      return file == null ? null : OutgoingMessage(imagePath: file.path);
    case _Attach.service:
      final items = await _loadServices(context, pro: pro, salonSlug: salonSlug);
      if (items == null || !context.mounted) return null;
      final picked = await _pickCard(context, 'Quelle prestation ?', items);
      return picked == null ? null : OutgoingMessage(serviceId: picked.id);
    case _Attach.product:
      final items = await _loadProducts(context, pro: pro, salonSlug: salonSlug);
      if (items == null || !context.mounted) return null;
      if (items.isEmpty) {
        GlowSnack.show(context, "Pas encore d'article en vente dans ce salon.");
        return null;
      }
      final picked = await _pickCard(context, 'Quel article ?', items);
      return picked == null ? null : OutgoingMessage(productId: picked.id);
    case _Attach.slot:
      return proposeSlot(context);
  }
}

Future<List<ChatCard>?> _loadServices(BuildContext context, {required bool pro, String? salonSlug}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    if (pro) {
      final salon = await container.read(proSalonProvider.future);
      return [
        for (final s in salon?.services ?? const [])
          if (s.isActive) ChatCard(id: s.id, name: s.name, price: s.price, durationMin: s.durationMin),
      ];
    }
    final salon = await container.read(salonDetailProvider(salonSlug!).future);
    return [for (final s in salon.services) ChatCard(id: s.id, name: s.name, price: s.price, durationMin: s.durationMin)];
  } on Object catch (e) {
    if (context.mounted) GlowSnack.error(context, ApiException.from(e).message);
    return null;
  }
}

Future<List<ChatCard>?> _loadProducts(BuildContext context, {required bool pro, String? salonSlug}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final list = pro
        ? await container.read(proProductsProvider.future)
        : await container.read(salonProductsProvider(salonSlug!).future);
    return [
      for (final p in list)
        if (p.isActive) ChatCard(id: p.id, name: p.name, price: p.price, image: p.photoThumb ?? p.photo, inStock: p.inStock),
    ];
  } on Object catch (e) {
    if (context.mounted) GlowSnack.error(context, ApiException.from(e).message);
    return null;
  }
}

Future<ChatCard?> _pickCard(BuildContext context, String title, List<ChatCard> items) {
  final money = MoneyFormatter();
  return showGlowSheet<ChatCard>(
    context,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlowSheetTitle(title),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final item in items)
                  ListTile(
                    title: Text(item.name),
                    subtitle: Text(
                      [money.format(item.price), if (item.durationMin != null) _duration(item.durationMin!), if (!item.inStock) 'épuisé'].join(' · '),
                    ),
                    trailing: const Icon(IconsaxPlusLinear.arrow_right_3, size: 18),
                    onTap: () => Navigator.pop(ctx, item),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

String _duration(int min) {
  final h = min ~/ 60;
  final m = min % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// Salon : propose un créneau libre (prestation → jour → heure). La cliente le réserve en un geste.
Future<OutgoingMessage?> proposeSlot(BuildContext context) async {
  final services = await _loadServices(context, pro: true);
  if (services == null || !context.mounted) return null;
  if (services.isEmpty) {
    GlowSnack.show(context, 'Ajoutez une prestation pour proposer un créneau.');
    return null;
  }
  final service = await _pickCard(context, 'Pour quelle prestation ?', services);
  if (service == null || !context.mounted) return null;
  final now = DateTime.now();
  final day = await showDatePicker(
    context: context,
    initialDate: now,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 59)),
    helpText: 'Quel jour ?',
  );
  if (day == null || !context.mounted) return null;
  final slot = await showGlowSheet<Slot>(
    context,
    builder: (ctx) => _SlotChooser(serviceId: service.id, day: DateFormat('yyyy-MM-dd').format(day)),
  );
  return slot == null ? null : OutgoingMessage(serviceId: service.id, slotAt: slot.startsAt);
}

class _SlotChooser extends ConsumerWidget {
  const _SlotChooser({required this.serviceId, required this.day});

  final int serviceId;
  final String day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final slots = ref.watch(proSlotsProvider((serviceId: serviceId, day: day)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GlowSheetTitle('Quelle heure ?', subtitle: 'Seuls les créneaux libres sont proposés.', padding: EdgeInsets.zero),
          const SizedBox(height: AppSpacing.md),
          slots.when(
            loading: () => const SkeletonChips(),
            error: (e, _) => Text('$e', style: t.bodyMedium),
            data: (list) => list.isEmpty
                ? Text('Aucun créneau libre ce jour-là.', style: t.bodyMedium)
                : Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final s in list) GlowChip(label: s.time, selected: false, onTap: () => Navigator.pop(context, s)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Salon : réponses rapides et message d'absence (CONCEPTION §20).
class QuickRepliesScreen extends ConsumerStatefulWidget {
  const QuickRepliesScreen({super.key});

  @override
  ConsumerState<QuickRepliesScreen> createState() => _QuickRepliesScreenState();
}

class _QuickRepliesScreenState extends ConsumerState<QuickRepliesScreen> {
  final List<TextEditingController> _replies = [];
  final _away = TextEditingController();
  String _defaultAway = '';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _replies) {
      c.dispose();
    }
    _away.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final replies = await ref.read(messagesRepositoryProvider(true)).quickReplies();
      final res = await ref.read(dioProvider).get('/pro/salon');
      final salon = (res.data['data'] as Map).cast<String, dynamic>();
      if (!mounted) return;
      setState(() {
        _replies.addAll([for (final r in replies) TextEditingController(text: r)]);
        _away.text = '${salon['away_message'] ?? ''}';
        _defaultAway = '${salon['default_away_message'] ?? ''}';
        _loading = false;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        GlowSnack.error(context, ApiException.from(e).message);
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final replies = [for (final c in _replies) c.text.trim()].where((r) => r.isNotEmpty).toList();
      await ref.read(messagesRepositoryProvider(true)).saveQuickReplies(replies);
      final away = _away.text.trim();
      await ref.read(dioProvider).patch('/pro/salon', data: {'away_message': away.isEmpty ? null : away});
      ref.invalidate(quickRepliesProvider);
      if (mounted) {
        GlowSnack.success(context, 'Réponses enregistrées.');
        Navigator.of(context).maybePop();
      }
    } on Object catch (e) {
      if (mounted) GlowSnack.error(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlowScreenHeader(eyebrow: 'Messages', title: 'Réponses rapides', showBack: true),
            Expanded(
              child: _loading
                  ? const SkeletonList(count: 5, leading: SkeletonLeading.none, lines: 1)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xl),
                      children: [
                        Text(
                          'Un geste pour répondre aux questions fréquentes. Elles apparaissent au-dessus du champ de saisie.',
                          style: t.bodyMedium?.copyWith(color: c.inkMuted),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        for (var i = 0; i < _replies.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _replies[i],
                                    maxLength: 200,
                                    minLines: 1,
                                    maxLines: 3,
                                    decoration: const InputDecoration(counterText: ''),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Retirer',
                                  icon: Icon(IconsaxPlusLinear.trash, color: c.inkMuted),
                                  onPressed: () => setState(() => _replies.removeAt(i).dispose()),
                                ),
                              ],
                            ),
                          ),
                        if (_replies.length < 10)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => setState(() => _replies.add(TextEditingController())),
                              icon: const Icon(IconsaxPlusLinear.add),
                              label: const Text('Ajouter une réponse'),
                            ),
                          ),
                        const SizedBox(height: AppSpacing.xl),
                        Text("Message d'absence", style: t.titleMedium),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Envoyé automatiquement quand une cliente écrit alors que le salon est fermé (une fois par 12 h).',
                          style: t.bodySmall?.copyWith(color: c.inkMuted),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _away,
                          maxLength: 280,
                          minLines: 2,
                          maxLines: 4,
                          decoration: InputDecoration(hintText: _defaultAway),
                        ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
              child: PillButton(label: _saving ? 'Enregistrement…' : 'Enregistrer', onPressed: _saving || _loading ? null : _save),
            ),
          ],
        ),
      ),
    );
  }
}
