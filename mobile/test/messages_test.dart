import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/features/messages/messages.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Messagerie (docs/CONCEPTION.md §16).
void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  test('conversation vue par la cliente : le salon', () {
    final c = Conversation.fromJson({
      'id': 4,
      'salon': {'slug': 'maison-akossiwa', 'name': 'Maison Akossiwa', 'cover': null, 'phone': '+22891000000'},
      'last_message': {'body': 'Oui, de 8h30 à 20h.', 'mine': false, 'created_at': '2026-12-07T09:00:00Z'},
      'unread': 2,
    });
    expect((c.id, c.title, c.phone, c.unread, c.salonSlug), (4, 'Maison Akossiwa', '+22891000000', 2, 'maison-akossiwa'));
    expect(c.preview, 'Oui, de 8h30 à 20h.');
  });

  test('conversation vue par le salon : la cliente, « Vous : » devant ses propres messages', () {
    final c = Conversation.fromJson({
      'id': 4,
      'client': {'id': 9, 'name': 'Ama M.', 'phone': null},
      'last_message': {'body': 'À samedi !', 'mine': true, 'created_at': '2026-12-07T09:00:00Z'},
      'unread': 0,
    });
    expect((c.title, c.phone), ('Ama M.', null));
    expect(c.preview, 'Vous : À samedi !');
  });

  test('message', () {
    final m = ChatMessage.fromJson({
      'id': 12,
      'body': 'Bonjour',
      'mine': true,
      'booking': 'GUABC123',
      'created_at': '2026-12-07T09:00:00Z',
    });
    expect((m.id, m.body, m.mine, m.booking), (12, 'Bonjour', true, 'GUABC123'));
  });

  test('WhatsApp : numéro sans « + », texte prérempli encodé', () {
    expect(
      whatsappUri('+228 91 00 00 00', 'Bonjour, à propos de mon RDV GU1').toString(),
      'https://wa.me/22891000000?text=Bonjour%2C%20%C3%A0%20propos%20de%20mon%20RDV%20GU1',
    );
    expect(whatsappUri(null, 'x'), isNull);
    expect(whatsappUri('12', 'x'), isNull);
  });

  test('ordre d\'affichage : les nouveaux messages s\'ajoutent sans doublon', () {
    final a = ChatMessage.fromJson({'id': 1, 'body': 'a', 'mine': true, 'created_at': '2026-12-07T09:00:00Z'});
    final b = ChatMessage.fromJson({'id': 2, 'body': 'b', 'mine': false, 'created_at': '2026-12-07T09:01:00Z'});
    expect(mergeMessages([a], [a, b]).map((m) => m.id), [1, 2]);
  });

  test('message retiré ou signalé', () {
    final m = ChatMessage.fromJson({
      'id': 3,
      'body': 'Message retiré par la modération.',
      'mine': false,
      'hidden': true,
      'reported': true,
      'created_at': '2026-12-07T09:00:00Z',
    });
    expect((m.hidden, m.reported), (true, true));
    expect(ChatMessage.fromJson({'id': 4, 'body': 'x', 'mine': false, 'created_at': '2026-12-07T09:00:00Z'}).reported, isFalse);
  });

  // ---------- Messagerie haut de gamme (§20) ----------

  test('photo, carte prestation, carte article et créneau proposé', () {
    final photo = ChatMessage.fromJson({
      'id': 5, 'kind': 'photo', 'body': null, 'photo': 'https://x/p.jpg', 'photo_thumb': 'https://x/t.jpg',
      'mine': true, 'read': true, 'created_at': '2026-12-07T09:00:00Z',
    });
    expect((photo.kind, photo.body, photo.photoThumb, photo.read), (MessageKind.photo, null, 'https://x/t.jpg', true));

    final service = ChatMessage.fromJson({
      'id': 6, 'kind': 'service', 'mine': false, 'created_at': '2026-12-07T09:00:00Z',
      'service': {'id': 4, 'name': 'Tresses box braids', 'price': 15000, 'duration_min': 240, 'image': null},
    });
    expect((service.service!.name, service.service!.price, service.service!.durationMin), ('Tresses box braids', 15000, 240));

    final product = ChatMessage.fromJson({
      'id': 7, 'kind': 'product', 'mine': false, 'created_at': '2026-12-07T09:00:00Z',
      'product': {'id': 2, 'name': 'Beurre de karité', 'price': 2500, 'photo': 'https://x/k.jpg', 'in_stock': false},
    });
    expect((product.product!.image, product.product!.inStock), ('https://x/k.jpg', false));

    final slot = ChatMessage.fromJson({
      'id': 8, 'kind': 'slot', 'mine': false, 'created_at': '2026-12-07T09:00:00Z',
      'service': {'id': 4, 'name': 'Tresses', 'price': 15000, 'duration_min': 240},
      'slot': {'service_id': 4, 'starts_at': '2026-12-08T14:00:00Z'},
    });
    expect((slot.kind, slot.slotServiceId, slot.slotAt), (MessageKind.slot, 4, DateTime.utc(2026, 12, 8, 14)));

    final auto = ChatMessage.fromJson({'id': 9, 'kind': 'auto', 'body': 'Fermé', 'mine': false, 'created_at': '2026-12-07T21:00:00Z'});
    expect(auto.isAuto, isTrue);
    // Type inconnu (appli plus ancienne que l'API) : affiché comme un texte.
    expect(ChatMessage.fromJson({'id': 10, 'kind': 'voice', 'body': 'x', 'mine': false, 'created_at': '2026-12-07T09:00:00Z'}).kind, MessageKind.text);
  });

  test('statut lu : mes messages jusqu\'au « lu jusqu\'à » de l\'autre côté', () {
    ChatMessage m(int id, bool mine) => ChatMessage.fromJson({'id': id, 'body': 'x', 'mine': mine, 'created_at': '2026-12-07T09:00:00Z'});
    final out = applyRead([m(1, true), m(2, false), m(3, true)], 2);
    expect(out.map((x) => x.read), [true, false, false]);
  });

  test('séparateurs de jour', () {
    final now = DateTime(2026, 12, 7, 15);
    expect(dayLabel(DateTime(2026, 12, 7, 9), now: now), "Aujourd'hui");
    expect(dayLabel(DateTime(2026, 12, 6, 23), now: now), 'Hier');
    expect(dayLabel(DateTime(2026, 12, 1, 10), now: now), 'mardi 1 décembre');
    ChatMessage m(int id, DateTime at) => ChatMessage.fromJson({'id': id, 'body': 'x', 'mine': true, 'created_at': at.toUtc().toIso8601String()});
    final list = [m(1, DateTime(2026, 12, 6, 10)), m(2, DateTime(2026, 12, 6, 11)), m(3, DateTime(2026, 12, 7, 8))];
    expect([for (var i = 0; i < list.length; i++) startsNewDay(list, i)], [true, false, true]);
  });

  test('recherche dans les conversations : nom ou dernier message, sans accents', () {
    Conversation c(int id, String name, String last) => Conversation.fromJson({
      'id': id, 'salon': {'slug': 's$id', 'name': name}, 'last_message': {'body': last, 'mine': false, 'created_at': '2026-12-07T09:00:00Z'},
    });
    final items = [c(1, 'Élégance by Dédé', 'À samedi'), c(2, 'Kossi Barber', 'Les mèches sont comprises')];
    expect(searchConversations(items, 'elegance').map((x) => x.id), [1]);
    expect(searchConversations(items, 'MECHES').map((x) => x.id), [2]);
    expect(searchConversations(items, '  ').length, 2);
  });

  test('archive et sourdine lues depuis l\'API', () {
    final c = Conversation.fromJson({'id': 1, 'client': {'name': 'Ama M.', 'photo': 'https://x/a.jpg'}, 'archived': true, 'muted': true, 'unread': 0});
    expect((c.archived, c.muted, c.photo), (true, true, 'https://x/a.jpg'));
    expect(c.copyWith(archived: false).archived, isFalse);
  });

  test('délai de réponse du salon', () {
    expect(responseTimeLabel(null), isNull);
    expect(responseTimeLabel(10), 'Répond en général en quelques minutes');
    expect(responseTimeLabel(40), "Répond en général en moins d'une heure");
    expect(responseTimeLabel(120), 'Répond en général en 1 à 3 heures');
    expect(responseTimeLabel(600), 'Répond en général dans la journée');
  });
}
