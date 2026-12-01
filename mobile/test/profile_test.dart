import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/api/models.dart';
import 'package:glowup/features/profile/profile_plus.dart';

/// Profil haut de gamme (docs/CONCEPTION.md §20).
void main() {
  AppUser user([Map<String, dynamic> extra = const {}]) =>
      AppUser.fromJson({'id': 1, 'name': 'Ama Mensah', 'phone': '+22890000001', 'role': 'client', ...extra});

  test('AppUser lit les préférences, le profil beauté et le mobile money', () {
    final u = user({
      'photo': 'https://x/a.jpg',
      'photo_thumb': 'https://x/t.jpg',
      'notification_prefs': {'bookings': true, 'messages': false},
      'beauty_profile': {'hair_type': 'crépus', 'sensitivities': 'Henné'},
      'share_beauty_profile': true,
      'payment_provider': 'flooz',
      'payment_phone': '+22896000001',
    });
    expect((u.photoThumb, u.wants('messages'), u.wants('orders')), ('https://x/t.jpg', false, true));
    expect((u.beautyProfile['hair_type'], u.shareBeautyProfile), ('crépus', true));
    expect((u.paymentProvider, u.paymentPhone), ('flooz', '+22896000001'));
    // Le cache du téléphone garde tout (aller-retour JSON).
    final again = AppUser.fromJson(u.toJson());
    expect((again.wants('messages'), again.paymentPhone), (false, '+22896000001'));
    expect(again.beautyProfile, equals(u.beautyProfile));
  });

  test('profil beauté vide renvoyé par l\'API comme objet vide', () {
    expect(user({'beauty_profile': <String, dynamic>{}}).beautyProfile, isEmpty);
  });

  test('complétion du profil : vraies étapes, la prochaine en premier', () {
    final empty = profileCompletion(user());
    expect((empty.done, empty.total, empty.next!.path), (0, 4, '/profile/photo'));
    final full = profileCompletion(user({
      'photo': 'p',
      'email': 'a@b.tg',
      'beauty_profile': {'hair_type': 'crépus'},
      'payment_phone': '+22890000001',
    }));
    expect((full.done, full.next), (4, null));
    expect(profileCompletion(user({'photo': 'p'})).next!.path, '/profile/beauty');
  });

  test('résumé des notifications', () {
    expect(notificationSummary(user()), 'Toutes activées');
    expect(notificationSummary(user({'notification_prefs': {'messages': false}})), 'Messages : coupées');
    expect(notificationSummary(user({'notification_prefs': {'messages': false, 'orders': false}})), '2 catégories coupées');
  });

  test('solidité du mot de passe', () {
    expect(passwordStrength(''), 0);
    expect(passwordStrength('abc'), 1);
    expect(passwordStrength('abcdefgh'), 1);
    expect(passwordStrength('abcdefg1'), 2);
    expect(passwordStrength('abcdefgh1234!'), 4);
  });

  test('verrouillage : redemandé après une minute en arrière-plan seulement', () {
    final now = DateTime(2026, 12, 1, 10);
    expect(shouldRelock(enabled: true, pausedAt: now.subtract(const Duration(seconds: 30)), now: now), isFalse);
    expect(shouldRelock(enabled: true, pausedAt: now.subtract(const Duration(minutes: 2)), now: now), isTrue);
    expect(shouldRelock(enabled: false, pausedAt: now.subtract(const Duration(minutes: 2)), now: now), isFalse);
    expect(shouldRelock(enabled: true, pausedAt: null, now: now), isFalse);
  });

  test('adresse enregistrée', () {
    final a = SavedAddress.fromJson({'id': 3, 'label': 'Maison', 'address': 'Bè Kpota, portail bleu', 'lat': 6.13, 'lng': 1.24});
    expect((a.label, a.hasPosition), ('Maison', true));
    expect(SavedAddress.fromJson({'id': 4, 'label': 'Bureau', 'address': 'Tokoin', 'lat': null, 'lng': null}).hasPosition, isFalse);
  });
}
