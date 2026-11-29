import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';
import 'package:glowup/features/map/map_support.dart';

/// Cartes des salons (docs/CONCEPTION.md §14, risques M1 à M5).
void main() {
  SalonSummary salon(int id, {bool exact = true, double lat = 6.13, double lng = 1.22}) => SalonSummary.fromJson({
    'id': id,
    'slug': 's$id',
    'name': 'Salon $id',
    'type': 'coiffure',
    'city': 'Lomé',
    'rating_avg': 4.5,
    'rating_count': 2,
    'latitude': lat,
    'longitude': lng,
    'location_exact': exact,
  });

  test('le modèle lit la position du salon', () {
    final s = salon(1, lat: 6.1721, lng: 1.214);
    expect((s.latitude, s.longitude, s.locationExact), (6.1721, 1.214, true));
    expect(SalonSummary.fromJson({'id': 2, 'slug': 'x', 'name': 'x', 'type': 'x', 'rating_avg': 0, 'rating_count': 0}).locationExact, isFalse);
  });

  test('M1 : seuls les salons à position exacte vont sur la carte', () {
    final split = MapSplit.of([salon(1), salon(2, exact: false), salon(3), salon(4, exact: false)]);
    expect(split.onMap.map((s) => s.id), [1, 3]);
    expect(split.hidden, 2);
    expect(split.hiddenText, '2 salons sans position précise ne sont pas sur la carte.');
    expect(MapSplit.of([salon(1), salon(2, exact: false)]).hiddenText, '1 salon sans position précise n\'est pas sur la carte.');
    expect(MapSplit.of([salon(1)]).hiddenText, isNull);
  });

  test('M2 : les tuiles sont configurables et toujours créditées', () {
    expect(MapTiles.url, contains('{z}/{x}/{y}'));
    expect(MapTiles.attribution, contains('OpenStreetMap'));
  });

  test('itinéraire vers la position exacte', () {
    expect(directionsUri(6.1721, 1.214).toString(), 'https://www.google.com/maps/dir/?api=1&destination=6.1721,1.214');
  });
}
