import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';

/// Profil haut de gamme (CONCEPTION §20) : adresses, aide, verrouillage de l'appli.

/// Catégories de notifications réglables, dans l'ordre d'affichage.
const notificationCategories = <(String, String, String)>[
  ('bookings', 'Rendez-vous', 'Confirmation, rappel de la veille, annulation'),
  ('messages', 'Messages', 'Nouveau message d\'un salon'),
  ('orders', 'Commandes', 'Commande confirmée, prête, livrée'),
  ('reviews', 'Avis', 'Demande d\'avis après un rendez-vous, réponse du salon'),
];

/// Champs du profil beauté (clé API, libellé, exemple).
const beautyFields = <(String, String, String)>[
  ('hair_type', 'Type de cheveux', 'Crépus, frisés, défrisés, locks…'),
  ('hair_length', 'Longueur', 'Courts, mi-longs, longs'),
  ('sensitivities', 'Sensibilités, allergies', 'Cuir chevelu sensible, allergie au henné…'),
  ('preferences', 'Préférences', 'Tresses pas trop serrées, produits naturels…'),
];

class SavedAddress {
  const SavedAddress({required this.id, required this.label, required this.address, this.lat, this.lng});

  final int id;
  final String label;
  final String address;
  final double? lat;
  final double? lng;

  bool get hasPosition => lat != null && lng != null;

  factory SavedAddress.fromJson(Map<String, dynamic> j) => SavedAddress(
    id: (j['id'] as num).toInt(),
    label: '${j['label']}',
    address: '${j['address']}',
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
  );
}

class ProfileRepository {
  const ProfileRepository(this._ref);

  final Ref _ref;

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<List<SavedAddress>> addresses() => _call(() async {
    final res = await _ref.read(dioProvider).get('/me/addresses');
    return [for (final a in res.data['data'] as List) SavedAddress.fromJson((a as Map).cast<String, dynamic>())];
  });

