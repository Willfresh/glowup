import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// Toast flottant (capsule `ink`) affiché sous le notch. Remplace `SnackBar`.
/// Usage : `AppToast.show(context, title: 'Ajouté au panier', subtitle: 'Robe maxi · M')`.
class AppToast {
  const AppToast._();

  static OverlayEntry? _current;

  static void show(
    BuildContext context, {
    required String title,
    String? subtitle,
    String? actionLabel,
    VoidCallback? onAction,
    IconData icon = Icons.check_rounded,
    Duration visible = AppDurations.toastVisible,
  }) {
    _current?.remove();
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastView(
        title: title,
        subtitle: subtitle,
        actionLabel: actionLabel,
        onAction: onAction,
        icon: icon,
        visible: visible,
        onDone: () {
          if (entry.mounted) entry.remove();
          if (_current == entry) _current = null;
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
    AppHaptics.impact();
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.title,
    required this.icon,
    required this.visible,
    required this.onDone,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;
  final Duration visible;
  final VoidCallback onDone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDurations.toastIn,
    reverseDuration: AppDurations.toastOut,
  );

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await _controller.forward();
    await Future<void>.delayed(widget.visible);
    if (!mounted) return;
    await _controller.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top + AppSpacing.xs;

    final curved = CurvedAnimation(
      parent: _controller,
      curve: AppCurves.bounce,
      reverseCurve: AppCurves.exit,
    );

    return Positioned(
      top: top,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, -1.2), end: Offset.zero).animate(curved),
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _controller, curve: AppCurves.standard),
          child: Material(
            color: c.ink,
            borderRadius: AppRadius.pill,
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
                    child: Icon(widget.icon, size: 18, color: c.primary),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelLarge?.copyWith(color: c.onInk),
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(color: c.onInk.withValues(alpha: .65)),
                          ),
                      ],
                    ),
                  ),
                  if (widget.actionLabel != null)
                    TextButton(
                      onPressed: () {
                        widget.onAction?.call();
                        widget.onDone();
                      },
                      child: Text(
                        widget.actionLabel!,
                        style: text.labelLarge?.copyWith(color: c.onInk),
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
