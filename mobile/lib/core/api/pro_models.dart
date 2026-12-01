/// Modèles de l'espace salon (API `/pro/*`).
library;

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double? _double(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
String? _str(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? [for (final e in v) (e as Map).cast<String, dynamic>()] : const [];

const salonTypes = {'coiffure': 'Coiffure', 'institut': 'Institut', 'barbier': 'Barbier', 'independant': 'Indépendant'};

const weekdayNames = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

class ProService {
  const ProService({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMin,
    required this.isActive,
    this.description,
    this.categoryId,
  });

  final int id;
  final String name;
  final String? description;
  final int price;
  final int durationMin;
  final bool isActive;
  final int? categoryId;

  factory ProService.fromJson(Map<String, dynamic> j) => ProService(
    id: _int(j['id']),
    name: '${j['name'] ?? ''}',
    description: _str(j['description']),
    price: _int(j['price']),
    durationMin: _int(j['duration_min']),
    isActive: j['is_active'] == true || j['is_active'] == 1,
    categoryId: j['category_id'] == null ? null : _int(j['category_id']),
  );
}

/// Une plage d'ouverture (heure locale « HH:MM »).
class OpeningRange {
  const OpeningRange({required this.weekday, required this.opensAt, required this.closesAt});

  final int weekday; // 1 = lundi … 7 = dimanche
  final String opensAt;
  final String closesAt;

  OpeningRange copyWith({String? opensAt, String? closesAt}) =>
      OpeningRange(weekday: weekday, opensAt: opensAt ?? this.opensAt, closesAt: closesAt ?? this.closesAt);

  bool get isValid => closesAt.compareTo(opensAt) > 0;

  Map<String, dynamic> toJson() => {'weekday': weekday, 'opens_at': opensAt, 'closes_at': closesAt};

  factory OpeningRange.fromJson(Map<String, dynamic> j) =>
      OpeningRange(weekday: _int(j['weekday']), opensAt: '${j['opens_at']}', closesAt: '${j['closes_at']}');
}

class SalonClosure {
  const SalonClosure({required this.id, required this.date, this.reason});

  final int id;
  final DateTime date; // jour local, sans heure
  final String? reason;

  factory SalonClosure.fromJson(Map<String, dynamic> j) =>
      SalonClosure(id: _int(j['id']), date: DateTime.parse('${j['date']}'), reason: _str(j['reason']));
}

class SalonPhotoItem {
  const SalonPhotoItem({required this.id, required this.url});

  final int id;
  final String url;
}

/// Mon salon, vu par son propriétaire.
class ProSalon {
  const ProSalon({
    required this.id,
    required this.slug,
    required this.name,
    required this.type,
    required this.city,
    required this.seats,
    required this.status,
    this.description,
    this.phone,
    this.district,
    this.address,
    this.latitude,
    this.longitude,
    this.locationExact = false,
    this.rejectionReason,
    this.cover,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.photos = const [],
    this.hours = const [],
    this.closures = const [],
    this.services = const [],
  });

  final int id;
  final String slug;
  final String name;
  final String type;
  final String? description;
  final String? phone;
  final String city;
  final String? district;
  final String? address;
  final double? latitude;
  final double? longitude;

  /// Position relevée sur place ; sinon, les coordonnées sont le centre de la ville (L8).
  final bool locationExact;
  final int seats;
  final String status;
  final String? rejectionReason;
  final String? cover;
  final double ratingAvg;
  final int ratingCount;
  final List<SalonPhotoItem> photos;
  final List<OpeningRange> hours;
  final List<SalonClosure> closures;
  final List<ProService> services;

  bool get isApproved => status == 'approved';
  String get typeLabel => salonTypes[type] ?? type;

  String get statusLabel => switch (status) {
    'approved' => 'En ligne',
    'pending' => 'En cours de validation',
    'rejected' => 'Refusé',
    'suspended' => 'Suspendu',
    _ => status,
  };

  /// Étapes restantes pour une fiche attractive (affichées tant qu'il en manque).
  List<String> get missingSteps => [
    if (cover == null) 'Ajoutez une photo de couverture',
    if (services.where((s) => s.isActive).isEmpty) 'Ajoutez au moins une prestation',
    if (hours.isEmpty) 'Indiquez vos horaires',
    if (phone == null) 'Indiquez un téléphone',
  ];

  factory ProSalon.fromJson(Map<String, dynamic> j) => ProSalon(
    id: _int(j['id']),
    slug: '${j['slug']}',
    name: '${j['name'] ?? ''}',
    type: '${j['type'] ?? 'coiffure'}',
    description: _str(j['description']),
    phone: _str(j['phone']),
    city: '${j['city'] ?? ''}',
    district: _str(j['district']),
    address: _str(j['address']),
    latitude: _double(j['latitude']),
    longitude: _double(j['longitude']),
    locationExact: j['location_exact'] == true,
    seats: _int(j['seats']),
    status: '${j['status'] ?? 'pending'}',
    rejectionReason: _str(j['rejection_reason']),
    cover: _str(j['cover']),
    ratingAvg: _double(j['rating_avg']) ?? 0,
    ratingCount: _int(j['rating_count']),
    photos: [for (final p in _list(j['photos'])) SalonPhotoItem(id: _int(p['id']), url: '${p['url']}')],
    hours: [for (final h in _list(j['opening_hours'])) OpeningRange.fromJson(h)],
    closures: [for (final c in _list(j['closures'])) SalonClosure.fromJson(c)],
    services: [for (final s in _list(j['services'])) ProService.fromJson(s)],
  );
}

/// Rendez-vous vu par le salon (contact client inclus).
class ProBooking {
  const ProBooking({
    required this.reference,
    required this.status,
    required this.paymentStatus,
    required this.price,
    required this.startsAt,
    required this.endsAt,
    required this.clientName,
    this.clientPhone,
    required this.serviceName,
    this.cancelReason,
    this.cancelledBy,
    this.source = 'app',
    this.note,
    this.beautyProfile = const {},
  });

  /// Profil beauté de la cliente, seulement si elle a accepté de le partager (§20, H7).
  final Map<String, String> beautyProfile;

  /// Lignes lisibles du profil beauté (« Cheveux : crépus, mi-longs »…).
  List<String> get beautyLines => beautyProfileLines(beautyProfile);

  final String reference;
  final String status;
  final String paymentStatus;

  /// `app` (réservé et payé en ligne) ou `salon` (appel, client de passage).
  final String source;
  bool get addedBySalon => source == 'salon';

  /// Note laissée à la réservation (C7).
  final String? note;

  String get paymentLabel => switch (paymentStatus) {
    'on_site' => 'À régler au salon',
    'paid' => 'Payé en ligne',
    'refund_due' => 'Remboursement en cours',
    'refunded' => 'Remboursé',
    _ => 'Non payé',
  };
  final int price;
  final DateTime startsAt;
  final DateTime endsAt;
  final String clientName;
  final String? clientPhone;
  final String serviceName;
  final String? cancelReason;
  final String? cancelledBy;

  bool get isConfirmed => status == 'confirmed';
  bool hasStarted(DateTime now) => !startsAt.isAfter(now);

  /// Le salon peut clôturer (terminé / absent) une fois l'heure passée.
  bool canClose(DateTime now) => isConfirmed && hasStarted(now);

  /// Le salon peut annuler un RDV à venir.
  bool canCancel(DateTime now) => (isConfirmed || status == 'pending_payment') && !hasStarted(now);

  String get statusLabel => switch (status) {
    'confirmed' => 'Confirmé',
    'pending_payment' => 'Paiement en cours',
    'completed' => 'Terminé',
    'no_show' => 'Absent',
    'cancelled' => cancelledBy == 'salon' ? 'Annulé par vous' : 'Annulé par le client',
    _ => status,
  };

  factory ProBooking.fromJson(Map<String, dynamic> j) {
    final client = (j['client'] as Map?)?.cast<String, dynamic>() ?? const {};
    final service = (j['service'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ProBooking(
      reference: '${j['reference']}',
      status: '${j['status']}',
      paymentStatus: '${j['payment_status']}',
      price: _int(j['price']),
      startsAt: DateTime.parse('${j['starts_at']}'),
      endsAt: DateTime.parse('${j['ends_at']}'),
      clientName: '${client['name'] ?? 'Client'}',
      clientPhone: _str(client['phone']),
      serviceName: '${service['name'] ?? ''}',
      cancelReason: _str(j['cancel_reason']),
      cancelledBy: _str(j['cancelled_by']),
      source: '${j['source'] ?? 'app'}',
      note: _str(j['note']),
      beautyProfile: {
        for (final e in ((client['beauty_profile'] as Map?) ?? const {}).entries)
          if (e.value != null && '${e.value}'.trim().isNotEmpty) '${e.key}': '${e.value}',
      },
    );
  }
}

class StatsPeriod {
  const StatsPeriod({this.bookings = 0, this.revenue = 0, this.noShow = 0, this.cancelled = 0});

  final int bookings;
  final int revenue;
  final int noShow;
  final int cancelled;

  factory StatsPeriod.fromJson(Map<String, dynamic>? j) => j == null
      ? const StatsPeriod()
      : StatsPeriod(
          bookings: _int(j['bookings']),
          revenue: _int(j['revenue']),
          noShow: _int(j['no_show']),
          cancelled: _int(j['cancelled']),
        );
}

class TopService {
  const TopService({required this.name, required this.count, required this.revenue});

  final String name;
  final int count;
  final int revenue;
}

class ProStats {
  const ProStats({
    required this.today,
    required this.week,
    required this.month,
    this.topServices = const [],
    this.ratingAvg = 0,
    this.ratingCount = 0,
  });

  final StatsPeriod today;
  final StatsPeriod week;
  final StatsPeriod month;
  final List<TopService> topServices;
  final double ratingAvg;
  final int ratingCount;

  factory ProStats.fromJson(Map<String, dynamic> j) => ProStats(
    today: StatsPeriod.fromJson((j['today'] as Map?)?.cast<String, dynamic>()),
    week: StatsPeriod.fromJson((j['week'] as Map?)?.cast<String, dynamic>()),
    month: StatsPeriod.fromJson((j['month'] as Map?)?.cast<String, dynamic>()),
    topServices: [
      for (final t in _list(j['top_services']))
        TopService(name: '${t['name']}', count: _int(t['count']), revenue: _int(t['revenue'])),
    ],
    ratingAvg: _double(j['rating_avg']) ?? 0,
    ratingCount: _int(j['rating_count']),
  );
}

/// Profil beauté (§20) : libellés des champs, dans l'ordre d'affichage.
const beautyFieldLabels = {
  'hair_type': 'Type de cheveux',
  'hair_length': 'Longueur',
  'sensitivities': 'Sensibilités, allergies',
  'preferences': 'Préférences',
};

List<String> beautyProfileLines(Map<String, String> profile) => [
  for (final e in beautyFieldLabels.entries)
    if ((profile[e.key] ?? '').trim().isNotEmpty) '${e.value} : ${profile[e.key]!.trim()}',
];
