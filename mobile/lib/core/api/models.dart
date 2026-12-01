/// Modèles de l'API GlowUp (lecture seule, construits depuis le JSON).
library;

import 'package:intl/intl.dart';

/// Délai d'annulation gratuite (CONCEPTION Q4, `glowup.free_cancellation_hours`).
const Duration kFreeCancellation = Duration(hours: 24);

/// Message d'annulation à montrer avant de payer : jamais de promesse intenable.
String cancellationNote(DateTime startsAt, DateTime now) => startsAt.difference(now) > kFreeCancellation
    ? "Annulation gratuite jusqu'à 24 h avant le rendez-vous."
    : "Rendez-vous dans moins de 24 h : il ne pourra plus être annulé dans l'appli. En cas d'empêchement, appelez le salon.";

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _double(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    required this.role,
    this.photo,
    this.photoThumb,
    this.notificationPrefs = const {},
    this.beautyProfile = const {},
    this.shareBeautyProfile = false,
    this.paymentProvider,
    this.paymentPhone,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String role;
  final String? photo;
  final String? photoThumb;

  /// Notifications par catégorie (`bookings`, `messages`, `orders`, `reviews`), CONCEPTION §20.
  final Map<String, bool> notificationPrefs;

  /// Profil beauté (type de cheveux, longueur, sensibilités, préférences).
  final Map<String, String> beautyProfile;

  /// Partagé avec le salon de chaque rendez-vous (H7) ?
  final bool shareBeautyProfile;

  /// Mobile money par défaut : `tmoney` ou `flooz`, et son numéro.
  final String? paymentProvider;
  final String? paymentPhone;

  bool get isSalon => role == 'salon';
  String get firstName => name.split(' ').first;

  /// Catégorie activée (tout est activé tant que rien n'est réglé).
  bool wants(String category) => notificationPrefs[category] ?? true;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
    id: _int(j['id']),
    name: '${j['name'] ?? ''}',
    email: j['email'] as String?,
    phone: j['phone'] as String?,
    role: '${j['role'] ?? 'client'}',
    photo: j['photo'] as String?,
    photoThumb: j['photo_thumb'] as String?,
    notificationPrefs: {
      for (final e in ((j['notification_prefs'] as Map?) ?? const {}).entries) '${e.key}': e.value == true,
    },
    beautyProfile: {
      for (final e in ((j['beauty_profile'] as Map?) ?? const {}).entries)
        if (e.value != null) '${e.key}': '${e.value}',
    },
    shareBeautyProfile: j['share_beauty_profile'] == true,
    paymentProvider: j['payment_provider'] as String?,
    paymentPhone: j['payment_phone'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': ?email,
    'phone': ?phone,
    'role': role,
    'photo': ?photo,
    'photo_thumb': ?photoThumb,
    'notification_prefs': notificationPrefs,
    'beauty_profile': beautyProfile,
    'share_beauty_profile': shareBeautyProfile,
    'payment_provider': ?paymentProvider,
    'payment_phone': ?paymentPhone,
  };
}

class Category {
  const Category({required this.id, required this.name, required this.slug, this.icon});

  final int id;
  final String name;
  final String slug;
  final String? icon;

  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: _int(j['id']), name: '${j['name']}', slug: '${j['slug']}', icon: j['icon'] as String?);
}

class SalonSummary {
  const SalonSummary({
    required this.id,
    required this.slug,
    required this.name,
    required this.type,
    required this.city,
    this.district,
    this.cover,
    this.coverThumb,
    required this.ratingAvg,
    required this.ratingCount,
    this.priceFrom,
    this.distanceKm,
    this.latitude,
    this.longitude,
    this.locationExact = false,
  });

  final int id;
  final String slug;
  final String name;
  final String type;
  final String city;

  /// Centre de la ville tant que [locationExact] est faux (CONCEPTION §13, L8).
  final double? latitude;
  final double? longitude;
  final bool locationExact;
  final String? district;
  final String? cover;

  /// Vignette légère (~640 px) pour les listes (U3) ; à défaut, [cover].
  final String? coverThumb;
  String? get listImage => coverThumb ?? cover;
  final double ratingAvg;
  final int ratingCount;
  final int? priceFrom;
  final double? distanceKm;

