<script setup lang="ts">
/** Fiche article : photo, prix, salon vendeur, ajout au panier ou question au salon. */
const config = useRuntimeConfig()
const route = useRoute()
const { user } = useSession()
const { error: toastError, show: success } = useToast()

const id = Number(route.params.id)
const { data, error } = await useFetch<{ data: any }>(`/products/${id}`, { baseURL: config.public.apiBase, key: `product-${id}` })
if (error.value || !data.value) throw createError({ statusCode: 404, statusMessage: 'Article introuvable', fatal: true })
const p = computed(() => data.value!.data)

useSeoMeta({
  title: () => `${p.value.name} · ${p.value.salon.name} · GlowUp`,
  description: () => `${p.value.name}, ${formatMoney(p.value.price)} chez ${p.value.salon.name} (${p.value.salon.city}). ${p.value.description ?? ''}`.trim(),
  ogImage: () => p.value.photo,
})
useHead(() => ({
  script: [{
    type: 'application/ld+json',
    innerHTML: JSON.stringify({
      '@context': 'https://schema.org',
      '@type': 'Product',
      name: p.value.name,
      description: p.value.description,
      image: p.value.photo ?? undefined,
      offers: {
        '@type': 'Offer', price: p.value.price, priceCurrency: 'XOF',
        availability: p.value.in_stock ? 'https://schema.org/InStock' : 'https://schema.org/OutOfStock',
        seller: { '@type': 'BeautySalon', name: p.value.salon.name },
      },
    }),
  }],
}))

const cart = useCart(p.value.salon.slug)
const quantity = ref(1)
const inCart = computed(() => cart.quantityOf(p.value.id))
const max = computed(() => Math.max(1, MAX_PER_ITEM - inCart.value))

function add() {
  cart.add(p.value, quantity.value)
  success(`${p.value.name} ajouté au panier`)
  quantity.value = 1
}

const asking = ref(false)
async function ask() {
  if (!user.value) return navigateTo({ path: '/connexion', query: { retour: route.fullPath } })
  asking.value = true
  try {
    const c = (await api<{ data: { id: number } }>(`/salons/${p.value.salon.slug}/conversation`, { method: 'POST' })).data
    await navigateTo({ path: `/messages/${c.id}`, query: { brouillon: `Bonjour, à propos de l'article « ${p.value.name} » : ` } })
  } catch (e: any) {
    toastError(e.message)
  } finally {
    asking.value = false
  }
}
</script>

<template>
  <div class="page">
    <NuxtLink :to="`/boutique/${p.salon.slug}`" class="back">← Boutique de {{ p.salon.name }}</NuxtLink>
    <div class="layout">
      <div class="media">
        <img v-if="p.photo" :src="p.photo" :alt="p.name">
        <span v-else class="media__ph" aria-hidden="true">{{ categoryLabel(p.category).charAt(0) }}</span>
      </div>
      <section class="info">
        <span class="eyebrow">{{ categoryLabel(p.category) }}</span>
        <h1>{{ p.name }}</h1>
        <p class="price">
          <strong class="num">{{ formatMoney(p.price) }}</strong>
          <span :class="p.in_stock ? 'ok' : 'out'">{{ p.in_stock ? 'Disponible' : 'Épuisé pour le moment' }}</span>
        </p>
        <p v-if="p.description" class="desc">{{ p.description }}</p>

        <div v-if="p.in_stock" class="buy">
          <div class="qty" role="group" aria-label="Quantité">
            <button type="button" aria-label="Retirer un" :disabled="quantity <= 1" @click="quantity--">−</button>
            <span class="num" aria-live="polite">{{ quantity }}</span>
            <button type="button" aria-label="Ajouter un" :disabled="quantity >= max" @click="quantity++">+</button>
          </div>
          <button class="btn" :disabled="inCart >= MAX_PER_ITEM" @click="add">Ajouter au panier</button>
        </div>
        <p v-if="inCart" class="small">
          {{ inCart }} dans le panier · <NuxtLink :to="`/commande/${p.salon.slug}`" class="link">Commander →</NuxtLink>
        </p>

        <NuxtLink :to="`/salons/${p.salon.slug}`" class="seller">
          <img v-if="p.salon.cover_thumb" :src="p.salon.cover_thumb" alt="">
          <span v-else class="seller__ph" aria-hidden="true">{{ p.salon.name.charAt(0) }}</span>
          <span class="seller__text">
            <span class="eyebrow">Vendu par</span>
            <strong>{{ p.salon.name }}</strong>
            <span class="muted small">{{ [p.salon.district, p.salon.city].filter(Boolean).join(', ') }}</span>
          </span>
          <span class="link">Voir le salon →</span>
        </NuxtLink>
        <button type="button" class="btn btn--secondary" :disabled="asking" @click="ask">{{ p.in_stock ? 'Une question sur l\'article ?' : 'Demander quand il revient' }}</button>
      </section>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 1080px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.back { display: inline-flex; align-items: center; min-height: 44px; color: var(--color-primary); text-decoration: none; font-weight: 500; }
.layout { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-12); margin-top: var(--space-4); align-items: start; }
.media { position: relative; aspect-ratio: 1; border-radius: var(--radius-lg); overflow: hidden; background: radial-gradient(120% 120% at 20% 15%, var(--color-decor-soft), var(--color-primary-soft)); }
.media img { width: 100%; height: 100%; object-fit: cover; }
.media__ph { position: absolute; inset: 0; display: grid; place-items: center; font-family: var(--font-display); font-size: var(--step-6, 6rem); color: var(--color-primary); opacity: .5; }
.info { display: grid; gap: var(--space-4); }
.info h1 { font-size: clamp(2rem, 4vw, 3rem); line-height: 1.05; margin: 0; }
.info p { margin: 0; }
.price { display: flex; flex-wrap: wrap; align-items: baseline; gap: var(--space-3); }
.price strong { font-size: var(--step-3); color: var(--color-primary); }
.ok { color: var(--color-success); font-weight: 500; font-size: var(--step--1); }
.out { color: var(--color-danger); font-weight: 500; font-size: var(--step--1); }
.desc { color: var(--color-ink-muted); font-size: var(--step-1); }
.buy { display: flex; flex-wrap: wrap; gap: var(--space-3); align-items: center; }
.buy .btn { flex: 1; min-width: 200px; }
.qty { display: inline-flex; align-items: center; border: 1px solid var(--color-line); border-radius: var(--radius-pill); }
.qty button { width: 44px; height: 44px; border: 0; background: none; font-size: var(--step-1); cursor: pointer; color: var(--color-ink); }
.qty button:disabled { color: var(--color-line); cursor: not-allowed; }
.qty span { min-width: 28px; text-align: center; font-weight: 600; }
.small { font-size: var(--step--1); }
.link { color: var(--color-primary); font-weight: 500; text-decoration: none; }
.seller { display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3); border-radius: var(--radius-md); background: var(--color-surface);
  text-decoration: none; color: inherit; margin-top: var(--space-4); transition: box-shadow var(--motion-base) var(--ease-out); }
.seller:hover { box-shadow: var(--shadow-soft); }
.seller img, .seller__ph { width: 56px; height: 56px; border-radius: var(--radius-pill); object-fit: cover; flex: none; }
.seller__ph { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-weight: 600; }
.seller__text { display: grid; flex: 1; min-width: 0; }
@media (max-width: 860px) { .layout { grid-template-columns: 1fr; gap: var(--space-6); } }
</style>
