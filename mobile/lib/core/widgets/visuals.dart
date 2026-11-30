import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme.dart';

/// Photos embarquées (Unsplash, sources dans docs/PHOTOS.md).
class GlowImages {
  const GlowImages._();

  static const _categories = {'tresses', 'coiffure', 'barbier', 'ongles', 'soins-visage', 'maquillage', 'spa'};

  /// Photo d'une catégorie (par slug), `null` si aucune n'est prévue.
  static String? category(String slug) => _categories.contains(slug) ? 'assets/images/categories/$slug.jpg' : null;

  /// Inspirations (grille façon Pinterest) : image, catégorie liée, légende,
  /// proportion largeur / hauteur (des hauteurs variées font le rythme).
  static const inspirations = <Inspiration>[
    Inspiration('assets/images/inspiration/01.jpg', 'tresses', 'Box braids', .72),
    Inspiration('assets/images/inspiration/02.jpg', 'coiffure', 'Afro naturel', .66),
    Inspiration('assets/images/inspiration/03.jpg', 'maquillage', 'Teint lumineux', .8),
    Inspiration('assets/images/inspiration/04.jpg', 'barbier', 'Dégradé net', .75),
    Inspiration('assets/images/inspiration/05.jpg', 'soins-visage', 'Peau sublimée', .7),
    Inspiration('assets/images/inspiration/06.jpg', 'tresses', 'Tresses dorées', .66),
    Inspiration('assets/images/inspiration/07.jpg', 'coiffure', 'Mise en beauté', 1.25),
    Inspiration('assets/images/inspiration/08.jpg', 'spa', 'Pierres chaudes', 1.4),
    Inspiration('assets/images/inspiration/09.jpg', 'maquillage', 'Regard intense', .68),
    Inspiration('assets/images/inspiration/10.jpg', 'tresses', 'Tresses & sourire', .8),
    Inspiration('assets/images/inspiration/11.jpg', 'ongles', 'Vernis soigné', .67),
    Inspiration('assets/images/inspiration/12.jpg', 'soins-visage', 'Rituel douceur', 1.5),
    Inspiration('assets/images/inspiration/13.jpg', 'barbier', 'Au barbershop', .72),
    Inspiration('assets/images/inspiration/14.jpg', 'maquillage', 'Palette nude', 1.5),
  ];

  /// Largeur de décodage : on ne garde pas en mémoire des images plus grandes qu'affichées.
  static int cacheWidth(BuildContext context, double logicalWidth) =>
      (logicalWidth * MediaQuery.devicePixelRatioOf(context)).round();

  /// Largeur de décodage d'une photo recadrée (`BoxFit.cover`) dans [box] : une photo
  /// paysage dans un cadre haut doit être décodée plus large que le cadre (×1,5 couvre
  /// le 3:2). `null` si le cadre n'a pas de taille finie : décodage normal.
  static int? coverCacheWidth(BuildContext context, BoxConstraints box) {
    final w = box.maxWidth, h = box.maxHeight;
    if (!w.isFinite || w <= 0) return null;
    final needed = h.isFinite ? (w > h * 1.5 ? w : h * 1.5) : w;
    return cacheWidth(context, needed).clamp(64, 2048);
  }
}

class Inspiration {
  const Inspiration(this.asset, this.category, this.label, this.ratio);

  final String asset;
  final String category;
  final String label;
  final double ratio;
}

/// Photo embarquée arrondie, apparition en fondu une fois décodée.
class GlowAssetPhoto extends StatelessWidget {
  const GlowAssetPhoto(this.asset, {super.key, this.radius, this.decodeWidth});

  final String asset;
  final BorderRadius? radius;
  final double? decodeWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: radius ?? AppRadius.content,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        cacheWidth: decodeWidth == null ? null : GlowImages.cacheWidth(context, decodeWidth!),
        frameBuilder: (context, child, frame, sync) {
          if (sync) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: AppDurations.enter,
            curve: AppCurves.enter,
            child: child,
          );
        },
        errorBuilder: (_, _, _) => ColoredBox(color: c.primarySoft),
      ),
    );
  }
}

/// Grille « Pinterest » : colonnes indépendantes, hauteurs variées, apparition
/// en cascade. Sans défilement propre : à placer dans une liste ou un Stack.
class PinterestGrid extends StatelessWidget {
  const PinterestGrid({
    super.key,
    required this.items,
    this.columns = 2,
    this.gap = AppSpacing.xs,
    this.onTap,
    this.showLabels = true,
    this.animate = true,
  });

  final List<Inspiration> items;
  final int columns;
  final double gap;
  final ValueChanged<Inspiration>? onTap;
  final bool showLabels;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final motion = animate && !reduceMotion(context);

