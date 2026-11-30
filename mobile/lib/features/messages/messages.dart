import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/config/app_config.dart';
import '../auth/auth_controller.dart';

/// Messagerie cliente ↔ salon (CONCEPTION §16).
///
/// Même modèle des deux côtés : la cliente voit le salon, le salon voit la
/// cliente (« Ama M. » tant qu'elle n'a pas réservé, C5).
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    this.phone,
    this.cover,
    this.salonSlug,
    this.lastBody,
    this.lastMine = false,
    this.lastAt,
    this.unread = 0,
  });

  final int id;

  /// Nom du salon (côté cliente) ou de la cliente (côté salon).
  final String title;
  final String? phone;
  final String? cover;
  final String? salonSlug;
  final String? lastBody;
  final bool lastMine;
  final DateTime? lastAt;
  final int unread;

  String get preview => lastBody == null ? '' : (lastMine ? 'Vous : $lastBody' : lastBody!);

  factory Conversation.fromJson(Map<String, dynamic> j) {
    final salon = (j['salon'] as Map?)?.cast<String, dynamic>();
    final client = (j['client'] as Map?)?.cast<String, dynamic>();
    final last = (j['last_message'] as Map?)?.cast<String, dynamic>();
    final who = salon ?? client ?? const {};
    return Conversation(
      id: (j['id'] as num).toInt(),
      title: '${who['name'] ?? ''}',
      phone: who['phone'] as String?,
      cover: salon?['cover'] as String?,
      salonSlug: salon?['slug'] as String?,
      lastBody: last?['body'] as String?,
      lastMine: last?['mine'] == true,
      lastAt: last == null ? null : DateTime.tryParse('${last['created_at']}'),
      unread: (j['unread'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.mine,
    required this.createdAt,
    this.booking,
    this.hidden = false,
    this.reported = false,
  });

  final int id;
  final String body;
  final bool mine;
  final DateTime createdAt;

  /// Référence du rendez-vous cité, s'il y en a un.
  final String? booking;

  /// Retiré par la modération (le texte est alors remplacé par l'API).
  final bool hidden;

  /// Déjà signalé : on ne propose plus de le signaler.
  final bool reported;

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: (j['id'] as num).toInt(),
    body: '${j['body']}',
    mine: j['mine'] == true,
    createdAt: DateTime.parse('${j['created_at']}'),
    booking: j['booking'] as String?,
    hidden: j['hidden'] == true,
    reported: j['reported'] == true,
  );
}

/// Ajoute les nouveaux messages (actualisation toutes les 5 s) sans doublon.
List<ChatMessage> mergeMessages(List<ChatMessage> current, List<ChatMessage> incoming) {
  final known = {for (final m in current) m.id};
  return [...current, ...incoming.where((m) => !known.contains(m.id))]..sort((a, b) => a.id.compareTo(b.id));
}

/// Lien « Écrire sur WhatsApp » (numéro international sans « + »), texte prérempli.
Uri? whatsappUri(String? phone, String text) {
  final digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length < 8) return null;
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(text)}');
}

/// Accès à l'API : `''` côté cliente, `/pro` côté salon.
class MessagesRepository {
  const MessagesRepository(this._ref, {required this.pro});

  final Ref _ref;
  final bool pro;

  String get _base => pro ? '/pro/conversations' : '/conversations';

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<List<Conversation>> list() => _call(() async {
    final res = await _ref.read(dioProvider).get(_base);
    return [for (final c in res.data['data'] as List) Conversation.fromJson((c as Map).cast<String, dynamic>())];
  });

  Future<int> unreadCount() => _call(() async {
    final res = await _ref.read(dioProvider).get('$_base/unread-count');
    return (res.data['data']['count'] as num).toInt();
  });

  /// Cliente : ouvre (ou retrouve) la conversation avec un salon.
  Future<Conversation> openWithSalon(String slug) => _call(() async {
    final res = await _ref.read(dioProvider).post('/salons/$slug/conversation');
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Salon : écrire à la cliente d'un rendez-vous.
  /// Salon : écrire à la cliente d'une commande de la boutique.
  Future<Conversation> openForOrder(String reference) => _call(() async {
    final res = await _ref.read(dioProvider).post('/pro/orders/$reference/conversation');
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<Conversation> openForBooking(String reference) => _call(() async {
    final res = await _ref.read(dioProvider).post('/pro/bookings/$reference/conversation');
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<List<ChatMessage>> messages(int id, {int after = 0}) => _call(() async {
    final res = await _ref
        .read(dioProvider)
        .get('$_base/$id/messages', queryParameters: {if (after > 0) 'after': after});
    return [for (final m in res.data['data'] as List) ChatMessage.fromJson((m as Map).cast<String, dynamic>())];
  });

  Future<ChatMessage> send(int id, String body, {String? booking}) => _call(() async {
    final res = await _ref.read(dioProvider).post('$_base/$id/messages', data: {'body': body, 'booking': ?booking});
    return ChatMessage.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Signaler un message reçu (CONCEPTION §17, M1).
  Future<ChatMessage> report(int id, int messageId, {String? reason}) => _call(() async {
    final res = await _ref.read(dioProvider).post('$_base/$id/messages/$messageId/report', data: {'reason': ?reason});
    return ChatMessage.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<void> markRead(int id) => _call(() => _ref.read(dioProvider).post('$_base/$id/read'));
}

final messagesRepositoryProvider = Provider.family<MessagesRepository, bool>(
  (ref, pro) => MessagesRepository(ref, pro: pro),
);

final conversationsProvider = FutureProvider.autoDispose.family<List<Conversation>, bool>(
  (ref, pro) => ref.watch(messagesRepositoryProvider(pro)).list(),
);

/// Pastille des messages non lus : rafraîchie toutes les 30 s tant qu'elle est affichée.
final unreadMessagesProvider = StreamProvider.autoDispose.family<int, bool>((ref, pro) async* {
  final user = ref.watch(authProvider).valueOrNull;
  if (user == null) {
    yield 0;
    return;
  }
  final repo = ref.watch(messagesRepositoryProvider(pro));
  // Arrêt net à la fermeture : sinon l'erreur du ref détruit, avalée plus bas, relançait la boucle sans fin.
  var alive = true;
  ref.onDispose(() => alive = false);
  while (alive) {
    try {
      yield await repo.unreadCount();
    } catch (_) {
      // Réseau instable : on garde la dernière valeur.
    }
    await Future<void>.delayed(kUnreadPollInterval);
  }
});
