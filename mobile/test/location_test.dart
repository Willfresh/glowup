import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';
import 'package:glowup/features/location/search_area.dart';
import 'package:glowup/features/salons/salon_repository.dart';

/// Module « Villes et proximité » (docs/CONCEPTION.md §13).
void main() {
  test('L1 : la position est arrondie à ~1 km dès sa création', () {
    final here = AreaNear(6.137512, 1.212345);
    expect(here.lat, 6.14);
    expect(here.lng, 1.21);
    expect(SalonQuery.inArea(here).toParams(), {'lat': 6.14, 'lng': 1.21});
  });

  test('la zone se sauvegarde et se relit à l\'identique', () {
    final near = AreaNear(6.14, 1.21);
    const city = AreaCity('Kpalimé', 'kpalime');
    const empty = AreaCity('Notsé', 'notse', center: (6.95, 1.17));
    for (final a in <SearchArea>[near, city, empty]) {
      expect(SearchArea.fromJson(a.toJson()), a);
    }
    expect((SearchArea.fromJson(empty.toJson())! as AreaCity).center, (6.95, 1.17));
    expect(SearchArea.fromJson({'mode': 'bidon'}), isNull);
    expect(SearchArea.fromJson({'mode': 'near'}), isNull);
  });

  test('ville avec salons : filtre par ville ; sans salon : les plus proches de son centre (L3)', () {
    const withSalons = City(name: 'Kpalimé', slug: 'kpalime', latitude: 6.9, longitude: 0.63, salonsCount: 2);
    const without = City(name: 'Notsé', slug: 'notse', latitude: 6.95, longitude: 1.1667);

    expect(SalonQuery.inArea(AreaCity.of(withSalons), category: 'tresses').toParams(), {
      'category': 'tresses',
      'city': 'kpalime',
    });
    expect(SalonQuery.inArea(AreaCity.of(without)).toParams(), {'lat': 6.95, 'lng': 1.17});
    expect(SalonQuery.inArea(null, q: 'akossiwa').toParams(), {'q': 'akossiwa'});
  });

  test('résultats « autour de moi » : rayon élargi et ville la plus proche', () {
    final res = SalonResults.fromJson({
      'data': [
        {'id': 1, 'slug': 'a', 'name': 'A', 'type': 'institut', 'city': 'Lomé', 'distance_km': 104.6},
      ],
      'meta': {
        'radius_km': 200,
        'expanded': true,
        'city': {'name': 'Kpalimé', 'slug': 'kpalime'},
      },
    });
    expect(res.items.single.distanceKm, 104.6);
    expect(res.radiusKm, 200);
    expect(res.expanded, isTrue);
    expect(res.nearestCity, 'Kpalimé');

    final plain = SalonResults.fromJson({'data': <Object>[]});
    expect(plain.isEmpty, isTrue);
    expect(plain.expanded, isFalse);
    expect(plain.radiusKm, isNull);
  });

  test('ville du référentiel lue depuis l\'API', () {
    final c = City.fromJson({
      'name': 'Sokodé',
      'slug': 'sokode',
      'region': 'Centrale',
      'latitude': 8.98,
      'longitude': 1.13,
      'salons_count': 1,
    });
    expect(c.name, 'Sokodé');
    expect(c.region, 'Centrale');
    expect(c.salonsCount, 1);
    expect(c.latitude, 8.98);
  });
}
