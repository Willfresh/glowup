import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../theme.dart';
import 'app_toast.dart';
import 'floating_nav_bar.dart';
import 'pill_button.dart';

export 'app_toast.dart';
export 'floating_nav_bar.dart';
export 'pill_button.dart';

/// ============================================================
/// Composants d'interface GlowUp — kit de design.
/// Toutes les couleurs viennent de `context.colors`, la typo de
/// `Theme.of(context).textTheme`, les espacements/rayons/durées des tokens.
/// ============================================================

enum GlowSnackType { success, error, info }

/// Notification flottante : délègue à `AppToast` (capsule `ink` sous le
/// notch, superposée à tout écran, ne bloque pas les taps).
class GlowSnack {
  static void show(BuildContext context, String message,
      {GlowSnackType type = GlowSnackType.info}) {
    final icon = switch (type) {
      GlowSnackType.success => IconsaxPlusBold.tick_circle,
      GlowSnackType.error => IconsaxPlusBold.danger,
      GlowSnackType.info => IconsaxPlusBold.info_circle,
    };
    AppToast.show(context, title: message, icon: icon);
  }

  static void success(BuildContext c, String m) =>
      show(c, m, type: GlowSnackType.success);
  static void error(BuildContext c, String m) =>
      show(c, m, type: GlowSnackType.error);
}

/// Libellé posé au-dessus d'un champ.
class GlowFieldLabel extends StatelessWidget {
  const GlowFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
          left: AppSpacing.xxs, bottom: AppSpacing.xs),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}

/// Bouton rond 42 px : `surface` + ombre douce, icône `ink` (kit : bouton
/// d'en-tête). Cible tactile ≥ 44 px garantie par le padding externe.
class GlowRoundButton extends StatelessWidget {
  const GlowRoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.iconColor,
    this.semanticLabel,
    this.badge = 0,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color? iconColor;
  final String? semanticLabel;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final button = Semantics(
      button: true,
      label: semanticLabel,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c.surface,
          shape: BoxShape.circle,
          boxShadow: AppShadows.soft(c),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(icon, size: size * .46, color: iconColor ?? c.ink),
          ),
        ),
      ),
    );
    return GlowBadge(count: badge, child: button);
  }
}

/// Bouton rond historique (sur photo comme sur fond) → `GlowRoundButton`.
class GlowGlassCircleButton extends StatelessWidget {
  const GlowGlassCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => GlowRoundButton(
      icon: icon, onTap: onTap, size: size, iconColor: iconColor);
}

/// En-tête d'écran du kit : eyebrow en capitales espacées + titre à gauche,
/// actions (boutons ronds) à droite. Bouton retour rond si la page est empilée.
class GlowScreenHeader extends StatelessWidget {
  const GlowScreenHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.actions = const [],
    this.showBack,
    this.padding = const EdgeInsets.fromLTRB(
        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.md),
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final List<Widget> actions;
  final bool? showBack;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final canPop = showBack ?? Navigator.of(context).canPop();
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (canPop) ...[
            GlowRoundButton(
              icon: IconsaxPlusLinear.arrow_left,
              semanticLabel: 'Retour',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null)
                  Text(eyebrow!.toUpperCase(), style: t.labelSmall),
                if (eyebrow != null) const SizedBox(height: AppSpacing.xxs),
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: canPop ? t.headlineSmall : t.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(subtitle!, style: t.bodySmall),
                ],
              ],
            ),
          ),
          for (var i = 0; i < actions.length; i++) ...[
            const SizedBox(width: AppSpacing.xs),
            actions[i],
          ],
        ],
      ),
    );
  }
}

/// AppBar historique, redessinée façon kit (retour rond + titre).
class GlowAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlowAppBar({
    super.key,
    required this.title,
    this.actions,
    this.bottom,
  });

  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(64 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canPop = Navigator.of(context).canPop();
    return AppBar(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 64,
      leadingWidth: canPop ? 64 : null,
      titleSpacing: canPop ? 4 : AppSpacing.screen,
      automaticallyImplyLeading: false,
      leading: canPop
          ? Center(
              child: GlowRoundButton(
                icon: IconsaxPlusLinear.arrow_left,
                semanticLabel: 'Retour',
                onTap: () => Navigator.of(context).maybePop(),
              ),
            )
          : null,
      title: Text(title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              )),
      actions: [
        ...?actions,
        const SizedBox(width: AppSpacing.sm),
      ],
      bottom: bottom,
    );
  }
}

