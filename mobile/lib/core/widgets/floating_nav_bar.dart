import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';
import 'ui.dart';

/// Tab bar flottante : pilule `ink`, cercle `surface` qui glisse entre les icônes.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.icons,
    required this.index,
    required this.onChanged,
    this.labels,
    this.badges,
  });

  final List<IconData> icons;
  final int index;
  final ValueChanged<int> onChanged;

  /// Libellés d'accessibilité (un par icône).
  final List<String>? labels;

  /// Pastilles (ex. messages non lus), une par onglet ; 0 = rien.
  final List<int>? badges;

  static const double height = 64;
  static const double _circle = 48;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final animate = !reduceMotion(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, bottomInset + AppSpacing.sm),
      child: Container(
        height: height,
        decoration: BoxDecoration(color: c.ink, borderRadius: AppRadius.pill, boxShadow: AppShadows.soft(c)),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / icons.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: animate ? AppDurations.nav : Duration.zero,
                  curve: AppCurves.bounce,
                  left: index * itemWidth + (itemWidth - _circle) / 2,
                  top: (height - _circle) / 2,
                  width: _circle,
                  height: _circle,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < icons.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == index,
                          label: labels?[i],
                          child: InkResponse(
                            radius: 28,
                            onTap: () {
                              if (i == index) return;
                              AppHaptics.select();
                              onChanged(i);
                            },
                            child: SizedBox(
                              height: height,
                              child: Center(
                                child: GlowBadge(
                                  count: badges != null && i < badges!.length ? badges![i] : 0,
                                  child: AnimatedSwitcher(
                                    duration: AppDurations.micro,
                                    child: Icon(
                                      icons[i],
                                      key: ValueKey('$i-${i == index}'),
                                      size: 22,
                                      color: i == index ? c.ink : c.onInk,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
