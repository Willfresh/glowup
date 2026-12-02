import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../explore/explore_screen.dart';
import '../location/search_area.dart';
import '../messages/messages.dart';
import '../messages/messages_screens.dart';
import '../profile/profile_plus.dart';
import '../salons/salon_repository.dart';
import 'shop.dart';
import 'shop_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Boutique d'un salon : tous ses articles, filtre par catégorie, panier en bas.
class SalonShopScreen extends ConsumerStatefulWidget {
  const SalonShopScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<SalonShopScreen> createState() => _SalonShopScreenState();
}

class _SalonShopScreenState extends ConsumerState<SalonShopScreen> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final async = ref.watch(salonProductsProvider(widget.slug));
    final salonName = ref.watch(salonDetailProvider(widget.slug)).valueOrNull?.summary.name;
    final cart = ref.watch(cartProvider(widget.slug));

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const SkeletonGrid(header: true),
          error: (e, _) =>
              GlowErrorState(message: '$e', onRetry: () => ref.invalidate(salonProductsProvider(widget.slug))),
          data: (all) {
            final categories = [
              for (final k in productCategories.keys)
                if (all.any((p) => p.category == k)) k,
            ];
            final shown = _category == null ? all : all.where((p) => p.category == _category).toList();
            return RefreshIndicator(
              onRefresh: () => ref.refresh(salonProductsProvider(widget.slug).future),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: GlowScreenHeader(title: 'Boutique', eyebrow: salonName, showBack: true),
                  ),
                  if (categories.length > 1)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: GlowChipRow(
                          children: [
                            GlowChip(
                              label: 'Tout',
                              selected: _category == null,
                              onTap: () => setState(() => _category = null),
                            ),
                            for (final k in categories)
                              GlowChip(
                                label: productCategories[k]!.$1,
                                icon: productCategories[k]!.$2,
                                selected: _category == k,
                                onTap: () => setState(() => _category = k),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (all.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: GlowEmptyState(
                        icon: IconsaxPlusLinear.bag_2,
                        title: 'Boutique vide pour l\'instant',
                        subtitle: 'Ce salon n\'a pas encore mis d\'articles en vente.',
                      ),
                    )
                  else
                    ProductGrid(
                      products: shown,
                      cart: cart,
                      onTap: (p) => context.push('/product/${p.id}?salon=${widget.slug}'),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: CartBar(slug: widget.slug),
    );
  }
}

/// Fiche article : photo, prix, description, salon vendeur, ajout au panier, question au salon.
class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _quantity = 1;

  void _add(Product p) {
    AppHaptics.impact();
    ref.read(cartProvider(p.salonSlug!).notifier).add(p, quantity: _quantity);
    AppToast.show(context, title: '${p.name} ajouté au panier');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final async = ref.watch(productProvider(widget.id));
    return Scaffold(
      backgroundColor: c.surface,
      body: async.when(
        loading: () => const SkeletonDetail(photoHeight: 360, rows: 2),
        error: (e, _) => SafeArea(
          child: GlowErrorState(message: '$e', onRetry: () => ref.invalidate(productProvider(widget.id))),
        ),
        data: (p) => _content(context, p),
      ),
      bottomNavigationBar: async.valueOrNull?.salonSlug == null ? null : CartBar(slug: async.value!.salonSlug!),
    );
  }

  Widget _content(BuildContext context, Product p) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;
    final inCart = ref.watch(cartProvider(p.salonSlug!)).quantityOf(p.id);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'product-${p.id}',
                      child: ProductImage(product: p, thumb: false, iconSize: 72),
                    ),
                    Positioned(
                      top: top + AppSpacing.xs,
                      left: AppSpacing.screen,
                      child: GlowRoundButton(
                        icon: IconsaxPlusLinear.arrow_left,
                        semanticLabel: 'Retour',
                        onTap: () => context.canPop() ? context.pop() : context.go('/home'),
                      ),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -AppRadius.sheetValue),
                child: Container(
                  decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.sheet),
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.categoryLabel.toUpperCase(), style: t.labelSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(p.name, style: t.headlineMedium),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            MoneyFormatter().format(p.price),
                            // Prix en Poppins : les chiffres « elzéviriens » de Playfair se lisent mal.
                            style: t.titleMedium?.copyWith(color: c.primary, fontWeight: FontWeight.w600, fontSize: 24),
                          ),
                          Text(
                            p.inStock ? 'Disponible' : 'Épuisé pour le moment',
                            style: t.labelMedium?.copyWith(color: p.inStock ? c.success : c.danger),
                          ),
                        ],
                      ),
                      if (p.description != null && p.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(p.description!, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      if (p.inStock)
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            QuantityStepper(
                              value: _quantity,
                              min: 1,
                              max: (CartController.maxPerItem - inCart).clamp(1, CartController.maxPerItem),
                              onChanged: (v) => setState(() => _quantity = v),
                            ),
                            if (inCart > 0) Text('Déjà $inCart dans le panier', style: t.bodySmall),
                          ],
                        ),
                      const SizedBox(height: AppSpacing.md),
                      PillButton(
                        label: p.inStock ? 'Ajouter au panier' : 'Demander au salon',
                        trailing: p.inStock ? IconsaxPlusLinear.bag_2 : IconsaxPlusLinear.message,
                        onPressed: p.inStock && inCart < CartController.maxPerItem
                            ? () => _add(p)
                            : p.inStock
                            ? null
                            : () => openSalonChat(context, ref, p.salonSlug!, draft: _question(p)),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text('Vendu par', style: t.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      _SellerCard(product: p),
                      const SizedBox(height: AppSpacing.sm),
                      if (p.inStock)
                        PillButton(
                          label: 'Une question sur l\'article ?',
                          trailing: IconsaxPlusLinear.message,
                          style: PillButtonStyle.secondary,
                          onPressed: () => openSalonChat(context, ref, p.salonSlug!, draft: _question(p)),
                        ),
                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _question(Product p) => 'Bonjour, à propos de l\'article « ${p.name} » : ';
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Material(
      color: c.bg,
      borderRadius: AppRadius.content,
      child: InkWell(
        borderRadius: AppRadius.content,
        onTap: () => context.push('/salon/${product.salonSlug}'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              GlowAvatar(name: product.salonName ?? '', url: product.salonCover, size: 48),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.salonName ?? '', style: t.titleSmall),
                    if (product.salonPlace != null) Text(product.salonPlace!, style: t.bodySmall),
                  ],
                ),
              ),
              Text('Voir le salon', style: t.labelMedium?.copyWith(color: c.primary)),
              Icon(IconsaxPlusLinear.arrow_right_3, size: 16, color: c.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Passer commande : articles, retrait ou livraison (position), mode de paiement, note.
class OrderCheckoutScreen extends ConsumerStatefulWidget {
  const OrderCheckoutScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<OrderCheckoutScreen> createState() => _OrderCheckoutScreenState();
}

class _OrderCheckoutScreenState extends ConsumerState<OrderCheckoutScreen> {
  bool _delivery = false;
  bool _payOnline = false;
  (double, double)? _position;
  bool _locating = false;
  bool _busy = false;
  final _address = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await locateForDelivery();
      if (!mounted) return;
      AppHaptics.impact();
      setState(() => _position = p);
    } on LocateException catch (e) {
      // Jamais bloquant : sans position, l'adresse décrite suffit au salon.
      if (mounted) GlowSnack.error(context, '$e Décrivez l\'adresse ci-dessous : le salon vous appellera si besoin.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit(Cart cart) async {
    if (_delivery && _position == null && _address.text.trim().length < 10) {
      GlowSnack.error(context, 'Envoyez votre position, ou décrivez l\'adresse (quartier, rue, repère).');
      return;
    }
    setState(() => _busy = true);
    try {
      final order = await ref
          .read(shopRepositoryProvider)
          .order(
            salonSlug: widget.slug,
            cart: cart,
            delivery: _delivery,
            lat: _position?.$1,
            lng: _position?.$2,
            address: _address.text.trim().isEmpty ? null : _address.text.trim(),
            payOnline: _payOnline,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          );
      if (!mounted) return;
      AppHaptics.impact();
      ref.read(cartProvider(widget.slug).notifier).clear();
      ref.invalidate(myOrdersProvider);
      context.pushReplacement('/orders/${order.reference}');
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
      ref.invalidate(salonProductsProvider(widget.slug));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final cart = ref.watch(cartProvider(widget.slug));
    final user = ref.watch(authProvider).valueOrNull;
    final salon = ref.watch(salonDetailProvider(widget.slug)).valueOrNull;

    if (user == null) {
      return Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: GlowEmptyState(
            icon: IconsaxPlusLinear.user,
            title: 'Connectez-vous pour commander',
            subtitle: 'Votre panier vous attend.',
            actionLabel: 'Se connecter',
            onAction: () => context.push(loginPath('/salon/${widget.slug}/commande')),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: GlowScreenHeader(title: 'Ma commande', eyebrow: salon?.summary.name, showBack: true),
            ),
            if (cart.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: GlowEmptyState(
                  icon: IconsaxPlusLinear.bag_2,
                  title: 'Panier vide',
                  actionLabel: 'Voir la boutique',
                  onAction: () => context.pushReplacement('/salon/${widget.slug}/boutique'),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                sliver: SliverList.list(
                  children: [
                    _Section(
                      children: [
                        for (final l in cart.items) ...[
                          _CartRow(slug: widget.slug, line: l),
                          if (l != cart.items.last) Divider(height: AppSpacing.md, color: c.line),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Comment recevoir vos articles ?', style: t.titleMedium),
                    const SizedBox(height: AppSpacing.sm),
                    _Choice(
                      icon: IconsaxPlusLinear.shop,
                      title: 'Je passe au salon',
                      subtitle: salon?.address ?? 'Retrait au salon, quand c\'est prêt',
                      selected: !_delivery,
                      onTap: () => setState(() => _delivery = false),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _Choice(
                      icon: IconsaxPlusLinear.truck_fast,
                      title: 'Livraison',
                      subtitle: 'Vous envoyez votre position au salon. Il vous dit s\'il y a des frais.',
                      selected: _delivery,
                      onTap: () => setState(() => _delivery = true),
                    ),
                    AnimatedSize(
                      duration: AppDurations.enter,
                      curve: AppCurves.enter,
                      alignment: Alignment.topCenter,
                      child: !_delivery
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: AppSpacing.sm),
                              child: _Section(
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        _position == null ? IconsaxPlusLinear.location : IconsaxPlusBold.location_tick,
                                        color: _position == null ? c.inkMuted : c.success,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          _position == null
                                              ? 'Position conseillée, pas encore envoyée'
                                              : 'Position enregistrée',
                                          style: t.titleSmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  PillButton(
                                    label: _locating
                                        ? 'Localisation…'
                                        : _position == null
                                        ? 'Envoyer ma position'
                                        : 'Mettre à jour ma position',
                                    trailing: IconsaxPlusLinear.gps,
                                    style: PillButtonStyle.secondary,
                                    onPressed: _locating ? null : _locate,
                                  ),
                                  // Adresses enregistrées dans le profil (§20) : un geste pour les reprendre.
                                  if (ref.watch(savedAddressesProvider).valueOrNull case final saved? when saved.isNotEmpty) ...[
                                    const SizedBox(height: AppSpacing.sm),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      children: [
                                        for (final a in saved)
                                          GlowChip(
                                            label: a.label,
                                            icon: IconsaxPlusLinear.location,
                                            selected: _address.text == a.address,
                                            onTap: () => setState(() {
                                              _address.text = a.address;
                                              if (a.hasPosition) _position = (a.lat!, a.lng!);
                                            }),
                                          ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.sm),
                                  TextField(
                                    controller: _address,
                                    maxLength: 255,
                                    textCapitalization: TextCapitalization.sentences,
                                    decoration: const InputDecoration(
                                      labelText: 'Adresse ou repère pour le livreur',
                                      hintText: 'Quartier, repère, couleur du portail…',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Paiement', style: t.titleMedium),
                    const SizedBox(height: AppSpacing.sm),
                    _Choice(
                      icon: IconsaxPlusLinear.money_3,
                      title: _delivery ? 'À la livraison' : 'Au retrait',
                      subtitle: _delivery
                          ? 'En espèces ou par mobile money, au livreur.'
                          : 'En espèces ou par mobile money, directement au salon.',
                      selected: !_payOnline,
                      onTap: () => setState(() => _payOnline = false),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _Choice(
                      icon: IconsaxPlusLinear.mobile,
                      title: 'Dans l\'appli',
                      subtitle: 'T-Money ou Flooz, une fois que le salon a confirmé avoir vos articles.',
                      selected: _payOnline,
                      onTap: () => setState(() => _payOnline = true),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: _note,
                      maxLength: 280,
                      maxLines: 3,
                      minLines: 1,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Note pour le salon (facultatif)',
                        hintText: 'Couleur, longueur, créneau de livraison…',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : Container(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.line)),
              ),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.sm,
                AppSpacing.screen,
                MediaQuery.paddingOf(context).bottom + AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TOTAL', style: t.labelSmall),
                      Text(
                        MoneyFormatter().format(cart.total),
                        style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: PillButton(
                      label: _busy ? 'Envoi…' : 'Envoyer la commande',
                      trailing: IconsaxPlusLinear.send_1,
                      onPressed: _busy ? null : () => _submit(cart),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.content),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

class _CartRow extends ConsumerWidget {
  const _CartRow({required this.slug, required this.line});

  final String slug;
  final CartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final p = line.product;
    return Row(
      children: [
        ClipRRect(
          borderRadius: AppRadius.small,
          child: SizedBox(width: 56, height: 56, child: ProductImage(product: p, iconSize: 22)),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(MoneyFormatter().format(p.price * line.quantity), style: t.bodySmall),
            ],
          ),
        ),
        QuantityStepper(
          value: line.quantity,
          max: CartController.maxPerItem,
          onChanged: (v) => ref.read(cartProvider(slug).notifier).setQuantity(p.id, v),
        ),
      ],
    );
  }
}

/// Carte de choix (une option parmi deux), bordure marquée quand elle est choisie.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: AppRadius.content,
        onTap: () {
          AppHaptics.select();
          onTap();
        },
        child: AnimatedContainer(
          duration: AppDurations.micro,
          curve: AppCurves.standard,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppRadius.content,
            border: Border.all(color: selected ? c.ink : c.line, width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? c.ink : c.inkMuted),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.titleSmall),
                    const SizedBox(height: 2),
                    Text(subtitle, style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              AnimatedSwitcher(
                duration: AppDurations.micro,
                child: Icon(
                  selected ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.record,
                  key: ValueKey(selected),
                  color: selected ? c.ink : c.line,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mes commandes (depuis le profil).
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final async = ref.watch(myOrdersProvider);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            const GlowScreenHeader(title: 'Mes commandes', showBack: true),
            Expanded(
              child: async.when(
                loading: () => const SkeletonList(leading: SkeletonLeading.square, trailing: true),
                error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(myOrdersProvider)),
                data: (orders) => orders.isEmpty
                    ? GlowEmptyState(
                        icon: IconsaxPlusLinear.bag_2,
                        title: 'Aucune commande',
                        subtitle: 'Les boutiques des salons proposent mèches, produits et soins.',
                        actionLabel: 'Chercher un article',
                        onAction: () {
                          ref.read(exploreArticlesProvider.notifier).state = true;
                          context.go('/explore');
                        },
                      )
                    : RefreshIndicator(
                        onRefresh: () => ref.refresh(myOrdersProvider.future),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
                          itemCount: orders.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
                          itemBuilder: (_, i) =>
                              OrderCard(order: orders[i], onTap: () => context.push('/orders/${orders[i].reference}')),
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

/// Carte de commande (listes cliente et salon).
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.onTap, this.forSalon = false});

  final ShopOrder order;
  final VoidCallback onTap;
  final bool forSalon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final when = order.createdAt == null ? '' : DateFormat('d MMM, HH:mm', 'fr').format(order.createdAt!);
    return Material(
      color: c.surface,
      borderRadius: AppRadius.content,
      child: InkWell(
        borderRadius: AppRadius.content,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      (forSalon ? order.clientName : order.salonName) ?? order.reference,
                      style: t.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    order.isDelivery ? IconsaxPlusLinear.truck_fast : IconsaxPlusLinear.shop,
                    size: 18,
                    color: c.inkMuted,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                [for (final i in order.items) '${i.quantity} × ${i.name}'].join(', '),
                style: t.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  OrderStatusPill(order: order),
                  Text(
                    '${MoneyFormatter().format(order.total)}${when.isEmpty ? '' : ' · $when'}',
                    style: t.labelMedium?.copyWith(color: c.inkMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Suivi d'une commande côté cliente : étapes, articles, paiement, annulation, contact.
class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key, required this.reference});

  final String reference;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  ShopOrder? _order;
  Object? _error;
  bool _busy = false;

  /// Commande en cours : l'écran se met à jour seul (confirmation, départ en livraison).
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(kOrderPollInterval, (_) {
      if (_order?.isOpen ?? true) _load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final o = await ref.read(shopRepositoryProvider).get(widget.reference);
      if (!mounted) return;
      setState(() {
        _order = o;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler la commande ?'),
        content: const Text('Le salon sera prévenu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Annuler la commande')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final o = await ref.read(shopRepositoryProvider).cancel(widget.reference);
      ref.invalidate(myOrdersProvider);
      if (mounted) setState(() => _order = o);
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay(ShopOrder o) async {
    final paid = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (_) => _OrderPaySheet(order: o),
    );
    await _load();
    if (paid == true && mounted) {
      AppHaptics.impact();
      AppToast.show(context, title: 'Paiement reçu. Merci !');
      ref.invalidate(myOrdersProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final o = _order;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: o == null
            ? (_error != null ? GlowErrorState(message: '$_error', onRetry: _load) : const SkeletonPage(count: 3, leading: SkeletonLeading.square, trailing: true))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                  children: [
                    GlowScreenHeader(title: 'Commande ${o.reference}', eyebrow: o.salonName, showBack: true),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OrderProgress(order: o),
                          if (o.canPay) ...[
                            const SizedBox(height: AppSpacing.md),
                            _Section(
                              children: [
                                Text('Le salon a confirmé : vous pouvez payer.', style: t.titleSmall),
                                const SizedBox(height: AppSpacing.sm),
                                PillButton(
                                  label: 'Payer ${MoneyFormatter().format(o.total)}',
                                  trailing: IconsaxPlusLinear.wallet_2,
                                  onPressed: () => _pay(o),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          OrderItemsCard(order: o),
                          const SizedBox(height: AppSpacing.md),
                          _Section(
                            children: [
                              _InfoRow(
                                icon: o.isDelivery ? IconsaxPlusLinear.truck_fast : IconsaxPlusLinear.shop,
                                title: o.isDelivery ? 'Livraison' : 'Retrait au salon',
                                value: o.isDelivery
                                    ? (o.deliveryAddress ?? 'À la position envoyée')
                                    : (o.salonAddress ?? o.salonName ?? ''),
                              ),
                              Divider(height: AppSpacing.lg, color: c.line),
                              _InfoRow(icon: IconsaxPlusLinear.wallet_2, title: 'Paiement', value: o.paymentLabel),
                              if (o.note != null) ...[
                                Divider(height: AppSpacing.lg, color: c.line),
                                _InfoRow(icon: IconsaxPlusLinear.note_2, title: 'Votre note', value: o.note!),
                              ],
                              if (o.cancelReason != null) ...[
                                Divider(height: AppSpacing.lg, color: c.line),
                                _InfoRow(icon: IconsaxPlusLinear.info_circle, title: 'Motif', value: o.cancelReason!),
                              ],
                            ],
                          ),
                          if (o.salonSlug != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            ContactSalonRow(slug: o.salonSlug!, salonName: o.salonName ?? '', phone: o.salonPhone),
                          ],
                          if (o.canCancel) ...[
                            const SizedBox(height: AppSpacing.sm),
                            TextButton(
                              onPressed: _busy ? null : _cancel,
                              style: TextButton.styleFrom(foregroundColor: c.danger, minimumSize: const Size(0, 48)),
                              child: const Text('Annuler la commande'),
                            ),
                          ],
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: context.colors.inkMuted),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title.toUpperCase(), style: t.labelSmall),
              const SizedBox(height: 2),
              Text(value, style: t.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

/// Étapes d'une commande : envoyée → confirmée → prête / en livraison → remise.
class OrderProgress extends StatelessWidget {
  const OrderProgress({super.key, required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    if (order.status == 'cancelled') {
      return _Section(
        children: [
          Row(
            children: [
              Icon(IconsaxPlusBold.close_circle, color: c.danger),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  order.cancelledBy == 'salon' ? 'Annulée par le salon' : 'Commande annulée',
                  style: t.titleMedium,
                ),
              ),
            ],
          ),
        ],
      );
    }
    final steps = [
      ('Envoyée', 'Le salon vérifie qu\'il a vos articles.'),
      ('Confirmée', 'Le salon prépare votre commande.'),
      (
        order.isDelivery ? 'En livraison' : 'Prête',
        order.isDelivery ? 'Le livreur est en route.' : 'Passez la récupérer au salon.',
      ),
      (order.isDelivery ? 'Livrée' : 'Retirée', 'Merci pour votre achat !'),
    ];
    final current = switch (order.status) {
      'pending' => 0,
      'confirmed' => 1,
      'ready' => 2,
      _ => 3,
    };
    return _Section(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    AnimatedContainer(
                      duration: AppDurations.enter,
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= current ? c.ink : c.surface,
                        border: Border.all(color: i <= current ? c.ink : c.line, width: 2),
                      ),
                      child: i < current || (i == current && current == 3)
                          ? Icon(Icons.check_rounded, size: 14, color: c.onInk)
                          : null,
                    ),
                    if (i < steps.length - 1) Expanded(child: Container(width: 2, color: i < current ? c.ink : c.line)),
                  ],
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i < steps.length - 1 ? AppSpacing.md : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(steps[i].$1, style: t.titleSmall?.copyWith(color: i <= current ? c.ink : c.inkMuted)),
                        if (i == current) Text(steps[i].$2, style: t.bodySmall),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Articles d'une commande et total.
class OrderItemsCard extends StatelessWidget {
  const OrderItemsCard({super.key, required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return _Section(
      children: [
        for (final i in order.items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${i.quantity} ×', style: t.titleSmall),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(i.name, style: t.bodyMedium)),
                const SizedBox(width: AppSpacing.xs),
                Text(MoneyFormatter().format(i.unitPrice * i.quantity), style: t.bodyMedium),
              ],
            ),
          ),
        Divider(height: AppSpacing.md, color: c.line),
        Row(
          children: [
            Expanded(child: Text('Total', style: t.titleMedium)),
            Text(MoneyFormatter().format(order.total), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
        if (order.isDelivery)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text('Hors frais de livraison éventuels, annoncés par le salon.', style: t.bodySmall),
          ),
      ],
    );
  }
}

/// Paiement mobile money d'une commande confirmée (même parcours que les RDV).
class _OrderPaySheet extends ConsumerStatefulWidget {
  const _OrderPaySheet({required this.order});

  final ShopOrder order;

  @override
  ConsumerState<_OrderPaySheet> createState() => _OrderPaySheetState();
}

class _OrderPaySheetState extends ConsumerState<_OrderPaySheet> {
  // Mobile money par défaut du profil (§20), sinon T-Money et le numéro du compte.
  late String _method = ref.read(authProvider).valueOrNull?.paymentProvider ?? 'tmoney';
  late final _phone = TextEditingController(
    text: ref.read(authProvider).valueOrNull?.paymentPhone ?? ref.read(authProvider).valueOrNull?.phone ?? '',
  );
  PaymentInfo? _payment;
  bool _busy = false;
  String? _phoneError;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _phoneError = null;
    });
    try {
      final p = await ref.read(shopRepositoryProvider).pay(widget.order.reference, method: _method, phone: _phone.text);
      if (!mounted) return;
      setState(() => _payment = p);
      _poll = Timer.periodic(kPaymentPollInterval, (_) => _check());
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _phoneError = e.fieldErrors['phone']);
      if (e.fieldErrors['phone'] == null) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    try {
      final o = await ref.read(shopRepositoryProvider).get(widget.order.reference);
      if (!mounted) return;
      if (o.paymentStatus == 'paid') {
        _poll?.cancel();
        Navigator.pop(context, true);
      }
    } catch (_) {
      // Réseau instable : on réessaie au prochain tour.
    }
  }

  Future<void> _simulate(bool success) async {
    try {
      await ref.read(shopRepositoryProvider).simulate(_payment!.id, success: success);
      if (!mounted) return;
      if (success) {
        await _check();
      } else {
        _poll?.cancel();
        setState(() => _payment = null);
        GlowSnack.error(context, 'Le paiement a été refusé. Vous pouvez réessayer.');
      }
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final p = _payment;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlowSheetTitle(
              'Payer ${MoneyFormatter().format(widget.order.total)}',
              subtitle: 'Commande ${widget.order.reference}',
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: AppSpacing.md),
            if (p == null) ...[
              _Choice(
                icon: IconsaxPlusLinear.mobile,
                title: 'T-Money',
                subtitle: 'Togocom',
                selected: _method == 'tmoney',
                onTap: () => setState(() => _method = 'tmoney'),
              ),
              const SizedBox(height: AppSpacing.xs),
              _Choice(
                icon: IconsaxPlusLinear.mobile,
                title: 'Flooz',
                subtitle: 'Moov Africa',
                selected: _method == 'flooz',
                onTap: () => setState(() => _method = 'flooz'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: 'Numéro mobile money', errorText: _phoneError),
              ),
              const SizedBox(height: AppSpacing.md),
              PillButton(label: _busy ? 'Envoi…' : 'Payer', onPressed: _busy ? null : _start),
            ] else ...[
              Row(
                children: [
                  const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text('En attente de validation sur votre téléphone…', style: t.titleSmall)),
                ],
              ),
              if (p.instructions != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(p.instructions!, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
              ],
              if (p.isDemo) ...[
                const SizedBox(height: AppSpacing.md),
                Text('MODE DÉMO', style: t.labelSmall),
                const SizedBox(height: AppSpacing.xs),
                PillButton(label: 'Simuler : paiement validé', onPressed: () => _simulate(true)),
                const SizedBox(height: AppSpacing.xs),
                PillButton(
                  label: 'Simuler : paiement refusé',
                  style: PillButtonStyle.secondary,
                  onPressed: () => _simulate(false),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Lien utilitaire : itinéraire vers une position (salon : livraison).
Future<void> openMaps(double lat, double lng) => launchUrl(mapsUri(lat, lng), mode: LaunchMode.externalApplication);

/// Salon : écrire à la cliente d'une commande, message prérempli avec la référence.
Future<void> openOrderChatAsSalon(BuildContext context, WidgetRef ref, String reference) async {
  try {
    final conv = await ref.read(messagesRepositoryProvider(true)).openForOrder(reference);
    if (!context.mounted) return;
    final draft = Uri.encodeComponent('À propos de votre commande $reference : ');
    context.push('/pro/messages/${conv.id}?draft=$draft', extra: (conv, null));
  } on ApiException catch (e) {
    if (context.mounted) GlowSnack.error(context, e.message);
  }
}
