import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../location/search_area.dart';

/// Filtres de recherche (immuables, utilisables comme clé de provider).
class SalonQuery {
  const SalonQuery({this.q, this.category, this.city, this.lat, this.lng});

  /// Mêmes filtres, limités à la zone choisie (ville, ou autour de la position).
  factory SalonQuery.inArea(SearchArea? area, {String? q, String? category}) => switch (area) {
    AreaNear(:final lat, :final lng) => SalonQuery(q: q, category: category, lat: lat, lng: lng),
    AreaCity(center: (final lat, final lng)) => SalonQuery(q: q, category: category, lat: lat, lng: lng),
    AreaCity(:final slug) => SalonQuery(q: q, category: category, city: slug),
    null => SalonQuery(q: q, category: category),
  };

  final String? q;
  final String? category;

  /// Slug ou nom de ville.
  final String? city;
  final double? lat;
  final double? lng;

  Map<String, dynamic> toParams() => {
    if (q != null && q!.isNotEmpty) 'q': q,
    if (category != null) 'category': category,
    if (city != null) 'city': city,
    if (lat != null && lng != null) ...{'lat': roundCoord(lat!), 'lng': roundCoord(lng!)},
  };

  @override
  bool operator ==(Object other) =>
      other is SalonQuery &&
      other.q == q &&
      other.category == category &&
      other.city == city &&
      other.lat == lat &&
      other.lng == lng;

  @override
  int get hashCode => Object.hash(q, category, city, lat, lng);
}

final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  try {
    final res = await ref.watch(dioProvider).get('/categories');
    return [for (final c in res.data['data'] as List) Category.fromJson(c as Map<String, dynamic>)];
  } catch (e) {
    throw ApiException.from(e);
  }
});

final salonsProvider = FutureProvider.family<SalonResults, SalonQuery>((ref, query) async {
  try {
    final res = await ref.watch(dioProvider).get('/salons', queryParameters: query.toParams());
    return SalonResults.fromJson((res.data as Map).cast<String, dynamic>());
  } catch (e) {
    throw ApiException.from(e);
  }
});

final salonDetailProvider = FutureProvider.family<SalonDetail, String>((ref, slug) async {
  try {
    final res = await ref.watch(dioProvider).get('/salons/$slug');
    return SalonDetail.fromJson(res.data['data'] as Map<String, dynamic>);
  } catch (e) {
    throw ApiException.from(e);
  }
});

typedef SlotKey = ({String slug, int serviceId, String date});

final slotsProvider = FutureProvider.autoDispose.family<List<Slot>, SlotKey>((ref, key) async {
  try {
    final res = await ref
        .watch(dioProvider)
        .get('/salons/${key.slug}/slots', queryParameters: {'service_id': key.serviceId, 'date': key.date});
    return [for (final s in res.data['data']['slots'] as List) Slot.fromJson(s as Map<String, dynamic>)];
  } catch (e) {
    throw ApiException.from(e);
  }
});
