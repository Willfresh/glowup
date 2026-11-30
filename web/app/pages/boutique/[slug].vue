<script setup lang="ts">
/** Boutique d'un salon : ses articles, filtre par catégorie, panier (CONCEPTION §18). */
const config = useRuntimeConfig()
const route = useRoute()
const slug = String(route.params.slug)

const [{ data: salonRes, error }, { data: productsRes }] = await Promise.all([
  useFetch<{ data: any }>(`/salons/${slug}`, { baseURL: config.public.apiBase, key: `salon-${slug}` }),
  useFetch<{ data: any[] }>(`/salons/${slug}/products`, { baseURL: config.public.apiBase, key: `products-${slug}` }),
])
if (error.value || !salonRes.value) throw createError({ statusCode: 404, statusMessage: 'Salon introuvable', fatal: true })
const salon = computed(() => salonRes.value!.data)
const products = computed(() => productsRes.value?.data ?? [])

useSeoMeta({
  title: () => `Boutique de ${salon.value.name} · mèches, produits et soins · GlowUp`,
  description: () => `Les articles vendus par ${salon.value.name} (${salon.value.city}) : commandez en ligne, retrait au salon ou livraison.`,
})

const category = ref<string | null>(null)
const categories = computed(() => Object.keys(productCategories).filter((k) => products.value.some((p) => p.category === k)))
const shown = computed(() => (category.value ? products.value.filter((p) => p.category === category.value) : products.value))
const { count, total, quantityOf } = useCart(slug)
</script>

<template>
  <div class="page">
    <NuxtLink :to="`/salons/${slug}`" class="back">← {{ salon.name }}</NuxtLink>
    <header class="head">
      <span class="eyebrow">Boutique · {{ salon.city }}</span>
      <h1>{{ salon.name }}</h1>
      <p class="muted">Mèches, produits et soins vendus par le salon. Retrait sur place ou livraison.</p>
    </header>

    <div v-if="categories.length > 1" class="chips" role="group" aria-label="Catégorie">
      <button type="button" class="chip" :class="{ 'is-on': !category }" :aria-pressed="!category" @click="category = null">Tout</button>
      <button v-for="k in categories" :key="k" type="button" class="chip" :class="{ 'is-on': category === k }" :aria-pressed="category === k" @click="category = k">
        {{ productCategories[k] }}
      </button>
    </div>

    <p v-if="!products.length" class="card empty">Ce salon n'a pas encore d'articles en vente.</p>
    <TransitionGroup v-else tag="div" name="grid" class="grid">
      <ProductCard v-for="(p, i) in shown" :key="p.id" :product="p" :in-cart="quantityOf(p.id)" class="reveal" :style="{ '--i': Math.min(i, 8) }" />
    </TransitionGroup>

    <Transition name="bar">
      <div v-if="count" class="cartbar">
        <span><span class="muted small">{{ count }} article{{ count > 1 ? 's' : '' }}</span> <strong class="num">{{ formatMoney(total) }}</strong></span>
        <NuxtLink :to="`/commande/${slug}`" class="btn">Commander →</NuxtLink>
      </div>
    </Transition>
  </div>
</template>

<style scoped>
.page { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-24); }
.back { display: inline-flex; align-items: center; min-height: 44px; color: var(--color-primary); text-decoration: none; font-weight: 500; }
.head { display: grid; gap: var(--space-2); margin: var(--space-2) 0 var(--space-8); }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.6rem); line-height: 1; margin: 0; }
.head p { margin: 0; }
.chips { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; margin-bottom: var(--space-6); }
.chip { flex: none; min-height: 44px; padding: 0 var(--space-4); border-radius: var(--radius-pill); border: 1px solid var(--color-line); background: var(--color-surface);
  color: var(--color-ink); font: inherit; font-size: var(--step--1); cursor: pointer; transition: background var(--motion-base) var(--ease-out); }
.chip.is-on { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(190px, 1fr)); gap: var(--space-4); }
.grid-move { transition: transform var(--motion-base) var(--ease-out); }
.empty { text-align: center; }
.small { font-size: var(--step--1); }
.cartbar { position: fixed; left: 50%; bottom: var(--space-6); transform: translateX(-50%); z-index: 30; display: flex; align-items: center; gap: var(--space-6);
  padding: var(--space-3) var(--space-3) var(--space-3) var(--space-6); border-radius: var(--radius-pill); background: var(--color-surface); box-shadow: var(--shadow-soft); }
.bar-enter-active, .bar-leave-active { transition: transform var(--motion-base) var(--ease-out), opacity var(--motion-base) var(--ease-out); }
.bar-enter-from, .bar-leave-to { opacity: 0; transform: translate(-50%, 20px); }
@media (max-width: 640px) {
  .grid { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: var(--space-3); }
  .cartbar { left: var(--gutter); right: var(--gutter); bottom: var(--space-3); transform: none; justify-content: space-between; }
  .bar-enter-from, .bar-leave-to { transform: translateY(20px); }
}
</style>
