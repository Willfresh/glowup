<script setup lang="ts">
/**
 * Recherche de salons : prestation, texte libre et zone (CONCEPTION §13).
 * `?ville=` garde une URL partageable et indexable ; « autour de moi » ne met
 * jamais la position dans l'URL (L1) : elle reste dans le navigateur.
 */
const config = useRuntimeConfig()
const route = useRoute()
const router = useRouter()
const { area, restore } = useArea()
const { data: cities } = await useCities()
const picker = ref()

const categorie = computed(() => String(route.query.categorie ?? ''))
const ville = computed(() => String(route.query.ville ?? ''))
const q = ref(String(route.query.q ?? ''))
/** Filtres de réservation (CONCEPTION §15), gardés dans l'URL : rien de personnel. */
const dispo = computed(() => (['aujourdhui', 'demain'].includes(String(route.query.dispo)) ? String(route.query.dispo) : ''))
const ouvert = computed(() => route.query.ouvert === '1')
const budget = computed(() => Number(route.query.budget) || 0)
const budgets = [3000, 5000, 10000, 20000]
const dispoOptions = [['aujourdhui', "Dispo aujourd'hui"], ['demain', 'Dispo demain']] as const

const urlCity = computed(() => cities.value?.data.find((c) => c.slug === ville.value))
/** La ville de l'URL prime ; sinon la zone choisie dans ce navigateur. */
const zone = computed<Area | null>(() => (urlCity.value ? cityArea(urlCity.value) : area.value))
const catName = computed(() => categories.find((c) => c.slug === categorie.value)?.name)

const { data, pending } = await useFetch<{ data: any[]; meta?: { radius_km?: number; expanded?: boolean } }>('/salons', {
  baseURL: config.public.apiBase,
  query: computed(() => ({
    category: categorie.value || undefined,
    q: (route.query.q as string) || undefined,
    available: dispo.value === 'aujourdhui' ? 'today' : dispo.value === 'demain' ? 'tomorrow' : undefined,
    open_now: ouvert.value ? 1 : undefined,
    max_price: budget.value || undefined,
    ...areaQuery(zone.value),
  })),
})
const salons = computed(() => data.value?.data ?? [])

/** Liste ou carte (CONCEPTION §14) ; la position n'apparaît pas dans l'URL (L1). */
const view = ref<'list' | 'map'>('list')
const here = computed<[number, number] | null>(() => (zone.value?.mode === 'near' ? [zone.value.lat, zone.value.lng] : null))
const expandedTo = computed(() => (data.value?.meta?.expanded ? data.value.meta.radius_km : undefined))

onMounted(restore)

// Choisir une zone remplace la ville de l'URL (seulement sur un choix explicite).
function onChosen() {
  if (ville.value) setQuery({ ville: undefined })
}

/**
 * Clics rapides : `route.query` n'est mis à jour qu'après la navigation ; on cumule
 * donc les changements en attente, sinon un 2e clic effacerait le 1er.
 */
let queued: Record<string, any> | null = null
function setQuery(patch: Record<string, string | undefined>) {
  queued = { ...(queued ?? route.query), ...patch }
  const next = queued
  router.replace({ query: next }).finally(() => { if (queued === next) queued = null })
}
let timer: ReturnType<typeof setTimeout> | undefined
watch(q, (v) => { clearTimeout(timer); timer = setTimeout(() => setQuery({ q: v.trim() || undefined }), 350) })

