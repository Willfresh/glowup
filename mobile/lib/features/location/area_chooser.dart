import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import 'search_area.dart';
import '../../core/widgets/skeletons.dart';

/// Libellé court de la zone : « Autour de moi », « Kpalimé »…
String areaLabel(SearchArea? area) => switch (area) {
  AreaNear() => 'Autour de moi',
  AreaCity(:final name) => name,
  null => 'Tout le Togo',
};

/// Choix de la zone : « Autour de moi » ou une ville (CONCEPTION §13).
/// Jamais bloquant : si la position échoue, la liste des villes reste là (L2).
class AreaChooser extends ConsumerStatefulWidget {
  const AreaChooser({super.key, required this.onChosen, this.scrollable = true});

  final VoidCallback onChosen;
  final bool scrollable;

  @override
  ConsumerState<AreaChooser> createState() => _AreaChooserState();
}

class _AreaChooserState extends ConsumerState<AreaChooser> {
  final _filter = TextEditingController();
  bool _locating = false;
  String? _locateError;

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  Future<void> _aroundMe() async {
    setState(() {
      _locating = true;
      _locateError = null;
    });
    try {
      await ref.read(searchAreaProvider.notifier).useMyPosition();
      if (mounted) widget.onChosen();
    } on LocateException catch (e) {
      if (mounted) setState(() => _locateError = '$e Choisissez plutôt une ville.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pick(City city) async {
    await ref.read(searchAreaProvider.notifier).choose(AreaCity.of(city));
    if (mounted) widget.onChosen();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final current = ref.watch(searchAreaProvider).valueOrNull;
    final cities = ref.watch(citiesProvider(true));
    final needle = _filter.text.trim().toLowerCase();

    final children = <Widget>[
      _AroundMeCard(selected: current is AreaNear, busy: _locating, onTap: _locating ? null : _aroundMe),
      if (_locateError != null) ...[
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(IconsaxPlusLinear.info_circle, size: 18, color: c.danger),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(_locateError!, style: t.bodySmall?.copyWith(color: c.danger)),
            ),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.xl),
      Text('OU CHOISISSEZ UNE VILLE', style: t.labelSmall),
      const SizedBox(height: AppSpacing.sm),
      GlowSearchField(controller: _filter, hint: 'Rechercher une ville', onChanged: (_) => setState(() {})),
      const SizedBox(height: AppSpacing.sm),
      ...cities.when(
        loading: () => [const SkeletonList(count: 5, leading: SkeletonLeading.none, lines: 1, padding: EdgeInsets.zero, shrinkWrap: true)],
        error: (e, _) => [GlowErrorState(message: '$e', onRetry: () => ref.invalidate(citiesProvider(true)))],
        data: (all) {
          final shown = [
            for (final city in all)
              if (needle.isEmpty || _fold(city.name).contains(_fold(needle))) city,
          ];
          final withSalons = shown.where((x) => x.salonsCount > 0).toList()
            ..sort((a, b) => b.salonsCount.compareTo(a.salonsCount));
          final others = shown.where((x) => x.salonsCount == 0).toList();
          if (shown.isEmpty) {
            return [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Text(
                  'Cette ville n\'est pas encore dans la liste. Essayez « Autour de moi ».',
                  style: t.bodyMedium?.copyWith(color: c.inkMuted),
                ),
              ),
            ];
          }
          return [
            for (final city in withSalons)
              _CityRow(
                city: city,
                selected: current is AreaCity && current.slug == city.slug,
                onTap: () => _pick(city),
              ),
            if (others.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs),
                child: Text('PAS ENCORE DE SALON · ON VOUS MONTRE LES PLUS PROCHES', style: t.labelSmall),
              ),
              for (final city in others)
                _CityRow(
                  city: city,
                  selected: current is AreaCity && current.slug == city.slug,
                  onTap: () => _pick(city),
                ),
            ],
          ];
        },
      ),
    ];

    if (!widget.scrollable) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
      children: children,
    );
  }
}

