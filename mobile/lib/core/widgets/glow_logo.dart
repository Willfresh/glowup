import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Logo GlowUp « peigne-soleil » : les dents d'un peigne afro forment les
/// rayons d'un soleil levant, au-dessus d'un horizon rose.
///
/// Même géométrie que tool/glowup_logo.py (repère 100 x 100) : ne pas
/// modifier l'une sans l'autre.
class GlowLogo extends StatefulWidget {
  const GlowLogo({super.key, this.size = 48, this.color, this.barColor, this.animate = false, this.glow = false});

  final double size;

  /// Couleur du peigne (par défaut : encre).
  final Color? color;

  /// Couleur de l'horizon (par défaut : rose de marque).
  final Color? barColor;

  /// Lever animé : les dents montent une à une, puis l'horizon s'étire.
  final bool animate;

  /// Halo doux derrière le logo (sur fond sombre).
  final bool glow;

  @override
  State<GlowLogo> createState() => _GlowLogoState();
}

class _GlowLogoState extends State<GlowLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(vsync: this, duration: AppDurations.logoRise);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.animate && !reduceMotion(context)) {
      if (!_ctl.isAnimating && _ctl.value == 0) _ctl.forward();
    } else {
      _ctl.value = 1;
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: AppConfig.appName,
      image: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _ctl,
          builder: (_, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: _LogoPainter(
              t: _ctl.value,
              color: widget.color ?? c.ink,
              barColor: widget.barColor ?? AppConfig.decorColor,
              glow: widget.glow,
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.t, required this.color, required this.barColor, required this.glow});

  final double t;
  final Color color;
  final Color barColor;
  final bool glow;

  // Le logo occupe x 20..80, y 17.5..81 : on recadre ce rectangle.
  static const _crop = Rect.fromLTRB(16, 14, 84, 85);
  static const _teeth = [
    (26.0, 40.0),
    (34.0, 30.0),
    (42.0, 24.0),
    (50.0, 20.0),
    (58.0, 24.0),
    (66.0, 30.0),
    (74.0, 40.0),
  ];
  static const _toothBottom = 60.0;

  /// Avancement d'une étape [start, end] de l'animation, adouci.
  double _phase(double start, double end) => AppCurves.enter.transform(((t - start) / (end - start)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _crop.width;
    canvas.save();
    canvas.scale(s);
    canvas.translate(-_crop.left, -_crop.top);

    Paint stroke(Color col, double w) => Paint()
      ..color = col
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;

    // Halo : s'allume à la fin du lever.
    if (glow) {
      final g = _phase(.7, 1);
      if (g > 0) {
        canvas.drawCircle(
          const Offset(50, 45),
          34,
          Paint()
            ..color = color.withValues(alpha: .22 * g)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
        );
      }
    }

    // Tête du peigne (le soleil) : apparaît d'abord.
    final head = _phase(0, .3);
    if (head > 0) {
      final half = 24 * head;
      canvas.drawLine(Offset(50 - half, 62), Offset(50 + half, 62), stroke(color, 12));
    }

    // Dents (rayons) : montent du centre vers les bords.
    for (var i = 0; i < _teeth.length; i++) {
      final (x, top) = _teeth[i];
      final order = (i - 3).abs(); // 0 au centre, 3 aux bords
      final p = _phase(.15 + order * .1, .55 + order * .1);
      if (p <= 0) continue;
      final y = _toothBottom - (_toothBottom - top) * p;
      canvas.drawLine(Offset(x, _toothBottom), Offset(x, math.min(y, _toothBottom - .01)), stroke(color, 5));
    }

    // Horizon rose : s'étire en dernier.
    final bar = _phase(.55, .95);
    if (bar > 0) {
      final half = 23 * bar;
      canvas.drawLine(Offset(50 - half, 78), Offset(50 + half, 78), stroke(barColor, 6));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.t != t || old.color != color || old.barColor != barColor || old.glow != glow;
}

/// Logo + nom « GlowUp » en Playfair, côte à côte.
class GlowLockup extends StatelessWidget {
  const GlowLockup({super.key, this.size = 32, this.color, this.style});

  final double size;
  final Color? color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlowLogo(size: size, color: color ?? c.ink),
        const SizedBox(width: AppSpacing.xs),
        Text(AppConfig.appName, style: (style ?? t.headlineSmall)?.copyWith(color: color ?? c.ink)),
      ],
    );
  }
}
