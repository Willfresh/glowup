import { addToCart, cartCount, cartTotal, setQuantity, type Cart, type CartProduct } from '~/utils/shop'

/**
 * Panier d'un salon (CONCEPTION §18). Gardé dans ce navigateur (confort : il survit
 * à un rechargement), jamais côté serveur : le total est recalculé à la commande (B1).
 */
export function useCart(slug: string) {
  const key = `glowup-cart-${slug}`
  const cart = useState<Cart>(key, () => ({}))
  const hydrated = useState<boolean>(`${key}-hydrated`, () => false)

  if (import.meta.client && !hydrated.value) {
    try {
      const saved = localStorage.getItem(key)
      if (saved) cart.value = JSON.parse(saved)
    } catch { /* stockage indisponible (navigation privée) : panier en mémoire seulement */ }
    hydrated.value = true
  }

  function save(next: Cart) {
    cart.value = next
    try {
      if (Object.keys(next).length) localStorage.setItem(key, JSON.stringify(next))
      else localStorage.removeItem(key)
    } catch { /* idem */ }
  }

  return {
    cart,
    count: computed(() => cartCount(cart.value)),
    total: computed(() => cartTotal(cart.value)),
    quantityOf: (id: number) => cart.value[id]?.quantity ?? 0,
    add: (p: CartProduct, quantity = 1) => save(addToCart(cart.value, p, quantity)),
    set: (id: number, quantity: number) => save(setQuantity(cart.value, id, quantity)),
    clear: () => save({}),
  }
}
