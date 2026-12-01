import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/models.dart';
import '../../core/data_saver.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../salons/salon_widgets.dart';
import 'map_support.dart';

/// Fond de carte commun : tuiles (assombries en mode sombre) + crédit (M2).
class GlowMap extends StatelessWidget {
  const GlowMap({
    super.key,
    required this.options,
    this.children = const [],
    this.controller,
    this.attributionInset = 0,
  });

  final MapOptions options;
  final List<Widget> children;
  final MapController? controller;

  /// Marge basse du crédit (au-dessus de la barre de navigation flottante).
  final double attributionInset;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FlutterMap(
      mapController: controller,
      options: options,
      children: [
        TileLayer(
          urlTemplate: MapTiles.url,
          userAgentPackageName: MapTiles.userAgentPackage,
          tileBuilder: dark ? darkModeTileBuilder : null,
        ),
        ...children,
        _Attribution(bottom: attributionInset),
      ],
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution({this.bottom = 0});

  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.xxs, AppSpacing.xxs, AppSpacing.xxs, AppSpacing.xxs + bottom),
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.surface.withValues(alpha: .85), borderRadius: AppRadius.small),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
            child: Text(MapTiles.attribution, style: Theme.of(context).textTheme.labelSmall),
          ),
        ),
      ),
    );
  }
}

/// Épingle d'un salon : rond « encre » ; plus grand et cerclé quand il est choisi.
class SalonPin extends StatelessWidget {
  const SalonPin({super.key, this.selected = false});

  static const double size = 44;

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: AnimatedContainer(
        duration: AppDurations.micro,
        curve: AppCurves.standard,
        width: selected ? size : size * .78,
        height: selected ? size : size * .78,
        decoration: BoxDecoration(
          color: c.ink,
          shape: BoxShape.circle,
          border: Border.all(color: selected ? c.decor : c.surface, width: selected ? 3 : 2),
          boxShadow: AppShadows.soft(c),
        ),
        child: Icon(IconsaxPlusBold.shop, size: selected ? 20 : 16, color: c.onInk),
      ),
    );
  }
}

/// Point « vous êtes ici » (position déjà arrondie à ~1 km, L1).
class _HerePin extends StatelessWidget {
  const _HerePin();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: c.primary,
          shape: BoxShape.circle,
          border: Border.all(color: c.surface, width: 3),
          boxShadow: AppShadows.soft(c),
        ),
      ),
    );
  }
}

/// Carte des résultats (onglet Explorer, CONCEPTION §14 bis).
///
/// - Vue large : salons voisins regroupés en bulles « 12 » (M6) ; toucher une bulle zoome dessus.
/// - Quartier : chaque salon est une pastille avec sa photo (vignette déjà vue dans la liste).
/// - Rue : le nom s'affiche sous chaque pastille (M7).
/// - En bas, les fiches défilent ; la fiche affichée et l'épingle grossie vont ensemble (M8).
/// - Économiseur de données : épingles-icônes, sans photo (M9).
class SalonsMapView extends ConsumerStatefulWidget {
  const SalonsMapView({super.key, required this.salons, required this.onOpen, this.here, this.bottomInset = 0});

  final List<SalonSummary> salons;
  final ValueChanged<SalonSummary> onOpen;

  /// Position de la cliente en mode « autour de moi ».
  final LatLng? here;
  final double bottomInset;

  @override
  ConsumerState<SalonsMapView> createState() => _SalonsMapViewState();
}

class _SalonsMapViewState extends ConsumerState<SalonsMapView> {
  final _map = MapController();
  final _pages = PageController(viewportFraction: .9);

  /// Zoom entier courant : les bulles ne se recalculent qu'en changeant de palier.
  double _zoom = MapTiles.cityZoom;
  int _index = 0;

