import 'package:flutter/material.dart';

import '../theme.dart';
import 'visuals.dart';

/// Skeletons d'écran : la forme du contenu à venir, avec le reflet de
/// [GlowSkeleton], à la place d'un loader centré. Chaque gabarit est annoncé
/// « Chargement » aux lecteurs d'écran et ne défile pas.

/// Enveloppe commune : annonce et défilement bloqué.
class _Loading extends StatelessWidget {
  const _Loading({required this.children, this.padding, this.shrinkWrap = false});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  /// Dans une liste déjà défilante : prend juste la hauteur de son contenu.
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chargement',
      liveRegion: true,
      child: ExcludeSemantics(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: shrinkWrap,
          padding:
              padding ?? const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xl),
          children: children,
        ),
      ),
    );
  }
}

/// Barre de texte arrondie.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, this.width, this.height = 12});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) => GlowSkeleton(width: width, height: height, radius: AppRadius.pill);
}

/// Forme de l'élément de tête d'une ligne.
enum SkeletonLeading { none, circle, square }

/// Une ligne de liste : vignette ou avatar, puis 2 ou 3 lignes de texte.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key, this.leading = SkeletonLeading.circle, this.lines = 2, this.trailing = false});

  final SkeletonLeading leading;
  final int lines;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const widths = [.55, .8, .4];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
      child: Row(
        children: [
          if (leading != SkeletonLeading.none) ...[
            GlowSkeleton(
              width: 48,
              height: 48,
              radius: leading == SkeletonLeading.circle ? AppRadius.pill : AppRadius.small,
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < lines; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.xs),
                    SkeletonLine(width: box.maxWidth * widths[i % widths.length], height: i == 0 ? 14 : 11),
                  ],
                ],
              ),
            ),
          ),
          if (trailing) ...[const SizedBox(width: AppSpacing.md), const SkeletonLine(width: 44, height: 14)],
        ],
      ),
    );
  }
}

/// Liste de lignes (messages, notifications, avis, commandes, prestations…).
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 6,
    this.leading = SkeletonLeading.circle,
    this.lines = 2,
    this.trailing = false,
    this.padding,
    this.shrinkWrap = false,
  });

  final int count;
  final SkeletonLeading leading;
  final int lines;
  final bool trailing;
  final EdgeInsetsGeometry? padding;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return _Loading(
      padding: padding,
      shrinkWrap: shrinkWrap,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.gap),
          SkeletonRow(leading: leading, lines: lines, trailing: trailing),
        ],
      ],
    );
  }
}

/// En-tête d'écran (bouton retour + titre) quand l'écran entier attend ses données.
class SkeletonHeader extends StatelessWidget {
  const SkeletonHeader({super.key, this.back = true});

  final bool back;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
      child: Row(
        children: [
          if (back) ...[
            GlowSkeleton(width: 44, height: 44, radius: AppRadius.pill),
            const SizedBox(width: AppSpacing.md),
          ],
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonLine(width: 70, height: 10),
              SizedBox(height: AppSpacing.xs),
              SkeletonLine(width: 150, height: 20),
            ],
          ),
        ],
      ),
    );
  }
}

/// Écran entier en attente : en-tête puis lignes.
class SkeletonPage extends StatelessWidget {
  const SkeletonPage({
    super.key,
    this.back = true,
    this.count = 5,
    this.leading = SkeletonLeading.square,
    this.lines = 2,
    this.trailing = false,
    this.top = const [],
  });

  final bool back;
  final int count;
  final SkeletonLeading leading;
  final int lines;
  final bool trailing;

  /// Bloc affiché entre l'en-tête et les lignes (bandeau de jours, cartes…).
  final List<Widget> top;

  @override
  Widget build(BuildContext context) {
    return _Loading(
      children: [
        SkeletonHeader(back: back),
        ...top,
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.gap),
          SkeletonRow(leading: leading, lines: lines, trailing: trailing),
        ],
      ],
    );
  }
}

/// Fiche (salon, article) : grande photo, titre, puces, puis lignes.
class SkeletonDetail extends StatelessWidget {
  const SkeletonDetail({super.key, this.photoHeight = 320, this.rows = 4});

  final double photoHeight;
  final int rows;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chargement',
      liveRegion: true,
      child: ExcludeSemantics(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            GlowSkeleton(height: photoHeight + MediaQuery.paddingOf(context).top, radius: BorderRadius.zero),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SkeletonLine(width: 90, height: 10),
                  const SizedBox(height: AppSpacing.sm),
                  const SkeletonLine(width: 220, height: 24),
                  const SizedBox(height: AppSpacing.sm),
                  const SkeletonLine(width: 160, height: 12),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final w in const [84.0, 110.0, 72.0]) SkeletonLine(width: w, height: 36),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  for (var i = 0; i < rows; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.gap),
                    const SkeletonRow(leading: SkeletonLeading.none, trailing: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grille d'articles (boutique, recherche).
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 6, this.header = false});

  final int count;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return _Loading(
      children: [
        if (header) const SkeletonHeader(),
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - AppSpacing.gap) / 2;
            return Wrap(
              spacing: AppSpacing.gap,
              runSpacing: AppSpacing.lg,
              children: [
                for (var i = 0; i < count; i++)
                  SizedBox(
                    width: w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GlowSkeleton(height: w * 1.1, radius: AppRadius.content),
                        const SizedBox(height: AppSpacing.sm),
                        SkeletonLine(width: w * .8, height: 13),
                        const SizedBox(height: AppSpacing.xs),
                        SkeletonLine(width: w * .45, height: 12),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Statistiques : 4 tuiles chiffrées puis un graphique.
class SkeletonStats extends StatelessWidget {
  const SkeletonStats({super.key, this.header = false});

  final bool header;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tile() => Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.card),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonLine(width: 60, height: 10),
          SizedBox(height: AppSpacing.sm),
          SkeletonLine(width: 90, height: 22),
        ],
      ),
    );
    return _Loading(
      children: [
        if (header) const SkeletonHeader(back: false),
        Row(
          children: [
            Expanded(child: tile()),
            const SizedBox(width: AppSpacing.gap),
            Expanded(child: tile()),
          ],
        ),
        const SizedBox(height: AppSpacing.gap),
        Row(
          children: [
            Expanded(child: tile()),
            const SizedBox(width: AppSpacing.gap),
            Expanded(child: tile()),
          ],
        ),
        const SizedBox(height: AppSpacing.gap),
        GlowSkeleton(height: 200, radius: AppRadius.card),
        const SizedBox(height: AppSpacing.gap),
        const SkeletonRow(leading: SkeletonLeading.none, trailing: true),
      ],
    );
  }
}

/// Fil de discussion : bulles alternées.
class SkeletonChat extends StatelessWidget {
  const SkeletonChat({super.key});

  @override
  Widget build(BuildContext context) {
    const bubbles = [(false, .62, 44.0), (true, .5, 36.0), (false, .72, 60.0), (true, .4, 36.0), (false, .55, 44.0)];
    return _Loading(
      children: [
        LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              for (final (mine, w, h) in bubbles)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: GlowSkeleton(width: box.maxWidth * w, height: h, radius: AppRadius.content),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Créneaux horaires en attente (puces).
class SkeletonChips extends StatelessWidget {
  const SkeletonChips({super.key, this.count = 8});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chargement',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [for (var i = 0; i < count; i++) const SkeletonLine(width: 72, height: 40)],
        ),
      ),
    );
  }
}
