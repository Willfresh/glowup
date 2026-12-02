import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/data_saver.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../bookings/booking_repository.dart';
import '../reviews/review_widgets.dart';
import '../map/salon_map.dart';
import '../messages/messages.dart';
import '../messages/messages_screens.dart';
import '../shop/shop_widgets.dart';
import 'salon_repository.dart';
import 'salon_widgets.dart';
import '../../core/widgets/skeletons.dart';

/// Fiche salon : photo héros plein écran, panneau qui remonte, barre basse
/// « prix + Réserver » (même grammaire que la fiche produit de référence).
class SalonDetailScreen extends ConsumerStatefulWidget {
  const SalonDetailScreen({super.key, required this.slug, this.serviceId, this.at});

  final String slug;

  /// Prestation déjà choisie (« Reprendre ce rendez-vous », créneau proposé).
  final int? serviceId;

  /// Créneau proposé par le salon dans la messagerie (§20) : la réservation s'ouvre dessus.
  final DateTime? at;

  @override
  ConsumerState<SalonDetailScreen> createState() => _SalonDetailScreenState();
}

class _SalonDetailScreenState extends ConsumerState<SalonDetailScreen> {
  late int? _serviceId = widget.serviceId;

  /// Le créneau proposé n'ouvre la réservation qu'une fois.
  bool _proposedOpened = false;

