import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/config/app_config.dart';
import '../auth/auth_controller.dart';

/// Messagerie cliente ↔ salon (CONCEPTION §16 et §20).
///
/// Même modèle des deux côtés : la cliente voit le salon, le salon voit la
/// cliente (« Ama M. » tant qu'elle n'a pas réservé, C5).
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    this.phone,
    this.cover,
    this.photo,
    this.salonSlug,
    this.lastBody,
    this.lastMine = false,
    this.lastAt,
    this.unread = 0,
    this.archived = false,
    this.muted = false,
  });

  final int id;

  /// Nom du salon (côté cliente) ou de la cliente (côté salon).
  final String title;
  final String? phone;
  final String? cover;

  /// Photo de profil de la cliente (côté salon).
  final String? photo;
  final String? salonSlug;
  final String? lastBody;
  final bool lastMine;
  final DateTime? lastAt;
  final int unread;
  final bool archived;
  final bool muted;

  String get preview => lastBody == null ? '' : (lastMine ? 'Vous : $lastBody' : lastBody!);

  Conversation copyWith({bool? archived, bool? muted}) => Conversation(
    id: id,
    title: title,
    phone: phone,
    cover: cover,
    photo: photo,
    salonSlug: salonSlug,
    lastBody: lastBody,
    lastMine: lastMine,
    lastAt: lastAt,
    unread: unread,
    archived: archived ?? this.archived,
    muted: muted ?? this.muted,
  );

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
      photo: client?['photo'] as String?,
      salonSlug: salon?['slug'] as String?,
      lastBody: last?['body'] as String?,
      lastMine: last?['mine'] == true,
      lastAt: last == null ? null : DateTime.tryParse('${last['created_at']}'),
      unread: (j['unread'] as num?)?.toInt() ?? 0,
      archived: j['archived'] == true,
      muted: j['muted'] == true,
    );
  }
}

/// Prestation ou article montré en carte dans la conversation (§20).
class ChatCard {
  const ChatCard({required this.id, required this.name, required this.price, this.image, this.durationMin, this.inStock = true});

  final int id;
  final String name;
  final int price;
  final String? image;
  final int? durationMin;
  final bool inStock;

  static ChatCard? fromJson(Object? raw, {String imageKey = 'image'}) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    return ChatCard(
      id: (j['id'] as num).toInt(),
      name: '${j['name']}',
      price: (j['price'] as num?)?.toInt() ?? 0,
      image: j[imageKey] as String?,
      durationMin: (j['duration_min'] as num?)?.toInt(),
      inStock: j['in_stock'] != false,
    );
  }
}

/// Types de message (§20).
enum MessageKind { text, photo, service, product, slot, auto }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.mine,
    required this.createdAt,
    this.kind = MessageKind.text,
    this.photo,
    this.photoThumb,
    this.read = false,
    this.booking,
    this.service,
    this.product,
    this.slotServiceId,
    this.slotAt,
    this.hidden = false,
    this.reported = false,
  });

  final int id;

  /// Texte (facultatif pour une photo ou une carte).
  final String? body;
  final bool mine;
  final DateTime createdAt;
  final MessageKind kind;
  final String? photo;
  final String? photoThumb;

  /// Mes messages : lus par l'autre côté (✓✓).
  final bool read;

  /// Référence du rendez-vous cité, s'il y en a un.
  final String? booking;
  final ChatCard? service;
  final ChatCard? product;

  /// Créneau proposé par le salon : prestation et heure de début.
  final int? slotServiceId;
  final DateTime? slotAt;

  /// Retiré par la modération (le texte est alors remplacé par l'API).
  final bool hidden;

  /// Déjà signalé : on ne propose plus de le signaler.
  final bool reported;

  bool get isAuto => kind == MessageKind.auto;

  ChatMessage withRead(bool value) => value == read
      ? this
      : ChatMessage(
          id: id,
          body: body,
          mine: mine,
          createdAt: createdAt,
          kind: kind,
          photo: photo,
          photoThumb: photoThumb,
          read: value,
          booking: booking,
          service: service,
          product: product,
          slotServiceId: slotServiceId,
          slotAt: slotAt,
          hidden: hidden,
          reported: reported,
        );

  factory ChatMessage.fromJson(Map<String, dynamic> j) {
    final slot = (j['slot'] as Map?)?.cast<String, dynamic>();
    return ChatMessage(
      id: (j['id'] as num).toInt(),
      body: j['body'] as String?,
      mine: j['mine'] == true,
      createdAt: DateTime.parse('${j['created_at']}'),
      kind: MessageKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => MessageKind.text),
      photo: j['photo'] as String?,
      photoThumb: j['photo_thumb'] as String?,
      read: j['read'] == true,
      booking: j['booking'] as String?,
      service: ChatCard.fromJson(j['service']),
      product: ChatCard.fromJson(j['product'], imageKey: 'photo'),
      slotServiceId: (slot?['service_id'] as num?)?.toInt(),
      slotAt: slot == null ? null : DateTime.tryParse('${slot['starts_at']}'),
      hidden: j['hidden'] == true,
      reported: j['reported'] == true,
    );
  }
}

