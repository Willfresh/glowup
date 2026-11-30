import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../location/search_area.dart';

/// Boutique des salons : articles, panier, commandes (docs/CONCEPTION.md §18).

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double? _double(Object? v) => v is num ? v.toDouble() : double.tryParse('$v');

/// Catégories d'articles : (libellé, icône). Ordre d'affichage des filtres.
const productCategories = <String, (String, IconData)>{
  'meches': ('Mèches', IconsaxPlusLinear.magicpen),
  'capillaires': ('Capillaires', IconsaxPlusLinear.drop),
  'soins': ('Soins', IconsaxPlusLinear.lovely),
  'maquillage': ('Maquillage', IconsaxPlusLinear.brush_1),
  'accessoires': ('Accessoires', IconsaxPlusLinear.bag_2),
  'autre': ('Autre', IconsaxPlusLinear.box),
};

class Product {
  const Product({
    required this.id,
    required this.name,
    this.description,
    required this.price,
    required this.category,
    this.photo,
    this.photoThumb,
    required this.inStock,
    this.isActive = true,
    this.salonSlug,
    this.salonName,
    this.salonCity,
    this.salonDistrict,
    this.salonCover,
    this.salonPhone,
  });

  final int id;
  final String name;
  final String? description;
  final int price;
  final String category;
  final String? photo;
  final String? photoThumb;
  final bool inStock;

  /// Visible des clientes (côté salon seulement).
  final bool isActive;

  /// Salon de l'article : renseigné dans la recherche et la fiche article.
  final String? salonSlug;
  final String? salonName;
  final String? salonCity;
  final String? salonDistrict;
  final String? salonCover;
  final String? salonPhone;

  String get categoryLabel => productCategories[category]?.$1 ?? 'Autre';
  IconData get categoryIcon => productCategories[category]?.$2 ?? IconsaxPlusLinear.box;
  String? get salonPlace => salonCity == null ? null : [?salonDistrict, salonCity!].join(', ');

  factory Product.fromJson(Map<String, dynamic> j) {
    final s = j['salon'] as Map<String, dynamic>?;
    return Product(
      id: _int(j['id']),
      name: '${j['name']}',
      description: j['description'] as String?,
      price: _int(j['price']),
      category: '${j['category'] ?? 'autre'}',
      photo: j['photo'] as String?,
      photoThumb: j['photo_thumb'] as String?,
      inStock: j['in_stock'] != false,
      isActive: j['is_active'] != false,
      salonSlug: s?['slug'] as String?,
      salonName: s?['name'] as String?,
      salonCity: s?['city'] as String?,
      salonDistrict: s?['district'] as String?,
      salonCover: s?['cover_thumb'] as String?,
      salonPhone: s?['phone'] as String?,
    );
  }
}

class OrderLine {
  const OrderLine({this.productId, required this.name, required this.unitPrice, required this.quantity, this.photo});

  final int? productId;
  final String name;
  final int unitPrice;
  final int quantity;
  final String? photo;

  factory OrderLine.fromJson(Map<String, dynamic> j) => OrderLine(
    productId: j['product_id'] == null ? null : _int(j['product_id']),
    name: '${j['name']}',
    unitPrice: _int(j['unit_price']),
    quantity: _int(j['quantity']),
    photo: j['photo'] as String?,
  );
}

class ShopOrder {
  const ShopOrder({
    required this.reference,
    required this.status,
    required this.fulfillment,
    required this.paymentMode,
    required this.paymentStatus,
    required this.total,
    this.note,
    this.createdAt,
    this.cancelledBy,
    this.cancelReason,
    this.deliveryLat,
    this.deliveryLng,
    this.deliveryAddress,
    this.canPay = false,
    this.canCancel = false,
    required this.items,
    this.salonSlug,
    this.salonName,
    this.salonPhone,
    this.salonAddress,
    this.clientId,
    this.clientName,
    this.clientPhone,
  });

  final String reference;

  /// pending | confirmed | ready | completed | cancelled
  final String status;

  /// pickup | delivery
  final String fulfillment;

  /// on_site | online
  final String paymentMode;

  /// on_site | unpaid | paid | refund_due | refunded
  final String paymentStatus;
  final int total;
  final String? note;
  final DateTime? createdAt;
  final String? cancelledBy;
  final String? cancelReason;
  final double? deliveryLat;
  final double? deliveryLng;
  final String? deliveryAddress;
  final bool canPay;
  final bool canCancel;
  final List<OrderLine> items;
  final String? salonSlug;
  final String? salonName;
  final String? salonPhone;
  final String? salonAddress;

  /// Côté salon uniquement.
  final int? clientId;
  final String? clientName;
  final String? clientPhone;

  bool get isDelivery => fulfillment == 'delivery';
  bool get isOpen => const {'pending', 'confirmed', 'ready'}.contains(status);
  int get itemsCount => items.fold(0, (n, i) => n + i.quantity);

