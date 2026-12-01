import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

enum PillButtonStyle { primary, secondary }

/// Bouton pill principal (`ink`) ou secondaire (`surface` + bordure `line`).
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.trailing,
    this.trailingColor,
    this.style = PillButtonStyle.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? trailing;

  /// Couleur de l'icône (logo de marque, par ex. WhatsApp) ; sinon celle du texte.
  final Color? trailingColor;
  final PillButtonStyle style;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null;
    final primary = widget.style == PillButtonStyle.primary;
    final bg = primary ? c.ink : c.surface;
    final fg = primary ? c.onInk : c.ink;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? .98 : 1,
          duration: AppDurations.micro,
          curve: AppCurves.standard,
          child: AnimatedOpacity(
            opacity: enabled ? 1 : .4,
            duration: AppDurations.micro,
            // Hauteur minimale 56 : avec un texte agrandi ou un bouton étroit, le libellé passe sur 2 lignes.
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              width: double.infinity,
              // Pas d'`alignment` : il étirerait le bouton à toute la hauteur disponible (barre du bas).
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: AppRadius.pill,
                border: primary ? null : Border.all(color: c.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: fg),
                    ),
                  ),
                  if (widget.trailing != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Icon(widget.trailing, size: 18, color: enabled ? widget.trailingColor ?? fg : fg),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
