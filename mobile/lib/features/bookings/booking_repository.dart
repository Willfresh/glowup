import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../auth/auth_controller.dart';

/// Accès API des réservations, paiements et favoris.
class BookingRepository {
  BookingRepository(this._ref);

  final Ref _ref;

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Booking _booking(dynamic res) => Booking.fromJson((res.data['data'] as Map).cast<String, dynamic>());

  /// [note] : message pour le salon (280 caractères, C7), facultatif.
  Future<Booking> create({required String salonSlug, required int serviceId, required DateTime startsAt, String? note}) =>
      _call(
        () async => _booking(
          await _ref
              .read(dioProvider)
              .post(
                '/bookings',
                data: {
                  'salon': salonSlug,
                  'service_id': serviceId,
                  'starts_at': startsAt.toUtc().toIso8601String(),
                  if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
                },
              ),
        ),
      );

  Future<Booking> get(String reference) =>
      _call(() async => _booking(await _ref.read(dioProvider).get('/bookings/$reference')));

  /// Laisser un avis sur un RDV honoré (1 à 5 étoiles, commentaire facultatif).
  Future<void> review(String reference, {required int rating, String? comment}) => _call(
    () => _ref.read(dioProvider).post('/bookings/$reference/review', data: {'rating': rating, 'comment': ?comment}),
  );

  Future<Booking> cancel(String reference, {String? reason}) => _call(
    () async => _booking(await _ref.read(dioProvider).post('/bookings/$reference/cancel', data: {'reason': ?reason})),
  );

  Future<PaymentInfo> pay(String reference, {required String method, String? phone}) => _call(() async {
    final res = await _ref
        .read(dioProvider)
        .post('/bookings/$reference/pay', data: {'method': method, 'phone': ?phone});
    return PaymentInfo.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Démo : simule la validation par le prestataire (passerelle « fake »).
  Future<Booking> simulate(int paymentId, {bool success = true}) => _call(
    () async => _booking(
      await _ref
          .read(dioProvider)
          .post('/dev/payments/$paymentId/simulate', data: {'status': success ? 'succeeded' : 'failed'}),
    ),
  );

  Future<void> setFavorite(String slug, bool favorite) => _call(() async {
    final dio = _ref.read(dioProvider);
    favorite ? await dio.put('/salons/$slug/favorite') : await dio.delete('/salons/$slug/favorite');
  });
}

final bookingRepositoryProvider = Provider<BookingRepository>(BookingRepository.new);

/// Mes rendez-vous (rechargé à chaque changement de session).
final myBookingsProvider = FutureProvider<List<Booking>>((ref) async {
  final user = await ref.watch(authProvider.future);
  if (user == null) return const [];
  try {
    final res = await ref.read(dioProvider).get('/bookings');
    return [for (final b in res.data['data'] as List) Booking.fromJson((b as Map).cast<String, dynamic>())];
  } catch (e) {
    throw ApiException.from(e);
  }
});

final myFavoritesProvider = FutureProvider<List<SalonSummary>>((ref) async {
  final user = await ref.watch(authProvider.future);
  if (user == null) return const [];
  try {
    final res = await ref.read(dioProvider).get('/me/favorites');
    return [for (final s in res.data['data'] as List) SalonSummary.fromJson((s as Map).cast<String, dynamic>())];
  } catch (e) {
    throw ApiException.from(e);
  }
});
