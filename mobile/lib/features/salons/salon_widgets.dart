import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/glow_logo.dart';
import '../../core/widgets/visuals.dart';

/// Photo de salon. Sans photo : pas d'image d'illustration (on croirait voir le
/// salon), mais une composition sobre : le peigne GlowUp en filigrane, l'initiale
/// et, sur les grands formats, « Photos à venir ».
class SalonImage extends StatelessWidget {
  const SalonImage({super.key, required this.name, this.url, this.monogramStyle, this.fit = BoxFit.cover});

  final String name;
  final String? url;
  final TextStyle? monogramStyle;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (url == null) return _NoPhoto(name: name, monogramStyle: monogramStyle);
    // Décodée à la taille affichée : une photo de 2000 px dans une carte de 150 px
    // coûtait du temps à chaque défilement et beaucoup de mémoire.
    return LayoutBuilder(
      builder: (context, box) => CachedNetworkImage(
        imageUrl: url!,
        fit: fit,
        memCacheWidth: GlowImages.coverCacheWidth(context, box),
        fadeInDuration: AppDurations.micro,
        placeholder: (_, _) => const GlowSkeleton(radius: BorderRadius.zero), // reflet pendant le téléchargement
        // Photo existante mais non chargée (réseau faible) : pas de « Photos à venir ».
        errorWidget: (_, _, _) => _NoPhoto(name: name, monogramStyle: monogramStyle, soon: false),
      ),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto({required this.name, this.monogramStyle, this.soon = true});

  final String name;
  final TextStyle? monogramStyle;

  /// Le salon n'a vraiment pas de photo (sinon : chargement raté, on ne dit rien).
  final bool soon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final initial = name.isEmpty ? '·' : name.characters.first.toUpperCase();
    return LayoutBuilder(
      builder: (context, box) {
        final large = box.maxHeight > 220 && box.maxWidth > 160;
        final side = box.biggest.shortestSide.isFinite ? box.biggest.shortestSide : 120.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(.7, -.6),
              radius: 1.2,
              colors: [c.decorSoft, c.primarySoft],
            ),
          ),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Peigne en filigrane, débordant du cadre.
              Positioned(
                right: -side * .18,
                bottom: -side * .12,
                child: Opacity(
                  opacity: .12,
                  child: GlowLogo(size: side * .9, color: c.primary, barColor: c.primary),
                ),
              ),
              Align(
                alignment: large ? const Alignment(0, -.25) : Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(initial, style: (monogramStyle ?? t.displayLarge)?.copyWith(color: c.primary)),
                    if (large && soon) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text('PHOTOS À VENIR', style: t.labelSmall?.copyWith(color: c.primary)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Étoiles d'avis en rose décoratif (jamais une action).
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 14});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= rating.round() ? IconsaxPlusBold.star_1 : IconsaxPlusLinear.star_1, size: size, color: c.decor),
      ],
    );
  }
}

/// Note compacte : ★ 4,8 (126)
class RatingInline extends StatelessWidget {
  const RatingInline({super.key, required this.avg, required this.count, this.onPhoto = false});

  final double avg;
  final int count;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final fg = onPhoto ? c.onPhoto : c.ink;
    // Pas encore d'avis : « Nouveau » plutôt qu'un « 0,0 (0) » qui dessert le salon.
    if (count == 0) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(IconsaxPlusLinear.magic_star, size: 14, color: c.decor),
          const SizedBox(width: AppSpacing.xxs),
          Text('Nouveau', style: t.labelLarge?.copyWith(color: fg)),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(IconsaxPlusBold.star_1, size: 14, color: c.decor),
        const SizedBox(width: AppSpacing.xxs),
        Text(avg.toStringAsFixed(1).replaceAll('.', ','), style: t.labelLarge?.copyWith(color: fg)),
        const SizedBox(width: AppSpacing.xxs),
        Text('($count)', style: t.bodySmall?.copyWith(color: onPhoto ? c.onPhoto : c.inkMuted)),
      ],
    );
  }
}

/// Grande carte « à la une » : photo pleine, infos dans un cartouche en bas.
class SalonFeatureCard extends StatelessWidget {
  const SalonFeatureCard({super.key, required this.salon, required this.onTap, this.width = 280});

  final SalonSummary salon;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final price = salon.priceFrom == null ? null : MoneyFormatter().format(salon.priceFrom!);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: ClipRRect(
          borderRadius: AppRadius.card,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'salon-${salon.slug}',
                child: SalonImage(name: salon.name, url: salon.listImage),
              ),
              Positioned(
                left: AppSpacing.sm,
                right: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${salon.typeLabel} · ${salon.district ?? salon.city}'.toUpperCase(),
                        style: t.labelSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(salon.name, style: t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.xs,
                        children: [
                          RatingInline(avg: salon.ratingAvg, count: salon.ratingCount),
                          if (price != null) Text('dès $price', style: t.labelLarge?.copyWith(color: c.primary)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne de liste : vignette + infos (façon « My Bag »).
class SalonTile extends StatelessWidget {
  const SalonTile({super.key, required this.salon, required this.onTap});

  final SalonSummary salon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final price = salon.priceFrom == null ? null : MoneyFormatter().format(salon.priceFrom!);

    return Material(
      color: c.surface,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.content,
                child: SizedBox(
                  width: 84,
                  height: 84,
                  child: SalonImage(name: salon.name, url: salon.listImage, monogramStyle: t.headlineMedium),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(salon.typeLabel.toUpperCase(), style: t.labelSmall),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(salon.name, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(IconsaxPlusLinear.location, size: 14, color: c.inkMuted),
                        const SizedBox(width: AppSpacing.xxs),
                        Expanded(
                          child: Text(
                            salon.distanceKm != null
                                ? '${salon.place} · ${salon.distanceKm!.toStringAsFixed(1).replaceAll('.', ',')} km'
                                : salon.place,
                            style: t.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      children: [
                        RatingInline(avg: salon.ratingAvg, count: salon.ratingCount),
                        if (price != null) Text('dès $price', style: t.labelLarge?.copyWith(color: c.primary)),
                      ],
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

/// Icône d'une catégorie (nom Iconsax renvoyé par l'API).
IconData categoryIcon(String? name) => switch (name) {
  'brush' => IconsaxPlusLinear.brush,
  'scissor' => IconsaxPlusLinear.scissor,
  'man' => IconsaxPlusLinear.man,
  'magic_star' => IconsaxPlusLinear.magic_star,
  'emoji_happy' => IconsaxPlusLinear.emoji_happy,
  'brush_2' => IconsaxPlusLinear.brush_2,
  'drop' => IconsaxPlusLinear.drop,
  _ => IconsaxPlusLinear.category,
};
