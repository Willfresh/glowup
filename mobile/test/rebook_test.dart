import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';

/// « Reprendre ce rendez-vous » (docs/CONCEPTION.md §15).
void main() {
  Booking booking(String status, {Duration from = const Duration(days: -10), bool withService = true}) {
    final start = DateTime.now().add(from);
    return Booking.fromJson({
      'reference': 'GU1',
      'status': status,
      'payment_status': 'paid',
      'price': 5000,
      'starts_at': start.toUtc().toIso8601String(),
      'ends_at': start.add(const Duration(hours: 1)).toUtc().toIso8601String(),
      'salon': {'slug': 'maison-akossiwa', 'name': 'Maison Akossiwa'},
      'service': withService ? {'id': 4, 'name': 'Tresses', 'duration_min': 60} : {'name': 'Tresses'},
    });
  }

  test('un rendez-vous passé se reprend : même salon, même prestation', () {
    final b = booking('completed');
    expect(b.canRebook, isTrue);
    expect(b.rebookPath, '/salon/maison-akossiwa?service=4');
    expect(booking('cancelled').canRebook, isTrue);
  });

  test('pas pour un rendez-vous à venir ni sans prestation connue', () {
    expect(booking('confirmed', from: const Duration(days: 2)).canRebook, isFalse);
    expect(booking('completed', withService: false).canRebook, isFalse);
  });
}
