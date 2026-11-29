import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Durées d'animation. Valeurs de départ, à ajuster au ressenti sur appareil réel.
class AppDurations {
  const AppDurations._();

  static const Duration micro = Duration(milliseconds: 180);
  static const Duration enter = Duration(milliseconds: 400);
  static const Duration page = Duration(milliseconds: 380);
  static const Duration nav = Duration(milliseconds: 300);
  static const Duration toastIn = Duration(milliseconds: 350);
  static const Duration toastOut = Duration(milliseconds: 250);
  static const Duration stagger = Duration(milliseconds: 60);
  static const Duration toastVisible = Duration(seconds: 2);

  /// Durée d'affichage d'un message : 2 s minimum, ~60 ms par caractère, 8 s au plus
  /// (un message long doit pouvoir être lu en entier).
  static Duration readingTime(String text) =>
      Duration(milliseconds: (text.length * 60).clamp(toastVisible.inMilliseconds, 8000));

  // Ajouts (hors kit) : animations d'ambiance longues.
  static const Duration slow = Duration(milliseconds: 500);
  static const Duration loader = Duration(milliseconds: 1100);
  static const Duration pulse = Duration(milliseconds: 1600);
  static const Duration crossFade = Duration(milliseconds: 900);
  static const Duration kenBurns = Duration(seconds: 9);
  static const Duration heroRotation = Duration(seconds: 5);
  static const Duration splashHold = Duration(milliseconds: 2200);

  /// Délai max pour obtenir la position avant de se rabattre sur la dernière connue.
  static const Duration locate = Duration(seconds: 12);

  /// Relevé GPS précis de la position d'un salon (plus long : satellites).
  static const Duration locateSalon = Duration(seconds: 25);

  /// Lever du logo : dents qui montent une à une puis halo.
  static const Duration logoRise = Duration(milliseconds: 1500);

  /// Défilement lent des colonnes de photos (onboarding).
  static const Duration drift = Duration(seconds: 38);

  /// Reflet des squelettes de chargement.
  static const Duration shimmer = Duration(milliseconds: 1300);
}

class AppCurves {
  const AppCurves._();

  static const Curve standard = Curves.easeOut;
  static const Curve enter = Curves.easeOutCubic;
  static const Curve page = Curves.easeInOutCubic;
  static const Curve exit = Curves.easeIn;
  static const Curve bounce = Curves.easeOutBack; // tab bar et toast uniquement
  static const Curve linear = Curves.linear; // défilements continus
}

class AppHaptics {
  const AppHaptics._();

  static void select() => HapticFeedback.selectionClick();
  static void impact() => HapticFeedback.lightImpact();
}

/// Anime une liste de widgets en cascade (fondu + glissement vertical).
/// Au-delà de 8 éléments, le décalage cesse d'augmenter.
extension CascadeX on List<Widget> {
  List<Widget> cascade({Duration step = AppDurations.stagger, double slide = .08}) {
    return [
      for (var i = 0; i < length; i++)
        this[i]
            .animate(delay: step * math.min(i, 8))
            .fadeIn(duration: AppDurations.enter, curve: AppCurves.enter)
            .slideY(begin: slide, end: 0, duration: AppDurations.enter, curve: AppCurves.enter),
    ];
  }
}

/// Vrai si l'utilisateur demande de réduire les animations.
bool reduceMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context);
