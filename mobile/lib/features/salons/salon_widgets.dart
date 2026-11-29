import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/visuals.dart';

/// Photo de salon ; sans photo, un monogramme serif sur fond café doux
/// (élégant plutôt qu'une icône grise) — la photo reste le héros dès qu'elle existe.
class SalonImage extends StatelessWidget {
  const SalonImage({super.key, required this.name, this.url, this.monogramStyle, this.fit = BoxFit.cover});

  final String name;
  final String? url;
  final TextStyle? monogramStyle;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final fallback = ColoredBox(
      color: c.primarySoft,
      child: Center(
        child: Text(
          name.isEmpty ? '·' : name.characters.first.toUpperCase(),
          style: (monogramStyle ?? t.displayLarge)?.copyWith(color: c.primary),
        ),
      ),
    );
    if (url == null) return fallback;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      fadeInDuration: AppDurations.micro,
      placeholder: (_, _) => const GlowSkeleton(radius: BorderRadius.zero), // reflet pendant le téléchargement
      errorWidget: (_, _, _) => fallback,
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
                child: SalonImage(name: salon.name, url: salon.cover),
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
                      Row(
                        children: [
                          RatingInline(avg: salon.ratingAvg, count: salon.ratingCount),
                          const Spacer(),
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
                  child: SalonImage(name: salon.name, url: salon.cover, monogramStyle: t.headlineMedium),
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
                    Row(
                      children: [
                        RatingInline(avg: salon.ratingAvg, count: salon.ratingCount),
                        const Spacer(),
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
