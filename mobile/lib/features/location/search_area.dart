import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/motion/motion.dart';

/// Zone de recherche choisie par la cliente (CONCEPTION §13) :
/// « autour de moi » (position arrondie) ou une ville du référentiel.
sealed class SearchArea {
  const SearchArea();

  Map<String, dynamic> toJson();

  static SearchArea? fromJson(Map<String, dynamic> j) => switch (j['mode']) {
    'near' when j['lat'] is num && j['lng'] is num => AreaNear(
      (j['lat'] as num).toDouble(),
      (j['lng'] as num).toDouble(),
    ),
    'city' when j['slug'] is String && j['name'] is String => AreaCity(
      j['name'] as String,
      j['slug'] as String,
      center: j['lat'] is num && j['lng'] is num ? ((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()) : null,
    ),
    _ => null,
  };
}

class AreaNear extends SearchArea {
  /// L1 : la position est arrondie à 2 décimales (~1 km) dès sa création.
  AreaNear(double lat, double lng) : lat = roundCoord(lat), lng = roundCoord(lng);

  final double lat;
  final double lng;

  @override
  Map<String, dynamic> toJson() => {'mode': 'near', 'lat': lat, 'lng': lng};

  @override
  bool operator ==(Object other) => other is AreaNear && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

class AreaCity extends SearchArea {
  const AreaCity(this.name, this.slug, {this.center});

  /// Ville du référentiel. Sans salon (`salonsCount == 0`), on cherche autour de
  /// son centre : la cliente voit les salons les plus proches plutôt qu'une liste vide (L3).
  factory AreaCity.of(City c) => AreaCity(
    c.name,
    c.slug,
    center: c.salonsCount == 0 && c.latitude != null && c.longitude != null ? (c.latitude!, c.longitude!) : null,
  );

  final String name;
  final String slug;

  /// Renseigné seulement pour une ville sans salon.
  final (double, double)? center;

  @override
  Map<String, dynamic> toJson() => {
    'mode': 'city',
    'name': name,
    'slug': slug,
    if (center != null) ...{'lat': center!.$1, 'lng': center!.$2},
  };

  @override
  bool operator ==(Object other) => other is AreaCity && other.slug == slug;

  @override
  int get hashCode => slug.hashCode;
}

/// ~1 km de précision : assez pour trier les salons, pas assez pour situer un domicile.
double roundCoord(double v) => (v * 100).roundToDouble() / 100;

/// Pourquoi la position n'a pas pu être lue (L2) : jamais bloquant, on propose les villes.
enum LocateFailure { serviceOff, denied, deniedForever, unavailable }

class LocateException implements Exception {
  const LocateException(this.reason);

  final LocateFailure reason;

  @override
  String toString() => switch (reason) {
    LocateFailure.serviceOff => 'La localisation est désactivée sur votre téléphone.',
    LocateFailure.denied => 'Vous n\'avez pas autorisé la localisation.',
    LocateFailure.deniedForever => 'La localisation est bloquée pour GlowUp dans les réglages du téléphone.',
    LocateFailure.unavailable => 'Impossible de trouver votre position pour le moment.',
  };
}

class SearchAreaStore {
  const SearchAreaStore(this._storage);

  static const _key = 'search_area';
  final FlutterSecureStorage _storage;

  Future<SearchArea?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return SearchArea.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  Future<void> write(SearchArea area) => _storage.write(key: _key, value: jsonEncode(area.toJson()));

  /// La question « Où cherchez-vous ? » a déjà été posée (choix fait ou « Plus tard »).
  static const _askedKey = 'search_area_asked';
  Future<bool> wasAsked() async => await _storage.read(key: _askedKey) == '1' || await read() != null;
  Future<void> markAsked() => _storage.write(key: _askedKey, value: '1');
}

final searchAreaStoreProvider = Provider<SearchAreaStore>((_) => const SearchAreaStore(FlutterSecureStorage()));

/// Lit la position du téléphone (approximative). [ask] : demander la permission si besoin.
Future<AreaNear> locate({bool ask = true}) async {
  if (!await Geolocator.isLocationServiceEnabled()) throw const LocateException(LocateFailure.serviceOff);
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied && ask) perm = await Geolocator.requestPermission();
  if (perm == LocationPermission.deniedForever) throw const LocateException(LocateFailure.deniedForever);
  if (perm == LocationPermission.denied || perm == LocationPermission.unableToDetermine) {
    throw const LocateException(LocateFailure.denied);
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      // « Équilibrée » : Wi-Fi/réseau, sinon GPS. La permission « approximative »
      // et l'arrondi à 2 décimales garantissent la discrétion (L1).
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: AppDurations.locate),
    );
    return AreaNear(p.latitude, p.longitude);
  } catch (_) {
    final last = await Geolocator.getLastKnownPosition();
    if (last == null) throw const LocateException(LocateFailure.unavailable);
    return AreaNear(last.latitude, last.longitude);
  }
}

/// Zone courante. `null` tant que la cliente n'a rien choisi (écran de choix).
class SearchAreaController extends AsyncNotifier<SearchArea?> {
  @override
  Future<SearchArea?> build() async {
    final saved = await ref.read(searchAreaStoreProvider).read().catchError((_) => null);
    // Elle a bougé depuis ? On rafraîchit sans redemander la permission.
    if (saved is AreaNear) Future(_refreshSilently);
    return saved;
  }

  Future<void> choose(SearchArea area) async {
    state = AsyncData(area);
    await ref.read(searchAreaStoreProvider).write(area).catchError((_) {});
  }

  /// « Autour de moi » : demande la permission ; lève [LocateException] sinon.
  Future<void> useMyPosition() async => choose(await locate());

  Future<void> _refreshSilently() async {
    try {
      final here = await locate(ask: false);
      if (state.valueOrNull is AreaNear && state.valueOrNull != here) await choose(here);
    } catch (_) {
      // Position indisponible : on garde la dernière connue.
    }
  }
}

final searchAreaProvider = AsyncNotifierProvider<SearchAreaController, SearchArea?>(SearchAreaController.new);

/// Villes qui ont des salons (les plus fournies d'abord) ; `all` : tout le référentiel.
final citiesProvider = FutureProvider.family<List<City>, bool>((ref, all) async {
  try {
    final res = await ref.watch(dioProvider).get('/cities', queryParameters: {if (all) 'all': 1});
    return [for (final c in res.data['data'] as List) City.fromJson((c as Map).cast<String, dynamic>())];
  } catch (e) {
    throw ApiException.from(e);
  }
});
