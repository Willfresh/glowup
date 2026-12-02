import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../messages/messages.dart';
import '../pro/salon_screens.dart';
import 'shop.dart';
import 'shop_screens.dart';
import 'shop_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Espace salon : articles de la boutique (ajout, photo, prix, disponible / épuisé).
class ProProductsScreen extends ConsumerWidget {
  const ProProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final async = ref.watch(proProductsProvider);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: async.when(
          loading: () => const SkeletonPage(leading: SkeletonLeading.square, trailing: true),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proProductsProvider)),
          data: (products) => RefreshIndicator(
            onRefresh: () => ref.refresh(proProductsProvider.future),
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
              children: [
                GlowScreenHeader(
                  title: 'Ma boutique',
                  eyebrow: '${products.where((p) => p.isActive).length} en vente',
                  showBack: true,
                  actions: [
                    GlowRoundButton(
                      icon: IconsaxPlusLinear.add,
                      semanticLabel: 'Ajouter un article',
                      onTap: () => showProductEditor(context),
                    ),
                  ],
                ),
                if (products.isEmpty)
                  GlowEmptyState(
                    icon: IconsaxPlusLinear.bag_2,
                    title: 'Aucun article',
                    subtitle:
                        'Vendez vos mèches, produits capillaires et soins : ils apparaissent sur votre fiche et dans la recherche.',
                    actionLabel: 'Ajouter un article',
                    onAction: () => showProductEditor(context),
                  )
                else
                  for (final p in products)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.gap),
                      child: Material(
                        color: c.surface,
                        borderRadius: AppRadius.content,
                        child: InkWell(
                          borderRadius: AppRadius.content,
                          onTap: () => showProductEditor(context, product: p),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: AppRadius.small,
                                  child: SizedBox(width: 64, height: 64, child: ProductImage(product: p, iconSize: 24)),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p.name, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          MoneyFormatter().format(p.price),
                                          if (!p.isActive) 'masqué' else if (!p.inStock) 'épuisé',
                                        ].join(' · '),
                                        style: t.bodySmall?.copyWith(
                                          color: !p.isActive || !p.inStock ? c.danger : c.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Disponible / épuisé en un geste, sans ouvrir la fiche.
                                Switch(
                                  value: p.inStock,
                                  onChanged: (v) async {
                                    try {
                                      await ref.read(shopRepositoryProvider).saveProduct(p.id, {'in_stock': v});
                                      ref.invalidate(proProductsProvider);
                                    } on ApiException catch (e) {
                                      if (context.mounted) GlowSnack.error(context, e.message);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                if (products.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, 0),
                    child: Text('L\'interrupteur indique si l\'article est disponible.', style: t.bodySmall),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fiche d'édition d'un article (feuille du bas).
Future<void> showProductEditor(BuildContext context, {Product? product}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: context.colors.surface,
  builder: (_) => _ProductEditor(product: product),
);

class _ProductEditor extends ConsumerStatefulWidget {
  const _ProductEditor({this.product});

  final Product? product;

  @override
  ConsumerState<_ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends ConsumerState<_ProductEditor> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _price = TextEditingController(text: widget.product == null ? '' : '${widget.product!.price}');
  late final _description = TextEditingController(text: widget.product?.description);
  late String _category = widget.product?.category ?? 'meches';
  late bool _inStock = widget.product?.inStock ?? true;
  late bool _active = widget.product?.isActive ?? true;
  String? _photoPath;
  bool _busy = false;
  Map<String, String> _errors = const {};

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
    final repo = ref.read(shopRepositoryProvider);
    try {
      final saved = await repo.saveProduct(widget.product?.id, {
        'name': _name.text.trim(),
        'price': int.tryParse(_price.text.replaceAll(RegExp(r'\D'), '')) ?? 0,
        'category': _category,
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
        'in_stock': _inStock,
        'is_active': _active,
      });
      if (_photoPath != null) await repo.uploadPhoto(saved.id, _photoPath!);
      ref.invalidate(proProductsProvider);
      if (!mounted) return;
      AppHaptics.impact();
      Navigator.pop(context);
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
        title: const Text('Supprimer cet article ?'),
        content: const Text('Les commandes déjà passées gardent son nom et son prix.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(shopRepositoryProvider).deleteProduct(widget.product!.id);
      ref.invalidate(proProductsProvider);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final p = widget.product;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            GlowSheetTitle(p == null ? 'Nouvel article' : 'Modifier l\'article', padding: EdgeInsets.zero),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                ClipRRect(
                  borderRadius: AppRadius.small,
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: _photoPath != null
                        ? Image.file(File(_photoPath!), fit: BoxFit.cover, errorBuilder: (_, _, _) => _picked(c))
                        : p != null
                        ? ProductImage(product: p, iconSize: 26)
                        : DecoratedBox(
                            decoration: BoxDecoration(color: c.bg),
                            child: Icon(IconsaxPlusLinear.camera, color: c.inkMuted),
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: PillButton(
                    label: _photoPath != null
                        ? 'Photo choisie'
                        : (p?.photo != null ? 'Changer la photo' : 'Ajouter une photo'),
                    trailing: IconsaxPlusLinear.camera,
                    style: PillButtonStyle.secondary,
                    onPressed: () async {
                      final path = await pickProImage(context);
                      if (path != null && mounted) setState(() => _photoPath = path);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _name,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Nom de l\'article', errorText: _errors['name']),
            ),
            TextField(
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Prix (FCFA)', errorText: _errors['price']),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('CATÉGORIE', style: t.labelSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final e in productCategories.entries)
                  GlowChip(
                    label: e.value.$1,
                    icon: e.value.$2,
                    selected: _category == e.key,
                    onTap: () => setState(() => _category = e.key),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _description,
              maxLength: 1000,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Description (facultatif)',
                hintText: 'Couleur, taille, contenance…',
                errorText: _errors['description'],
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _inStock,
              onChanged: (v) => setState(() => _inStock = v),
              title: Text('Disponible', style: t.titleSmall),
              subtitle: Text('Sinon, affiché « épuisé » et impossible à commander.', style: t.bodySmall),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: Text('En vente', style: t.titleSmall),
              subtitle: Text('Masquez l\'article sans le supprimer.', style: t.bodySmall),
            ),
            const SizedBox(height: AppSpacing.md),
            PillButton(label: _busy ? 'Enregistrement…' : 'Enregistrer', onPressed: _busy ? null : _save),
            if (p != null)
              TextButton(
                onPressed: _busy ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: c.danger, minimumSize: const Size(0, 48)),
                child: const Text('Supprimer l\'article'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _picked(AppColors c) => DecoratedBox(
    decoration: BoxDecoration(color: c.primarySoft),
    child: Icon(IconsaxPlusBold.tick_circle, color: c.primary),
  );
}

/// Espace salon : commandes reçues (en cours / terminées).
class ProOrdersScreen extends ConsumerStatefulWidget {
  const ProOrdersScreen({super.key});

  @override
  ConsumerState<ProOrdersScreen> createState() => _ProOrdersScreenState();
}

class _ProOrdersScreenState extends ConsumerState<ProOrdersScreen> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final async = ref.watch(proOrdersProvider(_open));
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            GlowScreenHeader(
              title: 'Commandes',
              showBack: true,
              actions: [
                GlowRoundButton(
                  icon: IconsaxPlusLinear.bag_2,
                  semanticLabel: 'Mes articles',
                  onTap: () => context.push('/pro/products'),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
              child: GlowSegmentedTabs(
                tabs: const [
                  (IconsaxPlusLinear.timer_1, IconsaxPlusBold.timer_1, 'En cours'),
                  (IconsaxPlusLinear.archive_tick, IconsaxPlusBold.archive_tick, 'Terminées'),
                ],
                selected: _open ? 0 : 1,
                onChanged: (i) => setState(() => _open = i == 0),
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const SkeletonList(leading: SkeletonLeading.square, trailing: true),
                error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proOrdersProvider(_open))),
                data: (orders) => orders.isEmpty
                    ? GlowEmptyState(
                        icon: IconsaxPlusLinear.bag_2,
                        title: _open ? 'Aucune commande en cours' : 'Aucune commande terminée',
                        subtitle: _open ? 'Les commandes de vos clientes s\'afficheront ici.' : null,
                      )
                    : RefreshIndicator(
                        onRefresh: () => ref.refresh(proOrdersProvider(_open).future),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
                          itemCount: orders.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                          itemBuilder: (_, i) => OrderCard(
                            order: orders[i],
                            forSalon: true,
                            onTap: () => context.push('/pro/orders/${orders[i].reference}'),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Espace salon : une commande, avec l'action suivante et le contact de la cliente.
class ProOrderDetailScreen extends ConsumerStatefulWidget {
  const ProOrderDetailScreen({super.key, required this.reference});

  final String reference;

  @override
  ConsumerState<ProOrderDetailScreen> createState() => _ProOrderDetailScreenState();
}

class _ProOrderDetailScreenState extends ConsumerState<ProOrderDetailScreen> {
  ShopOrder? _order;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final o = await ref.read(shopRepositoryProvider).proGet(widget.reference);
      if (!mounted) return;
      setState(() {
        _order = o;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _act(String action, {String? reason}) async {
    setState(() => _busy = true);
    try {
      final o = await ref.read(shopRepositoryProvider).proAction(widget.reference, action, reason: reason);
      AppHaptics.impact();
      ref.invalidate(proOrdersProvider);
      if (mounted) setState(() => _order = o);
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler la commande ?'),
        content: TextField(
          controller: reason,
          maxLength: 255,
          decoration: const InputDecoration(labelText: 'Motif pour la cliente', hintText: 'Article en rupture…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Annuler la commande')),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok == true) await _act('cancel', reason: text.isEmpty ? null : text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final o = _order;
    if (o == null) {
      return Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: _error != null ? GlowErrorState(message: '$_error', onRetry: _load) : const SkeletonPage(count: 3, leading: SkeletonLeading.square, trailing: true),
        ),
      );
    }
    final next = switch (o.status) {
      'pending' => ('confirm', 'J\'ai les articles : confirmer'),
      'confirmed' => o.isDelivery ? ('ready', 'Partie en livraison') : ('ready', 'Prête : prévenir la cliente'),
      'ready' => ('complete', o.isDelivery ? 'Livrée' : 'Remise à la cliente'),
      _ => null,
    };
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: [
              GlowScreenHeader(title: o.clientName ?? 'Commande', eyebrow: 'Commande ${o.reference}', showBack: true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OrderStatusPill(order: o),
                        Text(o.paymentLabel, style: t.labelMedium?.copyWith(color: c.inkMuted)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    OrderItemsCard(order: o),
                    if (o.note != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
                        child: Text('« ${o.note} »', style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(o.isDelivery ? 'À LIVRER' : 'RETRAIT AU SALON', style: t.labelSmall),
                          if (o.deliveryAddress != null) ...[
                            const SizedBox(height: AppSpacing.xxs),
                            Text(o.deliveryAddress!, style: t.bodyMedium),
                          ],
                          if (o.deliveryLat != null && o.deliveryLng != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            PillButton(
                              label: 'Itinéraire vers la cliente',
                              trailing: IconsaxPlusLinear.routing_2,
                              style: PillButtonStyle.secondary,
                              onPressed: () => openMaps(o.deliveryLat!, o.deliveryLng!),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              if (o.clientPhone != null)
                                GlowChip(
                                  label: 'Appeler',
                                  icon: IconsaxPlusLinear.call,
                                  selected: false,
                                  onTap: () => launchUrl(Uri.parse('tel:${o.clientPhone}')),
                                ),
                              if (whatsappUri(o.clientPhone, 'Bonjour, à propos de votre commande ${o.reference} : ')
                                  case final wa?)
                                GlowChip(
                                  label: 'WhatsApp',
                                  icon: FontAwesomeIcons.whatsapp.data,
                                  iconColor: AppBrandColors.whatsapp,
                                  selected: false,
                                  onTap: () => launchUrl(wa, mode: LaunchMode.externalApplication),
                                ),
                              GlowChip(
                                label: 'Message',
                                icon: IconsaxPlusLinear.message,
                                selected: false,
                                onTap: () => openOrderChatAsSalon(context, ref, o.reference),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (next != null)
                      PillButton(
                        label: _busy ? 'Un instant…' : next.$2,
                        trailing: IconsaxPlusLinear.tick_circle,
                        onPressed: _busy ? null : () => _act(next.$1),
                      ),
                    if (o.isOpen)
                      TextButton(
                        onPressed: _busy ? null : _cancel,
                        style: TextButton.styleFrom(foregroundColor: c.danger, minimumSize: const Size(0, 48)),
                        child: Text(
                          o.paymentStatus == 'paid' ? 'Annuler (la cliente sera remboursée)' : 'Annuler la commande',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