  String get statusLabel => switch (status) {
    'pending' => 'En attente du salon',
    'confirmed' => 'Confirmée',
    'ready' => isDelivery ? 'En livraison' : 'Prête au salon',
    'completed' => isDelivery ? 'Livrée' : 'Retirée',
    _ => 'Annulée',
  };

  String get paymentLabel => switch (paymentStatus) {
    'paid' => 'Payée dans l\'appli',
    'unpaid' => 'À payer dans l\'appli',
    'refund_due' => 'Remboursement en cours',
    'refunded' => 'Remboursée',
    _ => isDelivery ? 'Paiement à la livraison' : 'Paiement au retrait',
  };

  factory ShopOrder.fromJson(Map<String, dynamic> j) {
    final d = j['delivery'] as Map<String, dynamic>?;
    final s = j['salon'] as Map<String, dynamic>?;
    final c = j['client'] as Map<String, dynamic>?;
    return ShopOrder(
      reference: '${j['reference']}',
      status: '${j['status']}',
      fulfillment: '${j['fulfillment']}',
      paymentMode: '${j['payment_mode']}',
      paymentStatus: '${j['payment_status']}',
      total: _int(j['total']),
      note: j['note'] as String?,
      createdAt: DateTime.tryParse('${j['created_at']}')?.toLocal(),
      cancelledBy: j['cancelled_by'] as String?,
      cancelReason: j['cancel_reason'] as String?,
      deliveryLat: _double(d?['lat']),
      deliveryLng: _double(d?['lng']),
      deliveryAddress: d?['address'] as String?,
      canPay: j['can_pay'] == true,
      canCancel: j['can_cancel'] == true,
      items: [
        for (final i in (j['items'] as List? ?? const [])) OrderLine.fromJson((i as Map).cast<String, dynamic>()),
      ],
      salonSlug: s?['slug'] as String?,
      salonName: s?['name'] as String?,
      salonPhone: s?['phone'] as String?,
      salonAddress: s?['address'] as String?,
      clientId: c == null ? null : _int(c['id']),
      clientName: c?['name'] as String?,
      clientPhone: c?['phone'] as String?,
    );
  }
}

/// Itinéraire vers la position de livraison (ouvre Google Maps ou le navigateur).
Uri mapsUri(double lat, double lng) => Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');

// ---------- Panier (un par salon, en mémoire) ----------

class CartLine {
  const CartLine(this.product, this.quantity);

  final Product product;
  final int quantity;
}

class Cart {
  const Cart([this.byId = const {}]);

  final Map<int, CartLine> byId;

  bool get isEmpty => byId.isEmpty;
  int get count => byId.values.fold(0, (n, l) => n + l.quantity);
  int get total => byId.values.fold(0, (n, l) => n + l.quantity * l.product.price);
  int quantityOf(int productId) => byId[productId]?.quantity ?? 0;
  List<CartLine> get items => byId.values.toList();

  /// Lignes envoyées à l'API (le prix est recalculé par le serveur, B1).
  List<Map<String, int>> get lines => [
    for (final l in byId.values) {'product_id': l.product.id, 'quantity': l.quantity},
  ];
}

class CartController extends FamilyNotifier<Cart, String> {
  /// 10 exemplaires au plus par article (B3).
  static const maxPerItem = 10;

  @override
  Cart build(String salonSlug) => const Cart();

  void add(Product p, {int quantity = 1}) => setQuantity(p.id, quantityOf(p.id) + quantity, product: p);

  int quantityOf(int id) => state.quantityOf(id);

  void setQuantity(int productId, int quantity, {Product? product}) {
    final next = Map.of(state.byId);
    final p = product ?? next[productId]?.product;
    if (quantity <= 0 || p == null) {
      next.remove(productId);
    } else {
      next[productId] = CartLine(p, quantity.clamp(1, maxPerItem));
    }
    state = Cart(next);
  }

  void clear() => state = const Cart();
}

final cartProvider = NotifierProvider.family<CartController, Cart, String>(CartController.new);

// ---------- API ----------

class ShopRepository {
  ShopRepository(this._ref);

  final Ref _ref;

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  ShopOrder _order(dynamic res) => ShopOrder.fromJson((res.data['data'] as Map).cast<String, dynamic>());

  Future<ShopOrder> order({
    required String salonSlug,
    required Cart cart,
    required bool delivery,
    double? lat,
    double? lng,
    String? address,
    required bool payOnline,
    String? note,
  }) => _call(
    () async => _order(
      await _ref
          .read(dioProvider)
          .post(
            '/orders',
            data: {
              'salon': salonSlug,
              'items': cart.lines,
              'fulfillment': delivery ? 'delivery' : 'pickup',
              if (delivery) ...{'delivery_lat': lat, 'delivery_lng': lng, 'delivery_address': ?address},
              'payment_mode': payOnline ? 'online' : 'on_site',
              'note': ?note,
            },
          ),
    ),
  );

  Future<ShopOrder> get(String reference) =>
      _call(() async => _order(await _ref.read(dioProvider).get('/orders/$reference')));

  Future<ShopOrder> cancel(String reference) =>
      _call(() async => _order(await _ref.read(dioProvider).post('/orders/$reference/cancel')));