  void _openProposedSlot(SalonDetail salon) {
    final at = widget.at;
    if (_proposedOpened || at == null || _serviceId == null) return;
    if (!salon.services.any((s) => s.id == _serviceId)) return;
    _proposedOpened = true;
    final local = at.toLocal();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _book(
        salon,
        date: DateTime(local.year, local.month, local.day),
        slot: Slot(time: DateFormat('HH:mm').format(local), startsAt: at),
      );
    });
  }

  /// État local du cœur (optimiste) ; `null` = valeur venue de l'API.
  bool? _favorite;

  Future<void> _toggleFavorite(SalonDetail salon) async {
    if (ref.read(authProvider).valueOrNull == null) {
      context.push(loginPath('/salon/${widget.slug}'));
      return;
    }
    final next = !(_favorite ?? salon.isFavorite);
    AppHaptics.select();
    setState(() => _favorite = next);
    try {
      await ref.read(bookingRepositoryProvider).setFavorite(widget.slug, next);
      ref.invalidate(myFavoritesProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _favorite = !next);
      GlowSnack.error(context, '$e');
    }
  }

  static const _days = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

  /// Le bouton principal n'est jamais grisé : sans prestation choisie, il
  /// propose la liste, puis enchaîne sur les créneaux.
  Future<void> _chooseThenBook(SalonDetail salon) async {
    final picked = await showModalBottomSheet<ServiceItem>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => _ServicePickerSheet(services: salon.services),
    );
    if (picked == null || !mounted) return;
    setState(() => _serviceId = picked.id);
    _book(salon);
  }

  void _book(SalonDetail salon, {DateTime? date, Slot? slot}) {
    final user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      // La prestation choisie survit à la connexion.
      context.push(loginPath('/salon/${widget.slug}${_serviceId == null ? '' : '?service=$_serviceId'}'));
      return;
    }
    final service = salon.services.firstWhere((s) => s.id == _serviceId);
    showModalBottomSheet<void>(
      useRootNavigator: true, // au-dessus de la barre de navigation flottante
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BookingSheet(
        slug: widget.slug,
        service: service,
        openWeekdays: {for (final h in salon.hours) h.weekday},
        initialDate: date,
        initialSlot: slot,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final async = ref.watch(salonDetailProvider(widget.slug));

    return Scaffold(
      backgroundColor: c.surface,
      body: async.when(
        data: (salon) {
          _openProposedSlot(salon);
          return _content(context, salon);
        },
        loading: () => const SkeletonDetail(),
        error: (e, _) => SafeArea(
          child: GlowErrorState(message: '$e', onRetry: () => ref.invalidate(salonDetailProvider(widget.slug))),
        ),
      ),
      bottomNavigationBar: async.valueOrNull == null ? null : _bottomBar(context, async.value!),
    );
  }

  Widget _content(BuildContext context, SalonDetail salon) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final s = salon.summary;
    final heroHeight = MediaQuery.sizeOf(context).height * .46;
    final top = MediaQuery.paddingOf(context).top;

    // Photo et panneau dans le MÊME sliver : le panneau qui remonte sur la
    // photo n'est pas rogné par la limite entre deux slivers.
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: heroHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'salon-${s.slug}',
                      child: SalonImage(
                        name: s.name,
                        // Économiseur de données : la vignette suffit pour le haut de fiche.
                        url: ref.watch(dataSaverProvider)
                            ? (s.listImage ?? salon.photoThumbs.firstOrNull)
                            : (s.cover ?? salon.photos.firstOrNull),
                      ),
                    ),
                    Positioned(
                      top: top + AppSpacing.xs,
                      left: AppSpacing.screen,
                      child: GlowRoundButton(
                        icon: IconsaxPlusLinear.arrow_left,
                        semanticLabel: 'Retour',
                        onTap: () => context.canPop() ? context.pop() : context.go('/home'),
                      ),
                    ),
                    Positioned(
                      top: top + AppSpacing.xs,
                      right: AppSpacing.screen,
                      child: GlowRoundButton(
                        icon: (_favorite ?? salon.isFavorite) ? IconsaxPlusBold.heart : IconsaxPlusLinear.heart,
                        iconColor: (_favorite ?? salon.isFavorite) ? c.decor : null,
                        semanticLabel: 'Favori',
                        onTap: () => _toggleFavorite(salon),
                      ),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -AppRadius.sheetValue),
                child: Container(
                  decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.sheet),
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s.typeLabel} · ${s.place}'.toUpperCase(), style: t.labelSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(s.name, style: t.displaySmall),
                      const SizedBox(height: AppSpacing.sm),
                      if (s.ratingCount == 0)
                        Text("Nouveau sur GlowUp · pas encore d'avis", style: t.bodySmall)
                      else
                        Row(
                          children: [
                            RatingStars(rating: s.ratingAvg),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              '${s.ratingAvg.toStringAsFixed(1).replaceAll('.', ',')} · ${s.ratingCount} avis',
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      if (salon.description != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(salon.description!, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      ContactSalonRow(slug: widget.slug, salonName: s.name, phone: salon.phone),
                      if (responseTimeLabel(salon.responseMinutes) case final label?) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Icon(IconsaxPlusLinear.message_text, size: 16, color: c.inkMuted),
                            const SizedBox(width: AppSpacing.xxs),
                            Expanded(child: Text(label, style: t.bodySmall?.copyWith(color: c.inkMuted))),
                          ],
                        ),
                      ],
                      _NextSlotsCard(
                        slug: widget.slug,
                        serviceId: _serviceId,
                        onPick: (next, slot) {
                          setState(() => _serviceId = next.serviceId);
                          _book(salon, date: next.date, slot: slot);
                        },
                      ),
                      if (salon.photos.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xl),
                        Text('Photos', style: t.headlineSmall),
                        const SizedBox(height: AppSpacing.sm),
                        _Gallery(photos: salon.photos, thumbs: salon.photoThumbs, name: s.name),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      Text('Prestations', style: t.headlineSmall),
                      const SizedBox(height: AppSpacing.sm),
                      for (final service in salon.services) ...[
                        _ServiceRow(
                          service: service,
                          selected: service.id == _serviceId,
                          onTap: () {
                            AppHaptics.select();
                            setState(() => _serviceId = service.id);
                          },
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      // Boutique du salon (CONCEPTION §18) : seulement s'il vend des articles.
                      if (salon.productsCount > 0) ...[
                        const SizedBox(height: AppSpacing.xl),
                        SalonShopSection(slug: widget.slug, count: salon.productsCount),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      Text('Horaires', style: t.headlineSmall),
                      const SizedBox(height: AppSpacing.sm),
                      for (var d = 1; d <= 7; d++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                          child: Row(
                            children: [
                              Expanded(child: Text(_days[d - 1], style: t.bodyMedium)),
                              Text(
                                salon.hours
                                    .where((h) => h.weekday == d)
                                    .map((h) => '${h.opensAt} – ${h.closesAt}')
                                    .join(', ')
                                    .ifEmpty('Fermé'),
                                style: t.bodyMedium?.copyWith(color: c.inkMuted),
                              ),
                            ],
                          ),
                        ),
                      if (salon.address != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Icon(IconsaxPlusLinear.location, size: 18, color: c.inkMuted),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(child: Text(salon.address!, style: t.bodyMedium)),
                          ],
                        ),
                      ],
                      // Position exacte seulement : le centre de la ville n'est pas une adresse (L8).
                      if (s.locationExact && s.latitude != null && s.longitude != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        SalonMiniMap(lat: s.latitude!, lng: s.longitude!, onDemand: ref.watch(dataSaverProvider)),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      Row(
                        children: [
                          Expanded(child: Text('Avis', style: t.headlineSmall)),
                          if (s.ratingCount > 0) RatingInline(avg: s.ratingAvg, count: s.ratingCount),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (salon.reviews.isEmpty)
                        Text(
                          'Pas encore d\'avis écrit. Les avis apparaissent après un rendez-vous honoré.',
                          style: t.bodyMedium?.copyWith(color: c.inkMuted),
                        )
                      else
                        for (final r in salon.reviews)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                            child: ReviewTile(review: r),
                          ),
                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bottomBar(BuildContext context, SalonDetail salon) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final selected = salon.services.where((s) => s.id == _serviceId).firstOrNull;
    final price =
        selected?.price ?? salon.services.map((s) => s.price).fold<int?>(null, (a, b) => a == null || b < a ? b : a);

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        MediaQuery.paddingOf(context).bottom + AppSpacing.sm,
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((selected == null ? 'À partir de' : selected.durationLabel).toUpperCase(), style: t.labelSmall),
              // Prix en Poppins : les chiffres « elzéviriens » de Playfair se lisent mal.
              if (price != null)
                Text(MoneyFormatter().format(price), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: PillButton(
              label: selected == null ? 'Choisir une prestation' : 'Réserver',
              trailing: IconsaxPlusLinear.arrow_right,
              onPressed: salon.services.isEmpty
                  ? null
                  : (selected == null ? () => _chooseThenBook(salon) : () => _book(salon)),
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// « Prochaines disponibilités » : les premiers créneaux libres, réservables en
/// deux gestes. Discret s'il n'y a rien (pas d'écran vide ni d'erreur bloquante).
class _NextSlotsCard extends ConsumerWidget {
  const _NextSlotsCard({required this.slug, required this.onPick, this.serviceId});

  final String slug;

  /// Prestation choisie (ou reprise) : ses créneaux à elle.
  final int? serviceId;
  final void Function(NextSlots next, Slot slot) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final next = ref.watch(nextSlotsProvider((slug: slug, serviceId: serviceId))).valueOrNull;
    if (next == null || next.slots.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: c.bg, borderRadius: AppRadius.content),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(IconsaxPlusLinear.flash_1, size: 18, color: c.ink),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Prochaines disponibilités · ${next.dayLabel(DateTime.now())}',
                    style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text('Pour « ${next.serviceName} »', style: t.bodySmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final slot in next.slots)
                  GlowChip(label: slot.time, selected: false, onTap: () => onPick(next, slot)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Liste des prestations en feuille basse (bouton principal sans choix préalable).
class _ServicePickerSheet extends StatelessWidget {
  const _ServicePickerSheet({required this.services});

  final List<ServiceItem> services;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
          children: [
            Text('Quelle prestation ?', style: t.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            for (final service in services) ...[
              _ServiceRow(service: service, selected: false, onTap: () => Navigator.of(context).pop(service)),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        ),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.service, required this.selected, required this.onTap});

  final ServiceItem service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return AnimatedContainer(
      duration: AppDurations.micro,
      curve: AppCurves.standard,
      decoration: BoxDecoration(
        color: selected ? c.primarySoft : c.bg,
        borderRadius: AppRadius.content,
        border: Border.all(color: selected ? c.primary : c.bg, width: 1.5),
      ),
      child: InkWell(
        borderRadius: AppRadius.content,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(service.name, style: t.titleSmall),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(IconsaxPlusLinear.clock, size: 14, color: c.inkMuted),
                        const SizedBox(width: AppSpacing.xxs),
                        Flexible(
                          child: Text([service.durationLabel, ?service.categoryName].join(' · '), style: t.bodySmall),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Text(MoneyFormatter().format(service.price), style: t.titleSmall?.copyWith(color: c.primary)),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                selected ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.add_circle,
                color: selected ? c.primary : c.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Choix du jour et du créneau (créneaux calculés par l'API).
class _BookingSheet extends ConsumerStatefulWidget {
  const _BookingSheet({
    required this.slug,
    required this.service,
    this.openWeekdays = const {},
    this.initialDate,
    this.initialSlot,
  });

  final String slug;
  final ServiceItem service;

  /// Jours d'ouverture (1 = lundi) : les autres sont grisés, comme sur le site.
  final Set<int> openWeekdays;

  /// Ouverture depuis « Prochaines disponibilités » : jour et heure déjà choisis.
  final DateTime? initialDate;
  final Slot? initialSlot;

  @override
  ConsumerState<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends ConsumerState<_BookingSheet> {
  late final List<DateTime> _dates = List.generate(
    14,
    (i) => DateUtils.dateOnly(DateTime.now()).add(Duration(days: i)),
  );
  bool _isOpen(DateTime d) => widget.openWeekdays.isEmpty || widget.openWeekdays.contains(d.weekday);
  late DateTime _date = widget.initialDate ?? _dates.firstWhere(_isOpen, orElse: () => _dates.first);
  late Slot? _slot = widget.initialSlot;
  final _note = TextEditingController();
  bool _noteOpen = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool _busy = false;

  /// Bloque le créneau côté serveur (15 min) puis ouvre le paiement.
  Future<void> _reserve(SlotKey key) async {
    setState(() => _busy = true);
    try {
      final booking = await ref
          .read(bookingRepositoryProvider)
          .create(salonSlug: widget.slug, serviceId: widget.service.id, startsAt: _slot!.startsAt, note: _note.text);
      if (!mounted) return;
      ref.invalidate(myBookingsProvider);
      final router = GoRouter.of(context);
      Navigator.pop(context);
      router.push('/booking/${booking.reference}/checkout');
    } on ApiException catch (e) {
      if (!mounted) return;
      // Créneau pris entre-temps (409) : on rafraîchit la grille.
      ref.invalidate(slotsProvider(key));
      setState(() => _slot = null);
      GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final key = (slug: widget.slug, serviceId: widget.service.id, date: DateFormat('yyyy-MM-dd').format(_date));
    final slots = ref.watch(slotsProvider(key));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlowSheetTitle(
            widget.service.name,
            subtitle: '${widget.service.durationLabel} · ${MoneyFormatter().format(widget.service.price)}',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xs),
            child: Text('Jour'.toUpperCase(), style: t.labelSmall),
          ),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              itemCount: _dates.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (_, i) {
                final d = _dates[i];
                final selected = d == _date;
                final open = _isOpen(d);
                return GestureDetector(
                  onTap: open
                      ? () => setState(() {
                          _date = d;
                          _slot = null;
                        })
                      : null,
                  child: Opacity(
                    opacity: open ? 1 : .45,
                    child: AnimatedContainer(
                      duration: AppDurations.micro,
                      width: 58,
                      decoration: BoxDecoration(color: selected ? c.ink : c.bg, borderRadius: AppRadius.content),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            DateFormat.E('fr').format(d).replaceAll('.', '').toUpperCase(),
                            style: t.labelSmall?.copyWith(color: selected ? c.onInk : c.inkMuted),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            '${d.day}',
                            // Chiffres en Poppins (alignés), pas en Playfair.
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: selected ? c.onInk : c.ink,
                            ),
                          ),
                          if (!open) Text('fermé', style: t.labelSmall?.copyWith(color: c.inkMuted)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, AppSpacing.xs),
            child: Text('Créneau'.toUpperCase(), style: t.labelSmall),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .3, minHeight: 80),
            child: slots.when(
              data: (list) => list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: Text(
                        'Aucun créneau libre ce jour-là. Essayez une autre date.',
                        style: t.bodyMedium?.copyWith(color: c.inkMuted),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final s in list)
                            GlowChip(
                              label: s.time,
                              selected: s.time == _slot?.time,
                              onTap: () => setState(() => _slot = s),
                            ),
                        ],
                      ),
                    ),
              loading: () => const SkeletonChips(),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                child: Text('$e', style: t.bodyMedium?.copyWith(color: c.danger)),
              ),
            ),
          ),
          // Note pour le salon (C7) : repliée par défaut, la feuille reste courte.
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
            child: _noteOpen
                ? TextField(
                    controller: _note,
                    autofocus: true,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 280,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note pour le salon (facultatif)',
                      hintText: "Ex. : tresses jusqu'à la taille, j'apporte les mèches",
                    ),
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _noteOpen = true),
                      icon: const Icon(IconsaxPlusLinear.note_2, size: 18),
                      label: const Text('Ajouter une note pour le salon'),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
            child: PillButton(
              label: _busy
                  ? 'Réservation…'
                  : _slot == null
                  ? 'Choisissez un créneau'
                  : 'Continuer · ${_slot!.time}',
              trailing: _slot == null ? null : IconsaxPlusLinear.arrow_right,
              onPressed: _slot == null || _busy ? null : () => _reserve(key),
            ),
          ),
        ],
      ),
    );
  }
}

/// Galerie du salon : bande défilante, plein écran au toucher.
class _Gallery extends StatelessWidget {
  const _Gallery({required this.photos, required this.thumbs, required this.name});

  /// Plein écran : photos d'origine. Bandeau : vignettes (U3).
  final List<String> photos;
  final List<String> thumbs;
  final String name;

  static const _height = 180.0;

  void _open(BuildContext context, int index) {
    final c = context.colors;
    showDialog<void>(
      context: context,
      barrierColor: c.photoShade.withValues(alpha: .92),
      builder: (ctx) => Stack(
        children: [
          PageView.builder(
            controller: PageController(initialPage: index),
            itemCount: photos.length,
            itemBuilder: (_, i) => InteractiveViewer(
              child: Center(
                child: SalonImage(name: name, url: photos[i], fit: BoxFit.contain),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(ctx).top + AppSpacing.sm,
            right: AppSpacing.screen,
            child: GlowRoundButton(
              icon: IconsaxPlusLinear.close_circle,
              semanticLabel: 'Fermer',
              onTap: () => Navigator.pop(ctx),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, i) => Semantics(
          button: true,
          label: 'Photo ${i + 1} sur ${photos.length}',
          child: GestureDetector(
            onTap: () => _open(context, i),
            child: ClipRRect(
              borderRadius: AppRadius.content,
              // Largeurs alternées : rythme « mur de photos ».
              child: SizedBox(
                width: i.isEven ? 140 : 200,
                child: SalonImage(name: name, url: i < thumbs.length ? thumbs[i] : photos[i]),
              ),
            ),
          ),
        ).entrance(context, i),
      ),
    );
  }
}
