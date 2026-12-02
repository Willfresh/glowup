<script setup lang="ts">
/**
 * Choix de la zone : « Autour de moi » ou une ville (CONCEPTION §13).
 * Jamais bloquant : si la position échoue, la liste des villes reste là (L2).
 */
const { area, choose, locate } = useArea()
const emit = defineEmits<{ chosen: [area: Area | null] }>()
const { data: cities, pending } = useCities()

const dialog = ref<HTMLDialogElement>()
const filter = ref('')
const locating = ref(false)
const locateError = ref('')

const shown = computed(() => (cities.value?.data ?? []).filter((c) => !filter.value || fold(c.name).includes(fold(filter.value))))
const withSalons = computed(() => shown.value.filter((c) => c.salons_count > 0))
const others = computed(() => shown.value.filter((c) => c.salons_count === 0))

function open() {
  filter.value = ''
  locateError.value = ''
  dialog.value?.showModal()
}
function close() {
  dialog.value?.close()
}
async function aroundMe() {
  locating.value = true
  locateError.value = ''
  try {
    emit('chosen', await locate())
    close()
  } catch (e: any) {
    locateError.value = `${e.message} Choisissez plutôt une ville.`
  } finally {
    locating.value = false
  }
}
function pick(c: City | null) {
  const next = c ? cityArea(c) : null
  choose(next)
  emit('chosen', next)
  close()
}
const isCity = (slug: string) => area.value?.mode === 'city' && area.value.slug === slug
defineExpose({ open })
</script>

<template>
  <dialog ref="dialog" class="picker" aria-labelledby="picker-title" @click.self="close">
    <div class="picker__body">
      <header class="picker__head">
        <div>
          <span class="eyebrow">Zone de recherche</span>
          <h2 id="picker-title">Où cherchez-vous&nbsp;?</h2>
        </div>
        <button class="icon-btn" type="button" aria-label="Fermer" @click="close"><AppIcon name="close" /></button>
      </header>

      <button type="button" class="near" :disabled="locating" @click="aroundMe">
        <span class="near__icon"><AppIcon name="pin" /></span>
        <span class="near__text">
          <strong>Autour de moi</strong>
          <span>{{ locating ? 'Recherche de votre position…' : 'Les salons les plus proches, triés par distance' }}</span>
        </span>
        <AppIcon v-if="area?.mode === 'near'" name="check" />
      </button>
      <p v-if="locateError" class="error" role="alert">{{ locateError }}</p>
      <p class="muted small">Votre position est arrondie au kilomètre et reste dans votre navigateur.</p>

      <label class="search">
        <AppIcon name="search" />
        <input v-model="filter" class="input" type="search" placeholder="Rechercher une ville" aria-label="Rechercher une ville">
      </label>

      <div class="list">
        <div v-if="pending" class="list__skel" role="status" aria-label="Chargement des villes">
          <span v-for="i in 5" :key="i" class="skeleton" />
        </div>
        <button v-if="!filter" type="button" class="city" :class="{ 'is-active': !area }" @click="pick(null)">
          <span><strong>Tout le Togo</strong><span class="muted small">Les mieux notés, toutes villes</span></span>
          <AppIcon v-if="!area" name="check" />
        </button>
        <button v-for="c in withSalons" :key="c.slug" type="button" class="city" :class="{ 'is-active': isCity(c.slug) }" @click="pick(c)">
          <span><strong>{{ c.name }}</strong><span class="muted small">{{ c.salons_count }} salon{{ c.salons_count > 1 ? 's' : '' }}</span></span>
          <AppIcon v-if="isCity(c.slug)" name="check" />
        </button>
        <p v-if="others.length" class="eyebrow list__sep">Pas encore de salon · on vous montre les plus proches</p>
        <button v-for="c in others" :key="c.slug" type="button" class="city" :class="{ 'is-active': isCity(c.slug) }" @click="pick(c)">
          <span><strong>{{ c.name }}</strong><span class="muted small">Région {{ c.region }}</span></span>
          <AppIcon v-if="isCity(c.slug)" name="check" />
        </button>
        <p v-if="!pending && !shown.length" class="muted">Cette ville n'est pas encore dans la liste. Essayez « Autour de moi ».</p>
      </div>
    </div>
  </dialog>
</template>

<style scoped>
.picker { border: 0; padding: 0; border-radius: var(--radius-lg); width: min(560px, calc(100vw - 32px)); max-height: min(780px, calc(100dvh - 32px));
  background: var(--color-surface); color: var(--color-ink); box-shadow: var(--shadow-soft); }
.picker::backdrop { background: color-mix(in oklab, var(--color-ink) 45%, transparent); }
.picker__body { display: grid; gap: var(--space-4); padding: var(--space-6); }
.picker__head { display: flex; justify-content: space-between; align-items: start; gap: var(--space-4); }
.picker__head h2 { margin: var(--space-1) 0 0; }
.icon-btn { border: 0; background: var(--color-bg); border-radius: var(--radius-pill); width: 40px; height: 40px; display: grid; place-items: center; cursor: pointer; color: var(--color-ink); flex: none; }
.near { display: flex; align-items: center; gap: var(--space-4); padding: var(--space-4); border: 0; border-radius: var(--radius-lg);
  background: var(--color-ink); color: var(--color-on-ink); text-align: left; cursor: pointer; font: inherit; }
.near:disabled { opacity: .8; cursor: progress; }
.near__icon { width: 44px; height: 44px; border-radius: var(--radius-pill); display: grid; place-items: center; flex: none;
  background: color-mix(in oklab, var(--color-on-ink) 14%, transparent); }
.near__text { display: grid; gap: var(--space-1); flex: 1; }
.near__text span { font-size: var(--step--1); opacity: .8; }
.search { position: relative; display: block; }
.search :deep(.icon) { position: absolute; left: var(--space-4); top: 50%; transform: translateY(-50%); color: var(--color-ink-muted); }
.search .input { padding-left: calc(var(--space-4) * 2 + 20px); width: 100%; }
.list { display: grid; gap: var(--space-1); overflow: auto; max-height: 36dvh; }
.list__skel { display: grid; gap: var(--space-2); padding: var(--space-2); }
.list__skel .skeleton { height: 44px; }
.list__skel .skeleton:nth-child(odd) { width: 70%; }
.list__sep { margin: var(--space-3) 0 var(--space-1); }
.city { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); padding: var(--space-3) var(--space-2); border: 0;
  border-radius: var(--radius-md); background: transparent; color: inherit; text-align: left; cursor: pointer; font: inherit; }
.city > span { display: grid; }
.city:hover, .city.is-active { background: var(--color-bg); }
.small { font-size: var(--step--1); }
p { margin: 0; }
</style>
