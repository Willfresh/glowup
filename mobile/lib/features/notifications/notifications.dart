import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../../core/widgets/skeletons.dart';

/// Notification du centre de notifications (API `/me/notifications`).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.link,
    this.readAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String? link;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: '${j['id']}',
    type: '${j['type'] ?? ''}',
    title: '${j['title'] ?? ''}',
    body: '${j['body'] ?? ''}',
    link: j['link'] as String?,
    readAt: j['read_at'] == null ? null : DateTime.parse('${j['read_at']}'),
    createdAt: DateTime.parse('${j['created_at']}'),
  );

  /// Icône selon le type d'événement.
  IconData get icon => switch (type) {
    'booking.confirmed' || 'booking.new' => IconsaxPlusLinear.calendar_tick,
    'booking.reminder' => IconsaxPlusLinear.clock,
    'booking.cancelled_by_client' || 'booking.cancelled_by_salon' => IconsaxPlusLinear.calendar_remove,
    'booking.refunded' => IconsaxPlusLinear.money_recive,
    'review.request' || 'review.new' || 'review.replied' => IconsaxPlusLinear.star_1,
    'salon.approved' => IconsaxPlusLinear.shop,
    'salon.rejected' => IconsaxPlusLinear.info_circle,
    _ => IconsaxPlusLinear.notification,
  };
}

/// « à l'instant », « il y a 5 min », « il y a 3 h », « hier », « il y a 4 j ».
String timeAgo(DateTime at, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(at);
  if (d.inMinutes < 1) return 'à l\'instant';
  if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
  if (d.inHours < 24) return 'il y a ${d.inHours} h';
  if (d.inDays == 1) return 'hier';
  return 'il y a ${d.inDays} j';
}

class NotificationsState {
  const NotificationsState({this.items = const [], this.unread = 0});

  final List<AppNotification> items;
  final int unread;
}

/// Notifications du compte, rafraîchies régulièrement tant que l'app est ouverte.
class NotificationsController extends AsyncNotifier<NotificationsState> {
  Timer? _timer;

  @override
  Future<NotificationsState> build() async {
    final user = await ref.watch(authProvider.future);
    _timer?.cancel();
    ref.onDispose(() => _timer?.cancel());
    if (user == null) return const NotificationsState();
    _timer = Timer.periodic(kNotificationPoll, (_) => refresh());
    return _fetch();
  }

  Future<NotificationsState> _fetch() async {
    try {
      final res = await ref.read(dioProvider).get('/me/notifications');
      return NotificationsState(
        items: [for (final n in res.data['data'] as List) AppNotification.fromJson((n as Map).cast<String, dynamic>())],
        unread: (res.data['meta']?['unread'] as num?)?.toInt() ?? 0,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<void> refresh() async {
    final next = await AsyncValue.guard(_fetch);
    if (next.hasValue) state = next;
  }

  /// Tout marquer comme lu (à l'ouverture du centre).
  Future<void> markAllRead() async {
    final current = state.valueOrNull;
    if (current == null || current.unread == 0) return;
    try {
      await ref.read(dioProvider).post('/me/notifications/read');
      final now = DateTime.now();
      state = AsyncData(
        NotificationsState(
          items: [
            for (final n in current.items)
              AppNotification(
                id: n.id,
                type: n.type,
                title: n.title,
                body: n.body,
                link: n.link,
                createdAt: n.createdAt,
                readAt: n.readAt ?? now,
              ),
          ],
        ),
      );
    } catch (_) {
      // Sans réseau : elles resteront « non lues » jusqu'au prochain essai.
    }
  }
}

final notificationsProvider = AsyncNotifierProvider<NotificationsController, NotificationsState>(
  NotificationsController.new,
);

/// Cloche avec compteur, pour les en-têtes (client et salon).
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(notificationsProvider).valueOrNull?.unread ?? 0;
    return GlowRoundButton(
      icon: IconsaxPlusLinear.notification,
      semanticLabel: unread > 0 ? 'Notifications, $unread non lues' : 'Notifications',
      badge: unread,
      onTap: () => context.push('/notifications'),
    );
  }
}

/// Centre de notifications : la plus récente en haut, non lues marquées en rose.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Non lues au moment de l'ouverture : on les garde en évidence pendant la visite.
  Set<String> _freshIds = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(notificationsProvider.notifier).refresh();
      final items = ref.read(notificationsProvider).valueOrNull?.items ?? const [];
      if (mounted) {
        setState(
          () => _freshIds = {
            for (final n in items)
              if (n.isUnread) n.id,
          },
        );
      }
      await ref.read(notificationsProvider.notifier).markAllRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final state = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlowScreenHeader(eyebrow: 'Activité', title: 'Notifications', showBack: true),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.read(notificationsProvider.notifier).refresh(),
                child: state.when(
                  loading: () => const SkeletonList(count: 7),
                  error: (e, _) => ListView(
                    children: [GlowErrorState(message: '$e', onRetry: () => ref.invalidate(notificationsProvider))],
                  ),
                  data: (s) => s.items.isEmpty
                      ? ListView(
                          children: const [
                            GlowEmptyState(
                              icon: IconsaxPlusLinear.notification,
                              title: 'Rien de nouveau',
                              subtitle: 'Confirmations, rappels et annulations apparaîtront ici.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
                          itemCount: s.items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, i) {
                            final n = s.items[i];
                            final fresh = _freshIds.contains(n.id);
                            return Material(
                              color: c.surface,
                              borderRadius: AppRadius.content,
                              child: InkWell(
                                borderRadius: AppRadius.content,
                                onTap: n.link == null ? null : () => context.push(n.link!),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: fresh ? c.decorSoft : c.bg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(n.icon, size: 20, color: c.ink),
                                      ),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    n.title,
                                                    style: t.titleSmall?.copyWith(
                                                      fontWeight: fresh ? FontWeight.w600 : FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                                if (fresh)
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    margin: const EdgeInsets.only(left: AppSpacing.xs),
                                                    decoration: BoxDecoration(color: c.decor, shape: BoxShape.circle),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: AppSpacing.xxs),
                                            Text(n.body, style: t.bodySmall?.copyWith(color: c.ink)),
                                            const SizedBox(height: AppSpacing.xs),
                                            Text(timeAgo(n.createdAt), style: t.labelSmall),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ).entrance(context, i);
                          },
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
