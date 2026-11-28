import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Rapport de contraste WCAG entre deux couleurs (1 à 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Génère toute la palette à partir de la couleur principale de l'utilisateur.
/// Constantes = points de départ à ajuster au rendu ; elles passent
/// `test/palette_test.dart` (contrastes) pour 12 couleurs, en clair et en sombre.
class AppPalette {
  const AppPalette._();

  /// [lightBackground] / [lightInk] : valeurs imposées par une charte en mode
  /// clair (sinon dérivées). [decor] : couleur secondaire décorative, ajustée
  /// pour rester visible (3:1, contraste d'un élément graphique) sur `surface`.
  static AppColors fromSeed(
    Color seed,
    Brightness brightness, {
    Color? lightBackground,
    Color? lightInk,
    Color? decor,
  }) {
    final dark = brightness == Brightness.dark;
    final h = HSLColor.fromColor(seed);
    final hue = h.hue;

    Color tone(double s, double l, [double? hueOverride]) =>
        HSLColor.fromAHSL(1, _wrapHue(hueOverride ?? hue), s, l).toColor();

    // Neutres teintés par la teinte de la couleur principale.
    final bg = dark ? tone(.12, .07) : (lightBackground ?? tone(.14, .96));
    final surface = dark ? tone(.12, .11) : const Color(0xFFFFFFFF);
    final ink = dark ? tone(.10, .95) : (lightInk ?? tone(.12, .08));
    final onInk = bg;
    final line = dark
        ? tone(.10, .18)
        : lightBackground == null
            ? tone(.10, .89)
            : HSLColor.fromColor(lightBackground)
                .withLightness(
                    (HSLColor.fromColor(lightBackground).lightness - .08)
                        .clamp(0.0, 1.0))
                .toColor();
    final inkMuted = _ensureContrast(
      dark ? tone(.07, .65) : tone(.07, .50),
      bg,
      4.5,
      darken: !dark,
    );

    // Accent : la couleur de l'utilisateur, ajustée pour rester lisible sur `bg`.
    final primary = _ensureContrast(
      dark ? h.withLightness(math.max(h.lightness, .62)).toColor() : seed,
      bg,
      4.5,
      darken: !dark,
    );
    final primarySoft = dark
        ? tone(math.min(h.saturation * .5, .5), .18)
        : tone(math.min(h.saturation * .5, .6), .93);

    // Texte sur l'accent : blanc ou neutre foncé selon le meilleur contraste.
    final darkText = tone(.12, .06);
    const white = Color(0xFFFFFFFF);
    final onPrimary =
        contrastRatio(white, primary) >= contrastRatio(darkText, primary)
            ? white
            : darkText;

    // Couleurs sémantiques : teintes fixes, indépendantes de la couleur principale.
    Color semantic(double semanticHue) => _ensureContrast(
          HSLColor.fromAHSL(1, semanticHue, .55, dark ? .62 : .38).toColor(),
          bg,
          4.5,
          darken: !dark,
        );

    // Décor (rose poudré GlowUp) : par défaut, la couleur principale adoucie.
    final decorBase = decor ?? seed;
    final decorHsl = HSLColor.fromColor(decorBase);
    final decorColor = _ensureContrast(
      dark ? decorHsl.withLightness(math.max(decorHsl.lightness, .70)).toColor() : decorBase,
      surface,
      3,
      darken: !dark,
    );
    final decorSoft = dark
        ? decorHsl.withSaturation(math.min(decorHsl.saturation, .35)).withLightness(.20).toColor()
        : decorHsl.withLightness(.92).toColor();

    return AppColors(
      primary: primary,
      onPrimary: onPrimary,
      primarySoft: primarySoft,
      ink: ink,
      onInk: onInk,
      inkMuted: inkMuted,
      bg: bg,
      surface: surface,
      line: line,
      success: semantic(150),
      warning: semantic(35),
      danger: semantic(5),
      decor: decorColor,
      decorSoft: decorSoft,
    );
  }

  static double _wrapHue(double h) => ((h % 360) + 360) % 360;

  /// Modifie la luminosité par pas de 1 % jusqu'à atteindre le contraste voulu.
  static Color _ensureContrast(
    Color color,
    Color background,
    double minRatio, {
    required bool darken,
  }) {
    var hsl = HSLColor.fromColor(color);
    for (var i = 0; i < 100; i++) {
      if (contrastRatio(hsl.toColor(), background) >= minRatio) break;
      final next = (hsl.lightness + (darken ? -.01 : .01)).clamp(0.0, 1.0);
      hsl = hsl.withLightness(next);
    }
    return hsl.toColor();
  }
}
