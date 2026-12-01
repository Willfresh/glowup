<script setup lang="ts">
/** Espace salon : horaires de la semaine (une plage par jour) et fermetures exceptionnelles. */
definePageMeta({ layout: 'salon', middleware: 'salon' })
useSeoMeta({ title: 'Horaires · GlowUp', robots: 'noindex' })

const { salon, load, set } = useProSalon()
const { error: toastError, show } = useToast()

type Day = { open: boolean; opens_at: string; closes_at: string }
const week = ref<Day[]>([])
const dirty = ref(false)
const saving = ref(false)

function fill(s: any) {
  week.value = Array.from({ length: 7 }, (_, i) => {
    const h = s.opening_hours.find((x: any) => x.weekday === i + 1)
    return { open: !!h, opens_at: h?.opens_at ?? '08:00', closes_at: h?.closes_at ?? '18:00' }
  })
  dirty.value = false
}
onMounted(async () => {
  const s = await load()
  if (s) fill(s)
})

const invalid = (d: Day) => d.open && d.closes_at <= d.opens_at
const canSave = computed(() => dirty.value && !week.value.some(invalid))

async function saveHours() {
  saving.value = true
  try {
    const hours = week.value.flatMap((d, i) => (d.open ? [{ weekday: i + 1, opens_at: d.opens_at, closes_at: d.closes_at }] : []))
    const s = (await api<{ data: any }>('/pro/hours', { method: 'PUT', body: { hours } })).data
    set(s)
    fill(s)
    show('Horaires enregistrés : les créneaux sont recalculés.')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    saving.value = false
  }
}
/** Copie les horaires du lundi sur les jours ouverts (gain de temps). */
function copyMonday() {
  const m = week.value[0]
  week.value = week.value.map((d, i) => (i === 0 || !d.open ? d : { ...d, opens_at: m.opens_at, closes_at: m.closes_at }))
  dirty.value = true
}

// ---------- Fermetures ----------
const today = new Date().toISOString().slice(0, 10)
const closure = reactive({ date: '', reason: '' })
const closureError = ref('')
async function addClosure() {
  closureError.value = ''
  try {
    await api('/pro/closures', { method: 'POST', body: { date: closure.date, reason: closure.reason.trim() || undefined } })
    closure.date = ''
    closure.reason = ''
    await load(true)
    show('Jour de fermeture ajouté')
  } catch (e: any) {
    closureError.value = e.fields?.date ?? e.message
  }
}
async function removeClosure(id: number) {
  try {
    await api(`/pro/closures/${id}`, { method: 'DELETE' })
    await load(true)
  } catch (e: any) {
    toastError(e.message)
  }
}
const longDate = (d: string) => new Intl.DateTimeFormat('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' }).format(new Date(`${d}T12:00:00Z`))
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Horaires" />
    <div v-if="salon === undefined" class="skeleton skel" />
    <p v-else-if="salon === null" class="card">Créez d'abord votre salon. <NuxtLink to="/mon-salon/fiche" class="link">Créer mon salon →</NuxtLink></p>
    <div v-else class="layout">
      <section class="card">
        <div class="section-head">
          <h2>Semaine</h2>
          <button type="button" class="link-btn" @click="copyMonday">Copier lundi sur les jours ouverts</button>
        </div>
        <ul class="week">
          <li v-for="(d, i) in week" :key="i" class="day" :class="{ 'is-closed': !d.open }">
            <label class="day__name">
              <input v-model="d.open" type="checkbox" @change="dirty = true">
              {{ weekdays[i] }}
            </label>
            <span v-if="d.open" class="day__hours">
              <input v-model="d.opens_at" type="time" class="input time" :aria-label="`Ouverture ${weekdays[i]}`" @input="dirty = true">
              <span aria-hidden="true">–</span>
              <input v-model="d.closes_at" type="time" class="input time" :class="{ 'is-invalid': invalid(d) }" :aria-label="`Fermeture ${weekdays[i]}`" @input="dirty = true">
            </span>
            <span v-else class="muted">Fermé</span>
          </li>
        </ul>
        <p v-if="week.some(invalid)" class="error small">La fermeture doit être après l'ouverture.</p>
        <button class="btn" :disabled="!canSave || saving" @click="saveHours">{{ saving ? 'Enregistrement…' : 'Enregistrer les horaires' }}</button>
      </section>

      <section class="card">
        <h2>Jours de fermeture</h2>
        <p class="muted small">Congés, jours fériés : aucun créneau n'est proposé ces jours-là.</p>
        <form class="closure" @submit.prevent="addClosure">
          <input v-model="closure.date" type="date" class="input" :min="today" required aria-label="Date de fermeture">
          <input v-model="closure.reason" class="input" maxlength="120" placeholder="Motif (facultatif)" aria-label="Motif">
          <button class="btn btn--secondary" :disabled="!closure.date">Ajouter</button>
        </form>
        <p v-if="closureError" class="error small">{{ closureError }}</p>
        <p v-if="!salon.closures.length" class="muted">Aucune fermeture prévue.</p>
        <ul v-else class="closures">
          <li v-for="c in salon.closures" :key="c.id">
            <span><strong class="cap">{{ longDate(c.date) }}</strong><span v-if="c.reason" class="muted"> · {{ c.reason }}</span></span>
            <button type="button" class="link-btn danger" @click="removeClosure(c.id)">Retirer</button>
          </li>
        </ul>
      </section>
    </div>
  </div>
</template>

<style scoped>
.page { min-width: 0; }
.skel { height: 420px; border-radius: var(--radius-lg); }
.layout { display: grid; grid-template-columns: 1.2fr 1fr; gap: var(--space-6); align-items: start; }
h2 { font-size: var(--step-1); margin: 0 0 var(--space-3); }
.section-head { display: flex; justify-content: space-between; align-items: baseline; gap: var(--space-3); flex-wrap: wrap; }
.week { list-style: none; margin: 0 0 var(--space-4); padding: 0; display: grid; }
.day { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); min-height: 56px; border-bottom: 1px solid var(--color-line); flex-wrap: wrap; }
.day:last-child { border-bottom: 0; }
.day__name { display: inline-flex; align-items: center; gap: var(--space-2); min-height: 44px; font-weight: 500; cursor: pointer; min-width: 120px; }
.day__name input { width: 18px; height: 18px; }
.day__hours { display: inline-flex; align-items: center; gap: var(--space-2); }
.time { width: 140px; }
.is-invalid { border-color: var(--color-danger); }
.closure { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); gap: var(--space-2); margin: var(--space-3) 0; }
.closure .input { min-width: 0; }
.closure .btn { grid-column: 1 / -1; }
.closures { list-style: none; margin: 0; padding: 0; display: grid; }
.closures li { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); min-height: 52px; border-bottom: 1px solid var(--color-line); }
.cap::first-letter { text-transform: uppercase; }
.link-btn { min-height: 44px; border: 0; background: none; color: var(--color-primary); font: inherit; font-weight: 500; cursor: pointer; }
.danger { color: var(--color-danger); }
.link { color: var(--color-primary); font-weight: 500; }
.small { font-size: var(--step--1); }
@media (max-width: 1180px) { .layout { grid-template-columns: 1fr; } }
@media (max-width: 520px) {
  .closure { grid-template-columns: 1fr; }
  .day__hours { width: 100%; }
  .time { flex: 1; width: auto; min-width: 0; }
}
</style>