  @override
  void didUpdateWidget(SalonsMapView old) {
    super.didUpdateWidget(old);
    // Nouvelle recherche : on repart de la première fiche.
    if (old.salons != widget.salons) {
      _index = 0;
      if (_pages.hasClients) _pages.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _map.dispose();
    super.dispose();
  }

  void _onCamera(MapCamera camera) {
    final z = camera.zoom.floorToDouble();
    if (z != _zoom) setState(() => _zoom = z);
  }

  /// Fiche choisie depuis la carte : la liste du bas suit.
  void _select(int i) {
    setState(() => _index = i);
    if (_pages.hasClients) {
      _pages.animateToPage(i, duration: AppDurations.nav, curve: AppCurves.standard);
    }
  }

  /// Fiche choisie en faisant glisser la liste : la carte montre le salon s'il est hors champ.
  void _onPage(int i, List<SalonSummary> onMap) {
    setState(() => _index = i);
    final s = onMap[i];
    final point = LatLng(s.latitude!, s.longitude!);
    final camera = _map.camera;
    // Partie de la carte vraiment visible : au-dessus des fiches (la carte passe dessous).
    final hidden = _carouselTop(context);
    // Marges : la photo entière et son nom (sous la photo) doivent être visibles.
    const side = SalonPhotoPin.boxWidth / 4;
    final visible = Rect.fromLTRB(side, side * 3, camera.size.width - side, camera.size.height - hidden - SalonPhotoPin.boxHeight / 2);
    if (visible.contains(camera.latLngToScreenOffset(point))) return;
    // Salon centré dans cette partie visible, pas derrière les fiches.
    _map.move(point, camera.zoom, offset: Offset(0, -hidden / 2));
  }

  /// Hauteur cachée en bas de la carte : fiches, crédit et barre de navigation.
  double _carouselTop(BuildContext context) =>
      widget.bottomInset - AppSpacing.xxl - AppSpacing.md + SalonMapCarousel.creditClearance + SalonMapCarousel.heightFor(context);

  void _openCluster(MapCluster cluster, List<SalonSummary> onMap) {
    final points = [for (final s in cluster.salons) LatLng(s.latitude!, s.longitude!)];
    final bounds = LatLngBounds.fromPoints(points);
    // Même adresse (ou zoom maximal) : impossible de les séparer, on montre le premier.
    final samePlace = const Distance().as(LengthUnit.Meter, bounds.southWest, bounds.northEast) < 15;
    if (samePlace || _zoom >= 18) {
      _select(onMap.indexOf(cluster.salons.first));
      return;
    }
    _map.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: EdgeInsets.fromLTRB(72, 120, 72, widget.bottomInset + SalonMapCarousel.heightFor(context) + SalonPhotoPin.boxHeight / 2 + AppSpacing.md),
        maxZoom: 18,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final split = MapSplit.of(widget.salons);
    final onMap = split.onMap;
    final points = [for (final s in onMap) LatLng(s.latitude!, s.longitude!)];
    final fit = [...points, ?widget.here];
    final photos = !ref.watch(dataSaverProvider);
    final index = onMap.isEmpty ? 0 : _index.clamp(0, onMap.length - 1);
    final selected = onMap.isEmpty ? null : onMap[index];
    // La fiche affichée garde toujours sa propre épingle, hors des bulles.
    final clusters = clusterSalons([for (final s in onMap) if (s.id != selected?.id) s], _zoom);
    final names = MapTiles.showsNames(_zoom);

    Marker pinFor(SalonSummary s, {required bool isSelected}) => Marker(
      point: LatLng(s.latitude!, s.longitude!),
      width: SalonPhotoPin.boxWidth,
      height: SalonPhotoPin.boxHeight,
      child: SalonPhotoPin(
        salon: s,
        selected: isSelected,
        showName: isSelected || names,
        photo: photos,
        onTap: () => _select(onMap.indexOf(s)),
      ),
    );

    return Stack(
      children: [
        GlowMap(
          controller: _map,
          // Juste au-dessus de la barre flottante (bottomInset garde une marge pour les listes).
          attributionInset: widget.bottomInset - AppSpacing.xxl - AppSpacing.md,
          options: MapOptions(
            initialCenter: fit.isEmpty ? const LatLng(6.1319, 1.2228) : fit.first,
            initialZoom: MapTiles.cityZoom,
            initialCameraFit: fit.length > 1
                ? CameraFit.coordinates(
                    coordinates: fit,
                    // Bas : place pour les fiches, au-dessus de la barre.
                    padding: EdgeInsets.fromLTRB(56, 96, 56, widget.bottomInset + SalonMapCarousel.heightFor(context) + SalonPhotoPin.boxHeight / 2 + AppSpacing.md),
                    maxZoom: MapTiles.streetZoom,
                  )
                : null,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onMapReady: () => _onCamera(_map.camera),
            onPositionChanged: (camera, _) => _onCamera(camera),
          ),
          children: [
            MarkerLayer(
              markers: [
                if (widget.here != null) Marker(point: widget.here!, width: 24, height: 24, child: const _HerePin()),
                for (final cl in clusters)
                  if (cl.single)
                    pinFor(cl.salons.first, isSelected: false)
                  else
                    Marker(
                      point: cl.center,
                      width: SalonClusterBubble.size,
                      height: SalonClusterBubble.size,
                      child: SalonClusterBubble(count: cl.salons.length, onTap: () => _openCluster(cl, onMap)),
                    ),
                // Dessinée en dernier : au-dessus des autres.
                if (selected != null) pinFor(selected, isSelected: true),
              ],
            ),
          ],
        ),
        // Une seule consigne, en haut : rien ne doit masquer les épingles du bas.
        Positioned(
          left: AppSpacing.screen,
          right: AppSpacing.screen,
          top: AppSpacing.sm,
          child: Center(
            child: _Notice(
              onMap.isEmpty
                  ? "Aucun salon de cette zone n'a encore placé sa position exacte. Passez en liste pour les voir."
                  : [
                      ?split.hiddenText,
                      onMap.length > 1 ? 'Touchez un salon ou faites glisser les fiches.' : 'Touchez la fiche pour voir le salon.',
                    ].join('\n'),
            ),
          ),
        ),
        if (onMap.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            // Juste au-dessus du crédit de la carte, lui-même au ras de la barre de navigation.
            bottom: widget.bottomInset - AppSpacing.xxl - AppSpacing.md + SalonMapCarousel.creditClearance,
            height: SalonMapCarousel.heightFor(context),
            child: PageView.builder(
              controller: _pages,
              itemCount: onMap.length,
              onPageChanged: (i) => _onPage(i, onMap),
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                child: Semantics(
                  label: 'Salon ${i + 1} sur ${onMap.length}',
                  child: SalonTile(salon: onMap[i], onTap: () => widget.onOpen(onMap[i])),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Hauteur des fiches qui défilent en bas de la carte (une [SalonTile]).
abstract final class SalonMapCarousel {
  /// Hauteur d'une fiche (photo 84 px + marges), agrandie avec la taille du texte choisie.
  static double heightFor(BuildContext context) => MediaQuery.textScalerOf(context).scale(120);

  /// Place laissée sous les fiches pour le crédit « © contributeurs OpenStreetMap ».
  static const double creditClearance = 34;
}

/// Pastille d'un salon sur la carte : sa photo dans un rond, son nom dessous quand il y a la place.
/// La boîte du marqueur est centrée sur le rond : la photo est pile sur la position du salon.
class SalonPhotoPin extends StatelessWidget {
  const SalonPhotoPin({
    super.key,
    required this.salon,
    required this.onTap,
    this.selected = false,
    this.showName = false,
    this.photo = true,
  });

  static const double _small = 44;
  static const double _large = 58;
  static const double boxWidth = 140;
  static const double boxHeight = _large * 2 + 8;

  final SalonSummary salon;
  final VoidCallback onTap;
  final bool selected;
  final bool showName;

  /// Faux : économiseur de données, épingle-icône sans téléchargement.
  final bool photo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final side = selected ? _large : _small;
    return Semantics(
      button: true,
      selected: selected,
      label: salon.name,
      child: SizedBox(
        width: boxWidth,
        height: boxHeight,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: onTap,
              child: AnimatedContainer(
                duration: AppDurations.micro,
                curve: AppCurves.standard,
                width: side,
                height: side,
                decoration: BoxDecoration(
                  color: c.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? c.decor : c.surface, width: selected ? 3 : 2),
                  boxShadow: AppShadows.soft(c),
                ),
                child: ClipOval(
                  child: photo
                      ? SalonImage(name: salon.name, url: salon.listImage, monogramStyle: t.titleMedium)
                      : Icon(IconsaxPlusBold.shop, size: selected ? 22 : 16, color: c.onInk),
                ),
              ),
            ),
            if (showName)
              Positioned(
                top: boxHeight / 2 + side / 2 + 3,
                child: GestureDetector(
                  onTap: onTap,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: boxWidth - 8),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
                    decoration: BoxDecoration(
                      color: selected ? c.ink : c.surface,
                      borderRadius: AppRadius.pill,
                      boxShadow: AppShadows.soft(c),
                    ),
                    child: Text(
                      salon.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // Sans l'espacement large des surtitres : un nom de salon se lit d'un coup d'œil.
                      style: t.labelMedium?.copyWith(
                        color: selected ? c.onInk : c.ink,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        letterSpacing: 0,
                      ),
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

/// Bulle « 12 » : plusieurs salons trop proches pour ce zoom (M6).
class SalonClusterBubble extends StatelessWidget {
  const SalonClusterBubble({super.key, required this.count, required this.onTap});

  static const double size = 52;

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$count salons ici, zoomer',
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: Container(
            width: size - 4,
            height: size - 4,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.ink,
              shape: BoxShape.circle,
              // Anneau « plusieurs » : distingue la bulle d'une épingle simple.
              border: Border.all(color: c.surface, width: 3),
              boxShadow: [...AppShadows.soft(c), BoxShadow(color: c.ink.withValues(alpha: .25), spreadRadius: 4)],
            ),
            child: Text(
              '$count',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: c.onInk, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content, boxShadow: AppShadows.soft(c)),
      child: Text(text, style: style ?? Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
    );
  }
}

/// Petite carte de la fiche salon (position exacte seulement, L8) + itinéraire.
class SalonMiniMap extends StatefulWidget {
  const SalonMiniMap({super.key, required this.lat, required this.lng, this.height = 180, this.onDemand = false});

  final double lat;
  final double lng;
  final double height;

  /// Économiseur de données : le plan ne se charge que si on le demande (U3).
  final bool onDemand;

  @override
  State<SalonMiniMap> createState() => _SalonMiniMapState();
}

class _SalonMiniMapState extends State<SalonMiniMap> {
  bool _shown = false;

  double get lat => widget.lat;
  double get lng => widget.lng;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final point = LatLng(lat, lng);
    final hidden = widget.onDemand && !_shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: AppRadius.content,
          child: SizedBox(
            height: hidden ? null : widget.height,
            child: hidden
                ? Material(
                    color: c.bg,
                    child: InkWell(
                      onTap: () => setState(() => _shown = true),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          children: [
                            Icon(IconsaxPlusLinear.map_1, color: c.ink),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Afficher le plan (économiseur de données activé)',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : GlowMap(
                    options: MapOptions(
                      initialCenter: point,
                      initialZoom: MapTiles.streetZoom,
                      // Aperçu fixe : le défilement de la page ne doit pas être capturé par la carte.
                      interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                      onTap: (_, _) => _directions(),
                    ),
                    children: [
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: point,
                            width: SalonPin.size,
                            height: SalonPin.size,
                            child: const SalonPin(selected: true),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton.icon(
          onPressed: _directions,
          icon: const Icon(IconsaxPlusLinear.routing_2, size: 18),
          label: const Text('Itinéraire'),
        ),
      ],
    );
  }

  void _directions() => launchUrl(directionsUri(lat, lng), mode: LaunchMode.externalApplication);
}

/// Espace pro : placer le salon en déplaçant la carte sous une épingle fixe.
/// Renvoie la position choisie, ou `null` si la pro abandonne.
class PickOnMapScreen extends StatefulWidget {
  const PickOnMapScreen({super.key, required this.start, required this.startIsExact});

  final LatLng start;

  /// Faux : on part du centre de la ville, plus éloigné → zoom de ville.
  final bool startIsExact;

  @override
  State<PickOnMapScreen> createState() => _PickOnMapScreenState();
}

class _PickOnMapScreenState extends State<PickOnMapScreen> {
  late LatLng _center = widget.start;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          GlowMap(
            options: MapOptions(
              initialCenter: widget.start,
              initialZoom: widget.startIsExact ? MapTiles.streetZoom + 1 : MapTiles.cityZoom + 2,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onPositionChanged: (camera, _) => _center = camera.center,
            ),
          ),
          // Épingle fixe au centre : c'est la carte qui bouge dessous.
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: SalonPin.size),
                child: Icon(IconsaxPlusBold.location, size: SalonPin.size, color: c.ink),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Column(
                children: [
                  Row(
                    children: [
                      GlowRoundButton(
                        icon: IconsaxPlusLinear.arrow_left,
                        semanticLabel: 'Retour',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _Notice(
                          'Déplacez la carte pour mettre l\'épingle sur l\'entrée de votre salon.',
                          style: t.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  PillButton(label: 'Placer mon salon ici', onPressed: () => Navigator.of(context).pop(_center)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
