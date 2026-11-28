import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../salons/salon_widgets.dart';

const _labels = ['Décevant', 'Moyen', 'Bien', 'Très bien', 'Parfait'];

/// Sélecteur d'étoiles (1 à 5), en rose décoratif, avec libellé de la note.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              Semantics(
                button: true,
                selected: i <= value,
                label: '$i étoile${i > 1 ? 's' : ''}',
                child: IconButton(
                  iconSize: 40,
                  onPressed: () => onChanged(i),
                  icon: AnimatedScale(
                    scale: i <= value ? 1 : .86,
                    duration: AppDurations.micro,
                    curve: AppCurves.bounce,
                    child: Icon(
                      i <= value ? IconsaxPlusBold.star_1 : IconsaxPlusLinear.star_1,
                      color: i <= value ? c.decor : c.line,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(value == 0 ? 'Touchez une étoile' : _labels[value - 1], style: t.labelLarge?.copyWith(color: c.inkMuted)),
      ],
    );
  }
}

/// Avis affiché : auteur, étoiles, commentaire et réponse éventuelle du salon.
class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review, this.trailing});

  final ReviewItem review;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GlowAvatar(name: review.author ?? '?', size: 36),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(review.author ?? 'Client', style: t.titleSmall),
                  if (review.service != null) Text(review.service!, style: t.bodySmall),
                ],
              ),
            ),
            RatingStars(rating: review.rating.toDouble(), size: 13),
          ],
        ),
        if (review.comment != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(review.comment!, style: t.bodyMedium),
        ],
        if (review.reply != null) ...[
          const SizedBox(height: AppSpacing.sm),
          // Bandeau rose à gauche (une bordure d'un seul côté ne peut pas être arrondie).
          ClipRRect(
            borderRadius: AppRadius.small,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ColoredBox(color: c.decor, child: const SizedBox(width: 3)),
                  Expanded(
                    child: ColoredBox(
                      color: c.bg,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('RÉPONSE DU SALON', style: t.labelSmall),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(review.reply!, style: t.bodySmall?.copyWith(color: c.ink)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        ?trailing,
      ],
    );
  }
}
