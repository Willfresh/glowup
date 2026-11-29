import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';

/// Annulation gratuite (Q4) : ne jamais la promettre quand elle n'est plus possible.
void main() {
  final now = DateTime(2026, 11, 29, 14);

  test('plus de 24 h avant : annulation gratuite', () {
    expect(cancellationNote(DateTime(2026, 12, 1, 9), now), "Annulation gratuite jusqu'à 24 h avant le rendez-vous.");
  });

  test('moins de 24 h avant : on le dit au lieu de promettre', () {
    expect(
      cancellationNote(DateTime(2026, 11, 30, 9), now),
      'Rendez-vous dans moins de 24 h : il ne pourra plus être annulé dans l\'appli. En cas d\'empêchement, appelez le salon.',
    );
  });
}