/// « Kpalimé » ≈ « kpalime » pour la recherche.
String _fold(String s) {
  const from = 'àâäéèêëîïôöùûüç';
  const to = 'aaaeeeeiioouuuc';
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

class _AroundMeCard extends StatelessWidget {
  const _AroundMeCard({required this.selected, required this.busy, required this.onTap});

  final bool selected;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Material(
      color: c.ink,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.onInk.withValues(alpha: .12), shape: BoxShape.circle),
                child: busy
                    ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: c.onInk))
                    : Icon(IconsaxPlusBold.location, color: c.onInk),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Autour de moi',
                      style: t.titleMedium?.copyWith(color: c.onInk, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      busy ? 'Recherche de votre position…' : 'Les salons les plus proches, triés par distance',
                      style: t.bodySmall?.copyWith(color: c.onInk.withValues(alpha: .75)),
                    ),
                  ],
                ),
              ),
              Icon(selected ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.arrow_right_3, color: c.onInk, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({required this.city, required this.selected, required this.onTap});

  final City city;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final n = city.salonsCount;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.small,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(city.name, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
                  Text(
                    [
                      if (city.region != null && city.region != city.name) 'Région ${city.region}',
                      if (n > 0) '$n salon${n > 1 ? 's' : ''}',
                    ].join(' · '),
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(
              selected ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.arrow_right_3,
              size: 18,
              color: selected ? c.ink : c.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// Feuille du bas pour changer de zone depuis l'accueil ou la recherche.
Future<void> showAreaSheet(BuildContext context) => showGlowSheet<void>(
  context,
  builder: (ctx) => SizedBox(
    height: MediaQuery.sizeOf(ctx).height * .85,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GlowSheetTitle('Où cherchez-vous ?', subtitle: 'Changez quand vous voulez.'),
        Expanded(child: AreaChooser(onChosen: () => Navigator.of(ctx).pop())),
      ],
    ),
  ),
);

/// Pastille de zone (accueil, recherche) : « Autour de moi ▾ ».
class AreaPill extends ConsumerWidget {
  const AreaPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final area = ref.watch(searchAreaProvider).valueOrNull;
    return Semantics(
      button: true,
      label: 'Zone de recherche : ${areaLabel(area)}. Changer',
      child: InkWell(
        borderRadius: AppRadius.pill,
        onTap: () => showAreaSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(area is AreaNear ? IconsaxPlusBold.location : IconsaxPlusLinear.location, size: 16, color: c.decor),
              const SizedBox(width: AppSpacing.xxs),
              Text(areaLabel(area).toUpperCase(), style: t.labelSmall?.copyWith(color: c.ink)),
              const SizedBox(width: AppSpacing.xxs),
              Icon(IconsaxPlusLinear.arrow_down_1, size: 14, color: c.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Premier lancement (après l'onboarding) : « Où cherchez-vous ? ».
class LocationChoiceScreen extends ConsumerWidget {
  const LocationChoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    Future<void> done() async {
      await ref.read(searchAreaStoreProvider).markAsked().catchError((_) {});
      if (context.mounted) context.go(homeFor(ref.read(authProvider).valueOrNull));
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, AppSpacing.xxl),
          children: [
            const Align(alignment: Alignment.centerLeft, child: GlowLockup(size: 28)),
            const SizedBox(height: AppSpacing.xxl),
            Text('DERNIÈRE ÉTAPE', style: t.labelSmall),
            const SizedBox(height: AppSpacing.xxs),
            Text('Où cherchez-vous\nvotre salon ?', style: t.headlineLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Votre position reste sur votre téléphone. Vous pourrez changer à tout moment.',
              style: t.bodyMedium?.copyWith(color: c.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            AreaChooser(onChosen: done, scrollable: false),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton(onPressed: done, child: const Text('Plus tard, voir tout le Togo')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Choix d'une ville dans tout le référentiel (fiche d'un salon) — L4 : pas de saisie libre.
Future<City?> showCityPicker(BuildContext context) => showGlowSheet<City>(
  context,
  builder: (ctx) => SizedBox(height: MediaQuery.sizeOf(ctx).height * .8, child: const _CityPicker()),
);

class _CityPicker extends ConsumerStatefulWidget {
  const _CityPicker();

  @override
  ConsumerState<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends ConsumerState<_CityPicker> {
  final _filter = TextEditingController();

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cities = ref.watch(citiesProvider(true));
    final needle = _fold(_filter.text.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GlowSheetTitle('Ville du salon'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: GlowSearchField(
            controller: _filter,
            hint: 'Rechercher une ville',
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: cities.when(
            loading: () => const SkeletonList(count: 8, leading: SkeletonLeading.none, lines: 1),
            error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(citiesProvider(true))),
            data: (all) => ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xl),
              children: [
                for (final city in all)
                  if (needle.isEmpty || _fold(city.name).contains(needle))
                    _CityRow(city: city, selected: false, onTap: () => Navigator.of(context).pop(city)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
