import { test } from 'node:test'
import assert from 'node:assert/strict'
import { addToCart, cartCount, cartLines, cartTotal, categoryLabel, MAX_PER_ITEM, orderStatusLabel, paymentLabel, setQuantity } from '../app/utils/shop.ts'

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