/// Page de messages renvoyée par l'API, avec le « lu jusqu'à » de l'autre côté.
typedef MessagePage = ({List<ChatMessage> messages, int otherReadId});

/// Ajoute les nouveaux messages (actualisation toutes les 5 s) sans doublon.
List<ChatMessage> mergeMessages(List<ChatMessage> current, List<ChatMessage> incoming) {
  final known = {for (final m in current) m.id};
  return [...current, ...incoming.where((m) => !known.contains(m.id))]..sort((a, b) => a.id.compareTo(b.id));
}

/// ✓✓ : mes messages jusqu'à [otherReadId] sont lus.
List<ChatMessage> applyRead(List<ChatMessage> messages, int otherReadId) => [
  for (final m in messages) m.mine ? m.withRead(m.id <= otherReadId) : m,
];

/// Séparateur de jour : « Aujourd'hui », « Hier », « lundi 7 décembre ».
String dayLabel(DateTime at, {DateTime? now}) {
  final local = at.toLocal();
  final ref = (now ?? DateTime.now()).toLocal();
  final today = DateTime(ref.year, ref.month, ref.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return "Aujourd'hui";
  if (diff == 1) return 'Hier';
  final pattern = local.year == ref.year ? 'EEEE d MMMM' : 'EEEE d MMMM y';
  return DateFormat(pattern, 'fr').format(local);
}

/// Faut-il un séparateur avant le message [i] (liste dans l'ordre chronologique) ?
bool startsNewDay(List<ChatMessage> messages, int i) {
  if (i == 0) return true;
  final a = messages[i - 1].createdAt.toLocal();
  final b = messages[i].createdAt.toLocal();
  return a.year != b.year || a.month != b.month || a.day != b.day;
}

/// Recherche dans la liste des conversations : nom ou dernier message, sans accents ni casse.
List<Conversation> searchConversations(List<Conversation> items, String query) {
  final q = foldText(query.trim());
  if (q.isEmpty) return items;
  return [
    for (final c in items)
      if (foldText(c.title).contains(q) || foldText(c.lastBody ?? '').contains(q)) c,
  ];
}

/// Minuscules sans accents (« Élégance » → « elegance »).
String foldText(String s) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
  final lower = s.toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    buf.write(i < 0 ? ch : to[i]);
  }
  return buf.toString();
}

/// « Répond en général en moins d'une heure » (§20) ; null si pas assez de réponses.
String? responseTimeLabel(int? minutes) {
  if (minutes == null) return null;
  if (minutes <= 15) return 'Répond en général en quelques minutes';
  if (minutes < 60) return "Répond en général en moins d'une heure";
  if (minutes < 180) return 'Répond en général en 1 à 3 heures';
  if (minutes < 24 * 60) return 'Répond en général dans la journée';
  return 'Répond en général en quelques jours';
}

/// Lien « Écrire sur WhatsApp » (numéro international sans « + »), texte prérempli.
Uri? whatsappUri(String? phone, String text) {
  final digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length < 8) return null;
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(text)}');
}

