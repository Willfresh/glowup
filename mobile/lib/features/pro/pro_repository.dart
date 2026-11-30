import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/api/pro_models.dart';
import '../auth/auth_controller.dart';

/// Accès API de l'espace salon (`/pro/*`).
class ProRepository {
  ProRepository(this._ref);

  final Ref _ref;

  Dio get _dio => _ref.read(dioProvider);

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Map<String, dynamic> _data(Response res) => (res.data['data'] as Map).cast<String, dynamic>();

  Future<ProSalon> createSalon(Map<String, dynamic> body) =>
      _call(() async => ProSalon.fromJson(_data(await _dio.post('/pro/salon', data: body))));

  Future<ProSalon> updateSalon(Map<String, dynamic> body) =>
      _call(() async => ProSalon.fromJson(_data(await _dio.patch('/pro/salon', data: body))));

  Future<void> uploadCover(String filePath) => _call(() async {
    await _dio.post('/pro/salon/cover', data: FormData.fromMap({'image': await MultipartFile.fromFile(filePath)}));
  });

  Future<void> addPhoto(String filePath) => _call(() async {
    await _dio.post('/pro/salon/photos', data: FormData.fromMap({'image': await MultipartFile.fromFile(filePath)}));
  });

  Future<void> deletePhoto(int id) => _call(() => _dio.delete('/pro/salon/photos/$id'));

  Future<ProService> saveService({int? id, required Map<String, dynamic> body}) => _call(() async {
    final res = id == null
        ? await _dio.post('/pro/services', data: body)
        : await _dio.patch('/pro/services/$id', data: body);
    return ProService.fromJson(_data(res));
  });

  Future<void> deleteService(int id) => _call(() => _dio.delete('/pro/services/$id'));

  Future<ProSalon> saveHours(List<OpeningRange> hours) => _call(
    () async => ProSalon.fromJson(
      _data(
        await _dio.put(
          '/pro/hours',
          data: {
            'hours': [for (final h in hours) h.toJson()],
          },
        ),
      ),
    ),
  );

  Future<void> addClosure(String date, {String? reason}) =>
      _call(() => _dio.post('/pro/closures', data: {'date': date, 'reason': ?reason}));

  Future<void> deleteClosure(int id) => _call(() => _dio.delete('/pro/closures/$id'));

  /// Réponse publique du salon à un avis (une réponse, modifiable).
  Future<ReviewItem> replyToReview(int id, String reply) =>
      _call(() async => ReviewItem.fromJson(_data(await _dio.post('/pro/reviews/$id/reply', data: {'reply': reply}))));

  /// Rendez-vous pris par téléphone ou client de passage (S10).
  Future<ProBooking> addBooking({
    required int serviceId,
    required DateTime startsAt,
    required String clientName,
    String? clientPhone,
    String? note,
  }) => _call(
    () async => ProBooking.fromJson(
      _data(
        await _dio.post(
          '/pro/bookings',
          data: {
            'service_id': serviceId,
            'starts_at': startsAt.toUtc().toIso8601String(),
            'client_name': clientName,
            'client_phone': ?clientPhone,
            'note': ?note,
          },
        ),
      ),
    ),
  );

  Future<ProBooking> act(String reference, String action, {String? reason}) => _call(
    () async =>
        ProBooking.fromJson(_data(await _dio.post('/pro/bookings/$reference/$action', data: {'reason': ?reason}))),
  );
}

final proRepositoryProvider = Provider<ProRepository>(ProRepository.new);

/// Mon salon (`null` tant qu'il n'est pas créé).
final proSalonProvider = FutureProvider<ProSalon?>((ref) async {
  final user = await ref.watch(authProvider.future);
  if (user == null || !user.isSalon) return null;
  try {
    final res = await ref.read(dioProvider).get('/pro/salon');
    final data = res.data['data'];
    return data == null ? null : ProSalon.fromJson((data as Map).cast<String, dynamic>());
  } catch (e) {
    throw ApiException.from(e);
  }
});

/// Agenda d'une journée locale (« 2026-12-07 »).
final proAgendaProvider = FutureProvider.family<List<ProBooking>, String>((ref, day) async {
  await ref.watch(authProvider.future);
  try {
    final res = await ref.read(dioProvider).get('/pro/bookings', queryParameters: {'from': day, 'to': day});
    return [for (final b in res.data['data'] as List) ProBooking.fromJson((b as Map).cast<String, dynamic>())];
  } catch (e) {
    throw ApiException.from(e);
  }
});

/// Créneaux libres vus par le salon (sans délai de réservation en ligne).
final proSlotsProvider = FutureProvider.autoDispose.family<List<Slot>, ({int serviceId, String day})>((ref, key) async {
  try {
    final res = await ref
        .read(dioProvider)
        .get('/pro/slots', queryParameters: {'service_id': key.serviceId, 'date': key.day});
    return [for (final s in res.data['data']['slots'] as List) Slot.fromJson((s as Map).cast<String, dynamic>())];
  } catch (e) {
    throw ApiException.from(e);
  }
});

final proStatsProvider = FutureProvider<ProStats>((ref) async {
  await ref.watch(authProvider.future);
  try {
    final res = await ref.read(dioProvider).get('/pro/stats');
    return ProStats.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  } catch (e) {
    throw ApiException.from(e);
  }
});

/// Avis reçus par mon salon.
final proReviewsProvider = FutureProvider<List<ReviewItem>>((ref) async {
  await ref.watch(authProvider.future);
  try {
    final res = await ref.read(dioProvider).get('/pro/reviews');
    return [for (final r in res.data['data'] as List) ReviewItem.fromJson((r as Map).cast<String, dynamic>())];
  } catch (e) {
    throw ApiException.from(e);
  }
});
