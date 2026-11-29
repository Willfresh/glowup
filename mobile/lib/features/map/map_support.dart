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
Uri directionsUri(double lat, double lng) =>
    Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