/// Ce que l'on envoie : texte, photo, carte ou créneau (§20).
class OutgoingMessage {
  const OutgoingMessage({this.body, this.booking, this.imagePath, this.serviceId, this.productId, this.slotAt});

  final String? body;
  final String? booking;
  final String? imagePath;
  final int? serviceId;
  final int? productId;
  final DateTime? slotAt;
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

  Future<List<Conversation>> list({bool archived = false}) => _call(() async {
    final res = await _ref.read(dioProvider).get(_base, queryParameters: {if (archived) 'archived': 1});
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

  /// Salon : écrire à la cliente d'une commande de la boutique.
  Future<Conversation> openForOrder(String reference) => _call(() async {
    final res = await _ref.read(dioProvider).post('/pro/orders/$reference/conversation');
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Salon : écrire à la cliente d'un rendez-vous.
  Future<Conversation> openForBooking(String reference) => _call(() async {
    final res = await _ref.read(dioProvider).post('/pro/bookings/$reference/conversation');
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<MessagePage> messages(int id, {int after = 0}) => _call(() async {
    final res = await _ref
        .read(dioProvider)
        .get('$_base/$id/messages', queryParameters: {if (after > 0) 'after': after});
    final meta = (res.data['meta'] as Map?)?.cast<String, dynamic>();
    return (
      messages: [for (final m in res.data['data'] as List) ChatMessage.fromJson((m as Map).cast<String, dynamic>())],
      otherReadId: (meta?['other_read_id'] as num?)?.toInt() ?? 0,
    );
  });

  Future<ChatMessage> send(int id, OutgoingMessage m) => _call(() async {
    final fields = <String, dynamic>{
      if (m.body != null && m.body!.trim().isNotEmpty) 'body': m.body!.trim(),
      'booking': ?m.booking,
      'service_id': ?m.serviceId,
      'product_id': ?m.productId,
      if (m.slotAt != null) 'slot_at': m.slotAt!.toUtc().toIso8601String(),
    };
    final data = m.imagePath == null
        ? fields
        : FormData.fromMap({...fields, 'image': await MultipartFile.fromFile(m.imagePath!)});
    final res = await _ref.read(dioProvider).post('$_base/$id/messages', data: data);
    return ChatMessage.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Signaler un message reçu (CONCEPTION §17, M1).
  Future<ChatMessage> report(int id, int messageId, {String? reason}) => _call(() async {
    final res = await _ref.read(dioProvider).post('$_base/$id/messages/$messageId/report', data: {'reason': ?reason});
    return ChatMessage.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<void> markRead(int id) => _call(() => _ref.read(dioProvider).post('$_base/$id/read'));

  Future<Conversation> archive(int id, bool archived) => _call(() async {
    final res = await _ref.read(dioProvider).post('$_base/$id/archive', data: {'archived': archived});
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<Conversation> mute(int id, bool muted) => _call(() async {
    final res = await _ref.read(dioProvider).post('$_base/$id/mute', data: {'muted': muted});
    return Conversation.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Salon : réponses rapides (les siennes, ou la liste par défaut).
  Future<List<String>> quickReplies() => _call(() async {
    final res = await _ref.read(dioProvider).get('/pro/quick-replies');
    return [for (final r in res.data['data'] as List) '$r'];
  });

  Future<List<String>> saveQuickReplies(List<String> replies) => _call(() async {
    final res = await _ref.read(dioProvider).put('/pro/quick-replies', data: {'replies': replies});
    return [for (final r in res.data['data'] as List) '$r'];
  });
}

final messagesRepositoryProvider = Provider.family<MessagesRepository, bool>(
  (ref, pro) => MessagesRepository(ref, pro: pro),
);

final conversationsProvider = FutureProvider.autoDispose.family<List<Conversation>, bool>(
  (ref, pro) => ref.watch(messagesRepositoryProvider(pro)).list(),
);

final archivedConversationsProvider = FutureProvider.autoDispose.family<List<Conversation>, bool>(
  (ref, pro) => ref.watch(messagesRepositoryProvider(pro)).list(archived: true),
);

final quickRepliesProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(messagesRepositoryProvider(true)).quickReplies(),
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
