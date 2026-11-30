import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../profile/profile_screen.dart';
import '../salons/salon_widgets.dart';
import 'messages.dart';

/// « 09:14 » aujourd'hui, « hier », sinon « 3 déc. ».
String _when(DateTime? d) {
  if (d == null) return '';
  final local = d.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  if (day == today) return DateFormat('HH:mm', 'fr').format(local);
  if (today.difference(day).inDays == 1) return 'hier';
  return DateFormat('d MMM', 'fr').format(local);
}

/// Liste des conversations (cliente : onglet Messages ; salon : onglet Messages de l'espace pro).
class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key, this.pro = false});

  final bool pro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    if (!pro && ref.watch(authProvider).valueOrNull == null) {
      return Scaffold(
        backgroundColor: c.bg,
        body: const SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlowScreenHeader(eyebrow: 'Vos salons', title: 'Messages', showBack: false),
              Expanded(
                child: GuestPrompt(from: '/messages', icon: IconsaxPlusLinear.message, title: 'Écrivez aux salons'),
              ),
            ],
          ),
        ),
      );
    }
    final list = ref.watch(conversationsProvider(pro));
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlowScreenHeader(eyebrow: pro ? 'Vos clientes' : 'Vos salons', title: 'Messages', showBack: false),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(conversationsProvider(pro).future),
                child: list.when(
                  loading: () => const GlowLoaderCentered(),
                  error: (e, _) => ListView(
                    children: [
                      GlowErrorState(message: '$e', onRetry: () => ref.invalidate(conversationsProvider(pro))),
                    ],
                  ),
                  data: (items) => items.isEmpty
                      ? ListView(
                          children: [
                            GlowEmptyState(
                              icon: IconsaxPlusLinear.message,
                              title: 'Aucune conversation',
                              subtitle: pro
                                  ? 'Les questions de vos clientes arrivent ici. Vous pouvez aussi écrire à une cliente depuis son rendez-vous.'
                                  : 'Une question avant de réserver ? Écrivez au salon depuis sa fiche.',
                              actionLabel: pro ? null : 'Trouver un salon',
                              onAction: pro ? null : () => context.go('/explore'),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.screen,
                            0,
                            AppSpacing.screen,
                            glowNavClearance(context),
                          ),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, i) => _ConversationTile(
                            conversation: items[i],
                            onTap: () async {
                              await context.push(pro ? '/pro/messages/${items[i].id}' : '/messages/${items[i].id}');
                              ref.invalidate(conversationsProvider(pro));
                              ref.invalidate(unreadMessagesProvider(pro));
                            },
                          ).entrance(context, i),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.onTap});

  final Conversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final cv = conversation;
    final unread = cv.unread > 0;
    return Material(
      color: c.surface,
      borderRadius: AppRadius.content,
      child: InkWell(
        borderRadius: AppRadius.content,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: cv.salonSlug != null
                    ? ClipRRect(
                        borderRadius: AppRadius.small,
                        child: SalonImage(name: cv.title, url: cv.cover, monogramStyle: t.titleLarge),
                      )
                    : GlowAvatar(name: cv.title, size: 52),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(cv.title, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        Text(_when(cv.lastAt), style: t.labelSmall?.copyWith(color: unread ? c.ink : c.inkMuted)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            cv.preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(
                              color: unread ? c.ink : c.inkMuted,
                              fontWeight: unread ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: c.ink, borderRadius: AppRadius.pill),
                            child: Text('${cv.unread}', style: t.labelSmall?.copyWith(color: c.onInk)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Conversation ouverte : actualisée toutes les 5 s (pas de temps réel au MVP).
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.id, this.pro = false, this.initial, this.booking, this.draft});

  final int id;
  final bool pro;

  /// Début de message prérempli (question sur un article, une commande).
  final String? draft;

  /// En-tête déjà connu (depuis la liste ou la fiche) ; sinon retrouvé dans la liste.
  final Conversation? initial;

  /// Rendez-vous dont on parle (ouvert depuis un RDV) : joint au prochain message.
  final String? booking;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  List<ChatMessage> _messages = const [];
  Conversation? _meta;
  late String? _booking = widget.booking;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  Timer? _poll;

  MessagesRepository get _repo => ref.read(messagesRepositoryProvider(widget.pro));

  @override
  void initState() {
    super.initState();
    _meta = widget.initial;
    if (widget.draft != null) _input.text = widget.draft!;
    _input.addListener(() => setState(() {}));
    _load();
    _poll = Timer.periodic(kChatPollInterval, (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final msgs = await _repo.messages(widget.id);
      _meta ??= (await _repo.list()).where((c) => c.id == widget.id).firstOrNull;
      if (!mounted) return;
      setState(() {
        _messages = msgs;
        _loading = false;
        _error = null;
      });
      unawaited(_repo.markRead(widget.id).catchError((_) {}));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (_loading) return;
    try {
      final after = _messages.isEmpty ? 0 : _messages.last.id;
      final fresh = await _repo.messages(widget.id, after: after);
      if (!mounted || fresh.isEmpty) return;
      setState(() => _messages = mergeMessages(_messages, fresh));
      unawaited(_repo.markRead(widget.id).catchError((_) {}));
    } catch (_) {
      // Réseau instable : prochain essai dans 5 s.
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final m = await _repo.send(widget.id, text, booking: _booking);
      if (!mounted) return;
      _input.clear();
      setState(() {
        _messages = mergeMessages(_messages, [m]);
        _booking = null;
      });
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Appui long sur un message reçu → « Signaler » (M1).
  Future<void> _report(ChatMessage m) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController();
        return AlertDialog(
          title: const Text('Signaler ce message ?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("L'équipe GlowUp l'examinera. L'autre personne n'est pas prévenue."),
              TextField(
                controller: ctrl,
                maxLength: 255,
                decoration: const InputDecoration(hintText: 'Pourquoi ? (facultatif)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Signaler')),
          ],
        );
      },
    );
    if (reason == null || !mounted) return;
    try {
      final updated = await _repo.report(widget.id, m.id, reason: reason.isEmpty ? null : reason);
      if (!mounted) return;
      setState(() => _messages = [for (final x in _messages) x.id == m.id ? updated : x]);
      GlowSnack.success(context, "Merci : le message a été signalé à l'équipe GlowUp.");
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    }
  }

  void _whatsapp() {
    final uri = whatsappUri(
      _meta?.phone,
      _booking != null ? 'Bonjour, à propos de mon rendez-vous $_booking (GlowUp) : ' : 'Bonjour (GlowUp) : ',
    );
    if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final meta = _meta;
    final canWhatsapp = !widget.pro && whatsappUri(meta?.phone, '') != null;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            GlowScreenHeader(
              title: meta?.title ?? 'Conversation',
              eyebrow: widget.pro ? 'Cliente' : 'Salon',
              showBack: true,
              actions: [
                // Libellé explicite : une icône de téléphone ferait croire à un appel.
                if (canWhatsapp)
                  MediaQuery.textScalerOf(context).scale(1) > 1.15 || MediaQuery.sizeOf(context).width < 360
                      ? GlowRoundButton(
                          icon: IconsaxPlusLinear.messages_2,
                          semanticLabel: 'Écrire sur WhatsApp',
                          onTap: _whatsapp,
                        )
                      : GlowChip(
                          label: 'WhatsApp',
                          icon: IconsaxPlusLinear.messages_2,
                          selected: false,
                          onTap: _whatsapp,
                        ),
                if (!widget.pro && meta?.salonSlug != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  GlowRoundButton(
                    icon: IconsaxPlusLinear.shop,
                    semanticLabel: 'Voir le salon',
                    onTap: () => context.push('/salon/${meta!.salonSlug}'),
                  ),
                ],
              ],
            ),
            Expanded(
              child: _loading
                  ? const GlowLoaderCentered()
                  : _error != null
                  ? GlowErrorState(message: _error!, onRetry: _load)
                  : _messages.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Center(
                        child: Text(
                          widget.pro
                              ? 'Écrivez votre premier message à cette cliente.'
                              : 'Posez votre question : le salon vous répond ici. '
                                    'Vous serez prévenue dès qu\'il répond.',
                          style: t.bodyMedium?.copyWith(color: c.inkMuted),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        AppSpacing.sm,
                        AppSpacing.screen,
                        AppSpacing.sm,
                      ),
                      itemCount: _messages.length,
                      itemBuilder: (_, i) {
                        final m = _messages[_messages.length - 1 - i];
                        return _Bubble(
                          message: m,
                          onReport: m.mine || m.hidden || m.reported ? null : () => _report(m),
                        );
                      },
                    ),
            ),
            if (_booking != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
                child: Row(
                  children: [
                    Icon(IconsaxPlusLinear.calendar_2, size: 16, color: c.inkMuted),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(child: Text('À propos du rendez-vous $_booking', style: t.bodySmall)),
                    GestureDetector(
                      onTap: () => setState(() => _booking = null),
                      child: Icon(IconsaxPlusLinear.close_circle, size: 18, color: c.inkMuted),
                    ),
                  ],
                ),
              ),
            _Composer(controller: _input, sending: _sending, onSend: _input.text.trim().isEmpty ? null : _send),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, this.onReport});

  final ChatMessage message;

  /// Appui long : signaler (messages reçus seulement).
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final mine = message.mine;
    final fg = mine ? c.onInk : c.ink;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onReport,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
          child: Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
            decoration: BoxDecoration(color: mine ? c.ink : c.surface, borderRadius: AppRadius.content),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (message.booking != null)
                  Text('RDV ${message.booking}', style: t.labelSmall?.copyWith(color: fg.withValues(alpha: .7))),
                // Texte brut (C6) : jamais interprété.
                Text(
                  message.body,
                  style: t.bodyMedium?.copyWith(color: fg, fontStyle: message.hidden ? FontStyle.italic : null),
                ),
                const SizedBox(height: 2),
                Text(
                  [_when(message.createdAt), if (message.reported && !message.hidden && !mine) 'signalé'].join(' · '),
                  style: t.labelSmall?.copyWith(color: fg.withValues(alpha: .6)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.sending, required this.onSend});

  final TextEditingController controller;
  final bool sending;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.sm, AppSpacing.sm),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 5,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Votre message…', counterText: ''),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          GlowRoundButton(
            size: 48,
            icon: sending ? IconsaxPlusLinear.timer_1 : IconsaxPlusBold.send_1,
            semanticLabel: 'Envoyer',
            onTap: onSend ?? () {},
          ),
        ],
      ),
    );
  }
}