  /// « Institut », « Barbier »… pour les eyebrows.
  String get typeLabel => switch (type) {
    'coiffure' => 'Coiffure',
    'institut' => 'Institut',
    'barbier' => 'Barbier',
    'independant' => 'Indépendant',
    _ => type,
  };

  String get place => [if (district != null && district!.isNotEmpty) district, city].join(', ');

  factory SalonSummary.fromJson(Map<String, dynamic> j) => SalonSummary(
    id: _int(j['id']),
    slug: '${j['slug']}',
    name: '${j['name']}',
    type: '${j['type']}',
    city: '${j['city'] ?? ''}',
    district: j['district'] as String?,
    cover: j['cover'] as String?,
    coverThumb: j['cover_thumb'] as String?,
    ratingAvg: _double(j['rating_avg']),
    ratingCount: _int(j['rating_count']),
    priceFrom: j['price_from'] == null ? null : _int(j['price_from']),
    distanceKm: j['distance_km'] == null ? null : _double(j['distance_km']),
    latitude: j['latitude'] == null ? null : _double(j['latitude']),
    longitude: j['longitude'] == null ? null : _double(j['longitude']),
    locationExact: j['location_exact'] == true,
  );
}

class ServiceItem {
  const ServiceItem({
    required this.id,
    required this.name,
    this.description,
    required this.price,
    required this.durationMin,
    this.categoryName,
  });

  final int id;
  final String name;
  final String? description;
  final int price;
  final int durationMin;
  final String? categoryName;

  /// « 1 h 30 », « 45 min ».
  String get durationLabel {
    final h = durationMin ~/ 60;
    final m = durationMin % 60;
    if (h == 0) return '$m min';
    return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
  }

  factory ServiceItem.fromJson(Map<String, dynamic> j) => ServiceItem(
    id: _int(j['id']),
    name: '${j['name']}',
    description: j['description'] as String?,
    price: _int(j['price']),
    durationMin: _int(j['duration_min']),
    categoryName: (j['category'] as Map?)?['name'] as String?,
  );
}

class OpeningHours {
  const OpeningHours({required this.weekday, required this.opensAt, required this.closesAt});

  final int weekday;
  final String opensAt;
  final String closesAt;

  factory OpeningHours.fromJson(Map<String, dynamic> j) =>
      OpeningHours(weekday: _int(j['weekday']), opensAt: '${j['opens_at']}', closesAt: '${j['closes_at']}');
}

class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.rating,
    this.comment,
    this.author,
    this.reply,
    this.service,
    this.createdAt,
  });

  final int id;
  final int rating;
  final String? comment;

  /// Prénom + initiale (« Ama M. »), jamais le nom complet.
  final String? author;

  /// Réponse publique du salon.
  final String? reply;
  final String? service;
  final DateTime? createdAt;

  factory ReviewItem.fromJson(Map<String, dynamic> j) => ReviewItem(
    id: _int(j['id']),
    rating: _int(j['rating']),
    comment: j['comment'] as String?,
    author: j['author'] as String?,
    reply: j['reply'] as String?,
    service: j['service'] as String?,
    createdAt: j['created_at'] == null ? null : DateTime.parse('${j['created_at']}'),
  );
}

class SalonDetail {
  const SalonDetail({
    required this.summary,
    this.description,
    this.phone,
    this.address,
    required this.photos,
    this.photoThumbs = const [],
    required this.hours,
    required this.services,
    required this.reviews,
    this.isFavorite = false,
    this.productsCount = 0,
    this.responseMinutes,
  });

  final bool isFavorite;

  /// Délai de réponse habituel du salon dans la messagerie (§20) ; null avant 3 réponses.
  final int? responseMinutes;

  /// Articles en vente dans la boutique du salon (CONCEPTION §18).
  final int productsCount;
  final SalonSummary summary;
  final String? description;
  final String? phone;
  final String? address;
  final List<String> photos;

  /// Vignettes des photos, dans le même ordre (galerie de la fiche).
  final List<String> photoThumbs;
  final List<OpeningHours> hours;
  final List<ServiceItem> services;
  final List<ReviewItem> reviews;

