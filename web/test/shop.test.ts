import { test } from 'node:test'
import assert from 'node:assert/strict'
import { addToCart, cartCount, cartLines, cartTotal, categoryLabel, mapsUrl, MAX_PER_ITEM, nextOrderAction, orderStatusLabel, paymentLabel, setQuantity } from '../app/utils/shop.ts'

const meches = { id: 1, name: 'Mèches 1B', price: 1500 }
const karite = { id: 2, name: 'Karité', price: 2500 }

test('panier : ajout, quantités bornées à 10, total et lignes envoyées', () => {
  let cart = addToCart({}, meches)
  cart = addToCart(cart, meches, 3)
  cart = addToCart(cart, karite)
  assert.equal(cartCount(cart), 5)
  assert.equal(cartTotal(cart), 4 * 1500 + 2500)
  assert.deepEqual(cartLines(cart), [{ product_id: 1, quantity: 4 }, { product_id: 2, quantity: 1 }])

  cart = addToCart(cart, meches, 50)
  assert.equal(cart[1].quantity, MAX_PER_ITEM)

  cart = setQuantity(cart, 1, 0)
  assert.deepEqual(Object.keys(cart), ['2'])
})

test('libellés : catégorie, statut selon retrait ou livraison, paiement', () => {
  assert.equal(categoryLabel('meches'), 'Mèches')
  assert.equal(categoryLabel('inconnue'), 'Autre')
  assert.equal(orderStatusLabel({ status: 'ready', fulfillment: 'delivery' }), 'En livraison')
  assert.equal(orderStatusLabel({ status: 'ready', fulfillment: 'pickup' }), 'Prête au salon')
  assert.equal(orderStatusLabel({ status: 'pending', fulfillment: 'pickup' }), 'En attente du salon')
  assert.equal(paymentLabel({ payment_status: 'on_site', fulfillment: 'delivery' }), 'Paiement à la livraison')
  assert.equal(paymentLabel({ payment_status: 'unpaid', fulfillment: 'pickup' }), "À payer en ligne")
})

test('espace salon : prochaine action selon le statut et le mode de remise', () => {
  assert.deepEqual(nextOrderAction({ status: 'pending', fulfillment: 'delivery' }), { action: 'confirm', label: "J'ai les articles : confirmer" })
  assert.deepEqual(nextOrderAction({ status: 'confirmed', fulfillment: 'pickup' }), { action: 'ready', label: 'Prête : prévenir la cliente' })
  assert.deepEqual(nextOrderAction({ status: 'confirmed', fulfillment: 'delivery' }), { action: 'ready', label: 'Partie en livraison' })
  assert.deepEqual(nextOrderAction({ status: 'ready', fulfillment: 'delivery' }), { action: 'complete', label: 'Livrée' })
  assert.equal(nextOrderAction({ status: 'completed', fulfillment: 'pickup' }), null)
  assert.equal(nextOrderAction({ status: 'cancelled', fulfillment: 'pickup' }), null)
})

test('itinéraire vers la position de livraison', () => {
  assert.equal(mapsUrl(6.1375, 1.2123), 'https://www.google.com/maps/search/?api=1&query=6.1375,1.2123')
})