/// Ouvre la conversation avec un salon (depuis sa fiche, un rendez-vous ou un article).
/// [draft] : début de message prérempli (« À propos de l'article… »), modifiable.
Future<void> openSalonChat(BuildContext context, WidgetRef ref, String slug, {String? booking, String? draft}) async {
  if (ref.read(authProvider).valueOrNull == null) {
    context.push(loginPath('/salon/$slug'));
    return;
  }
  try {
    final conv = await ref.read(messagesRepositoryProvider(false)).openWithSalon(slug);
    if (!context.mounted) return;
    context.push(
      '/messages/${conv.id}${draft == null ? '' : '?draft=${Uri.encodeComponent(draft)}'}',
      extra: (conv, booking),
    );
  } on ApiException catch (e) {
    if (context.mounted) GlowSnack.error(context, e.message);
  }
}

/// Salon : écrire à la cliente d'un rendez-vous.
Future<void> openBookingChatAsSalon(BuildContext context, WidgetRef ref, String reference) async {
  try {
    final conv = await ref.read(messagesRepositoryProvider(true)).openForBooking(reference);
    if (!context.mounted) return;
    context.push('/pro/messages/${conv.id}', extra: (conv, reference));
  } on ApiException catch (e) {
    if (context.mounted) GlowSnack.error(context, e.message);
  }
}

