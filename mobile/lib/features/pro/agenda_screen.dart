import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/api/pro_models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../bookings/booking_widgets.dart';
import '../notifications/notifications.dart';
import '../messages/messages_screens.dart';
import 'pro_repository.dart';
import 'pro_widgets.dart';
import '../../core/widgets/skeletons.dart';

const _agendaDays = 14;

/// Agenda du salon : frise de 14 jours, RDV du jour choisi, actions rapides.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  late final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _day = _today;

  Future<void> _addBooking(ProSalon salon, String day) async {
    final services = salon.services.where((x) => x.isActive).toList();
    if (services.isEmpty) {
      GlowSnack.error(context, "Ajoutez d'abord une prestation active.");
      return;
    }
    final added = await showModalBottomSheet<bool>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (_) => _WalkInSheet(services: services, day: _day),
    );
    if (added == true && mounted) {
      ref.invalidate(proAgendaProvider(day));
      GlowSnack.success(context, "Rendez-vous ajouté à l'agenda.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final salon = ref.watch(proSalonProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: salon.when(
          loading: () => SkeletonPage(
            back: false,
            leading: SkeletonLeading.square,
            top: [GlowSkeleton(height: 72, radius: AppRadius.card), const SizedBox(height: AppSpacing.gap)],
          ),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proSalonProvider)),
          data: (s) {
            if (s == null) return const NoSalonYet();
            final day = apiDay(_day);
            // Jour fermé (horaires ou fermeture exceptionnelle) : rien à ajouter.
            final off =
                s.closures.any((cl) => apiDay(cl.date) == day) || !s.hours.any((h) => h.weekday == _day.weekday);
            final bookings = ref.watch(proAgendaProvider(day));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlowScreenHeader(
                  eyebrow: s.name,
                  title: 'Agenda',
                  showBack: false,
                  actions: [
                    GlowRoundButton(
                      icon: IconsaxPlusLinear.add,
                      semanticLabel: 'Ajouter un rendez-vous',
                      onTap: off
                          ? () => GlowSnack.show(context, 'Le salon est fermé ce jour-là. Choisissez un jour ouvert.')
                          : () => _addBooking(s, day),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const NotificationBell(),
                  ],
                ),
                if (!s.isApproved)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
                    child: SalonStatusBanner(salon: s),
                  ),
                _DayStrip(
                  first: _today,
                  selected: _day,
                  closed: {for (final cl in s.closures) apiDay(cl.date)},
                  openWeekdays: {for (final h in s.hours) h.weekday},
                  onSelect: (d) => setState(() => _day = d),
                ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref.refresh(proAgendaProvider(day).future),
                    child: bookings.when(
                      loading: () => const SkeletonList(count: 5, leading: SkeletonLeading.square),
                      error: (e, _) => ListView(
                        children: [
                          GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proAgendaProvider(day))),
                        ],
                      ),
                      data: (list) {
                        if (list.isEmpty) {
                          return ListView(
                            children: [
                              GlowEmptyState(
                                icon: IconsaxPlusLinear.calendar_2,
                                title: off ? 'Fermé ce jour-là' : 'Aucun rendez-vous',
                                subtitle: off
                                    ? 'Vos horaires ou une fermeture exceptionnelle : aucune réservation possible.'
                                    : 'Les réservations payées apparaissent ici automatiquement. '
                                          'Un appel ou une cliente de passage ? Ajoutez-la vous-même.',
                                actionLabel: off ? null : 'Ajouter un rendez-vous',
                                onAction: off ? null : () => _addBooking(s, day),
                              ),
                            ],
                          );
                        }
                        final revenue = list
                            .where((b) => b.status == 'confirmed' || b.status == 'completed')
                            .fold<int>(0, (sum, b) => sum + b.price);
                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.screen,
                            0,
                            AppSpacing.screen,
                            glowNavClearance(context),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: AppSpacing.xxs, bottom: AppSpacing.sm),
                              child: Text(
                                '${list.length} rendez-vous · ${MoneyFormatter().format(revenue)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            for (final (i, b) in list.indexed) ...[
                              _ProBookingCard(booking: b, onTap: () => _openActions(b, day)).entrance(context, i),
                              const SizedBox(height: AppSpacing.gap),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openActions(ProBooking b, String day) async {
    final now = DateTime.now();
    final action = await showModalBottomSheet<String>(
      useRootNavigator: true, // au-dessus de la barre de navigation flottante
      context: context,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlowSheetTitle(b.clientName, subtitle: '${b.serviceName} · ${formatTime(b.startsAt)} · ${b.statusLabel}'),
            if (b.note != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
                child: Text('Note : « ${b.note} »', style: Theme.of(ctx).textTheme.bodyMedium),
              ),
            // Profil beauté partagé par la cliente (H7).
            if (b.beautyLines.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(color: ctx.colors.bg, borderRadius: AppRadius.small),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PROFIL BEAUTÉ', style: Theme.of(ctx).textTheme.labelSmall?.copyWith(letterSpacing: 1)),
                      const SizedBox(height: AppSpacing.xxs),
                      for (final line in b.beautyLines) Text(line, style: Theme.of(ctx).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            // Cliente avec un compte : on peut lui écrire dans GlowUp.
            if (!b.addedBySalon)
              GlowSheetOption(
                icon: IconsaxPlusLinear.message,
                label: 'Écrire à la cliente',
                onTap: () => Navigator.pop(ctx, 'message'),
              ),
            if (b.clientPhone != null)
              GlowSheetOption(
                icon: IconsaxPlusLinear.call,
                label: 'Appeler ${b.clientPhone}',
                onTap: () => Navigator.pop(ctx, 'call'),
              ),
            if (b.canClose(now)) ...[
              GlowSheetOption(
                icon: IconsaxPlusLinear.tick_circle,
                label: 'Marquer terminé',
                onTap: () => Navigator.pop(ctx, 'complete'),
              ),
              GlowSheetOption(
                icon: IconsaxPlusLinear.user_minus,
                label: 'Client absent',
                onTap: () => Navigator.pop(ctx, 'no-show'),
              ),
            ],
            if (b.canCancel(now))
              GlowSheetOption(
                icon: IconsaxPlusLinear.calendar_remove,
                label: 'Annuler le rendez-vous',
                color: context.colors.danger,
                onTap: () => Navigator.pop(ctx, 'cancel'),
              ),
            if (b.isConfirmed && !b.hasStarted(now))
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.md),
                child: Text(
                  'Vous pourrez le marquer terminé ou absent à partir de ${formatTime(b.startsAt)}.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    if (action == 'call') {
      await launchUrl(Uri(scheme: 'tel', path: b.clientPhone));
      return;
    }
    if (action == 'message') {
      await openBookingChatAsSalon(context, ref, b.reference);
      return;
    }
    String? reason;
    if (action == 'cancel') {
      reason = await askReason(
        context,
        title: 'Annuler ce rendez-vous ?',
        hint: 'Motif transmis au client (ex. : coiffeuse malade)',
      );
      if (reason == null || !mounted) return;
    }
    try {
      await ref.read(proRepositoryProvider).act(b.reference, action, reason: reason);
      ref.invalidate(proAgendaProvider(day));
      ref.invalidate(proStatsProvider);
      if (!mounted) return;
      GlowSnack.show(context, switch (action) {
        'complete' => 'Rendez-vous terminé.',
        'no-show' => 'Absence enregistrée.',
        _ => b.paymentStatus == 'paid' ? 'Rendez-vous annulé. Le client sera remboursé.' : 'Rendez-vous annulé.',
      });
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    }
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.first,
    required this.selected,
    required this.onSelect,
    required this.closed,
    required this.openWeekdays,
  });

  final DateTime first;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final Set<String> closed;
  final Set<int> openWeekdays;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return SizedBox(
      height: 20 + MediaQuery.textScalerOf(context).scale(58),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        itemCount: _agendaDays,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final d = first.add(Duration(days: i));
          final isSel = DateUtils.isSameDay(d, selected);
          final isOff = closed.contains(apiDay(d)) || !openWeekdays.contains(d.weekday);
          final fg = isSel ? c.onInk : (isOff ? c.inkMuted : c.ink);
          return Semantics(
            selected: isSel,
            button: true,
            label: DateFormat('EEEE d MMMM', 'fr').format(d),
            child: InkWell(
              borderRadius: AppRadius.content,
              onTap: () => onSelect(d),
              child: AnimatedContainer(
                duration: AppDurations.micro,
                curve: AppCurves.standard,
                width: 56,
                decoration: BoxDecoration(color: isSel ? c.ink : c.surface, borderRadius: AppRadius.content),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      i == 0 ? 'AUJ.' : DateFormat.E('fr').format(d).replaceAll('.', '').toUpperCase(),
                      style: t.labelSmall?.copyWith(color: fg),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${d.day}',
                      style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: fg),
                    ),
                    if (isOff) Text('fermé', style: t.labelSmall?.copyWith(color: fg)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProBookingCard extends StatelessWidget {
  const _ProBookingCard({required this.booking, required this.onTap});

  final ProBooking booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final inactive = booking.status == 'cancelled' || booking.status == 'no_show';
    return Material(
      color: c.surface,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(formatTime(booking.startsAt), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(formatTime(booking.endsAt), style: t.bodySmall),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: c.line,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleSmall?.copyWith(
                        decoration: inactive ? TextDecoration.lineThrough : null,
                        color: inactive ? c.inkMuted : c.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(booking.serviceName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                    if (booking.note != null) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Icon(IconsaxPlusLinear.note_2, size: 14, color: c.inkMuted),
                          const SizedBox(width: AppSpacing.xxs),
                          Expanded(
                            child: Text(
                              booking.note!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.xs,
                          children: [
                            ProStatusPill(booking: booking),
                            // Saisi par le salon : réglé sur place, pas en ligne.
                            if (booking.addedBySalon)
                              Text('Au salon', style: t.labelSmall?.copyWith(color: c.inkMuted)),
                          ],
                        ),
                        Text(MoneyFormatter().format(booking.price), style: t.labelLarge),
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

/// Rendez-vous pris par téléphone ou client de passage : même grille de
/// créneaux et même capacité que l'appli (S10), réglé au salon.
class _WalkInSheet extends ConsumerStatefulWidget {
  const _WalkInSheet({required this.services, required this.day});

  final List<ProService> services;
  final DateTime day;

  @override
  ConsumerState<_WalkInSheet> createState() => _WalkInSheetState();
}

class _WalkInSheetState extends ConsumerState<_WalkInSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  late ProService _service = widget.services.first;
  Slot? _slot;
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {})); // le bouton s'active dès que le nom est saisi
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      await ref
          .read(proRepositoryProvider)
          .addBooking(
            serviceId: _service.id,
            startsAt: _slot!.startsAt,
            clientName: _name.text.trim(),
            clientPhone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      if (e.fieldErrors.isEmpty) {
        GlowSnack.error(context, e.message);
        ref.invalidate(proSlotsProvider((serviceId: _service.id, day: apiDay(widget.day))));
        setState(() => _slot = null);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final slots = ref.watch(proSlotsProvider((serviceId: _service.id, day: apiDay(widget.day))));
    final dayLabel = DateFormat('EEEE d MMMM', 'fr').format(widget.day);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xl),
        children: [
          Text('Ajouter un rendez-vous', style: t.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text('${dayLabel[0].toUpperCase()}${dayLabel.substring(1)} · réglé au salon', style: t.bodySmall),
          const SizedBox(height: AppSpacing.md),
          ProField(label: 'Nom du client', controller: _name, hint: 'Ex. : Ama K.', error: _errors['client_name']),
          ProField(
            label: 'Téléphone (facultatif)',
            controller: _phone,
            hint: '+228 90 00 00 00',
            keyboardType: TextInputType.phone,
            icon: IconsaxPlusLinear.call,
            error: _errors['client_phone'],
          ),
          ProField(label: 'Note (facultatif)', controller: _note, hint: 'Ex. : vient avec sa fille'),
          const GlowFieldLabel('Prestation'),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final sv in widget.services)
                GlowChip(
                  label: '${sv.name} · ${MoneyFormatter().format(sv.price)}',
                  selected: sv.id == _service.id,
                  onTap: () => setState(() {
                    _service = sv;
                    _slot = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const GlowFieldLabel('Heure'),
          slots.when(
            loading: () => const SkeletonChips(),
            error: (e, _) => Text('$e', style: t.bodySmall),
            data: (list) => list.isEmpty
                ? Text('Plus de place ce jour-là pour cette prestation.', style: t.bodySmall)
                : Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final sl in list)
                        GlowChip(
                          label: sl.time,
                          selected: sl.time == _slot?.time,
                          onTap: () => setState(() => _slot = sl),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          PillButton(
            label: _busy ? 'Ajout…' : (_slot == null ? 'Choisissez une heure' : 'Ajouter à ${_slot!.time}'),
            onPressed: _slot == null || _busy || _name.text.trim().length < 2 ? null : _save,
          ),
        ],
      ),
    );
  }
}
