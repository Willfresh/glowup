import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/features/shop/shop.dart';

/// Boutique des salons (docs/CONCEPTION.md §18).
void main() {
  final meches = Product.fromJson({
    'id': 1,
    'name': 'Mèches X-Pression 1B',
    'description': 'Noir naturel',
    'price': 1500,
    'category': 'meches',
    'photo': null,
    'photo_thumb': null,
    'in_stock': true,
    'salon': {'slug': 'maison-akossiwa', 'name': 'Maison Akossiwa', 'city': 'Lomé', 'district': 'Bè', 'phone': '+22891000000'},
  });
  final karite = Product.fromJson({'id': 2, 'name': 'Karité', 'price': 2500, 'category': 'soins', 'in_stock': false});

  test('article, avec son salon dans la recherche', () {
    expect((meches.id, meches.price, meches.inStock, meches.categoryLabel), (1, 1500, true, 'Mèches'));
    expect((meches.salonSlug, meches.salonName, meches.salonPlace), ('maison-akossiwa', 'Maison Akossiwa', 'Bè, Lomé'));
    expect(karite.salonSlug, isNull);
    expect(karite.categoryLabel, 'Soins');
  });

  test('panier : quantités bornées, total, lignes envoyées', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final cart = c.read(cartProvider('maison-akossiwa').notifier);

    cart.add(meches);
    cart.add(meches, quantity: 3);
    expect(c.read(cartProvider('maison-akossiwa')).count, 4);
    expect(c.read(cartProvider('maison-akossiwa')).total, 6000);

    cart.add(meches, quantity: 20); // 10 au plus (B3)
    expect(c.read(cartProvider('maison-akossiwa')).quantityOf(1), 10);

    cart.setQuantity(1, 0);
    expect(c.read(cartProvider('maison-akossiwa')).isEmpty, isTrue);

    cart.add(meches, quantity: 2);
    expect(c.read(cartProvider('maison-akossiwa')).lines, [
      {'product_id': 1, 'quantity': 2},
    ]);
    // Un panier par salon.
    expect(c.read(cartProvider('autre-salon')).isEmpty, isTrue);
  });

  test('commande : statuts et libellés selon retrait ou livraison', () {
    final o = ShopOrder.fromJson({
      'reference': 'GCDEMO01',
      'status': 'ready',
      'fulfillment': 'delivery',
      'payment_mode': 'online',
      'payment_status': 'unpaid',
      'total': 8500,
      'note': 'Pour samedi',
      'created_at': '2026-11-30T10:00:00Z',
      'delivery': {'lat': 6.1375, 'lng': 1.2123, 'address': 'Portail bleu'},
      'can_pay': true,
      'can_cancel': false,
      'items': [
        {'product_id': 1, 'name': 'Mèches', 'unit_price': 1500, 'quantity': 4, 'photo': null},
        {'product_id': null, 'name': 'Karité', 'unit_price': 2500, 'quantity': 1, 'photo': null},
      ],
      'salon': {'slug': 'maison-akossiwa', 'name': 'Maison Akossiwa', 'phone': '+22891000000'},
      'client': {'id': 9, 'name': 'Ama Mensah', 'phone': '+22890000001'},
    });
    expect((o.reference, o.total, o.canPay, o.canCancel, o.isDelivery), ('GCDEMO01', 8500, true, false, true));
    expect(o.statusLabel, 'En livraison');
    expect(o.itemsCount, 5);
    expect((o.deliveryLat, o.deliveryAddress), (6.1375, 'Portail bleu'));
    expect((o.clientName, o.clientPhone, o.salonName), ('Ama Mensah', '+22890000001', 'Maison Akossiwa'));
    expect(o.paymentLabel, 'À payer dans l\'appli');

    final pickup = ShopOrder.fromJson({
      'reference': 'GC1',
      'status': 'ready',
      'fulfillment': 'pickup',
      'payment_mode': 'on_site',
      'payment_status': 'on_site',
      'total': 0,
      'items': const [],
    });
    expect(pickup.statusLabel, 'Prête au salon');
    expect(pickup.paymentLabel, 'Paiement au retrait');
    expect(pickup.deliveryLat, isNull);
  });

  test('lien Google Maps vers la position de livraison', () {
    expect(mapsUri(6.1375, 1.2123).toString(), 'https://www.google.com/maps/search/?api=1&query=6.1375,1.2123');
  });
}