const heading = computed(() => {
  const what = catName.value ?? 'Tous les salons'
  const z = zone.value
  if (!z) return what
  if (z.mode === 'near') return `${what} autour de vous`
  return z.center ? `${what} près de ${z.name}` : `${what} à ${z.name}`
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
        <ClientOnly>
          <button type="button" class="zone" :aria-label="`Zone : ${areaLabel(zone)}. Changer`" @click="picker?.open()">
            <AppIcon name="pin" />
            <span>{{ areaLabel(zone) }}</span>
            <AppIcon name="chevron" />
          </button>
          <template #fallback>
            <button type="button" class="zone" disabled><AppIcon name="pin" /><span>{{ urlCity?.name ?? 'Tout le Togo' }}</span></button>
          </template>
        </ClientOnly>
      </div>
      <div class="chips" role="list">
        <button role="listitem" class="chip" :class="{ 'is-active': !categorie }" @click="setQuery({ categorie: undefined })">Tout</button>
        <button v-for="c in categories" :key="c.slug" role="listitem" class="chip" :class="{ 'is-active': categorie === c.slug }"
                @click="setQuery({ categorie: c.slug })">{{ c.name }}</button>
      </div>
      <div class="chips" role="group" aria-label="Filtres">
        <button v-for="[v, label] in dispoOptions" :key="v" class="chip" :aria-pressed="dispo === v"
                :class="{ 'is-active': dispo === v }" @click="setQuery({ dispo: dispo === v ? undefined : v })">{{ label }}</button>
        <button class="chip" :aria-pressed="ouvert" :class="{ 'is-active': ouvert }" @click="setQuery({ ouvert: ouvert ? undefined : '1' })">Ouvert maintenant</button>
        <label class="chip chip--select" :class="{ 'is-active': budget }">
          <span class="sr-only">Budget</span>
          <select :value="budget" @change="setQuery({ budget: Number(($event.target as HTMLSelectElement).value) ? ($event.target as HTMLSelectElement).value : undefined })">
            <option :value="0">Budget : sans limite</option>
            <option v-for="b in budgets" :key="b" :value="b">Jusqu'à {{ formatMoney(b) }}</option>
          </select>
        </label>
      </div>
    </header>

    <div class="bar">
    <p class="count muted" aria-live="polite">
      {{ pending ? 'Recherche…' : `${salons.length} salon${salons.length > 1 ? 's' : ''}` }}
      <template v-if="!pending && expandedTo"> · rien tout près, voici les plus proches (jusqu'à {{ expandedTo }} km)</template>
    </p>
      <div class="views" role="group" aria-label="Affichage">
        <button type="button" :aria-pressed="view === 'list'" @click="view = 'list'">Liste</button>
        <button type="button" :aria-pressed="view === 'map'" @click="view = 'map'"><AppIcon name="pin" /> Carte</button>
      </div>
    </div>

    <div v-if="pending && !salons.length" class="grid">
      <div v-for="i in 6" :key="i" class="skeleton card-skel" />
    </div>
    <div v-else-if="!salons.length" class="empty">
      <h2>Aucun salon pour cette recherche</h2>
      <template v-if="dispo || ouvert || budget">
        <p class="muted">Aucun salon ne correspond à tous ces filtres.</p>
        <button class="btn btn--secondary" @click="setQuery({ dispo: undefined, ouvert: undefined, budget: undefined })">Retirer les filtres</button>
      </template>
      <template v-else>
        <p class="muted">Essayez une autre prestation, un autre quartier ou une autre zone.</p>
        <button class="btn btn--secondary" @click="picker?.open()">Changer de zone</button>
      </template>
    </div>
    <ClientOnly v-else-if="view === 'map'">
      <SalonMap :salons="salons" :here="here" />
    </ClientOnly>
    <div v-else class="grid">
      <SalonCard v-for="(s, i) in salons" :key="s.slug" :salon="s" class="reveal" :style="{ '--i': i }" />
    </div>
    <AreaPicker ref="picker" @chosen="onChosen" />
  </div>
</template>

<style scoped>
.page { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; }
/* minmax(0, 1fr) : la rangée de filtres défile dans sa largeur au lieu d'élargir la page (téléphone). */
.head { display: grid; grid-template-columns: minmax(0, 1fr); gap: var(--space-4); margin-bottom: var(--space-6); }
.head h1 { font-size: clamp(2.2rem, 5vw, 4rem); line-height: 1.02; }
.filters { display: flex; gap: var(--space-3); flex-wrap: wrap; margin-top: var(--space-2); }
.search { position: relative; flex: 1 1 320px; }
.search .icon { position: absolute; left: var(--space-4); top: 50%; transform: translateY(-50%); color: var(--color-ink-muted); }
.search .input { padding-left: calc(var(--space-4) * 2 + 20px); }
.zone { display: inline-flex; align-items: center; gap: var(--space-2); padding: 0 var(--space-4); min-height: 52px; border: 1px solid var(--color-line);
  border-radius: var(--radius-pill); background: var(--color-surface); color: var(--color-ink); font: inherit; cursor: pointer; }
.zone :deep(.icon:first-child) { color: var(--color-decor); }
.zone:hover { border-color: var(--color-ink); }
.chips { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; padding-bottom: var(--space-1); }
.chip { flex: none; border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); cursor: pointer;
  transition: background var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out); }
.chip.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.chip--select { padding: 0; display: inline-flex; position: relative; } /* garde le libellé masqué dans la rangée qui défile */
.chip--select select { appearance: none; border: 0; background: transparent; color: inherit; font: inherit; padding: var(--space-2) var(--space-4); cursor: pointer; border-radius: var(--radius-pill); }
.chip--select option { color: var(--color-ink); background: var(--color-surface); }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
.bar { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); margin-bottom: var(--space-4); }
.count { margin: 0; font-size: var(--step--1); }
.views { display: inline-flex; padding: var(--space-1); gap: var(--space-1); background: var(--color-surface); border: 1px solid var(--color-line); border-radius: var(--radius-pill); flex: none; }
.views button { display: inline-flex; align-items: center; gap: var(--space-1); border: 0; background: transparent; color: var(--color-ink); font: inherit; font-size: var(--step--1);
  padding: var(--space-2) var(--space-4); border-radius: var(--radius-pill); cursor: pointer; }
.views button[aria-pressed="true"] { background: var(--color-ink); color: var(--color-on-ink); }
.views :deep(.icon) { width: 16px; height: 16px; }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: var(--space-4); }
.card-skel { aspect-ratio: 4 / 5; border-radius: var(--radius-lg); }
.empty { text-align: center; padding: var(--space-16) 0; display: grid; gap: var(--space-3); justify-items: center; }
.empty p { margin: 0; }
</style>
