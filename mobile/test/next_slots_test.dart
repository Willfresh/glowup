import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Prochains créneaux de la fiche salon (docs/CONCEPTION.md §15).
void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  final json = {
    'service': {'id': 7, 'name': 'Coupe', 'duration_min': 30, 'price': 3000},
    'date': '2026-12-08',
    'slots': [
      {'time': '09:00', 'starts_at': '2026-12-08T09:00:00Z'},
      {'time': '09:30', 'starts_at': '2026-12-08T09:30:00Z'},
    ],
  };

  test('lecture de la réponse', () {
    final n = NextSlots.fromJson(json);
    expect((n.serviceId, n.serviceName, n.durationMin), (7, 'Coupe', 30));
    expect(n.date, DateTime(2026, 12, 8));
    expect(n.slots.map((s) => s.time), ['09:00', '09:30']);
    expect(NextSlots.fromJson({...json, 'date': null, 'slots': []}).slots, isEmpty);
  });

  test('libellé du jour : aujourd\'hui, demain, sinon le jour en toutes lettres', () {
    final n = NextSlots.fromJson(json);
    expect(n.dayLabel(DateTime(2026, 12, 8, 7)), "Aujourd'hui");
    expect(n.dayLabel(DateTime(2026, 12, 7, 23)), 'Demain');
    expect(n.dayLabel(DateTime(2026, 12, 5)), 'Mardi 8 déc.');
  });
}
