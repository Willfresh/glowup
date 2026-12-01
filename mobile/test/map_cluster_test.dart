import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';
import 'package:glowup/features/map/map_support.dart';

/// Carte des salons avec photos (CONCEPTION §14 bis, risques M6 à M9).
void main() {
  SalonSummary salon(int id, double lat, double lng) => SalonSummary.fromJson({
    'id': id,
    'slug': 's$id',
    'name': 'Salon $id',
    'type': 'coiffure',
    'city': 'Lomé',
    'rating_avg': 4.5,
    'rating_count': 2,
    'latitude': lat,
    'longitude': lng,
    'location_exact': true,
  });

  // Deux salons à ~550 m l'un de l'autre, un troisième à ~5,5 km.
  final a = salon(1, 6.1300, 1.2200);
  final b = salon(2, 6.1350, 1.2200);
  final far = salon(3, 6.1800, 1.2200);

  test('M6 : vue de la ville, les salons voisins sont regroupés en une bulle', () {
    final clusters = clusterSalons([a, b, far], 12);
    expect(clusters.map((c) => c.salons.map((s) => s.id).toList()), [
      [1, 2],
      [3],
    ]);
    expect(clusters.first.single, isFalse);
    // Bulle au milieu de ses salons.
    expect(clusters.first.center.latitude, closeTo(6.1325, 1e-9));
  });

  test('M6 : en zoomant, chaque salon retrouve sa place', () {
    final clusters = clusterSalons([a, b, far], 17);
    expect(clusters.length, 3);
    expect(clusters.every((c) => c.single), isTrue);
  });

  test('M6 : même adresse (deux salons dans un même immeuble) : regroupés à tout zoom', () {
    final twin = salon(4, 6.1300, 1.2200);
    expect(clusterSalons([a, twin], 19).single.salons.length, 2);
  });

  test('M7 : les noms ne s\'affichent qu\'à l\'échelle de la rue, avec plus d\'espace entre les épingles', () {
    expect(MapTiles.showsNames(12), isFalse);
    expect(MapTiles.showsNames(MapTiles.labelZoom), isTrue);
    expect(MapTiles.pinSpacing(MapTiles.labelZoom), greaterThan(MapTiles.pinSpacing(12)));
  });

  test('ordre stable : le regroupement ne dépend que des positions et de l\'ordre reçu', () {
    final first = clusterSalons([a, b, far], 12);
    final again = clusterSalons([a, b, far], 12);
    expect(again.map((c) => c.salons.map((s) => s.id).toList()), first.map((c) => c.salons.map((s) => s.id).toList()));
    expect(clusterSalons(const [], 12), isEmpty);
  });
}
