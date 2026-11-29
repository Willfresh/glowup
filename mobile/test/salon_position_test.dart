import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/pro_models.dart';
import 'package:glowup/features/pro/salon_position.dart';

/// Position exacte du salon (docs/CONCEPTION.md §13, L8 à L10).
void main() {
  ProSalon salon({bool exact = false}) => ProSalon.fromJson({
    'id': 1,
    'slug': 's',
    'name': 'Salon',
    'type': 'coiffure',
    'city': 'Kpalimé',
    'seats': 1,
    'status': 'approved',
    'latitude': exact ? 6.9012345 : 6.9,
    'longitude': exact ? 0.6321 : 0.6333,
    'location_exact': exact,
  });

  test('L8 : le centre de la ville n\'est pas une position du salon', () {
    expect(SalonSpot.of(salon()), isNull);
    final spot = SalonSpot.of(salon(exact: true))!;
    expect((spot.lat, spot.lng), (6.9012345, 0.6321));
  });

  test('la position n\'est envoyée que si la pro l\'a touchée', () {
    final spot = SalonSpot.of(salon(exact: true));
    expect(positionBody(spot, changed: false), isEmpty);
    expect(positionBody(const SalonSpot(6.9, 0.63, accuracyM: 8), changed: true), {'latitude': 6.9, 'longitude': 0.63});
    // Retirée : le serveur la remplace par le centre de la ville.
    expect(positionBody(null, changed: true), {'latitude': null, 'longitude': null});
  });

  test('L10 : une position trop floue est refusée', () {
    expect(precisionProblem(12), isNull);
    expect(precisionProblem(100), isNull);
    expect(precisionProblem(1500), contains('±1,5 km'));
    expect(precisionProblem(350), contains('±350 m'));
  });

  test('libellé de précision lisible', () {
    expect(accuracyLabel(12.4), '±12 m');
    expect(accuracyLabel(2400), '±2,4 km');
    expect(const SalonSpot(1, 2).accuracyText, isNull);
  });

  test('lien de carte vers la position exacte', () {
    expect(mapsUri(const SalonSpot(6.9012, 0.6321)).toString(), 'https://www.google.com/maps/search/?api=1&query=6.9012,0.6321');
  });
}
