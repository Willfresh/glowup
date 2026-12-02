import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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
import 'chat_attachments.dart';
import 'messages.dart';
import '../../core/widgets/skeletons.dart';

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
/// Recherche, conversations archivées, sourdine (CONCEPTION §20).
class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key, this.pro = false});

  final bool pro;

  @override
  ConsumerState<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final _search = TextEditingController();
  bool _archived = false;

  bool get pro => widget.pro;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(conversationsProvider(pro));
    ref.invalidate(archivedConversationsProvider(pro));
    ref.invalidate(unreadMessagesProvider(pro));
  }

  /// Appui long : archiver / sourdine.
  Future<void> _options(Conversation cv) async {
    final repo = ref.read(messagesRepositoryProvider(pro));
    final action = await showGlowSheet<String>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlowSheetTitle(cv.title),
          GlowSheetOption(
            icon: cv.muted ? IconsaxPlusLinear.volume_high : IconsaxPlusLinear.volume_slash,
            label: cv.muted ? 'Réactiver les notifications' : 'Mettre en sourdine',
            onTap: () => Navigator.pop(ctx, 'mute'),
          ),
          GlowSheetOption(
            icon: cv.archived ? IconsaxPlusLinear.archive_minus : IconsaxPlusLinear.archive_add,
            label: cv.archived ? 'Désarchiver' : 'Archiver',
            onTap: () => Navigator.pop(ctx, 'archive'),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    try {
      if (action == 'mute') {
        await repo.mute(cv.id, !cv.muted);
        if (mounted) GlowSnack.success(context, cv.muted ? 'Notifications réactivées.' : 'Conversation en sourdine : plus de notification, les messages restent comptés.');
      } else {
        await repo.archive(cv.id, !cv.archived);
        if (mounted) GlowSnack.success(context, cv.archived ? 'Conversation désarchivée.' : 'Conversation archivée. Un nouveau message la fera revenir.');
      }
      _refreshAll();
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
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
    final provider = _archived ? archivedConversationsProvider(pro) : conversationsProvider(pro);
    final list = ref.watch(provider);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlowScreenHeader(
              eyebrow: pro ? 'Vos clientes' : 'Vos salons',
              title: _archived ? 'Archivées' : 'Messages',
              showBack: false,
              actions: [
                if (pro)
                  GlowRoundButton(
                    icon: IconsaxPlusLinear.message_edit,
                    semanticLabel: 'Réponses rapides',
                    onTap: () => context.push('/pro/quick-replies'),
                  ),
                if (pro) const SizedBox(width: AppSpacing.xs),
                GlowRoundButton(
                  icon: _archived ? IconsaxPlusLinear.message : IconsaxPlusLinear.archive_1,
                  semanticLabel: _archived ? 'Retour aux messages' : 'Conversations archivées',
                  onTap: () => setState(() => _archived = !_archived),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
              child: GlowSearchField(controller: _search, hint: pro ? 'Rechercher une cliente, un message' : 'Rechercher un salon, un message'),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(provider.future),
                child: list.when(
                  loading: () => const SkeletonList(count: 7),
                  error: (e, _) => ListView(
                    children: [GlowErrorState(message: '$e', onRetry: () => ref.invalidate(provider))],
                  ),
                  data: (all) {
                    final items = searchConversations(all, _search.text);
                    if (items.isEmpty) {
                      return ListView(
                        children: [
                          GlowEmptyState(
                            icon: _archived ? IconsaxPlusLinear.archive_1 : IconsaxPlusLinear.message,
                            title: _search.text.trim().isNotEmpty
                                ? 'Aucun résultat'
                                : _archived
                                ? 'Aucune conversation archivée'
                                : 'Aucune conversation',
                            subtitle: _search.text.trim().isNotEmpty
                                ? 'Essayez un autre nom ou un autre mot.'
                                : _archived
                                ? 'Appui long sur une conversation pour la ranger ici.'
                                : pro
                                ? 'Les questions de vos clientes arrivent ici. Vous pouvez aussi écrire à une cliente depuis son rendez-vous.'
                                : 'Une question avant de réserver ? Écrivez au salon depuis sa fiche.',
                            actionLabel: pro || _archived || _search.text.isNotEmpty ? null : 'Trouver un salon',
                            onAction: pro || _archived || _search.text.isNotEmpty ? null : () => context.go('/explore'),
                          ),
                        ],
                      );
                    }
                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, glowNavClearance(context)),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, i) => _ConversationTile(
                        conversation: items[i],
                        onLongPress: () => _options(items[i]),
                        onTap: () async {
                          await context.push(pro ? '/pro/messages/${items[i].id}' : '/messages/${items[i].id}', extra: (items[i], null));
                          _refreshAll();
                        },
                      ).entrance(context, i),
                    );
                  },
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
  const _ConversationTile({required this.conversation, required this.onTap, required this.onLongPress});

  final Conversation conversation;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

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
        onLongPress: onLongPress,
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
                    : GlowAvatar(name: cv.title, url: cv.photo, size: 52),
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
                        if (cv.muted) ...[
                          Icon(IconsaxPlusLinear.volume_slash, size: 14, color: c.inkMuted, semanticLabel: 'En sourdine'),
                          const SizedBox(width: AppSpacing.xxs),
                        ],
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
      final page = await _repo.messages(widget.id);
      if (_meta == null) {
        final all = [...await _repo.list(), ...await _repo.list(archived: true)];
        _meta = all.where((c) => c.id == widget.id).firstOrNull;
      }
      if (!mounted) return;
      setState(() {
        _messages = applyRead(page.messages, page.otherReadId);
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
      final page = await _repo.messages(widget.id, after: after);
      if (!mounted) return;
      // ✓✓ mis à jour à chaque actualisation, même sans nouveau message.
      setState(() => _messages = applyRead(mergeMessages(_messages, page.messages), page.otherReadId));
      if (page.messages.isNotEmpty) unawaited(_repo.markRead(widget.id).catchError((_) {}));
    } catch (_) {
      // Réseau instable : prochain essai dans 5 s.
    }
  }

  Future<void> _send([OutgoingMessage? attachment]) async {
    final text = _input.text.trim();
    if (_sending || (attachment == null && text.isEmpty)) return;
    setState(() => _sending = true);
    try {
      final out = OutgoingMessage(
        body: attachment == null ? text : (attachment.imagePath != null && text.isNotEmpty ? text : null),
        booking: _booking,
        imagePath: attachment?.imagePath,
        serviceId: attachment?.serviceId,
        productId: attachment?.productId,
        slotAt: attachment?.slotAt,
      );
      final m = await _repo.send(widget.id, out);
      if (!mounted) return;
      if (out.body != null) _input.clear();
      setState(() {
        _messages = mergeMessages(_messages, [m]);
        _booking = null;
      });
      // Un message d'absence a pu partir : on le récupère tout de suite.
      unawaited(_refresh());
    } on ApiException catch (e) {
      if (mounted) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _attach() async {
    final out = await pickAttachment(context, pro: widget.pro, salonSlug: _meta?.salonSlug);
    if (out != null) await _send(out);
  }

  /// Appui long : copier, signaler (messages reçus).
  Future<void> _messageOptions(ChatMessage m) async {
    final canReport = !m.mine && !m.hidden && !m.reported && !m.isAuto;
    final hasText = (m.body ?? '').isNotEmpty && !m.hidden;
    if (!canReport && !hasText) return;
    final action = await showGlowSheet<String>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasText)
            GlowSheetOption(icon: IconsaxPlusLinear.copy, label: 'Copier le texte', onTap: () => Navigator.pop(ctx, 'copy')),
          if (canReport)
            GlowSheetOption(
              icon: IconsaxPlusLinear.flag,
              label: 'Signaler ce message',
              color: context.colors.danger,
              onTap: () => Navigator.pop(ctx, 'report'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: m.body!));
      if (mounted) GlowSnack.success(context, 'Texte copié.');
    } else if (action == 'report') {
      await _report(m);
    }
  }

  /// Signaler un message reçu (M1).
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

  Future<void> _conversationOptions() async {
    final meta = _meta;
    if (meta == null) return;
    final action = await showGlowSheet<String>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlowSheetOption(
            icon: meta.muted ? IconsaxPlusLinear.volume_high : IconsaxPlusLinear.volume_slash,
            label: meta.muted ? 'Réactiver les notifications' : 'Mettre en sourdine',
            onTap: () => Navigator.pop(ctx, 'mute'),
          ),
          GlowSheetOption(
            icon: meta.archived ? IconsaxPlusLinear.archive_minus : IconsaxPlusLinear.archive_add,
            label: meta.archived ? 'Désarchiver' : 'Archiver',
            onTap: () => Navigator.pop(ctx, 'archive'),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    try {
      final updated = action == 'mute' ? await _repo.mute(widget.id, !meta.muted) : await _repo.archive(widget.id, !meta.archived);
      if (!mounted) return;
      setState(() => _meta = meta.copyWith(archived: updated.archived, muted: updated.muted));
      GlowSnack.success(
        context,
        action == 'mute'
            ? (updated.muted ? 'En sourdine : plus de notification pour cette conversation.' : 'Notifications réactivées.')
            : (updated.archived ? 'Conversation archivée.' : 'Conversation désarchivée.'),
      );
      if (action == 'archive' && updated.archived) Navigator.of(context).maybePop();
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

  /// Cliente : réserver la prestation ou le créneau proposé (le parcours revérifie la disponibilité, H4).
  void _book(ChatMessage m) {
    final slug = _meta?.salonSlug;
    final serviceId = m.slotServiceId ?? m.service?.id;
    if (slug == null || serviceId == null) return;
    final at = m.slotAt == null ? '' : '&at=${Uri.encodeComponent(m.slotAt!.toUtc().toIso8601String())}';
    context.push('/salon/$slug?service=$serviceId$at');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final meta = _meta;
    final canWhatsapp = !widget.pro && whatsappUri(meta?.phone, '') != null;
    final quick = widget.pro ? ref.watch(quickRepliesProvider).valueOrNull ?? const <String>[] : const <String>[];
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            GlowScreenHeader(
              title: meta?.title ?? 'Conversation',
              eyebrow: [widget.pro ? 'Cliente' : 'Salon', if (meta?.muted == true) 'en sourdine'].join(' · '),
              showBack: true,
              actions: [
                // Libellé explicite : une icône de téléphone ferait croire à un appel.
                if (canWhatsapp)
                  MediaQuery.textScalerOf(context).scale(1) > 1.15 || MediaQuery.sizeOf(context).width < 380
                      ? GlowRoundButton(icon: FontAwesomeIcons.whatsapp.data, iconColor: AppBrandColors.whatsapp, semanticLabel: 'Écrire sur WhatsApp', onTap: _whatsapp)
                      : GlowChip(label: 'WhatsApp', icon: FontAwesomeIcons.whatsapp.data, iconColor: AppBrandColors.whatsapp, selected: false, onTap: _whatsapp),
                if (!widget.pro && meta?.salonSlug != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  GlowRoundButton(
                    icon: IconsaxPlusLinear.shop,
                    semanticLabel: 'Voir le salon',
                    onTap: () => context.push('/salon/${meta!.salonSlug}'),
                  ),
                ],
                if (meta != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  GlowRoundButton(icon: IconsaxPlusLinear.more, semanticLabel: 'Options de la conversation', onTap: _conversationOptions),
                ],
              ],
            ),
            Expanded(
              child: _loading
                  ? const SkeletonChat()
                  : _error != null
                  ? GlowErrorState(message: _error!, onRetry: _load)
                  : _messages.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Center(
                        child: Text(
                          widget.pro
                              ? 'Écrivez votre premier message à cette cliente.'
                              : 'Posez votre question, joignez une photo du modèle voulu : le salon vous répond ici. '
                                    'Vous serez prévenue dès qu\'il répond.',
                          style: t.bodyMedium?.copyWith(color: c.inkMuted),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.sm),
                      itemCount: _messages.length,
                      itemBuilder: (_, i) {
                        final index = _messages.length - 1 - i;
                        final m = _messages[index];
                        final bubble = m.isAuto
                            ? _AutoNotice(message: m)
                            : _Bubble(
                                message: m,
                                pro: widget.pro,
                                onLongPress: () => _messageOptions(m),
                                onBook: widget.pro ? null : () => _book(m),
                                onOpenProduct: widget.pro || m.product == null ? null : () => context.push('/product/${m.product!.id}'),
                              );
                        if (!startsNewDay(_messages, index)) return bubble;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [_DaySeparator(label: dayLabel(m.createdAt)), bubble],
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
            if (quick.isNotEmpty && !_loading)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                  itemCount: quick.length,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (_, i) => Center(
                    child: GlowChip(
                      label: quick[i].length > 38 ? '${quick[i].substring(0, 36)}…' : quick[i],
                      selected: false,
                      onTap: () {
                        _input.text = quick[i];
                        _input.selection = TextSelection.collapsed(offset: _input.text.length);
                      },
                    ),
                  ),
                ),
              ),
            _Composer(
              controller: _input,
              sending: _sending,
              onAttach: _sending ? null : _attach,
              onSend: _input.text.trim().isEmpty ? null : () => _send(),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
          decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.pill, border: Border.all(color: c.line)),
          child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.inkMuted)),
        ),
      ),
    );
  }
}

/// Message d'absence automatique du salon : discret, centré.
class _AutoNotice extends StatelessWidget {
  const _AutoNotice({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.lg),
      child: Column(
        children: [
          Text('Réponse automatique · ${_when(message.createdAt)}', style: t.labelSmall?.copyWith(color: c.inkMuted)),
          const SizedBox(height: 2),
          Text(message.body ?? '', textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: c.inkMuted, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.pro, this.onLongPress, this.onBook, this.onOpenProduct});

  final ChatMessage message;
  final bool pro;
  final VoidCallback? onLongPress;

  /// Cliente : réserver la prestation ou le créneau de la carte.
  final VoidCallback? onBook;
  final VoidCallback? onOpenProduct;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final m = message;
    final mine = m.mine;
    final fg = mine ? c.onInk : c.ink;
    final maxWidth = MediaQuery.sizeOf(context).width * .78;
    final body = (m.body ?? '').isNotEmpty;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: m.photo != null ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
            decoration: BoxDecoration(color: mine ? c.ink : c.surface, borderRadius: AppRadius.content),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m.booking != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('RDV ${m.booking}', style: t.labelSmall?.copyWith(color: fg.withValues(alpha: .7))),
                  ),
                if (m.photo != null) _PhotoThumb(message: m, width: maxWidth - 8),
                if (m.kind == MessageKind.slot && m.slotAt != null)
                  _CardTile(
                    mine: mine,
                    icon: IconsaxPlusLinear.calendar_tick,
                    eyebrow: 'Créneau proposé',
                    title: DateFormat("EEEE d MMMM 'à' HH:mm", 'fr').format(m.slotAt!.toLocal()),
                    subtitle: m.service == null ? null : '${m.service!.name} · ${MoneyFormatter().format(m.service!.price)}',
                    action: pro ? null : 'Réserver ce créneau',
                    onAction: onBook,
                  )
                else if (m.service != null)
                  _CardTile(
                    mine: mine,
                    icon: IconsaxPlusLinear.scissor,
                    eyebrow: 'Prestation',
                    title: m.service!.name,
                    subtitle: [MoneyFormatter().format(m.service!.price), if (m.service!.durationMin != null) _minutes(m.service!.durationMin!)].join(' · '),
                    action: pro ? null : 'Réserver',
                    onAction: onBook,
                  ),
                if (m.product != null)
                  _CardTile(
                    mine: mine,
                    image: m.product!.image,
                    icon: IconsaxPlusLinear.bag_2,
                    eyebrow: 'Article',
                    title: m.product!.name,
                    subtitle: [MoneyFormatter().format(m.product!.price), if (!m.product!.inStock) 'épuisé'].join(' · '),
                    action: onOpenProduct == null ? null : "Voir l'article",
                    onAction: onOpenProduct,
                  ),
                if (body)
                  Padding(
                    padding: m.photo != null ? const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xs, AppSpacing.sm, 0) : EdgeInsets.zero,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      // Texte brut (C6) : jamais interprété.
                      child: Text(m.body!, style: t.bodyMedium?.copyWith(color: fg, fontStyle: m.hidden ? FontStyle.italic : null)),
                    ),
                  ),
                const SizedBox(height: 2),
                Padding(
                  padding: m.photo != null ? const EdgeInsets.fromLTRB(0, 0, AppSpacing.xs, 2) : EdgeInsets.zero,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        [_when(m.createdAt), if (m.reported && !m.hidden && !mine) 'signalé'].join(' · '),
                        style: t.labelSmall?.copyWith(color: fg.withValues(alpha: .6)),
                      ),
                      if (mine) ...[
                        const SizedBox(width: 4),
                        Icon(
                          m.read ? Icons.done_all_rounded : Icons.done_rounded,
                          size: 14,
                          color: m.read ? c.decorSoft : fg.withValues(alpha: .6),
                          semanticLabel: m.read ? 'Lu' : 'Envoyé',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _minutes(int min) {
  final h = min ~/ 60;
  final m = min % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// Carte dans une bulle : prestation, article ou créneau proposé.
class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.mine,
    required this.icon,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.image,
    this.action,
    this.onAction,
  });

  final bool mine;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String? subtitle;
  final String? image;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final fg = mine ? c.onInk : c.ink;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: mine ? c.onInk.withValues(alpha: .08) : c.bg,
        borderRadius: AppRadius.small,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.small,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: image != null
                      ? CachedNetworkImage(imageUrl: image!, fit: BoxFit.cover, memCacheWidth: 132)
                      : ColoredBox(color: mine ? c.onInk.withValues(alpha: .1) : c.surface, child: Icon(icon, color: fg, size: 20)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(eyebrow.toUpperCase(), style: t.labelSmall?.copyWith(color: fg.withValues(alpha: .6), letterSpacing: 1)),
                    Text(title, style: t.titleSmall?.copyWith(color: fg)),
                    if (subtitle != null) Text(subtitle!, style: t.bodySmall?.copyWith(color: fg.withValues(alpha: .75))),
                  ],
                ),
              ),
            ],
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: PillButton(label: action!, onPressed: onAction),
            ),
          ],
        ],
      ),
    );
  }
}

