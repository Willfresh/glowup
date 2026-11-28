import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';

void main() {
  test('SalonSummary lit le JSON de l\'API (nombres en texte ou absents)', () {
    final s = SalonSummary.fromJson({
      'id': 1,
      'slug': 'maison-akossiwa',
      'name': 'Maison Akossiwa',
      'type': 'institut',
      'city': 'Lomé',
      'district': 'Bè',
      'cover': null,
      'rating_avg': '4.8',
      'rating_count': 126,
      'price_from': 5000,
      'distance_km': 1.66,
    });
    expect(s.ratingAvg, 4.8);
    expect(s.priceFrom, 5000);
    expect(s.typeLabel, 'Institut');
    expect(s.place, 'Bè, Lomé');
  });

  test('durée lisible des prestations', () {
    ServiceItem make(int min) => ServiceItem(id: 1, name: 'x', price: 1, durationMin: min);
    expect(make(45).durationLabel, '45 min');
    expect(make(60).durationLabel, '1 h');
    expect(make(90).durationLabel, '1 h 30');
    expect(make(240).durationLabel, '4 h');
  });

  test('Booking lit la réservation, son salon et son paiement', () {
    final b = Booking.fromJson({
      'reference': 'GUAB12CD',
      'status': 'pending_payment',
      'payment_status': 'unpaid',
      'price': 7500,
      'starts_at': '2099-12-08T10:00:00Z',
      'ends_at': '2099-12-08T11:00:00Z',
      'expires_at': '2099-12-07T07:15:00Z',
      'can_cancel': true,
      'salon': {'slug': 'maison-akossiwa', 'name': 'Maison Akossiwa', 'district': 'Bè', 'city': 'Lomé', 'cover': null},
      'service': {'id': 1, 'name': 'Tresses', 'duration_min': 60},
      'payment': {'id': 3, 'status': 'pending', 'amount': 7500, 'method': 'tmoney', 'is_demo': true},
    });
    expect(b.statusLabel, 'À payer');
    expect(b.isUpcoming, isTrue);
    expect(b.salonPlace, 'Bè, Lomé');
    expect(b.payment!.isDemo, isTrue);
    expect(b.payment!.amount, 7500);
  });

  test('Slot conserve l\'instant UTC', () {
    final slot = Slot.fromJson({'time': '09:30', 'starts_at': '2026-12-01T09:30:00Z'});
    expect(slot.startsAt.isUtc, isTrue);
    expect(slot.time, '09:30');
  });

  test("ReviewItem lit l'auteur abrégé et la réponse du salon", () {
    final r = ReviewItem.fromJson({
      'id': 4,
      'rating': 5,
      'comment': 'Parfait',
      'author': 'Ama M.',
      'service': 'Tresses',
      'reply': 'Merci !',
      'created_at': '2026-12-05T15:00:00Z',
    });
    expect(r.author, 'Ama M.');
    expect(r.reply, 'Merci !');
    expect(r.createdAt!.isUtc, isTrue);
  });

  test('Booking : avis possible ou déjà donné', () {
    Booking make(Map<String, dynamic> extra) => Booking.fromJson({
      'reference': 'GU1',
      'status': 'completed',
      'payment_status': 'paid',
      'price': 1,
      'starts_at': '2026-12-05T10:00:00Z',
      'ends_at': '2026-12-05T11:00:00Z',
      ...extra,
    });
    expect(make({'can_review': true}).canReview, isTrue);
    final done = make({
      'can_review': false,
      'review': {'rating': 4, 'comment': 'Bien'},
    });
    expect(done.canReview, isFalse);
    expect(done.myRating, 4);
    expect(done.myComment, 'Bien');
  });
}
