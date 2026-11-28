import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Adapter le chemin du package si le nom du projet diffère.
import 'package:glowup/core/config/app_config.dart';
import 'package:glowup/core/theme/app_palette.dart';

/// Vérifie les contrastes de la palette dérivée pour des couleurs variées,
/// en clair et en sombre. À lancer avec `flutter test`.
void main() {
  for (final brightness in Brightness.values) {
    test('charte GlowUp / ${brightness.name} : contrastes valides', () {
      final c = AppPalette.fromSeed(
        AppConfig.primaryColor,
        brightness,
        lightBackground: AppConfig.lightBackground,
        lightInk: AppConfig.lightInk,
        decor: AppConfig.decorColor,
      );
      void atLeast(String label, Color a, Color b, double min) =>
          expect(contrastRatio(a, b), greaterThanOrEqualTo(min), reason: label);
      atLeast('ink sur bg', c.ink, c.bg, 4.5);
      atLeast('ink sur surface', c.ink, c.surface, 4.5);
      atLeast('inkMuted sur bg', c.inkMuted, c.bg, 4.5);
      atLeast('onInk sur ink', c.onInk, c.ink, 4.5);
      atLeast('primary sur bg', c.primary, c.bg, 4.5);
      atLeast('onPrimary sur primary', c.onPrimary, c.primary, 4.5);
      atLeast('decor sur surface (graphique)', c.decor, c.surface, 3);
      if (brightness == Brightness.light) {
        expect(c.bg, AppConfig.lightBackground);
        expect(c.ink, AppConfig.lightInk);
      }
    });
  }

  const seeds = <String, Color>{
    'bordeaux': Color(0xFF6B1F3A),
    'bleu': Color(0xFF2563EB),
    'vert': Color(0xFF16A34A),
    'jaune': Color(0xFFFACC15),
    'noir': Color(0xFF0A0A0A),
    'vert néon': Color(0xFF39FF14),
    'rose pâle': Color(0xFFF9A8D4),
    'orange': Color(0xFFF97316),
    'blanc': Color(0xFFFFFFFF),
    'gris': Color(0xFF808080),
    'violet': Color(0xFF7C85F5),
    'turquoise': Color(0xFF0D9488),
  };

  for (final entry in seeds.entries) {
    for (final brightness in Brightness.values) {
      test('${entry.key} / ${brightness.name} : contrastes valides', () {
        final c = AppPalette.fromSeed(entry.value, brightness);

        void atLeast(String label, Color a, Color b, double min) {
          expect(contrastRatio(a, b), greaterThanOrEqualTo(min), reason: label);
        }

        atLeast('ink sur bg', c.ink, c.bg, 4.5);
        atLeast('ink sur surface', c.ink, c.surface, 4.5);
        atLeast('inkMuted sur bg', c.inkMuted, c.bg, 4.5);
        atLeast('onInk sur ink', c.onInk, c.ink, 4.5);
        atLeast('primary sur bg', c.primary, c.bg, 4.5);
        atLeast('onPrimary sur primary', c.onPrimary, c.primary, 4.5);
        atLeast('success sur bg', c.success, c.bg, 4.5);
        atLeast('warning sur bg', c.warning, c.bg, 4.5);
        atLeast('danger sur bg', c.danger, c.bg, 4.5);
        // `line` doit rester discret mais visible.
        atLeast('line sur bg', c.line, c.bg, 1.05);
      });
    }
  }
}