  factory SalonDetail.fromJson(Map<String, dynamic> j) => SalonDetail(
    summary: SalonSummary.fromJson(j),
    isFavorite: j['is_favorite'] == true,
    productsCount: _int(j['products_count']),
    responseMinutes: (j['response_minutes'] as num?)?.toInt(),
    description: j['description'] as String?,
    phone: j['phone'] as String?,
    address: j['address'] as String?,
    photos: [for (final p in (j['photos'] as List? ?? const [])) '$p'],
    photoThumbs: [for (final p in (j['photo_thumbs'] as List? ?? const [])) '$p'],
    hours: [
      for (final h in (j['opening_hours'] as List? ?? const [])) OpeningHours.fromJson(h as Map<String, dynamic>),
    ],
    services: [for (final s in (j['services'] as List? ?? const [])) ServiceItem.fromJson(s as Map<String, dynamic>)],
    reviews: [for (final r in (j['reviews'] as List? ?? const [])) ReviewItem.fromJson(r as Map<String, dynamic>)],
  );
}

class PaymentInfo {
  const PaymentInfo({
    required this.id,
    required this.status,
    required this.amount,
    this.method,
    this.instructions,
    required this.isDemo,
  });

  final int id;
  final String status; // pending | succeeded | failed
  final int amount;
  final String? method;
  final String? instructions;
  final bool isDemo;

  factory PaymentInfo.fromJson(Map<String, dynamic> j) => PaymentInfo(
    id: _int(j['id']),
    status: '${j['status']}',
    amount: _int(j['amount']),
    method: j['method'] as String?,
    instructions: j['instructions'] as String?,
    isDemo: j['is_demo'] == true,
  );
}

class Booking {
  const Booking({
    required this.reference,
    required this.status,
    required this.paymentStatus,
    required this.price,
    required this.startsAt,
    required this.endsAt,
    this.expiresAt,
    required this.canCancel,
    this.canReview = false,
    this.myRating,
    this.myComment,
    required this.salonSlug,
    required this.salonName,
    required this.salonPlace,
    this.salonCover,
    this.salonPhone,
    this.salonAddress,
    required this.serviceName,
    required this.durationMin,
    this.serviceId,
    this.note,
    this.payment,
  });

  final String reference;
  final String status; // pending_payment | confirmed | completed | cancelled | no_show | expired
  final String paymentStatus; // unpaid | paid | refund_due | refunded
  final int price;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? expiresAt;
  final bool canCancel;

  /// RDV honoré, pas encore noté, dans les 30 jours.
  final bool canReview;
  final int? myRating;
  final String? myComment;
  final String salonSlug;
  final String salonName;
  final String salonPlace;
  final String? salonCover;
  final String? salonPhone;
  final String? salonAddress;
  final String serviceName;
  final int durationMin;
  final int? serviceId;

  /// Note laissée au salon à la réservation.
  final String? note;
  final PaymentInfo? payment;

  /// « Reprendre ce rendez-vous » : même salon, même prestation, nouveau créneau.
  bool get canRebook => !isUpcoming && serviceId != null && salonSlug.isNotEmpty && status != 'pending_payment';
  String get rebookPath => '/salon/$salonSlug?service=$serviceId';

  bool get isUpcoming => endsAt.isAfter(DateTime.now()) && (status == 'confirmed' || status == 'pending_payment');

  /// Libellé client du statut.
  String get statusLabel => switch (status) {
    'pending_payment' => 'À payer',
    'confirmed' => 'Confirmé',
    'completed' => 'Terminé',
    'cancelled' => 'Annulé',
    'no_show' => 'Absent',
    'expired' => 'Expiré',
    _ => status,
  };

