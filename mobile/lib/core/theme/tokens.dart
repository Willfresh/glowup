import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Échelle d'espacement sur grille de 4.
/// Couleurs de marques tierces, réservées à leur logo.
class AppBrandColors {
  AppBrandColors._();

  /// Vert WhatsApp : logo des liens « Écrire sur WhatsApp ».
  static const whatsapp = Color(0xFF25D366);
}

class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20; // marge d'écran
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 40;

  static const double screen = lg;
  static const double gap = sm; // écart entre cartes
}

/// Rayons par rôle.
class AppRadius {
  const AppRadius._();

  static const double cardValue = 24;
  static const double contentValue = 20;
  static const double sheetValue = 28;
  static const double pillValue = 999;

  /// Petites surfaces (vignettes, tuiles d'icône, cases de calendrier).
  static const double smallValue = 12;

  /// Champ de saisie : pilule parfaite à 52-56 px de haut, mais rectangle
  /// arrondi (et non ellipse) quand le champ passe en multi-ligne.
  static const double fieldValue = 28;

  static final BorderRadius card = BorderRadius.circular(cardValue);
  static final BorderRadius content = BorderRadius.circular(contentValue);
  static final BorderRadius pill = BorderRadius.circular(pillValue);
  static final BorderRadius small = BorderRadius.circular(smallValue);
  static final BorderRadius field = BorderRadius.circular(fieldValue);
  static const BorderRadius sheet = BorderRadius.vertical(top: Radius.circular(sheetValue));
}

/// Ombre unique, très douce.
class AppShadows {
  const AppShadows._();

  static List<BoxShadow> soft(AppColors c) => [
    BoxShadow(color: c.ink.withValues(alpha: .07), blurRadius: 24, offset: const Offset(0, 8)),
  ];
}