/// Champ de recherche pilule (kit) : `surface`, icône à gauche, 52 px.
/// En mode [readOnly], c'est un bouton qui ouvre la recherche.
class GlowSearchField extends StatelessWidget {
  const GlowSearchField({
    super.key,
    this.controller,
    this.hint = 'Rechercher',
    this.onTap,
    this.onSubmitted,
    this.onChanged,
    this.readOnly = false,
    this.autofocus = false,
    this.trailing,
    this.focusNode,
  });

  final TextEditingController? controller;
  final String hint;
  final VoidCallback? onTap;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool readOnly;
  final bool autofocus;
  final Widget? trailing;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadius.pill,
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.md),
          Icon(IconsaxPlusLinear.search_normal_1, size: 20, color: c.inkMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: readOnly
                ? GestureDetector(
                    onTap: onTap,
                    behavior: HitTestBehavior.opaque,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                    ),
                  )
                : TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    onTap: onTap,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction: TextInputAction.search,
                    style: t.bodyMedium,
                    decoration: InputDecoration(
                      hintText: hint,
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
          ),
          if (trailing != null) trailing! else const SizedBox(width: AppSpacing.md),
        ],
      ),
    );
  }
}

/// Pastille de filtre (kit) : active = `ink`/`onInk`, inactive =
/// `surface` + bordure `line`. [accent] conservé pour compatibilité (ignoré).
class GlowChip extends StatelessWidget {
  const GlowChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accent;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onInk : c.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: AppDurations.micro,
        curve: AppCurves.standard,
        decoration: BoxDecoration(
          color: selected ? c.ink : c.surface,
          borderRadius: AppRadius.pill,
          border: Border.all(color: selected ? c.ink : c.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.pill,
            onTap: () {
              AppHaptics.select();
              onTap();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: icon != null ? AppSpacing.sm : AppSpacing.md,
                  vertical: AppSpacing.xs + 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: fg),
                    const SizedBox(width: AppSpacing.xs - 2),
                  ],
                  Text(label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: fg)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sélecteur segmenté : rail `surface` bordé, l'onglet actif est une pilule
/// `ink` qui GLISSE (même grammaire que la tab bar flottante).
class GlowSegmentedTabs extends StatelessWidget {
  const GlowSegmentedTabs({
    super.key,
    required this.tabs, // (icône linéaire, icône bold, libellé)
    required this.selected,
    required this.onChanged,
  });

  final List<(IconData, IconData, String)> tabs;
  final int selected;
  final ValueChanged<int> onChanged;

  static const double _h = 48;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final animate = !reduceMotion(context);
    return Container(
      height: _h,
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadius.pill,
        border: Border.all(color: c.line),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth / tabs.length;
        return Stack(
          children: [
            AnimatedPositioned(
              duration: animate ? AppDurations.nav : Duration.zero,
              curve: AppCurves.bounce,
              left: selected * w,
              top: 0,
              bottom: 0,
              width: w,
              child: DecoratedBox(
                decoration:
                    BoxDecoration(color: c.ink, borderRadius: AppRadius.pill),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == selected,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == selected) return;
                          AppHaptics.select();
                          onChanged(i);
                        },
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(i == selected ? tabs[i].$2 : tabs[i].$1,
                                  size: 16,
                                  color: i == selected ? c.onInk : c.inkMuted),
                              const SizedBox(width: AppSpacing.xs - 2),
                              Flexible(
                                child: Text(
                                  tabs[i].$3,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.labelLarge?.copyWith(
                                      color: i == selected
                                          ? c.onInk
                                          : c.inkMuted),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

/// Indicateur d'activité : trois points `ink` qui pulsent en cascade.
/// [color] force une couleur (bouton plein, scène sombre).
class GlowLoader extends StatefulWidget {
  const GlowLoader({super.key, this.size = 8, this.color});

  final double size;
  final Color? color;

  @override
  State<GlowLoader> createState() => _GlowLoaderState();
}

class _GlowLoaderState extends State<GlowLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: AppDurations.loader)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.ink;
    return Semantics(
      label: 'Chargement',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: widget.size * .6),
              Builder(builder: (_) {
                final t = (_c.value - i * .18) % 1.0;
                final k = (1 - (2 * t - 1).abs()).clamp(0.0, 1.0);
                return Transform.scale(
                  scale: .6 + .4 * k,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .3 + .7 * k),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pastille de compteur (`danger`) posée sur une icône. 0 → rien.
class GlowBadge extends StatelessWidget {
  const GlowBadge({super.key, required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;
    final c = context.colors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -2,
          right: -2,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.danger,
              borderRadius: AppRadius.pill,
              border: Border.all(color: c.surface, width: 2),
            ),
            child: Text(
              count > 9 ? '9+' : '$count',
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: c.onPrimary, letterSpacing: 0, height: 1.1),
            ),
          ),
        ),
      ],
    );
  }
}

/// État vide (kit) : rond `primarySoft` + icône, titre, texte, action pilule.
class GlowEmptyState extends StatelessWidget {
  const GlowEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color,
    this.actionLabel,
    this.onAction,
    this.forceDark = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final titleColor = forceDark ? c.surface : c.ink;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: c.primary),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title,
                textAlign: TextAlign.center,
                style: t.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600, color: titleColor)),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(subtitle!, textAlign: TextAlign.center, style: t.bodySmall),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: 260,
                child: PillButton(
                  label: actionLabel!,
                  trailing: IconsaxPlusLinear.arrow_right,
                  onPressed: () {
                    AppHaptics.select();
                    onAction!();
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Remonte un scrollable en haut (saut direct si animations réduites).
void glowScrollToTop(BuildContext context, ScrollController controller) {
  if (!controller.hasClients) return;
  if (reduceMotion(context) || controller.offset <= 0) {
    controller.jumpTo(0);
  } else {
    controller.animateTo(0,
        duration: AppDurations.enter, curve: AppCurves.enter);
  }
}

/// Loader centré.
class GlowLoaderCentered extends StatelessWidget {
  const GlowLoaderCentered({super.key, this.padding});

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    const child = Center(child: GlowLoader());
    return padding != null ? Padding(padding: padding!, child: child) : child;
  }
}

/// Dialogue : carte `surface` rayon 24, titre + contenu + actions.
Future<T?> showGlowDialog<T>(
  BuildContext context, {
  required String title,
  required Widget content,
  List<Widget> actions = const [],
}) {
  final c = context.colors;
  return showDialog<T>(
    context: context,
    barrierColor: c.ink.withValues(alpha: .45),
    builder: (context) {
      return Dialog(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
        insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl, vertical: AppSpacing.xl),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpacing.sm),
              DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.bodyMedium,
                child: content,
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

/// Feuille du bas : coins 28 en haut, poignée, fond `surface`.
Future<T?> showGlowSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext) builder,
}) {
  final c = context.colors;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: c.surface,
    barrierColor: c.ink.withValues(alpha: .4),
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    isScrollControlled: true,
    builder: (context) {
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(
                  top: AppSpacing.sm, bottom: AppSpacing.xs),
              decoration:
                  BoxDecoration(color: c.line, borderRadius: AppRadius.pill),
            ),
            Flexible(child: builder(context)),
          ],
        ),
      );
    },
  );
}

