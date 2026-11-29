import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/pro_models.dart';

/// Rendez-vous ajoutés par le salon (docs/CONCEPTION.md §15, S10 à S12).
void main() {
  ProBooking booking(String source, String payment) => ProBooking.fromJson({
    'reference': 'GU1',
    'status': 'confirmed',
    'payment_status': payment,
    'source': source,
    'price': 15000,
    'starts_at': '2026-12-07T10:00:00Z',
    'ends_at': '2026-12-07T11:00:00Z',
    'client': {'name': 'Ama K.', 'phone': '+22890123456'},
    'service': {'name': 'Tresses'},
  });

  test('un rendez-vous saisi par le salon se distingue et se règle au salon', () {
    final b = booking('salon', 'on_site');
    expect(b.addedBySalon, isTrue);
    expect(b.paymentLabel, 'À régler au salon');
    expect(booking('app', 'paid').addedBySalon, isFalse);
    expect(booking('app', 'paid').paymentLabel, 'Payé en ligne');
  });
}