  Future<SavedAddress> saveAddress({
    int? id,
    required String label,
    required String address,
    double? lat,
    double? lng,
  }) => _call(() async {
    final body = {'label': label.trim(), 'address': address.trim(), 'lat': lat, 'lng': lng};
    final res = id == null
        ? await _ref.read(dioProvider).post('/me/addresses', data: body)
        : await _ref.read(dioProvider).patch('/me/addresses/$id', data: body);
    return SavedAddress.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<void> deleteAddress(int id) => _call(() => _ref.read(dioProvider).delete('/me/addresses/$id'));

  /// Contacts de l'équipe (vides tant qu'ils ne sont pas configurés côté serveur).
  Future<({String? whatsapp, String? email})> appConfig() => _call(() async {
    final res = await _ref.read(dioProvider).get('/app-config');
    final d = (res.data['data'] as Map).cast<String, dynamic>();
    return (whatsapp: d['support_whatsapp'] as String?, email: d['support_email'] as String?);
  });
}

final profileRepositoryProvider = Provider<ProfileRepository>(ProfileRepository.new);

final savedAddressesProvider = FutureProvider.autoDispose<List<SavedAddress>>(
  (ref) => ref.watch(profileRepositoryProvider).addresses(),
);

final appConfigProvider = FutureProvider<({String? whatsapp, String? email})>(
  (ref) => ref.watch(profileRepositoryProvider).appConfig(),
);

/// Questions fréquentes : uniquement les règles réelles de GlowUp (CONCEPTION).
const faq = <(String, String)>[
  (
    'Comment réserver00a0?',
    'Choisissez un salon, une prestation puis un créneau libre. Le créneau vous est gardé 15 minutes le temps de payer en T-Money ou Flooz.',
  ),
  (
    'Puis-je annuler un rendez-vous00a0?',
    "Oui, gratuitement jusqu'à 24 h avant. Si vous aviez payé, GlowUp vous rembourse. Moins de 24 h avant, appelez directement le salon.",
  ),
  ('Et si le salon annule ?', 'Vous êtes prévenue tout de suite et, si vous aviez payé, GlowUp vous rembourse.'),
  (
    'Les salons sont-ils vérifiés00a0?',
    "Oui : l'équipe GlowUp valide chaque salon (photos, prestations, prix, horaires) avant qu'il soit visible.",
  ),
  (
    'Comment fonctionne la boutique00a0?',
    "Vous commandez les articles d'un salon, puis vous les retirez sur place ou vous vous faites livrer en envoyant votre position. Vous payez au retrait, ou dans l'appli une fois la commande confirmée par le salon.",
  ),
  (
    'Qui voit mon profil beauté00a0?',
    "Personne, sauf si vous activez le partage : alors seuls les salons où vous avez rendez-vous le voient, dans leur agenda. Il n'apparaît jamais dans une notification.",
  ),
  (
    'Un message me dérange, que faire00a0?',
    "Appui long sur le message, puis « Signaler » : l'équipe GlowUp l'examine. L'autre personne n'est pas prévenue.",
  ),
];

/// Verrouillage de l'appli par empreinte, visage ou code de l'appareil (§20, H11).
/// Réglage propre au téléphone ; jamais de mot de passe GlowUp stocké.
class AppLockController extends Notifier<bool> {
  static const _key = 'app_lock';
  final _storage = const FlutterSecureStorage();
  final _auth = LocalAuthentication();

  @override
  bool build() {
    Future(() async {
      try {
        if (await _storage.read(key: _key) == '1') state = true;
      } catch (_) {
        // Stockage illisible : pas de verrouillage.
      }
    });
    return false;
  }

  /// L'appareil a-t-il un verrouillage (empreinte, visage ou code) ?
  Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Demande l'empreinte / le visage (repli sur le code de l'appareil, H11).
  Future<bool> unlock({String reason = 'Déverrouillez GlowUp'}) async {
    try {
      return await _auth.authenticate(localizedReason: reason);
    } catch (_) {
      return false;
    }
  }

  /// Activer demande une première vérification : on ne verrouille pas quelqu'un dehors.
  Future<bool> set(bool on) async {
    if (on && !await unlock(reason: 'Confirmez pour activer le verrouillage')) return false;
    state = on;
    try {
      await _storage.write(key: _key, value: on ? '1' : '0');
    } catch (_) {
      // Le réglage vaut pour cette session.
    }
    return true;
  }
}

final appLockProvider = NotifierProvider<AppLockController, bool>(AppLockController.new);

/// Après combien de temps en arrière-plan l'appli redemande le déverrouillage.
const kAppLockGrace = Duration(seconds: 60);

/// Faut-il redemander le déverrouillage en revenant au premier plan ?
bool shouldRelock({required bool enabled, required DateTime? pausedAt, required DateTime now}) =>
    enabled && pausedAt != null && now.difference(pausedAt) >= kAppLockGrace;

/// Étape du profil à compléter (libellé, écran à ouvrir).
typedef ProfileStep = ({String label, String path});

/// Complétion du profil cliente : uniquement des éléments réels et utiles.
class ProfileCompletion {
  const ProfileCompletion({required this.done, required this.total, this.next});

  final int done;
  final int total;

  /// Prochaine étape conseillée ; null quand tout est complet.
  final ProfileStep? next;
}

ProfileCompletion profileCompletion(AppUser user) {
  final steps = <(bool, ProfileStep)>[
    (user.photo != null, (label: 'Ajoutez une photo : les salons vous reconnaissent.', path: '/profile/photo')),
    (user.beautyProfile.isNotEmpty, (label: 'Décrivez vos cheveux et vos préférences.', path: '/profile/beauty')),
    (user.paymentPhone != null, (label: 'Enregistrez votre numéro mobile money.', path: '/profile/payment')),
    (user.email != null, (label: 'Ajoutez un e-mail pour recevoir vos confirmations.', path: '/profile/edit')),
  ];
  final missing = steps.where((s) => !s.$1).toList();
  return ProfileCompletion(
    done: steps.length - missing.length,
    total: steps.length,
    next: missing.isEmpty ? null : missing.first.$2,
  );
}

/// « Toutes activées », « Messages coupés », « 2 catégories coupées ».
String notificationSummary(AppUser user) {
  final off = [
    for (final (key, label, _) in notificationCategories)
      if (!user.wants(key)) label,
  ];
  if (off.isEmpty) return 'Toutes activées';
  if (off.length == 1) return '${off.first} : coupées';
  return '${off.length} catégories coupées';
}

/// Solidité d'un mot de passe, de 0 (vide) à 4 : longueur, lettres, chiffres, symboles.
int passwordStrength(String p) {
  if (p.isEmpty) return 0;
  var score = 0;
  if (p.length >= 8) score++;
  if (p.length >= 12) score++;
  if (RegExp('[A-Za-z]').hasMatch(p) && RegExp('[0-9]').hasMatch(p)) score++;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
  return score.clamp(1, 4);
}
