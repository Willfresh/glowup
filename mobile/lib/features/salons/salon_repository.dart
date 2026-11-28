import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';

/// Filtres de recherche (immuables, utilisables comme clé de provider).
class SalonQuery {
  const SalonQuery({this.q, this.category, this.city});

  final String? q;
  final String? category;
  final String? city;

  Map<String, dynamic> toParams() => {
        if (q != null && q!.isNotEmpty) 'q': q,
        if (category != null) 'category': category,
        if (city != null) 'city': city,
      };

  @override
  bool operator ==(Object other) =>
      other is SalonQuery && other.q == q && other.category == category && other.city == city;

  @override
  int get hashCode => Object.hash(q, category, city);
}

final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  try {
    final res = await ref.watch(dioProvider).get('/categories');
    return [for (final c in res.data['data'] as List) Category.fromJson(c as Map<String, dynamic>)];
  } catch (e) {
    throw ApiException.from(e);
  }
});

final salonsProvider = FutureProvider.family<List<SalonSummary>, SalonQuery>((ref, query) async {
  try {
    final res = await ref.watch(dioProvider).get('/salons', queryParameters: query.toParams());
    return [for (final s in res.data['data'] as List) SalonSummary.fromJson(s as Map<String, dynamic>)];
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
    final res = await ref.watch(dioProvider).get(
      '/salons/${key.slug}/slots',
      queryParameters: {'service_id': key.serviceId, 'date': key.date},
    );
    return [for (final s in res.data['data']['slots'] as List) Slot.fromJson(s as Map<String, dynamic>)];
  } catch (e) {
    throw ApiException.from(e);
  }
});