    return LayoutBuilder(
      builder: (context, box) {
        final colWidth = (box.maxWidth - gap * (columns - 1)) / columns;
        // Répartition gloutonne : chaque image va dans la colonne la plus courte.
        final cols = List.generate(columns, (_) => <(int, Inspiration)>[]);
        final heights = List.filled(columns, 0.0);
        for (var i = 0; i < items.length; i++) {
          var k = 0;
          for (var j = 1; j < columns; j++) {
            if (heights[j] < heights[k]) k = j;
          }
          cols[k].add((i, items[i]));
          heights[k] += colWidth / items[i].ratio + gap;
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var k = 0; k < columns; k++) ...[
              if (k > 0) SizedBox(width: gap),
              SizedBox(
                width: colWidth,
                child: Column(
                  children: [
                    for (final (i, item) in cols[k])
                      Padding(
                        padding: EdgeInsets.only(bottom: gap),
                        child: _tile(context, c, t, item, colWidth, i, motion),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _tile(BuildContext context, AppColors c, TextTheme t, Inspiration item, double w, int i, bool motion) {
    Widget tile = AspectRatio(
      aspectRatio: item.ratio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GlowAssetPhoto(item.asset, radius: AppRadius.content, decodeWidth: w),
          if (showLabels)
            Positioned(
              left: AppSpacing.xs,
              bottom: AppSpacing.xs,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                decoration: BoxDecoration(color: c.surface.withValues(alpha: .9), borderRadius: AppRadius.pill),
                child: Text(item.label, style: t.labelMedium),
              ),
            ),
        ],
      ),
    );
    if (onTap != null) {
      tile = Semantics(
        button: true,
        label: item.label,
        child: GestureDetector(onTap: () => onTap!(item), child: tile),
      );
    }
    if (!motion) return tile;
    return tile
        .animate(delay: AppDurations.stagger * (i < 10 ? i : 10))
        .fadeIn(duration: AppDurations.enter, curve: AppCurves.enter)
        .scaleXY(begin: .94, end: 1, duration: AppDurations.enter, curve: AppCurves.enter);
  }
}

/// Carte catégorie illustrée : photo plein cadre, voile bas, nom en serif.
class CategoryPhotoCard extends StatelessWidget {
  const CategoryPhotoCard({super.key, required this.label, required this.asset, required this.onTap, this.width = 120});

  final String label;
  final String? asset;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: ClipRRect(
            borderRadius: AppRadius.content,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (asset != null)
                  GlowAssetPhoto(asset!, radius: BorderRadius.zero, decodeWidth: width)
                else
                  ColoredBox(color: c.primarySoft),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.photoShade.withValues(alpha: 0), c.photoShade.withValues(alpha: .65)],
                      stops: const [.45, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: AppSpacing.sm,
                  right: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: Text(
                    label,
                    maxLines: 2,
                    style: t.titleMedium?.copyWith(color: c.onPhoto, fontWeight: FontWeight.w600),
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

/// Bloc de chargement avec reflet qui glisse (au lieu d'un simple loader).
class GlowSkeleton extends StatelessWidget {
  const GlowSkeleton({super.key, this.width, this.height, this.radius});

  final double? width;
  final double? height;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: c.primarySoft, borderRadius: radius ?? AppRadius.content),
    );
    if (reduceMotion(context)) return box;
    return box
        .animate(onPlay: (ctl) => ctl.repeat())
        .shimmer(duration: AppDurations.shimmer, color: c.surface.withValues(alpha: .6));
  }
}

/// Squelette d'une carte salon de liste.
class SalonTileSkeleton extends StatelessWidget {
  const SalonTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
      child: Row(
        children: [
          GlowSkeleton(width: 96, height: 96, radius: AppRadius.content),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlowSkeleton(width: 70, height: 10, radius: AppRadius.pill),
                const SizedBox(height: AppSpacing.sm),
                GlowSkeleton(width: 160, height: 16, radius: AppRadius.pill),
                const SizedBox(height: AppSpacing.sm),
                GlowSkeleton(width: 110, height: 12, radius: AppRadius.pill),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste de squelettes pendant le chargement d'une liste de salons.
class SalonListSkeleton extends StatelessWidget {
  const SalonListSkeleton({super.key, this.count = 4, this.padding});

  final int count;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[const SalonTileSkeleton(), const SizedBox(height: AppSpacing.gap)],
        ],
      ),
    );
  }
}

/// Apparition d'un élément de liste (fondu + léger glissement), décalée selon
/// sa position ; neutralisée si l'utilisateur réduit les animations.
extension GlowEntrance on Widget {
  Widget entrance(BuildContext context, int index) {
    if (reduceMotion(context)) return this;
    return animate(delay: AppDurations.stagger * (index < 8 ? index : 8))
        .fadeIn(duration: AppDurations.enter, curve: AppCurves.enter)
        .slideY(begin: .08, end: 0, duration: AppDurations.enter, curve: AppCurves.enter);
  }
}
