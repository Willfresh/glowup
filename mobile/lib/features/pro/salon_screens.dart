import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/api/pro_models.dart';
import '../../core/theme.dart';
import '../../core/theme_mode.dart';
import '../../core/widgets/ui.dart';
import '../shop/shop.dart';
import '../auth/auth_controller.dart';
import '../location/area_chooser.dart';
import '../location/search_area.dart';
import '../map/salon_map.dart';
import '../salons/salon_widgets.dart';
import '../profile/legal_links.dart';
import 'pro_repository.dart';
import 'pro_widgets.dart';
import 'salon_position.dart';
import '../../core/widgets/skeletons.dart';

/// Les images sont réduites sur le téléphone avant l'envoi (réseau mobile, S8).
const _maxImageSide = 1600.0;
const _imageQuality = 80;

Future<String?> pickProImage(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    useRootNavigator: true, // au-dessus de la barre de navigation flottante
    context: context,
    showDragHandle: true,
    backgroundColor: context.colors.surface,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlowSheetOption(
            icon: IconsaxPlusLinear.gallery,
            label: 'Choisir dans la galerie',
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          GlowSheetOption(
            icon: IconsaxPlusLinear.camera,
            label: 'Prendre une photo',
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    ),
  );
  if (source == null) return null;
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: _maxImageSide,
    maxHeight: _maxImageSide,
    imageQuality: _imageQuality,
  );
  return file?.path;
}

/// Onglet « Mon salon » : couverture, état, fiche, horaires, photos, compte.
class MySalonScreen extends ConsumerStatefulWidget {
  const MySalonScreen({super.key});

  @override
  ConsumerState<MySalonScreen> createState() => _MySalonScreenState();
}

class _MySalonScreenState extends ConsumerState<MySalonScreen> {
  bool _uploading = false;

