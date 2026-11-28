import 'package:flutter/material.dart';

/// Jeu de couleurs sémantiques de l'app. Toujours obtenu via `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.ink,
    required this.onInk,
    required this.inkMuted,
    required this.bg,
    required this.surface,
    required this.line,
    required this.success,
    required this.warning,
    required this.danger,
    required this.decor,
    required this.decorSoft,
  });

  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color ink;
  final Color onInk;
  final Color inkMuted;
  final Color bg;
  final Color surface;
  final Color line;
  final Color success;
  final Color warning;
  final Color danger;

  /// Couleur secondaire DÉCORATIVE (rose poudré GlowUp). Jamais pour une
  /// action ni pour du texte courant : favoris, étoiles, badges, illustrations.
  final Color decor;

  /// Fond très doux de la couleur décorative (puces, pastilles, encarts).
  final Color decorSoft;

  @override
  AppColors copyWith({
    Color? primary,
    Color? onPrimary,
    Color? primarySoft,
    Color? ink,
    Color? onInk,
    Color? inkMuted,
    Color? bg,
    Color? surface,
    Color? line,
    Color? success,
    Color? warning,
    Color? danger,
    Color? decor,
    Color? decorSoft,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
      ink: ink ?? this.ink,
      onInk: onInk ?? this.onInk,
      inkMuted: inkMuted ?? this.inkMuted,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      line: line ?? this.line,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      decor: decor ?? this.decor,
      decorSoft: decorSoft ?? this.decorSoft,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      onInk: Color.lerp(onInk, other.onInk, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      line: Color.lerp(line, other.line, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      decor: Color.lerp(decor, other.decor, t)!,
      decorSoft: Color.lerp(decorSoft, other.decorSoft, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

/// Ajout (hors kit) : couleurs pour le contenu posé SUR une photo/vidéo.
/// Elles ne s'inversent pas avec le thème : texte toujours clair, voile
/// toujours sombre (dérivés de la palette, jamais codés en dur).
extension AppColorsPhoto on AppColors {
  bool get isDark => bg.computeLuminance() < .5;

  /// Texte/icône clair lisible sur une image voilée.
  Color get onPhoto => isDark ? ink : surface;

  /// Neutre très sombre pour les voiles (scrim) et capsules sur photo.
  Color get photoShade => isDark ? bg : ink;

  /// Aplat qui remplace une photo absente : sombre, mais toujours distinct
  /// du fond d'écran (en mode sombre, `bg` le rendrait invisible).
  Color get photoFallback => isDark ? surface : ink;
}
