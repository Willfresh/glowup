import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/features/location/search_area.dart';
import 'package:glowup/features/salons/salon_repository.dart';

/// Filtres de recherche (docs/CONCEPTION.md §15).
void main() {
  test('les filtres partent dans la requête, seulement quand ils sont actifs', () {
    const q = SalonQuery(category: 'tresses', available: Availability.today, openNow: true, maxPrice: 10000);
    expect(q.toParams(), {'category': 'tresses', 'available': 'today', 'open_now': 1, 'max_price': 10000});
    expect(const SalonQuery().toParams(), isEmpty);
    expect(const SalonQuery(available: Availability.tomorrow).toParams(), {'available': 'tomorrow'});
  });

  test('copyWith garde, change ou efface chaque filtre', () {
    const q = SalonQuery(q: 'box', category: 'tresses', maxPrice: 5000);
    final cleared = q.copyWith(category: null, maxPrice: null);
    expect((cleared.q, cleared.category, cleared.maxPrice), ('box', null, null));
    final kept = q.copyWith(openNow: true);
    expect((kept.category, kept.maxPrice, kept.openNow), ('tresses', 5000, true));
    expect(q.copyWith(), q);
  });

  test('la zone garde les filtres', () {
    const filters = SalonQuery(category: 'barbier', available: Availability.tomorrow, maxPrice: 3000, openNow: true);
    final near = SalonQuery.inArea(AreaNear(6.14, 1.21), filters: filters);
    expect(near.toParams(), {
      'category': 'barbier',
      'available': 'tomorrow',
      'open_now': 1,
      'max_price': 3000,
      'lat': 6.14,
      'lng': 1.21,
    });
    expect(SalonQuery.inArea(const AreaCity('Kara', 'kara'), filters: filters).city, 'kara');
  });

  test('nombre de filtres actifs (pastille « Filtres »)', () {
    expect(const SalonQuery().activeFilters, 0);
    expect(const SalonQuery(openNow: true, maxPrice: 5000, available: Availability.today).activeFilters, 3);
  });
}