/// Photo dans une bulle : vignette, plein écran au toucher (zoom).
class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.message, required this.width});

  final ChatMessage message;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tag = 'chat-photo-${message.id}';
    return GestureDetector(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => _PhotoViewer(url: message.photo!, tag: tag),
        ),
      ),
      child: Hero(
        tag: tag,
        child: ClipRRect(
          borderRadius: AppRadius.content,
          child: CachedNetworkImage(
            imageUrl: message.photoThumb ?? message.photo!,
            width: width,
            height: width * 1.1,
            fit: BoxFit.cover,
            memCacheWidth: GlowImages.cacheWidth(context, width),
            placeholder: (_, _) => ColoredBox(color: c.surface),
            errorWidget: (_, _, _) => ColoredBox(color: c.surface, child: Icon(IconsaxPlusLinear.gallery_slash, color: c.inkMuted)),
          ),
        ),
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.url, required this.tag});

  final String url;
  final String tag;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(child: Hero(tag: tag, child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain))),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: GlowRoundButton(icon: IconsaxPlusLinear.close_circle, semanticLabel: 'Fermer', onTap: () => Navigator.of(context).pop()),
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.sending, required this.onSend, required this.onAttach});

  final TextEditingController controller;
  final bool sending;
  final VoidCallback? onSend;
  final VoidCallback? onAttach;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xs, AppSpacing.sm, AppSpacing.sm),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GlowRoundButton(size: 48, icon: IconsaxPlusLinear.add, semanticLabel: 'Joindre une photo, une prestation…', onTap: onAttach ?? () {}),
          const SizedBox(width: AppSpacing.xs),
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
      trailing: FontAwesomeIcons.whatsapp.data,
      trailingColor: AppBrandColors.whatsapp,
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
