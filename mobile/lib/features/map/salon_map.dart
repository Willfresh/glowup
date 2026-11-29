import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/models.dart';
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

/// Carte des résultats (onglet Explorer). Toucher une épingle montre le salon.
class SalonsMapView extends StatefulWidget {
  const SalonsMapView({super.key, required this.salons, required this.onOpen, this.here, this.bottomInset = 0});

  final List<SalonSummary> salons;
  final ValueChanged<SalonSummary> onOpen;

  /// Position de la cliente en mode « autour de moi ».
  final LatLng? here;
  final double bottomInset;

  @override
  State<SalonsMapView> createState() => _SalonsMapViewState();
}

class _SalonsMapViewState extends State<SalonsMapView> {
  SalonSummary? _selected;

  @override
  Widget build(BuildContext context) {
    final split = MapSplit.of(widget.salons);
    final points = [for (final s in split.onMap) LatLng(s.latitude!, s.longitude!)];
    final fit = [...points, ?widget.here];

    return Stack(
      children: [
        GlowMap(
          // Juste au-dessus de la barre flottante (bottomInset garde une marge pour les listes).
          attributionInset: widget.bottomInset - AppSpacing.xxl - AppSpacing.md,
          options: MapOptions(
            initialCenter: fit.isEmpty ? const LatLng(6.1319, 1.2228) : fit.first,
            initialZoom: MapTiles.cityZoom,
            initialCameraFit: fit.length > 1
                ? CameraFit.coordinates(
                    coordinates: fit,
                    // Bas : place pour la fiche du salon choisi, au-dessus de la barre.
                    padding: EdgeInsets.fromLTRB(56, 96, 56, widget.bottomInset + 140),
                    maxZoom: MapTiles.streetZoom,
                  )
                : null,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onTap: (_, _) => setState(() => _selected = null),
          ),
          children: [
            MarkerLayer(
              markers: [
                if (widget.here != null) Marker(point: widget.here!, width: 24, height: 24, child: const _HerePin()),
                for (final s in split.onMap)
                  Marker(
                    point: LatLng(s.latitude!, s.longitude!),
                    width: SalonPin.size,
                    height: SalonPin.size,
                    child: Semantics(
                      button: true,
                      label: s.name,
                      child: GestureDetector(
                        onTap: () => setState(() => _selected = s),
                        child: SalonPin(selected: _selected?.id == s.id),
                      ),
                    ),
                  ),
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
              split.onMap.isEmpty
                  ? "Aucun salon de cette zone n'a encore placé sa position exacte. Passez en liste pour les voir."
                  : [?split.hiddenText, 'Touchez une épingle pour voir le salon.'].join('\n'),
            ),
          ),
        ),
        if (_selected != null)
          Positioned(
            left: AppSpacing.screen,
            right: AppSpacing.screen,
            bottom: widget.bottomInset + AppSpacing.sm,
            child: SalonTile(salon: _selected!, onTap: () => widget.onOpen(_selected!)),
          ),
      ],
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
