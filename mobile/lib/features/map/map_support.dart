import 'dart:ui' show Offset;

import 'package:flutter_map/flutter_map.dart' show Epsg3857;
import 'package:latlong2/latlong.dart';

import '../../core/api/models.dart';

/// Fond de carte (CONCEPTION §14, M2).
///
/// Par défaut, les tuiles publiques d'OpenStreetMap : gratuites, mais réservées
/// à un usage modéré. Avant le lancement, passer à un fournisseur (MapTiler,
/// Stadia, Thunderforest…) avec `--dart-define=MAP_TILES_URL=...`.
class MapTiles {
  const MapTiles._();

  static const String url = String.fromEnvironment(
    'MAP_TILES_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Obligatoire, quel que soit le fournisseur.
  static const String attribution = String.fromEnvironment(
    'MAP_TILES_ATTRIBUTION',
    defaultValue: '© contributeurs OpenStreetMap',
  );

  static const String userAgentPackage = 'com.glowup.glowup';

  /// Zoom d'une rue : on lit le nom des voies autour du salon.
  static const double streetZoom = 16;

  /// Zoom d'une ville entière.
  static const double cityZoom = 12;

  /// M7 : à partir de ce zoom (une rue), le nom du salon s'affiche sous sa photo.
  static const double labelZoom = 15;

  static bool showsNames(double zoom) => zoom >= labelZoom;

  /// Écart minimal (px) entre deux épingles avant de les regrouper ; plus large
  /// quand les noms s'affichent, pour qu'ils ne se chevauchent pas.
  static double pinSpacing(double zoom) => showsNames(zoom) ? 100 : 56;
}

/// Groupe de salons trop proches pour être séparés à ce zoom (M6) : une bulle « 12 ».
class MapCluster {
  const MapCluster(this.salons, this.center);

  final List<SalonSummary> salons;

  /// Milieu des salons du groupe.
  final LatLng center;

  bool get single => salons.length == 1;
}

/// Regroupe les salons à moins de [MapTiles.pinSpacing] pixels l'un de l'autre au [zoom] donné.
/// Calcul en pixels absolus du monde : le résultat ne change pas quand on fait glisser la carte,
/// seulement quand on zoome (pas de bulles qui clignotent). Ordre stable : celui reçu.
List<MapCluster> clusterSalons(List<SalonSummary> salons, double zoom) {
  const crs = Epsg3857();
  final spacing = MapTiles.pinSpacing(zoom);
  final seeds = <Offset>[];
  final groups = <List<SalonSummary>>[];
  for (final s in salons) {
    if (s.latitude == null || s.longitude == null) continue;
    final p = crs.latLngToOffset(LatLng(s.latitude!, s.longitude!), zoom);
    final i = seeds.indexWhere((seed) => (seed - p).distance < spacing);
    if (i == -1) {
      seeds.add(p);
      groups.add([s]);
    } else {
      groups[i].add(s);
    }
  }
  return [
    for (final g in groups)
      MapCluster(
        g,
        LatLng(
          g.map((s) => s.latitude!).reduce((x, y) => x + y) / g.length,
          g.map((s) => s.longitude!).reduce((x, y) => x + y) / g.length,
        ),
      ),
  ];
}

/// M1 : un salon placé au centre de sa ville n'a pas sa place sur une carte
/// (tous les salons d'une ville s'y empileraient, au mauvais endroit).
class MapSplit {
  const MapSplit._(this.onMap, this.hidden);

  factory MapSplit.of(List<SalonSummary> salons) {
    final onMap = [
      for (final s in salons)
        if (s.locationExact && s.latitude != null && s.longitude != null) s,
    ];
    return MapSplit._(onMap, salons.length - onMap.length);
  }

  final List<SalonSummary> onMap;
  final int hidden;

  String? get hiddenText => switch (hidden) {
    0 => null,
    1 => '1 salon sans position précise n\'est pas sur la carte.',
    _ => '$hidden salons sans position précise ne sont pas sur la carte.',
  };
}

/// Itinéraire dans l'appli de cartes du téléphone.
Uri directionsUri(double lat, double lng) => Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
