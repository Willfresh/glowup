<script setup lang="ts">
/** Recherche de salons : prestation, ville, texte libre (rendu serveur, URL partageable). */
const config = useRuntimeConfig()
const route = useRoute()
const router = useRouter()

const categorie = computed(() => String(route.query.categorie ?? ''))
const ville = computed(() => String(route.query.ville ?? ''))
const q = ref(String(route.query.q ?? ''))

const cityName = computed(() => cities.find((c) => c.slug === ville.value)?.name)
const catName = computed(() => categories.find((c) => c.slug === categorie.value)?.name)

const { data, pending } = await useFetch<{ data: any[] }>('/salons', {
  baseURL: config.public.apiBase,
  query: computed(() => ({
    category: categorie.value || undefined,
    city: cityName.value,
    q: (route.query.q as string) || undefined,
  })),
})
const salons = computed(() => data.value?.data ?? [])

function setQuery(patch: Record<string, string | undefined>) {
  router.replace({ query: { ...route.query, ...patch } })
}
let timer: ReturnType<typeof setTimeout> | undefined
watch(q, (v) => { clearTimeout(timer); timer = setTimeout(() => setQuery({ q: v.trim() || undefined }), 350) })

const heading = computed(() => {
  const what = catName.value ?? 'Tous les salons'
  return cityName.value ? `${what} à ${cityName.value}` : what
})
useSeoMeta({
  title: () => `${heading.value} · GlowUp`,
  description: () => `${salons.value.length} salons vérifiés. Réservez en ligne et payez en T-Money ou Flooz.`,
})
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Trouver un salon</span>
      <h1>{{ heading }}</h1>
      <div class="filters">
        <label class="search">
          <AppIcon name="search" />
          <input v-model="q" class="input" type="search" placeholder="Nom du salon, quartier, prestation…" aria-label="Rechercher">
        </label>
        <select class="input select" :value="ville" aria-label="Ville" @change="setQuery({ ville: ($event.target as HTMLSelectElement).value || undefined })">
          <option value="">Toutes les villes</option>
          <option v-for="c in cities" :key="c.slug" :value="c.slug">{{ c.name }}</option>
        </select>
      </div>
      <div class="chips" role="list">
        <button role="listitem" class="chip" :class="{ 'is-active': !categorie }" @click="setQuery({ categorie: undefined })">Tout</button>
        <button v-for="c in categories" :key="c.slug" role="listitem" class="chip" :class="{ 'is-active': categorie === c.slug }"
                @click="setQuery({ categorie: c.slug })">{{ c.name }}</button>
      </div>
    </header>

    <p class="count muted" aria-live="polite">{{ pending ? 'Recherche…' : `${salons.length} salon${salons.length > 1 ? 's' : ''}` }}</p>

    <div v-if="pending && !salons.length" class="grid">
      <div v-for="i in 6" :key="i" class="skeleton card-skel" />
    </div>
    <div v-else-if="!salons.length" class="empty">
      <h2>Aucun salon pour cette recherche</h2>
      <p class="muted">Essayez une autre prestation ou un autre quartier.</p>
      <button class="btn btn--secondary" @click="router.replace({ query: {} }); q = ''">Voir tous les salons</button>
    </div>
    <div v-else class="grid">
      <SalonCard v-for="(s, i) in salons" :key="s.slug" :salon="s" class="reveal" :style="{ '--i': i }" />
    </div>
  </div>
</template>

<style scoped>
.page { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; }
.head { display: grid; gap: var(--space-4); margin-bottom: var(--space-6); }
.head h1 { font-size: clamp(2.2rem, 5vw, 4rem); line-height: 1.02; }
.filters { display: flex; gap: var(--space-3); flex-wrap: wrap; margin-top: var(--space-2); }
.search { position: relative; flex: 1 1 320px; }
.search .icon { position: absolute; left: var(--space-4); top: 50%; transform: translateY(-50%); color: var(--color-ink-muted); }
.search .input { padding-left: calc(var(--space-4) * 2 + 20px); }
.select { width: auto; min-width: 200px; }
.chips { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; padding-bottom: var(--space-1); }
.chip { flex: none; border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); cursor: pointer;
  transition: background var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out); }
.chip.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.count { margin: 0 0 var(--space-4); font-size: var(--step--1); }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: var(--space-4); }
.card-skel { aspect-ratio: 4 / 5; border-radius: var(--radius-lg); }
.empty { text-align: center; padding: var(--space-16) 0; display: grid; gap: var(--space-3); justify-items: center; }
.empty p { margin: 0; }
</style>