  Future<void> _upload(Future<void> Function(String path) send, String done) async {
    final path = await pickProImage(context);
    if (path == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await send(path);
      ref.invalidate(proSalonProvider);
      if (mounted) GlowSnack.show(context, done);
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final salon = ref.watch(proSalonProvider);
    final user = ref.watch(authProvider).valueOrNull;
    final repo = ref.read(proRepositoryProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: salon.when(
          loading: () => SkeletonPage(
            back: false,
            count: 4,
            leading: SkeletonLeading.square,
            top: [GlowSkeleton(height: 180, radius: AppRadius.card), const SizedBox(height: AppSpacing.gap)],
          ),
          error: (e, _) => GlowErrorState(message: '$e', onRetry: () => ref.invalidate(proSalonProvider)),
          data: (s) {
            if (s == null) return const NoSalonYet();
            final missing = s.missingSteps;
            return RefreshIndicator(
              onRefresh: () => ref.refresh(proSalonProvider.future),
              child: ListView(
                padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, glowNavClearance(context)),
                children: [
                  GlowScreenHeader(
                    eyebrow: s.statusLabel,
                    title: s.name,
                    showBack: false,
                    padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
                  ),
                  // Couverture
                  ClipRRect(
                    borderRadius: AppRadius.card,
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          SalonImage(name: s.name, url: s.cover),
                          Positioned(
                            right: AppSpacing.sm,
                            bottom: AppSpacing.sm,
                            child: _uploading
                                ? const GlowLoader()
                                : GlowGlassCircleButton(
                                    icon: IconsaxPlusLinear.camera,
                                    onTap: () => _upload(repo.uploadCover, 'Couverture mise à jour.'),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SalonStatusBanner(salon: s),
                  if (!s.isApproved) const SizedBox(height: AppSpacing.md),
                  if (missing.isNotEmpty) ...[
                    ProSection(
                      title: 'Pour une fiche complète',
                      child: Column(
                        children: [
                          for (final m in missing)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                              child: Row(
                                children: [
                                  Icon(IconsaxPlusLinear.record, size: 18, color: c.decor),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(child: Text(m, style: t.bodyMedium)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  ProSection(
                    title: 'Mon salon',
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: IconsaxPlusLinear.shop,
                          label: 'Informations',
                          value: '${s.typeLabel} · ${[s.district, s.city].whereType<String>().join(', ')}',
                          onTap: () => context.push('/pro/salon/edit'),
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.clock,
                          label: 'Horaires et fermetures',
                          value: s.hours.isEmpty ? 'Non renseignés' : '${s.hours.length} jours d\'ouverture',
                          onTap: () => context.push('/pro/hours'),
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.star_1,
                          label: 'Avis clients',
                          value: s.ratingCount == 0
                              ? 'Pas encore d\'avis'
                              : '${s.ratingAvg.toStringAsFixed(1).replaceAll('.', ',')} · ${s.ratingCount} avis',
                          onTap: () => context.push('/pro/reviews'),
                        ),
                        if (s.isApproved)
                          _LinkRow(
                            icon: IconsaxPlusLinear.eye,
                            label: 'Voir ma fiche publique',
                            onTap: () => context.push('/salon/${s.slug}'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Boutique (CONCEPTION §18) : articles et commandes reçues.
                  ProSection(
                    title: 'Boutique',
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: IconsaxPlusLinear.receipt_item,
                          label: 'Commandes',
                          value: switch (ref.watch(proOrdersProvider(true)).valueOrNull?.length) {
                            null => 'Suivre les commandes de vos clientes',
                            0 => 'Aucune en cours',
                            final n => '$n en cours',
                          },
                          onTap: () => context.push('/pro/orders'),
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.bag_2,
                          label: 'Mes articles',
                          value: 'Mèches, produits, soins à vendre',
                          onTap: () => context.push('/pro/products'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ProSection(
                    title: 'Photos (${s.photos.length}/12)',
                    child: _Gallery(
                      salon: s,
                      busy: _uploading,
                      onAdd: () => _upload(repo.addPhoto, 'Photo ajoutée.'),
                      onDelete: (id) async {
                        try {
                          await repo.deletePhoto(id);
                          ref.invalidate(proSalonProvider);
                        } catch (e) {
                          if (context.mounted) GlowSnack.error(context, '$e');
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ProSection(
                    title: 'Compte',
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: IconsaxPlusLinear.user,
                          label: user?.name ?? 'Mon compte',
                          value: user?.phone ?? user?.email,
                          onTap: () => context.push('/profile/edit'),
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.moon,
                          label: 'Apparence',
                          value: switch (ref.watch(themeModeProvider)) {
                            ThemeMode.light => 'Clair',
                            ThemeMode.dark => 'Sombre',
                            _ => 'Système',
                          },
                          onTap: () {
                            final n = ref.read(themeModeProvider.notifier);
                            n.state = switch (n.state) {
                              ThemeMode.system => ThemeMode.light,
                              ThemeMode.light => ThemeMode.dark,
                              _ => ThemeMode.system,
                            };
                          },
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.search_normal,
                          label: 'Parcourir GlowUp en client',
                          onTap: () => context.go('/home'),
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.document_text,
                          label: 'Conditions et confidentialité',
                          onTap: () => openLegal('/cgu'),
                        ),
                        _LinkRow(
                          icon: IconsaxPlusLinear.trash,
                          label: 'Supprimer mon compte',
                          onTap: () => context.push('/profile/delete'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  PillButton(
                    label: 'Se déconnecter',
                    style: PillButtonStyle.secondary,
                    trailing: IconsaxPlusLinear.logout,
                    onPressed: () async {
                      await ref.read(authProvider.notifier).logout();
                      if (context.mounted) context.go('/home');
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.icon, required this.label, this.value, this.onTap});

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        child: Row(
          children: [
            Icon(icon, color: c.ink),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
                  if (value != null && value!.isNotEmpty) Text(value!, style: t.bodySmall),
                ],
              ),
            ),
            if (onTap != null) Icon(IconsaxPlusLinear.arrow_right_3, size: 18, color: c.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.salon, required this.onAdd, required this.onDelete, required this.busy});

  final ProSalon salon;
  final VoidCallback onAdd;
  final ValueChanged<int> onDelete;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      // Sans padding explicite, la grille ajoute la marge système du bas (grand vide).
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.xs,
      crossAxisSpacing: AppSpacing.xs,
      children: [
        for (final p in salon.photos)
          ClipRRect(
            borderRadius: AppRadius.small,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SalonImage(name: salon.name, url: p.url),
                Positioned(
                  top: AppSpacing.xxs,
                  right: AppSpacing.xxs,
                  child: GlowGlassCircleButton(icon: IconsaxPlusLinear.trash, size: 32, onTap: () => onDelete(p.id)),
                ),
              ],
            ),
          ),
        if (salon.photos.length < 12)
          Semantics(
            button: true,
            label: 'Ajouter une photo',
            child: InkWell(
              borderRadius: AppRadius.small,
              onTap: busy ? null : onAdd,
              child: Container(
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: AppRadius.small,
                  border: Border.all(color: c.line),
                ),
                child: Icon(IconsaxPlusLinear.gallery_add, color: c.inkMuted),
              ),
            ),
          ),
      ],
    );
  }
}

/// Création (première fois) ou modification des informations du salon.
class SalonFormScreen extends ConsumerStatefulWidget {
  const SalonFormScreen({super.key, this.initial});

  final ProSalon? initial;

  @override
  ConsumerState<SalonFormScreen> createState() => _SalonFormScreenState();
}

class _SalonFormScreenState extends ConsumerState<SalonFormScreen> {
  late final ProSalon? _s = widget.initial;
  late final _name = TextEditingController(text: _s?.name);
  late final _city = TextEditingController(text: _s?.city);
  late final _district = TextEditingController(text: _s?.district);
  late final _address = TextEditingController(text: _s?.address);
  late final _phone = TextEditingController(text: _s?.phone);
  late final _description = TextEditingController(text: _s?.description);
  late String _type = _s?.type ?? 'coiffure';
  late int _seats = _s?.seats ?? 1;
  late SalonSpot? _spot = _s == null ? null : SalonSpot.of(_s);
  bool _spotChanged = false;
  bool _locating = false;
  String? _spotError;
  bool _spotNeedsSettings = false;
  Map<String, String> _errors = const {};
  bool _busy = false;

  bool get _creating => _s == null;

  @override
  void dispose() {
    for (final c in [_name, _city, _district, _address, _phone, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _spotError = null;
      _spotNeedsSettings = false;
    });
    try {
      final spot = await locateSalon();
      if (!mounted) return;
      setState(() {
        _spot = spot;
        _spotChanged = true;
      });
      GlowSnack.success(context, 'Position relevée (${spot.accuracyText}). Pensez à enregistrer.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _spotError = '$e';
          _spotNeedsSettings =
              (e is ImprecisePositionException && e.needsSettings) ||
              (e is LocateException && e.reason == LocateFailure.deniedForever);
        });
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Placer sur la carte : depuis la position actuelle du salon, sinon le centre de sa ville.
  Future<void> _pickOnMap() async {
    final cities = await ref.read(citiesProvider(true).future).catchError((_) => <City>[]);
    final city = cities.where((x) => x.name == _city.text.trim()).firstOrNull;
    final spot = _spot;
    final start = spot != null
        ? LatLng(spot.lat, spot.lng)
        : (city?.latitude != null ? LatLng(city!.latitude!, city.longitude!) : const LatLng(6.1319, 1.2228));
    if (!mounted) return;
    final picked = await Navigator.of(context, rootNavigator: true).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => PickOnMapScreen(start: start, startIsExact: spot != null),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _spot = SalonSpot(picked.latitude, picked.longitude);
      _spotChanged = true;
      _spotError = null;
      _spotNeedsSettings = false;
    });
  }

  void _removeSpot() => setState(() {
    _spot = null;
    _spotChanged = true;
    _spotError = null;
  });

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _errors = const {};
    });
    final body = {
      'name': _name.text.trim(),
      'type': _type,
      'city': _city.text.trim(),
      'district': _opt(_district),
      'address': _opt(_address),
      'phone': _opt(_phone),
      'description': _opt(_description),
      'seats': _seats,
      ...positionBody(_spot, changed: _spotChanged),
    };
    try {
      final repo = ref.read(proRepositoryProvider);
      _creating ? await repo.createSalon(body) : await repo.updateSalon(body);
      ref.invalidate(proSalonProvider);
      if (!mounted) return;
      GlowSnack.show(
        context,
        _creating ? 'Salon créé ! Ajoutez maintenant vos prestations.' : 'Informations enregistrées.',
      );
      _creating ? context.go('/pro/services') : context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      if (e.fieldErrors.isEmpty) GlowSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
          children: [
            GlowScreenHeader(
              eyebrow: _creating ? 'Espace pro' : 'Mon salon',
              title: _creating ? 'Créer mon salon' : 'Informations',
              subtitle: _creating ? 'Votre fiche sera vérifiée par GlowUp avant d\'être visible.' : null,
              showBack: true,
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
            ),
            const _FormSection('1 · Votre salon', 'Ce que les clientes voient en premier.'),
            ProField(label: 'Nom du salon', controller: _name, hint: 'Ex. : Maison Akossiwa', error: _errors['name']),
            const GlowFieldLabel('Type'),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final e in salonTypes.entries)
                  GlowChip(label: e.value, selected: _type == e.key, onTap: () => setState(() => _type = e.key)),
              ],
            ),
            const _FormSection('2 · Où vous trouver', 'Pour apparaître dans les recherches près de chez elles.'),
            ProField(
              label: 'Ville',
              controller: _city,
              hint: 'Choisir la ville',
              icon: IconsaxPlusLinear.location,
              error: _errors['city'],
              onTap: () async {
                final city = await showCityPicker(context);
                if (city != null) setState(() => _city.text = city.name);
              },
            ),
            ProField(label: 'Quartier', controller: _district, hint: 'Ex. : Tokoin', error: _errors['district']),
            ProField(
              label: 'Adresse ou repère',
              controller: _address,
              hint: 'Ex. : face à la pharmacie du Bel Air',
              error: _errors['address'],
            ),
            const GlowFieldLabel('Position sur la carte'),
            _PositionCard(
              spot: _spot,
              city: _city.text.trim(),
              locating: _locating,
              error: _spotError ?? _errors['latitude'] ?? _errors['longitude'],
              onLocate: _locating ? null : _locate,
              onPickOnMap: _pickOnMap,
              onRemove: _removeSpot,
              onSettings: _spotNeedsSettings ? Geolocator.openAppSettings : null,
            ),
            const SizedBox(height: AppSpacing.md),
            const _FormSection(
              '3 · Contact et accueil',
              'Pour vous joindre et savoir combien de clientes vous recevez.',
            ),
            ProField(
              label: 'Téléphone du salon',
              controller: _phone,
              hint: '+228 90 00 00 00',
              keyboardType: TextInputType.phone,
              icon: IconsaxPlusLinear.call,
              error: _errors['phone'],
            ),
            const GlowFieldLabel('Postes de travail'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
              child: Row(
                children: [
                  Expanded(child: Text('Clients servis en même temps', style: t.bodyMedium)),
                  GlowRoundButton(
                    icon: IconsaxPlusLinear.minus,
                    semanticLabel: 'Un poste de moins',
                    onTap: () => setState(() => _seats = (_seats - 1).clamp(1, 30)),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '$_seats',
                      textAlign: TextAlign.center,
                      style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  GlowRoundButton(
                    icon: IconsaxPlusLinear.add,
                    semanticLabel: 'Un poste de plus',
                    onTap: () => setState(() => _seats = (_seats + 1).clamp(1, 30)),
                  ),
                ],
              ),
            ),
            const _FormSection('4 · Présentation', 'Facultatif : votre style, vos spécialités.'),
            ProField(
              label: 'Présentation (facultatif)',
              controller: _description,
              maxLines: 4,
              error: _errors['description'],
            ),
            const SizedBox(height: AppSpacing.sm),
            PillButton(
              label: _busy ? 'Enregistrement…' : (_creating ? 'Créer mon salon' : 'Enregistrer'),
              trailing: _creating ? IconsaxPlusLinear.arrow_right : null,
              onPressed: _busy ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// Titre de section du formulaire « Informations » (le formulaire reste une seule
/// page, mais se lit en 4 étapes courtes).
class _FormSection extends StatelessWidget {
  const _FormSection(this.title, this.hint);

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: t.titleLarge),
          const SizedBox(height: 2),
          Text(hint, style: t.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Divider(height: 1, color: context.colors.line),
        ],
      ),
    );
  }
}

/// Position du salon : relevée sur place (GPS) ou, à défaut, centre de la ville (L8).
class _PositionCard extends StatelessWidget {
  const _PositionCard({
    required this.spot,
    required this.city,
    required this.locating,
    required this.error,
    required this.onLocate,
    required this.onPickOnMap,
    required this.onRemove,
    this.onSettings,
  });

  final SalonSpot? spot;
  final String city;
  final bool locating;
  final String? error;
  final VoidCallback? onLocate;
  final VoidCallback onPickOnMap;
  final VoidCallback onRemove;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final s = spot;
    final where = city.isEmpty ? 'votre ville' : city;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(s != null ? IconsaxPlusBold.location_tick : IconsaxPlusLinear.location, color: c.ink, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s != null ? 'Position exacte' : 'Position approximative',
                      style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s != null
                          ? [
                              if (s.accuracyText != null) 'Relevée à ${s.accuracyText} près.',
                              'Les clientes voient votre salon sur la carte et à la bonne distance.',
                            ].join(' ')
                          : 'Votre salon est placé au centre de $where. Relevez sa position depuis le salon, '
                                'ou placez-le sur la carte, pour que les clientes du quartier vous trouvent en premier.',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(error!, style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error)),
            if (onSettings != null) TextButton(onPressed: onSettings, child: const Text('Ouvrir les réglages')),
          ],
          const SizedBox(height: AppSpacing.sm),
          PillButton(
            label: locating
                ? 'Recherche du GPS…'
                : (s != null ? 'Relever à nouveau ici' : 'Je suis au salon : relever la position'),
            style: PillButtonStyle.secondary,
            onPressed: onLocate,
          ),
          Row(
            children: [
              TextButton.icon(
                onPressed: onPickOnMap,
                icon: const Icon(IconsaxPlusLinear.map_1, size: 18),
                label: Text(s != null ? 'Ajuster sur la carte' : 'Placer sur la carte'),
              ),
              const Spacer(),
              if (s != null) TextButton(onPressed: onRemove, child: const Text('Retirer')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Horaires de la semaine (une plage par jour) et fermetures exceptionnelles.
class HoursScreen extends ConsumerStatefulWidget {
  const HoursScreen({super.key, required this.salon});

  final ProSalon salon;

  @override
  ConsumerState<HoursScreen> createState() => _HoursScreenState();
}

class _HoursScreenState extends ConsumerState<HoursScreen> {
  static const _defaultRange = ('09:00', '18:00');

  late final Map<int, OpeningRange?> _week = {
    for (var d = 1; d <= 7; d++) d: widget.salon.hours.where((h) => h.weekday == d).firstOrNull,
  };
  late List<SalonClosure> _closures = [...widget.salon.closures];
  bool _busy = false;
  bool _dirty = false;

  /// Refus du serveur (ex. rendez-vous hors horaires) : affiché en entier, pas en toast.
  String? _saveError;

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay _parse(String s) => TimeOfDay(hour: int.parse(s.substring(0, 2)), minute: int.parse(s.substring(3, 5)));

  Future<void> _pickTime(int day, bool opening) async {
    final r = _week[day]!;
    final picked = await showTimePicker(
      context: context,
      initialTime: _parse(opening ? r.opensAt : r.closesAt),
      helpText: opening ? 'Ouverture' : 'Fermeture',
    );
    if (picked == null) return;
    setState(() {
      _week[day] = opening ? r.copyWith(opensAt: _fmt(picked)) : r.copyWith(closesAt: _fmt(picked));
      _dirty = true;
    });
  }

  Future<void> _saveHours() async {
    final ranges = _week.values.whereType<OpeningRange>().toList();
    final invalid = ranges.where((r) => !r.isValid).toList();
    if (invalid.isNotEmpty) {
      GlowSnack.error(context, '${weekdayNames[invalid.first.weekday - 1]} : la fermeture doit suivre l\'ouverture.');
      return;
    }
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      await ref.read(proRepositoryProvider).saveHours(ranges);
      ref.invalidate(proSalonProvider);
      if (!mounted) return;
      setState(() => _dirty = false);
      GlowSnack.show(context, 'Horaires enregistrés.');
    } catch (e) {
      if (mounted) setState(() => _saveError = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addClosure() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'Jour de fermeture',
    );
    if (date == null || !mounted) return;
    final reason = await askReason(context, title: 'Motif (facultatif)', hint: 'Ex. : jour férié, formation');
    if (!mounted) return;
    try {
      await ref.read(proRepositoryProvider).addClosure(apiDay(date), reason: reason);
      final fresh = await ref.refresh(proSalonProvider.future);
      if (!mounted) return;
      setState(() => _closures = [...?fresh?.closures]);
      GlowSnack.show(context, 'Fermeture ajoutée.');
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    }
  }

  Future<void> _removeClosure(SalonClosure cl) async {
    try {
      await ref.read(proRepositoryProvider).deleteClosure(cl.id);
      ref.invalidate(proSalonProvider);
      if (mounted) setState(() => _closures.remove(cl));
    } catch (e) {
      if (mounted) GlowSnack.error(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xxl),
          children: [
            const GlowScreenHeader(
              eyebrow: 'Mon salon',
              title: 'Horaires',
              subtitle: 'Les créneaux proposés aux clients en découlent.',
              showBack: true,
              padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
            ),
            ProSection(
              title: 'Semaine',
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var d = 1; d <= 7; d++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
                      child: Row(
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, box) {
                                final day = Text(weekdayNames[d - 1], style: t.bodyLarge);
                                final hours = _week[d] == null
                                    ? Text('Fermé', style: t.bodyMedium?.copyWith(color: c.inkMuted))
                                    : Wrap(
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        spacing: AppSpacing.xxs,
                                        children: [
                                          _TimeButton(label: _week[d]!.opensAt, onTap: () => _pickTime(d, true)),
                                          Text('–', style: t.bodyMedium),
                                          _TimeButton(
                                            label: _week[d]!.closesAt,
                                            error: !_week[d]!.isValid,
                                            onTap: () => _pickTime(d, false),
                                          ),
                                        ],
                                      );
                                // Petit écran ou texte agrandi : le jour au-dessus des horaires.
                                if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 250) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      day,
                                      const SizedBox(height: AppSpacing.xxs),
                                      hours,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    SizedBox(width: 92, child: day),
                                    Expanded(child: hours),
                                  ],
                                );
                              },
                            ),
                          ),
                          Switch(
                            value: _week[d] != null,
                            onChanged: (open) => setState(() {
                              _week[d] = open
                                  ? OpeningRange(weekday: d, opensAt: _defaultRange.$1, closesAt: _defaultRange.$2)
                                  : null;
                              _dirty = true;
                            }),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (_saveError != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.content),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(IconsaxPlusLinear.danger, size: 20, color: context.colors.danger),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(_saveError!, style: Theme.of(context).textTheme.bodyMedium)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            PillButton(
              label: _busy ? 'Enregistrement…' : 'Enregistrer les horaires',
              onPressed: _busy || !_dirty ? null : _saveHours,
            ),
            const SizedBox(height: AppSpacing.xl),
            ProSection(
              title: 'Fermetures exceptionnelles',
              trailing: TextButton.icon(
                onPressed: _addClosure,
                icon: const Icon(IconsaxPlusLinear.add, size: 18),
                label: const Text('Ajouter'),
              ),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: _closures.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        'Aucune. Ajoutez vos congés et jours fériés : aucun créneau ne sera proposé ces jours-là.',
                        style: t.bodySmall,
                      ),
                    )
                  : Column(
                      children: [
                        for (final cl in _closures)
                          ListTile(
                            leading: Icon(IconsaxPlusLinear.calendar_remove, color: c.ink),
                            title: Text(
                              toBeginningOfSentenceCase(DateFormat('EEEE d MMMM y', 'fr').format(cl.date)),
                              style: t.bodyLarge,
                            ),
                            subtitle: cl.reason == null ? null : Text(cl.reason!, style: t.bodySmall),
                            trailing: IconButton(
                              tooltip: 'Supprimer',
                              icon: Icon(IconsaxPlusLinear.trash, color: c.inkMuted),
                              onPressed: () => _removeClosure(cl),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({required this.label, required this.onTap, this.error = false});

  final String label;
  final VoidCallback onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: AppRadius.small,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: AppRadius.small,
          border: error ? Border.all(color: c.danger) : null,
        ),
        child: Text(label, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: error ? c.danger : c.ink)),
      ),
    );
  }
}