  factory Booking.fromJson(Map<String, dynamic> j) {
    final salon = (j['salon'] as Map?)?.cast<String, dynamic>() ?? const {};
    final service = (j['service'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Booking(
      reference: '${j['reference']}',
      status: '${j['status']}',
      paymentStatus: '${j['payment_status']}',
      price: _int(j['price']),
      startsAt: DateTime.parse('${j['starts_at']}'),
      endsAt: DateTime.parse('${j['ends_at']}'),
      expiresAt: j['expires_at'] == null ? null : DateTime.parse('${j['expires_at']}'),
      canCancel: j['can_cancel'] == true,
      canReview: j['can_review'] == true,
      myRating: j['review'] == null ? null : _int((j['review'] as Map)['rating']),
      myComment: j['review'] == null ? null : (j['review'] as Map)['comment'] as String?,
      salonSlug: '${salon['slug'] ?? ''}',
      salonName: '${salon['name'] ?? ''}',
      salonPlace: [salon['district'], salon['city']].whereType<String>().where((s) => s.isNotEmpty).join(', '),
      salonCover: salon['cover'] as String?,
      salonPhone: salon['phone'] as String?,
      salonAddress: salon['address'] as String?,
      serviceId: service['id'] == null ? null : _int(service['id']),
      note: j['note'] as String?,
      serviceName: '${service['name'] ?? ''}',
      durationMin: _int(service['duration_min']),
      payment: j['payment'] == null ? null : PaymentInfo.fromJson((j['payment'] as Map).cast<String, dynamic>()),
    );
  }
}

class Slot {
  const Slot({required this.time, required this.startsAt});

  final String time;
  final DateTime startsAt;

  factory Slot.fromJson(Map<String, dynamic> j) =>
      Slot(time: '${j['time']}', startsAt: DateTime.parse('${j['starts_at']}'));
}

/// Prochains créneaux libres d'un salon, pour sa prestation la plus courte (§15).
class NextSlots {
  const NextSlots({
    required this.serviceId,
    required this.serviceName,
    required this.durationMin,
    this.date,
    this.slots = const [],
  });

  final int serviceId;
  final String serviceName;
  final int durationMin;

  /// Jour local des créneaux ; `null` si rien de libre sur 14 jours.
  final DateTime? date;
  final List<Slot> slots;

  factory NextSlots.fromJson(Map<String, dynamic> j) {
    final s = (j['service'] as Map).cast<String, dynamic>();
    final d = j['date'] == null ? null : DateTime.parse('${j['date']}');
    return NextSlots(
      serviceId: _int(s['id']),
      serviceName: '${s['name']}',
      durationMin: _int(s['duration_min']),
      date: d == null ? null : DateTime(d.year, d.month, d.day),
      slots: [for (final x in (j['slots'] as List? ?? const [])) Slot.fromJson((x as Map).cast<String, dynamic>())],
    );
  }

  String dayLabel(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final diff = date!.difference(today).inDays;
    if (diff == 0) return "Aujourd'hui";
    if (diff == 1) return 'Demain';
    final label = DateFormat('EEEE d MMM', 'fr').format(date!);
    return label[0].toUpperCase() + label.substring(1);
  }
}

/// Ville du référentiel (CONCEPTION §13). `salonsCount` : salons visibles.
class City {
  const City({
    required this.name,
    required this.slug,
    this.region,
    this.latitude,
    this.longitude,
    this.salonsCount = 0,
  });

  final String name;
  final String slug;
  final String? region;
  final double? latitude;
  final double? longitude;
  final int salonsCount;

  factory City.fromJson(Map<String, dynamic> j) => City(
    name: '${j['name']}',
    slug: '${j['slug']}',
    region: j['region'] as String?,
    latitude: j['latitude'] == null ? null : _double(j['latitude']),
    longitude: j['longitude'] == null ? null : _double(j['longitude']),
    salonsCount: _int(j['salons_count']),
  );
}

/// Résultat d'une recherche de salons. En mode « autour de moi » : rayon
/// réellement utilisé (élargi s'il n'y avait rien tout près) et ville la plus proche.
class SalonResults {
  const SalonResults(this.items, {this.radiusKm, this.expanded = false, this.nearestCity});

  final List<SalonSummary> items;
  final double? radiusKm;
  final bool expanded;
  final String? nearestCity;

  bool get isEmpty => items.isEmpty;

  factory SalonResults.fromJson(Map<String, dynamic> j) {
    final meta = (j['meta'] as Map?)?.cast<String, dynamic>() ?? const {};
    final city = (meta['city'] as Map?)?.cast<String, dynamic>();
    return SalonResults(
      [for (final s in j['data'] as List) SalonSummary.fromJson((s as Map).cast<String, dynamic>())],
      radiusKm: meta['radius_km'] == null ? null : _double(meta['radius_km']),
      expanded: meta['expanded'] == true,
      nearestCity: city?['name'] as String?,
    );
  }
}