/// « Écrire au salon » (messagerie GlowUp) + « WhatsApp » (si le salon a un numéro).
class ContactSalonRow extends ConsumerWidget {
  const ContactSalonRow({super.key, required this.slug, required this.salonName, this.phone, this.booking});

  final String slug;
  final String salonName;
  final String? phone;

  /// Rendez-vous dont on parle (depuis le détail d'un RDV).
  final String? booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wa = whatsappUri(
      phone,
      booking != null
          ? 'Bonjour $salonName, à propos de mon rendez-vous $booking (GlowUp) : '
          : 'Bonjour $salonName, je vous contacte depuis GlowUp : ',
    );
    final write = PillButton(
      label: 'Écrire au salon',
      trailing: IconsaxPlusLinear.message,
      style: PillButtonStyle.secondary,
      onPressed: () => openSalonChat(context, ref, slug, booking: booking),
    );
    if (wa == null) return write;
    final whatsapp = PillButton(
      label: 'WhatsApp',
      trailing: IconsaxPlusLinear.messages_2,
      style: PillButtonStyle.secondary,
      onPressed: () => launchUrl(wa, mode: LaunchMode.externalApplication),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Côte à côte s'il reste ~170 px de texte par bouton, sinon l'un sous l'autre.
        final sideBySide = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 340;
        return sideBySide
            ? Row(
                children: [
                  Expanded(child: write),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: whatsapp),
                ],
              )
            : Column(
                children: [
                  write,
                  const SizedBox(height: AppSpacing.xs),
                  whatsapp,
                ],
              );
      },
    );
  }
}
