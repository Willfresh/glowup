<script setup lang="ts">
/** Recherche d'articles sur toutes les boutiques des salons : on voit à quel salon appartient chaque article. */
const config = useRuntimeConfig()
const route = useRoute()
const router = useRouter()

const text = ref(String(route.query.q ?? ''))
const category = computed(() => (route.query.categorie ? String(route.query.categorie) : null))
const city = computed(() => (route.query.ville ? String(route.query.ville) : null))

const { data, pending } = await useFetch<{ data: any[] }>('/products', {
  baseURL: config.public.apiBase,
  query: computed(() => ({ q: route.query.q || undefined, category: category.value ?? undefined, city: city.value ?? undefined })),
  key: 'products-search',
})
const items = computed(() => data.value?.data ?? [])

useSeoMeta({
  title: () => (route.query.q ? `« ${route.query.q} » dans les boutiques des salons · GlowUp` : 'Mèches, produits capillaires et soins au Togo · GlowUp'),
  description: 'Trouvez mèches, produits capillaires et soins vendus par les salons du Togo : commande en ligne, retrait au salon ou livraison.',
})

function search() {
  router.replace({ query: { ...route.query, q: text.value.trim() || undefined } })
}
function pick(k: string | null) {
  router.replace({ query: { ...route.query, categorie: k ?? undefined } })
}
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Boutiques des salons</span>
      <h1>Trouver un article</h1>
      <form class="search" role="search" @submit.prevent="search">
        <label for="q" class="sr-only">Article recherché</label>
        <input id="q" v-model="text" class="input" type="search" placeholder="Mèches, karité, huile de ricin…" autocomplete="off">
        <button class="btn" type="submit">Rechercher</button>
      </form>
    </header>

    <div class="chips" role="group" aria-label="Catégorie">
      <button type="button" class="chip" :class="{ 'is-on': !category }" :aria-pressed="!category" @click="pick(null)">Tout</button>
      <button v-for="(label, k) in productCategories" :key="k" type="button" class="chip" :class="{ 'is-on': category === k }" :aria-pressed="category === k" @click="pick(k)">
        {{ label }}
      </button>
    </div>

    <p class="muted small count" aria-live="polite">
      <template v-if="pending">Recherche…</template>
      <template v-else>{{ items.length }} article{{ items.length > 1 ? 's' : '' }} · cliquez pour voir le salon qui le vend</template>
    </p>
    <div v-if="pending && !items.length" class="grid"><span v-for="i in 8" :key="i" class="skeleton skel" /></div>
    <p v-else-if="!items.length" class="card empty">Aucun article ne correspond. Essayez un autre mot ou une autre catégorie.</p>
    <div v-else class="grid">
      <ProductCard v-for="(p, i) in items" :key="p.id" :product="p" show-salon class="reveal" :style="{ '--i': Math.min(i, 8) }" />
    </div>
  </div>
</template>

<style scoped>
.page { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.head { display: grid; gap: var(--space-3); margin-bottom: var(--space-6); }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.6rem); line-height: 1; margin: 0; }
.search { display: flex; gap: var(--space-2); max-width: 640px; }
.search .input { flex: 1; min-width: 0; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }
.chips { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; margin-bottom: var(--space-4); }
.chip { flex: none; min-height: 44px; padding: 0 var(--space-4); border-radius: var(--radius-pill); border: 1px solid var(--color-line); background: var(--color-surface);
  color: var(--color-ink); font: inherit; font-size: var(--step--1); cursor: pointer; }
.chip.is-on { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.count { margin: 0 0 var(--space-4); }
.small { font-size: var(--step--1); }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(200px, 1fr)); gap: var(--space-4); }
.skel { aspect-ratio: 3 / 4; border-radius: var(--radius-md); }
.empty { text-align: center; }
@media (max-width: 640px) { .grid { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: var(--space-3); } .search { flex-direction: column; } }
</style>
