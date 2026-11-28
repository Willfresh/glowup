import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/features/notifications/notifications.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

void main() {
  test('AppNotification lit la réponse de l\'API', () {
    final n = AppNotification.fromJson({
      'id': 'a1',
      'type': 'booking.reminder',
      'title': 'Demain chez Maison Akossiwa',
      'body': 'Rappel : « Tresses » le mardi 8 décembre à 10:00.',
      'link': '/booking/GUAB12CD',
      'read_at': null,
      'created_at': '2026-12-07T07:00:00Z',
    });
    expect(n.isUnread, isTrue);
    expect(n.link, '/booking/GUAB12CD');
    expect(n.icon, IconsaxPlusLinear.clock);
    expect(n.createdAt.isUtc, isTrue);
  });

  test('type inconnu : icône générique', () {
    final n = AppNotification.fromJson({
      'id': 'x',
      'type': 'autre',
      'created_at': '2026-12-07T07:00:00Z',
      'read_at': '2026-12-07T08:00:00Z',
    });
    expect(n.icon, IconsaxPlusLinear.notification);
    expect(n.isUnread, isFalse);
  });

  test('temps écoulé en français', () {
    final now = DateTime.utc(2026, 12, 7, 12);
    expect(timeAgo(now.subtract(const Duration(seconds: 20)), now: now), 'à l\'instant');
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), 'il y a 5 min');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), 'il y a 3 h');
    expect(timeAgo(now.subtract(const Duration(hours: 30)), now: now), 'hier');
    expect(timeAgo(now.subtract(const Duration(days: 4)), now: now), 'il y a 4 j');
  });
}
