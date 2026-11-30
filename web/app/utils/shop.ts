/** Boutique des salons (CONCEPTION §18) : fonctions pures, testées avec node --test. */

export interface CartProduct { id: number; name: string; price: number; photo_thumb?: string | null; category?: string }
export type Cart = Record<number, { product: CartProduct; quantity: number }>

/** 10 exemplaires au plus par article (B3). */
export const MAX_PER_ITEM = 10

export const productCategories: Record<string, string> = {
  meches: 'Mèches',
  capillaires: 'Capillaires',
  soins: 'Soins',
  maquillage: 'Maquillage',
  accessoires: 'Accessoires',
  autre: 'Autre',
}

export const categoryLabel = (key: string | null | undefined) => productCategories[key ?? ''] ?? 'Autre'

export function setQuantity(cart: Cart, productId: number, quantity: number, product?: CartProduct): Cart {
  const next = { ...cart }
  const p = product ?? cart[productId]?.product
  if (quantity <= 0 || !p) delete next[productId]
  else next[productId] = { product: p, quantity: Math.min(quantity, MAX_PER_ITEM) }
  return next
}

export const addToCart = (cart: Cart, product: CartProduct, quantity = 1): Cart =>
  setQuantity(cart, product.id, (cart[product.id]?.quantity ?? 0) + quantity, product)

export const cartCount = (cart: Cart) => Object.values(cart).reduce((n, l) => n + l.quantity, 0)
export const cartTotal = (cart: Cart) => Object.values(cart).reduce((n, l) => n + l.quantity * l.product.price, 0)

/** Lignes envoyées à l'API : le prix est recalculé par le serveur (B1). */
export const cartLines = (cart: Cart) => Object.values(cart).map((l) => ({ product_id: l.product.id, quantity: l.quantity }))

export function orderStatusLabel(o: { status: string; fulfillment: string }): string {
  const delivery = o.fulfillment === 'delivery'
  switch (o.status) {
    case 'pending': return 'En attente du salon'
    case 'confirmed': return 'Confirmée'
    case 'ready': return delivery ? 'En livraison' : 'Prête au salon'
    case 'completed': return delivery ? 'Livrée' : 'Retirée'
    default: return 'Annulée'
  }
}

export const orderStatusTone = (status: string) =>
  ({ pending: 'warning', cancelled: 'danger', completed: 'neutral' } as Record<string, string>)[status] ?? 'success'

export function paymentLabel(o: { payment_status: string; fulfillment: string }): string {
  switch (o.payment_status) {
    case 'paid': return 'Payée en ligne'
    case 'unpaid': return 'À payer en ligne'
    case 'refund_due': return 'Remboursement en cours'
    case 'refunded': return 'Remboursée'
    default: return o.fulfillment === 'delivery' ? 'Paiement à la livraison' : 'Paiement au retrait'
  }
}

/** Espace salon : action suivante sur une commande (confirmer → prête / en livraison → remise). */
export function nextOrderAction(o: { status: string; fulfillment: string }): { action: string; label: string } | null {
  const delivery = o.fulfillment === 'delivery'
  switch (o.status) {
    case 'pending': return { action: 'confirm', label: "J'ai les articles : confirmer" }
    case 'confirmed': return delivery ? { action: 'ready', label: 'Partie en livraison' } : { action: 'ready', label: 'Prête : prévenir la cliente' }
    case 'ready': return { action: 'complete', label: delivery ? 'Livrée' : 'Remise à la cliente' }
    default: return null
  }
}

/** Itinéraire vers la position de livraison (Google Maps, appli ou navigateur). */
export const mapsUrl = (lat: number, lng: number) => `https://www.google.com/maps/search/?api=1&query=${lat},${lng}`