/// Ligne d'option dans une feuille : pastille d'icône + libellé + chevron.
class GlowSheetOption extends StatelessWidget {
  const GlowSheetOption({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final danger = color != null && color == c.danger;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screen, vertical: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: danger ? c.danger.withValues(alpha: .1) : c.bg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: danger ? c.danger : c.ink),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(label,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: danger ? c.danger : c.ink)),
            ),
            Icon(IconsaxPlusLinear.arrow_right_3, size: 18, color: c.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// Titre de feuille du bas : titre + sous-texte discret, marges d'écran.
class GlowSheetTitle extends StatelessWidget {
  const GlowSheetTitle(this.title, {super.key, this.subtitle, this.padding});

  final String title;
  final String? subtitle;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: padding ??
          const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs,
              AppSpacing.screen, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title,
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(subtitle!, style: t.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Rangée horizontale défilante de pastilles (marges d'écran, écart 8).
class GlowChipRow extends StatelessWidget {
  const GlowChipRow({
    super.key,
    required this.children,
    this.height = 48,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
  });

  final List<Widget> children;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding,
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
          itemBuilder: (_, i) => Center(child: children[i]),
        ),
      );
}

/// Pilule de filtre qui ouvre un sélecteur ; active = `ink`, avec croix
/// pour retirer le filtre. Inactive = `surface` + chevron.
class GlowFilterPill extends StatelessWidget {
  const GlowFilterPill({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.onClear,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = active ? c.onInk : c.ink;
    return Semantics(
      button: true,
      selected: active,
      child: AnimatedContainer(
        duration: AppDurations.micro,
        curve: AppCurves.standard,
        height: 40,
        decoration: BoxDecoration(
          color: active ? c.ink : c.surface,
          borderRadius: AppRadius.pill,
          border: Border.all(color: active ? c.ink : c.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.pill,
            onTap: () {
              AppHaptics.select();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.only(
                  left: AppSpacing.sm, right: AppSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    GlowLoader(size: 5, color: fg)
                  else
                    Icon(icon, size: 16, color: fg),
                  const SizedBox(width: AppSpacing.xs - 2),
                  Text(label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: fg)),
                  const SizedBox(width: AppSpacing.xxs),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: active && onClear != null ? onClear : onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxs),
                      child: Icon(
                        active && onClear != null
                            ? IconsaxPlusLinear.close_circle
                            : IconsaxPlusLinear.arrow_down_1,
                        size: 16,
                        color: active ? c.onInk : c.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// État d'erreur réseau : rond `danger` doux + message + « Réessayer ».
class GlowErrorState extends StatelessWidget {
  const GlowErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                  color: c.danger.withValues(alpha: .1),
                  shape: BoxShape.circle),
              child: Icon(IconsaxPlusLinear.wifi_square,
                  size: 30, color: c.danger),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Oups, ça n\'a pas chargé',
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.xs),
            Text(message, textAlign: TextAlign.center, style: t.bodySmall),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: 200,
                child: PillButton(
                  label: 'Réessayer',
                  style: PillButtonStyle.secondary,
                  onPressed: onRetry,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bas de liste à réserver sous la tab bar flottante.
double glowNavClearance(BuildContext context) =>
    FloatingNavBar.height +
    MediaQuery.paddingOf(context).bottom +
    AppSpacing.xxl;

/// Avatar rond : photo (fondu) ou initiale sur `primarySoft`. [ring] ajoute
/// un anneau `ink` (sélection, stories), [icon] remplace l'initiale.
class GlowAvatar extends StatelessWidget {
  const GlowAvatar({
    super.key,
    required this.name,
    this.url,
    this.size = 48,
    this.ring = false,
    this.icon,
  });

  final String name;
  final String? url;
  final double size;
  final bool ring;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = Container(
      color: icon != null ? c.ink : c.primarySoft,
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, size: size * .4, color: c.onInk)
          : Padding(
              padding: EdgeInsets.all(size * .26),
              child: FittedBox(
                child: Text(
                  name.trim().isNotEmpty
                      ? name.trim().characters.first.toUpperCase()
                      : '?',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: c.primary, fontWeight: FontWeight.w600),
                ),
              ),
            ),
    );
    final face = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url == null || url!.isEmpty
            ? initial
            : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                memCacheWidth: (size * 3).round(),
                fadeInDuration: AppDurations.enter,
                placeholder: (_, _) => initial,
                errorWidget: (_, _, _) => initial,
              ),
      ),
    );
    if (!ring) return face;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.ink, width: 1.5),
      ),
      child: face,
    );
  }
}
