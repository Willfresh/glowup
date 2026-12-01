import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/pro_models.dart';

void main() {
  test('ProSalon lit la fiche privée et liste ce qui manque', () {
    final s = ProSalon.fromJson({
      'id': 1,
      'slug': 'studio-elea',
      'name': 'Studio Éléa',
      'type': 'institut',
      'city': 'Lomé',
      'seats': 2,
      'status': 'pending',
      'phone': null,
      'cover': null,
      'latitude': '6.13',
      'opening_hours': [
        {'weekday': 1, 'opens_at': '09:00', 'closes_at': '18:00'},
      ],
      'closures': [
        {'id': 4, 'date': '2026-12-24', 'reason': 'Noël'},
      ],
      'services': [
        {'id': 9, 'name': 'Soin', 'price': 5000, 'duration_min': 45, 'is_active': false},
      ],
      'photos': [
        {'id': 3, 'url': 'http://x/a.jpg'},
      ],
    });
    expect(s.statusLabel, 'En cours de validation');
    expect(s.typeLabel, 'Institut');
    expect(s.latitude, 6.13);
    expect(s.closures.single.date, DateTime(2026, 12, 24));
    expect(s.services.single.isActive, isFalse);
    expect(s.missingSteps, [
      'Ajoutez une photo de couverture',
      'Ajoutez au moins une prestation', // la seule prestation est masquée
      'Indiquez un téléphone',
    ]);
  });

  test('ProBooking : actions possibles selon l\'heure', () {
    final b = ProBooking.fromJson({
      'reference': 'GUAB12CD',
      'status': 'confirmed',
      'payment_status': 'paid',
      'price': 7500,
      'starts_at': '2026-12-07T10:00:00Z',
      'ends_at': '2026-12-07T11:00:00Z',
      'client': {'name': 'Kossi', 'phone': '+22891234567'},
      'service': {'name': 'Tresses'},
    });
    final before = DateTime.utc(2026, 12, 7, 9);
    final after = DateTime.utc(2026, 12, 7, 10, 5);

    expect(b.canCancel(before), isTrue);
    expect(b.canClose(before), isFalse);
    expect(b.canCancel(after), isFalse);
    expect(b.canClose(after), isTrue);
    expect(b.clientPhone, '+22891234567');
  });

  test('libellé d\'annulation selon l\'auteur', () {
    ProBooking make(String by) => ProBooking.fromJson({
      'reference': 'R',
      'status': 'cancelled',
      'payment_status': 'refund_due',
      'price': 1,
      'starts_at': '2026-12-07T10:00:00Z',
      'ends_at': '2026-12-07T11:00:00Z',
      'cancelled_by': by,
    });
    expect(make('salon').statusLabel, 'Annulé par vous');
    expect(make('client').statusLabel, 'Annulé par le client');
  });

  test('plage horaire valide seulement si la fermeture suit l\'ouverture', () {
    const r = OpeningRange(weekday: 1, opensAt: '09:00', closesAt: '18:00');
    expect(r.isValid, isTrue);
    expect(r.copyWith(closesAt: '08:30').isValid, isFalse);
    expect(r.toJson(), {'weekday': 1, 'opens_at': '09:00', 'closes_at': '18:00'});
  });

  test('ProStats lit les périodes et le top des prestations', () {
    final s = ProStats.fromJson({
      'today': {'bookings': 2, 'revenue': 13000},
      'week': {'bookings': 2, 'revenue': 13000, 'no_show': 0},
      'month': {'bookings': 3, 'revenue': 23000, 'no_show': 1},
      'top_services': [
        {'id': 1, 'name': 'Tresses', 'count': 2, 'revenue': 20000},
      ],
      'rating_avg': 4.8,
      'rating_count': 12,
    });
    expect(s.month.revenue, 23000);
    expect(s.month.noShow, 1);
    expect(s.topServices.first.name, 'Tresses');
  });

  test('profil beauté partagé : lignes lisibles, champs vides ignorés (§20, H7)', () {
    final b = ProBooking.fromJson({
      'reference': 'GU1', 'status': 'confirmed', 'payment_status': 'paid', 'price': 5000,
      'starts_at': '2026-12-08T10:00:00Z', 'ends_at': '2026-12-08T11:00:00Z',
      'client': {'name': 'Ama Mensah', 'beauty_profile': {'hair_type': 'crépus', 'sensitivities': 'Allergie au henné', 'preferences': ' '}},
      'service': {'name': 'Tresses'},
    });
    expect(b.beautyLines, ['Type de cheveux : crépus', 'Sensibilités, allergies : Allergie au henné']);
    final none = ProBooking.fromJson({
      'reference': 'GU2', 'status': 'confirmed', 'payment_status': 'paid', 'price': 5000,
      'starts_at': '2026-12-08T10:00:00Z', 'ends_at': '2026-12-08T11:00:00Z',
      'client': {'name': 'Ama', 'beauty_profile': null}, 'service': {'name': 'Tresses'},
    });
    expect(none.beautyLines, isEmpty);
  });
}