  Future<PaymentInfo> pay(String reference, {required String method, String? phone}) => _call(() async {
    final res = await _ref.read(dioProvider).post('/orders/$reference/pay', data: {'method': method, 'phone': ?phone});
    return PaymentInfo.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  /// Démo seulement (passerelle « fake ») : simule la réponse de l'opérateur.
  Future<void> simulate(int paymentId, {bool success = true}) => _call(
    () => _ref
        .read(dioProvider)
        .post('/dev/payments/$paymentId/simulate', data: {'status': success ? 'succeeded' : 'failed'}),
  );

  // Espace salon
  Future<ShopOrder> proGet(String reference) =>
      _call(() async => _order(await _ref.read(dioProvider).get('/pro/orders/$reference')));

  Future<ShopOrder> proAction(String reference, String action, {String? reason}) => _call(
    () async => _order(await _ref.read(dioProvider).post('/pro/orders/$reference/$action', data: {'reason': ?reason})),
  );

  Future<Product> saveProduct(int? id, Map<String, dynamic> body) => _call(() async {
    final dio = _ref.read(dioProvider);
    final res = id == null
        ? await dio.post('/pro/products', data: body)
        : await dio.patch('/pro/products/$id', data: body);
    return Product.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  });

  Future<void> deleteProduct(int id) => _call(() => _ref.read(dioProvider).delete('/pro/products/$id'));

  Future<void> uploadPhoto(int id, String filePath) => _call(
    () async => _ref
        .read(dioProvider)
        .post('/pro/products/$id/photo', data: FormData.fromMap({'image': await MultipartFile.fromFile(filePath)})),
  );
}

final shopRepositoryProvider = Provider<ShopRepository>(ShopRepository.new);

List<Product> _products(dynamic res) => [
  for (final p in (res.data['data'] as List)) Product.fromJson((p as Map).cast<String, dynamic>()),
];

List<ShopOrder> _orders(dynamic res) => [
  for (final o in (res.data['data'] as List)) ShopOrder.fromJson((o as Map).cast<String, dynamic>()),
];

/// Articles d'un salon (fiche salon, boutique).
final salonProductsProvider = FutureProvider.autoDispose.family<List<Product>, String>((ref, slug) async {
  try {
    return _products(await ref.watch(dioProvider).get('/salons/$slug/products'));
  } catch (e) {
    throw ApiException.from(e);
  }
});

/// Recherche d'articles sur tous les salons.
typedef ProductQuery = ({String text, String? category, String? city});

final productSearchProvider = FutureProvider.autoDispose.family<List<Product>, ProductQuery>((ref, q) async {
  try {
    return _products(
      await ref
          .watch(dioProvider)
          .get(
            '/products',
            queryParameters: {if (q.text.isNotEmpty) 'q': q.text, 'category': ?q.category, 'city': ?q.city},
          ),
    );
  } catch (e) {
    throw ApiException.from(e);
  }
});

final productProvider = FutureProvider.autoDispose.family<Product, int>((ref, id) async {
  try {
    final res = await ref.watch(dioProvider).get('/products/$id');
    return Product.fromJson((res.data['data'] as Map).cast<String, dynamic>());
  } catch (e) {
    throw ApiException.from(e);
  }
});

final myOrdersProvider = FutureProvider.autoDispose<List<ShopOrder>>((ref) async {
  try {
    return _orders(await ref.watch(dioProvider).get('/orders'));
  } catch (e) {
    throw ApiException.from(e);
  }
});

/// Commandes reçues par le salon : en cours (`true`) ou terminées.
final proOrdersProvider = FutureProvider.autoDispose.family<List<ShopOrder>, bool>((ref, open) async {
  try {
    return _orders(
      await ref.watch(dioProvider).get('/pro/orders', queryParameters: {'status': open ? 'open' : 'done'}),
    );
  } catch (e) {
    throw ApiException.from(e);
  }
});

final proProductsProvider = FutureProvider.autoDispose<List<Product>>((ref) async {
  try {
    return _products(await ref.watch(dioProvider).get('/pro/products'));
  } catch (e) {
    throw ApiException.from(e);
  }
});

/// Position de livraison (GPS). Une position approximative est acceptée :
/// l'indication d'adresse complète, et le salon peut appeler la cliente.
Future<(double, double)> locateForDelivery() async {
  if (!await Geolocator.isLocationServiceEnabled()) throw const LocateException(LocateFailure.serviceOff);
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
  if (perm == LocationPermission.deniedForever) throw const LocateException(LocateFailure.deniedForever);
  if (perm == LocationPermission.denied || perm == LocationPermission.unableToDetermine) {
    throw const LocateException(LocateFailure.denied);
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
    );
    return (p.latitude, p.longitude);
  } catch (_) {
    // Pas de signal (intérieur) : la dernière position connue, si le téléphone en a une.
    final last = await Geolocator.getLastKnownPosition();
    if (last != null) return (last.latitude, last.longitude);
    throw const LocateException(LocateFailure.unavailable);
  }
}
