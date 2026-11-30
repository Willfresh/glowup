import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import 'shop.dart';

/// Photo d'article ; sans photo : icône de sa catégorie sur fond doux (jamais une fausse photo).
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.product, this.thumb = true, this.iconSize = 34});

  final Product product;
  final bool thumb;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final url = thumb ? (product.photoThumb ?? product.photo) : (product.photo ?? product.photoThumb);
    final placeholder = _CategoryArt(icon: product.categoryIcon, size: iconSize);
    if (url == null) return placeholder;
    return LayoutBuilder(
      builder: (context, box) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth: GlowImages.coverCacheWidth(context, box), // décodée à la taille affichée
        fadeInDuration: AppDurations.micro,
        placeholder: (_, _) => const GlowSkeleton(radius: BorderRadius.zero),
        errorWidget: (_, _, _) => placeholder,
      ),
    );
  }
}

class _CategoryArt extends StatelessWidget {
  const _CategoryArt({required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(center: const Alignment(-.6, -.7), radius: 1.3, colors: [c.decorSoft, c.primarySoft]),
      ),
      child: Center(
        child: Icon(icon, size: size, color: c.primary.withValues(alpha: .55)),
      ),
    );
  }
}

/// Carte d'article (grilles et carrousels). [showSalon] : dans la recherche.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap, this.showSalon = false, this.inCart = 0});

  final Product product;
  final VoidCallback onTap;
  final bool showSalon;

  /// Quantité déjà dans le panier (pastille).
  final int inCart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '${product.name}, ${MoneyFormatter().format(product.price)}${product.inStock ? '' : ', épuisé'}',
      child: Material(
        color: c.surface,
        borderRadius: AppRadius.content,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'product-${product.id}',
                        child: ProductImage(product: product),
                      ),
                      if (!product.inStock)
                        Positioned(
                          left: AppSpacing.xs,
                          top: AppSpacing.xs,
                          child: _Tag('Épuisé', color: c.ink),
                        ),
                      if (inCart > 0)
                        Positioned(
                          right: AppSpacing.xs,
                          top: AppSpacing.xs,
                          child: _Tag('× $inCart', color: c.primary),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        MoneyFormatter().format(product.price),
                        style: t.labelLarge?.copyWith(color: product.inStock ? c.primary : c.inkMuted),
                      ),
                      if (showSalon && product.salonName != null) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Row(
                          children: [
                            Icon(IconsaxPlusLinear.shop, size: 13, color: c.inkMuted),
                            const SizedBox(width: AppSpacing.xxs),
                            Expanded(
                              child: Text(
                                product.salonName!,
                                style: t.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: AppRadius.pill),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.colors.onInk)),
    );
  }
}

/// Grille d'articles qui s'adapte à la largeur (2 colonnes sur téléphone).
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, required this.onTap, this.showSalon = false, this.cart});

  final List<Product> products;
  final ValueChanged<Product> onTap;
  final bool showSalon;
  final Cart? cart;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      sliver: SliverLayoutBuilder(
        builder: (context, box) {
          final columns = (box.crossAxisExtent / 190).floor().clamp(2, 5);
          final rows = (products.length / columns).ceil();
          // Rangées à la hauteur de leur plus grande carte : ni vide sous un nom court,
          // ni débordement avec un nom sur deux lignes ou un texte agrandi.
          return SliverList.separated(
            itemCount: rows,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gap),
            itemBuilder: (context, r) => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: AppSpacing.gap),
                    Expanded(
                      child: r * columns + c < products.length
                          ? ProductCard(
                              product: products[r * columns + c],
                              showSalon: showSalon,
                              inCart: cart?.quantityOf(products[r * columns + c].id) ?? 0,
                              onTap: () => onTap(products[r * columns + c]),
                            ).entrance(context, r * columns + c)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// « Boutique » sur la fiche salon : quelques articles en carrousel + « Tout voir ».
class SalonShopSection extends ConsumerWidget {
  const SalonShopSection({super.key, required this.slug, required this.count});

  final String slug;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final products = ref.watch(salonProductsProvider(slug)).valueOrNull;
    final cart = ref.watch(cartProvider(slug));
    final cardWidth = MediaQuery.textScalerOf(context).scale(1) > 1.2 ? 170.0 : 150.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Boutique', style: t.headlineSmall)),
            TextButton.icon(
              onPressed: () => context.push('/salon/$slug/boutique'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(IconsaxPlusLinear.arrow_right_3, size: 18),
              label: Text(count > 1 ? 'Les $count articles' : 'Voir'),
            ),
          ],
        ),
        Text('Mèches, produits et soins vendus par le salon.', style: t.bodySmall),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: cardWidth + 28 + MediaQuery.textScalerOf(context).scale(80),
          child: products == null
              ? ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.gap),
                  itemBuilder: (_, _) => SizedBox(
                    width: cardWidth,
                    child: GlowSkeleton(radius: AppRadius.content),
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: products.length.clamp(0, 8),
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.gap),
                  itemBuilder: (_, i) => SizedBox(
                    width: cardWidth,
                    child: ProductCard(
                      product: products[i],
                      inCart: cart.quantityOf(products[i].id),
                      onTap: () => context.push('/product/${products[i].id}?salon=$slug'),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Barre « panier » en bas de la boutique et de la fiche article.
class CartBar extends ConsumerWidget {
  const CartBar({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final cart = ref.watch(cartProvider(slug));
    return AnimatedSwitcher(
      duration: AppDurations.enter,
      switchInCurve: AppCurves.enter,
      transitionBuilder: (child, anim) => SizeTransition(sizeFactor: anim, axisAlignment: -1, child: child),
      child: cart.isEmpty
          ? const SizedBox(width: double.infinity)
          : Container(
              key: const ValueKey('cart'),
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
                      Text('${cart.count} ARTICLE${cart.count > 1 ? 'S' : ''}', style: t.labelSmall),
                      Text(
                        MoneyFormatter().format(cart.total),
                        style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: PillButton(
                      label: 'Commander',
                      trailing: IconsaxPlusLinear.arrow_right,
                      onPressed: () => context.push('/salon/$slug/commande'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// − 2 + : quantité d'un article.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onChanged, this.min = 0, this.max = 10});

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    Widget button(IconData icon, String label, int next, bool enabled) => Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled
            ? () {
                AppHaptics.select();
                onChanged(next);
              }
            : null,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 18, color: enabled ? c.ink : c.line)),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(IconsaxPlusLinear.minus, 'Retirer un', value - 1, value > min),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text('$value', textAlign: TextAlign.center, style: t.titleSmall),
          ),
          button(IconsaxPlusLinear.add, 'Ajouter un', value + 1, value < max),
        ],
      ),
    );
  }
}

/// Pastille de statut d'une commande.
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({super.key, required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (order.status) {
      'pending' => c.warning,
      'cancelled' => c.danger,
      'completed' => c.inkMuted,
      _ => c.success,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: AppRadius.pill),
      child: Text(order.statusLabel, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
    );
  }
}
