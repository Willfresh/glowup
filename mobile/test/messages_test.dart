import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/features/messages/messages.dart';

/// Messagerie (docs/CONCEPTION.md §16).
void main() {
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
}
