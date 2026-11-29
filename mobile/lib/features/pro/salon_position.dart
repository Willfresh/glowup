import 'package:geolocator/geolocator.dart';

import '../../core/api/pro_models.dart';
import '../../core/motion/motion.dart';
import '../location/search_area.dart';

/// Position exacte du salon, relevée sur place par la pro (CONCEPTION §13).
///
/// Contrairement à la position de la cliente (arrondie à ~1 km, L1), celle-ci
/// est publique : c'est l'adresse d'un commerce, montrée sur la carte.
class SalonSpot {
  const SalonSpot(this.lat, this.lng, {this.accuracyM});

  final double lat;
  final double lng;

  /// Précision annoncée par le téléphone, seulement juste après le relevé.
  final double? accuracyM;

  /// L8 : un salon placé au centre de sa ville n'a pas de position à montrer.
  static SalonSpot? of(ProSalon s) =>
      s.locationExact && s.latitude != null && s.longitude != null ? SalonSpot(s.latitude!, s.longitude!) : null;

  String? get accuracyText => accuracyM == null ? null : accuracyLabel(accuracyM!);
}

/// Au-delà, on situerait mal le salon dans son quartier (L10).
const maxAccuracyM = 100.0;

/// Champs à envoyer : rien si la pro n'y a pas touché ; `null` = retirée.
Map<String, double?> positionBody(SalonSpot? spot, {required bool changed}) =>
    changed ? {'latitude': spot?.lat, 'longitude': spot?.lng} : const {};

String accuracyLabel(double m) =>
    m < 1000 ? '±${m.round()} m' : '±${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

/// Message si la position est trop floue pour être enregistrée, sinon `null`.
String? precisionProblem(double accuracyM) => accuracyM <= maxAccuracyM
    ? null
    : 'Position trop imprécise (${accuracyLabel(accuracyM)}). '
          'Activez la « position exacte » pour GlowUp, sortez près d\'une fenêtre, puis réessayez.';

Uri mapsUri(SalonSpot s) => Uri.parse('https://www.google.com/maps/search/?api=1&query=${s.lat},${s.lng}');

class ImprecisePositionException implements Exception {
  const ImprecisePositionException(this.message, {this.needsSettings = false});

  final String message;

  /// La permission « exacte » a été refusée : seuls les réglages peuvent la donner.
  final bool needsSettings;

  @override
  String toString() => message;
}

/// Relève la position précise du téléphone (GPS). Lève [LocateException] ou
/// [ImprecisePositionException] ; jamais de repli sur une ancienne position :
/// elle pourrait avoir été prise ailleurs qu'au salon.
Future<SalonSpot> locateSalon() async {
  if (!await Geolocator.isLocationServiceEnabled()) throw const LocateException(LocateFailure.serviceOff);
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
  if (perm == LocationPermission.deniedForever) throw const LocateException(LocateFailure.deniedForever);
  if (perm == LocationPermission.denied || perm == LocationPermission.unableToDetermine) {
    throw const LocateException(LocateFailure.denied);
  }
  // Android 12+ / iOS 14+ : la cliente qu'elle était a pu n'accorder que la position
  // approximative. On redemande : Android propose alors de passer en « exacte ».
  if (await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.reduced) {
    await Geolocator.requestPermission();
  }
  if (await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.reduced) {
    throw const ImprecisePositionException(
      'GlowUp n\'a accès qu\'à votre position approximative. '
      'Autorisez la « position exacte » dans les réglages du téléphone pour placer votre salon.',
      needsSettings: true,
    );
  }
  final Position p;
  try {
    p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: AppDurations.locateSalon),
    );
  } catch (_) {
    throw const LocateException(LocateFailure.unavailable);
  }
  final problem = precisionProblem(p.accuracy);
  if (problem != null) throw ImprecisePositionException(problem);
  return SalonSpot(p.latitude, p.longitude, accuracyM: p.accuracy);
}
