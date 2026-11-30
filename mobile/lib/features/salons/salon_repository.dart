import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../location/search_area.dart';

/// « Disponible aujourd'hui / demain » : au moins un créneau libre ce jour-là.
enum Availability {
  today('today', "Dispo aujourd'hui"),
  tomorrow('tomorrow', 'Dispo demain');

  const Availability(this.param, this.label);

  final String param;
  final String label;
}

const _keep = Object();

/// Filtres de recherche (immuables, utilisables comme clé de provider).
class SalonQuery {
  const SalonQuery({
    this.q,
    this.category,
    this.city,
    this.lat,
    this.lng,
    this.available,
    this.openNow = false,
    this.maxPrice,
  });

  /// Mêmes filtres, limités à la zone choisie (ville, ou autour de la position).
  factory SalonQuery.inArea(SearchArea? area, {SalonQuery filters = const SalonQuery(), String? q, String? category}) {
    final f = filters.copyWith(q: q ?? filters.q, category: category ?? filters.category, city: null);
    return switch (area) {
      AreaNear(:final lat, :final lng) => f.copyWith(lat: lat, lng: lng),
      AreaCity(center: (final lat, final lng)) => f.copyWith(lat: lat, lng: lng),
      AreaCity(:final slug) => f.copyWith(city: slug),
      null => f,
    };
  }

  final String? q;
  final String? category;

  /// Slug ou nom de ville.
  final String? city;
  final double? lat;
  final double? lng;
  final Availability? available;
  final bool openNow;

  /// Au moins une prestation (de la catégorie choisie) à ce prix ou moins.
  final int? maxPrice;

  /// Filtres de la feuille « Filtres » (hors texte, catégorie et zone).
  int get activeFilters => (available != null ? 1 : 0) + (openNow ? 1 : 0) + (maxPrice != null ? 1 : 0);

  /// Passer `null` efface un champ ; l'omettre le garde.
  SalonQuery copyWith({
    Object? q = _keep,
    Object? category = _keep,
    Object? city = _keep,
    Object? lat = _keep,
    Object? lng = _keep,
    Object? available = _keep,
    bool? openNow,
    Object? maxPrice = _keep,
  }) => SalonQuery(
    q: identical(q, _keep) ? this.q : q as String?,
    category: identical(category, _keep) ? this.category : category as String?,
    city: identical(city, _keep) ? this.city : city as String?,
    lat: identical(lat, _keep) ? this.lat : lat as double?,
    lng: identical(lng, _keep) ? this.lng : lng as double?,
    available: identical(available, _keep) ? this.available : available as Availability?,
    openNow: openNow ?? this.openNow,
    maxPrice: identical(maxPrice, _keep) ? this.maxPrice : maxPrice as int?,
  );

  Map<String, dynamic> toParams() => {
    if (q != null && q!.isNotEmpty) 'q': q,
    if (category != null) 'category': category,
    if (city != null) 'city': city,
    if (available != null) 'available': available!.param,
    if (openNow) 'open_now': 1,
    if (maxPrice != null) 'max_price': maxPrice,
    if (lat != null && lng != null) ...{'lat': roundCoord(lat!), 'lng': roundCoord(lng!)},
  };

  @override
  bool operator ==(Object other) =>
      other is SalonQuery &&
      other.q == q &&
      other.category == category &&
      other.city == city &&
      other.lat == lat &&
      other.lng == lng &&
      other.available == available &&
      other.openNow == openNow &&
      other.maxPrice == maxPrice;

  @override
  int get hashCode => Object.hash(q, category, city, lat, lng, available, openNow, maxPrice);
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

/// Prochains créneaux libres (fiche salon) : de la prestation choisie, sinon de
/// la plus courte. `null` : aucune prestation.
final nextSlotsProvider = FutureProvider.autoDispose.family<NextSlots?, ({String slug, int? serviceId})>((
  ref,
  key,
) async {
  try {
    final res = await ref
        .watch(dioProvider)
        .get('/salons/${key.slug}/next-slots', queryParameters: {'service_id': ?key.serviceId});
    final data = res.data['data'];
    return data == null ? null : NextSlots.fromJson((data as Map).cast<String, dynamic>());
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
