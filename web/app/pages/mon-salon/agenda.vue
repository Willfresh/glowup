<script setup lang="ts">
/** Espace salon : agenda jour par jour, suivi des RDV et ajout d'une cliente venue sans réservation. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Agenda · GlowUp', robots: 'noindex' })

const { salon, load: loadSalon } = useProSalon()
const { error: toastError, show } = useToast()

const lome = (d: Date, opts: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat('fr-FR', { ...opts, timeZone: 'Africa/Lome' }).format(d)
const isoDay = (d: Date) => lome(d, { year: 'numeric', month: '2-digit', day: '2-digit' }).split('/').reverse().join('-')
const days = Array.from({ length: 21 }, (_, i) => {
  const d = new Date(Date.now() + i * 86400000)
  return { iso: isoDay(d), label: i === 0 ? 'Auj.' : lome(d, { weekday: 'short' }).replace('.', ''), day: lome(d, { day: 'numeric' }), weekday: ((d.getUTCDay() + 6) % 7) + 1 }
})
const day = ref(days[0].iso)
const bookings = ref<any[] | null>(null)
const loadError = ref('')

async function load() {
  bookings.value = null
  try {
    bookings.value = (await api<{ data: any[] }>('/pro/bookings', { query: { from: day.value, to: day.value } })).data
  } catch (e: any) {
    loadError.value = e.status === 404 ? "Créez d'abord votre salon." : e.message
    bookings.value = []
  }
}
watch(day, load)
onMounted(() => { loadSalon(); load() })

const openDays = computed(() => new Set((salon.value?.opening_hours ?? []).map((h: any) => h.weekday)))
const closedDates = computed(() => new Set((salon.value?.closures ?? []).map((c: any) => c.date)))
const isOff = (d: typeof days[number]) => !openDays.value.has(d.weekday) || closedDates.value.has(d.iso)
const time = (iso: string) => lome(new Date(iso), { hour: '2-digit', minute: '2-digit' })
const revenue = computed(() => (bookings.value ?? []).filter((b) => ['confirmed', 'completed'].includes(b.status)).reduce((n, b) => n + b.price, 0))
const statusLabels: Record<string, { label: string; tone: string }> = {
  confirmed: { label: 'Confirmé', tone: 'success' }, completed: { label: 'Terminé', tone: 'neutral' },
  no_show: { label: 'Absente', tone: 'danger' }, cancelled: { label: 'Annulé', tone: 'danger' },
}
const started = (b: any) => new Date(b.starts_at).getTime() <= Date.now()

async function act(b: any, action: 'complete' | 'no-show') {
  try {
    const res = (await api<{ data: any }>(`/pro/bookings/${b.reference}/${action}`, { method: 'POST' })).data
    bookings.value = bookings.value!.map((x) => (x.reference === b.reference ? res : x))
  } catch (e: any) {
    toastError(e.message)
  }
}
const cancelDialog = ref<{ open: () => void; close: () => void } | null>(null)
const cancelling = ref<any>(null)
function askCancel(b: any) {
  cancelling.value = b
  cancelDialog.value?.open()
}
async function cancel(reason: string) {
  try {
    const res = (await api<{ data: any }>(`/pro/bookings/${cancelling.value.reference}/cancel`, { method: 'POST', body: { reason } })).data
    bookings.value = bookings.value!.map((x) => (x.reference === res.reference ? res : x))
    cancelDialog.value?.close()
    show('Rendez-vous annulé : la cliente est prévenue (et remboursée si elle avait payé).')
  } catch (e: any) {
    toastError(e.message)
  }
}
async function write(b: any) {
  try {
    const c = (await api<{ data: { id: number } }>(`/pro/bookings/${b.reference}/conversation`, { method: 'POST' })).data
    await navigateTo({ path: `/mon-salon/messages/${c.id}`, query: { rdv: b.reference } })
  } catch (e: any) {
    toastError(e.message)
  }
}

// ---------- Cliente venue sans réservation ----------
const walkIn = ref<HTMLDialogElement>()
const wi = reactive({ service_id: null as number | null, starts_at: '', client_name: '', client_phone: '', note: '' })
const slots = ref<any[] | null>(null)
const wiErrors = ref<Record<string, string>>({})
const adding = ref(false)
async function openWalkIn() {
  await loadSalon()
  Object.assign(wi, { service_id: salon.value?.services?.find((s: any) => s.is_active)?.id ?? null, starts_at: '', client_name: '', client_phone: '', note: '' })
  wiErrors.value = {}
  walkIn.value?.showModal()
  loadSlots()
}
async function loadSlots() {
  slots.value = null
  wi.starts_at = ''
  if (!wi.service_id) return (slots.value = [])
  try {
    slots.value = (await api<{ data: { slots: any[] } }>('/pro/slots', { query: { service_id: wi.service_id, date: day.value } })).data.slots
  } catch {
    slots.value = []
  }
}
watch(() => wi.service_id, () => { if (walkIn.value?.open) loadSlots() })
async function addWalkIn() {
  adding.value = true
  wiErrors.value = {}
  try {
    await api('/pro/bookings', { method: 'POST', body: { ...wi, client_phone: wi.client_phone.trim() || undefined, note: wi.note.trim() || undefined } })
    walkIn.value?.close()
    show('Rendez-vous ajouté à l\'agenda')
    await load()
  } catch (e: any) {
    wiErrors.value = e.fields ?? {}
    if (!Object.keys(wiErrors.value).length) toastError(e.message)
    if (e.status === 409) loadSlots()
  } finally {
    adding.value = false
  }
}
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Agenda" />

    <div class="days" role="listbox" aria-label="Jour">
      <button v-for="d in days" :key="d.iso" role="option" type="button" class="day" :class="{ 'is-selected': day === d.iso, 'is-off': isOff(d) }"
              :aria-selected="day === d.iso" @click="day = d.iso">
        <span class="day__label">{{ d.label }}</span>
        <span class="day__num num">{{ d.day }}</span>
        <span v-if="isOff(d)" class="day__off">fermé</span>
      </button>
    </div>

    <div class="bar">
      <p class="muted">
        <template v-if="bookings">{{ bookings.length }} rendez-vous · <span class="num">{{ formatMoney(revenue) }}</span></template>
      </p>
      <button class="btn" type="button" @click="openWalkIn">+ Cliente sans réservation</button>
    </div>

    <p v-if="loadError" class="card">{{ loadError }}</p>
    <div v-else-if="!bookings" class="list"><span v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <p v-else-if="!bookings.length" class="card empty muted">Aucun rendez-vous ce jour-là.</p>
    <ul v-else class="list">
      <li v-for="(b, i) in bookings" :key="b.reference" class="rdv reveal" :class="{ 'is-done': b.status !== 'confirmed' }" :style="{ '--i': Math.min(i, 8) }">
        <span class="rdv__time num">{{ time(b.starts_at) }}<span class="muted small">{{ time(b.ends_at) }}</span></span>
        <span class="rdv__body">
          <span class="rdv__top">
            <strong>{{ b.client?.name ?? 'Cliente' }}</strong>
            <StatusPill :tone="statusLabels[b.status]?.tone ?? 'neutral'" :label="statusLabels[b.status]?.label ?? b.status" />
            <span v-if="b.source === 'salon'" class="muted small">Au salon</span>
          </span>
          <span class="muted">{{ b.service?.name }} · <span class="num">{{ formatMoney(b.price) }}</span><template v-if="b.client?.phone"> · <a :href="`tel:${b.client.phone}`" class="link">{{ b.client.phone }}</a></template></span>
          <span v-if="b.note" class="note">« {{ b.note }} »</span>
          <span v-if="b.client?.beauty_profile" class="beauty">
            <span class="beauty__title">Profil beauté</span>
            <template v-for="[key, label] in beautyFields" :key="key"><span v-if="b.client.beauty_profile[key]">{{ label }} : {{ b.client.beauty_profile[key] }}</span></template>
          </span>
          <span v-if="b.cancel_reason" class="muted small">Motif : {{ b.cancel_reason }}</span>
          <span v-if="b.status === 'confirmed'" class="actions">
            <button v-if="started(b)" type="button" class="btn btn--small" @click="act(b, 'complete')">Terminé</button>
            <button v-if="started(b)" type="button" class="btn btn--secondary btn--small" @click="act(b, 'no-show')">Absente</button>
            <button v-if="b.source !== 'salon'" type="button" class="btn btn--secondary btn--small" @click="write(b)">Message</button>
            <button v-if="!started(b)" type="button" class="link-danger" @click="askCancel(b)">Annuler</button>
          </span>
        </span>
      </li>
    </ul>

    <ReasonDialog ref="cancelDialog" title="Annuler ce rendez-vous ?" text="La cliente est prévenue avec votre motif ; si elle a payé, elle est remboursée."
                  label="Motif" placeholder="Empêchement, salon fermé…" confirm="Annuler le rendez-vous" danger @confirm="cancel" />

    <dialog ref="walkIn" class="dialog" @click.self="walkIn?.close()">
      <form class="dialog__body" @submit.prevent="addWalkIn">
        <h2>Cliente sans réservation</h2>
        <p class="muted small">Pour une cliente venue au salon ou qui a appelé : le créneau est bloqué, paiement sur place.</p>
        <div class="field">
          <label for="wi-srv">Prestation</label>
          <select id="wi-srv" v-model.number="wi.service_id" class="input">
            <option v-for="s in (salon?.services ?? []).filter((x: any) => x.is_active)" :key="s.id" :value="s.id">{{ s.name }} · {{ formatMoney(s.price) }}</option>
          </select>
        </div>
        <div class="field">
          <span class="label">Heure ({{ days.find((d) => d.iso === day)?.label }} {{ days.find((d) => d.iso === day)?.day }})</span>
          <div class="slots">
            <span v-if="!slots" class="muted small">Recherche des créneaux…</span>
            <span v-else-if="!slots.length" class="muted small">Plus de créneau libre ce jour-là pour cette prestation.</span>
            <button v-for="s in slots ?? []" :key="s.starts_at" type="button" class="slot num" :class="{ 'is-selected': wi.starts_at === s.starts_at }" @click="wi.starts_at = s.starts_at">{{ s.time }}</button>
          </div>
          <span v-if="wiErrors.starts_at" class="error small">{{ wiErrors.starts_at }}</span>
        </div>
        <div class="grid2">
          <div class="field">
            <label for="wi-name">Nom de la cliente</label>
            <input id="wi-name" v-model="wi.client_name" class="input" maxlength="80" required>
            <span v-if="wiErrors.client_name" class="error small">{{ wiErrors.client_name }}</span>
          </div>
          <div class="field">
            <label for="wi-phone">Téléphone (facultatif)</label>
            <input id="wi-phone" v-model="wi.client_phone" class="input" type="tel" placeholder="Pour lui envoyer un SMS">
            <span v-if="wiErrors.client_phone" class="error small">{{ wiErrors.client_phone }}</span>
          </div>
        </div>
        <div class="field">
          <label for="wi-note">Note (facultatif)</label>
          <input id="wi-note" v-model="wi.note" class="input" maxlength="280">
        </div>
        <div class="dialog__actions">
          <button type="button" class="btn btn--secondary" @click="walkIn?.close()">Annuler</button>
          <button class="btn" :disabled="adding || !wi.starts_at || !wi.client_name.trim()">{{ adding ? 'Ajout…' : 'Ajouter à l\'agenda' }}</button>
        </div>
      </form>
    </dialog>
  </div>
</template>

<style scoped>
.page { max-width: 960px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.days { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; margin: 0 calc(var(--gutter) * -1) var(--space-4); padding: 0 var(--gutter) var(--space-1); }
.days::-webkit-scrollbar { display: none; }
.day { flex: none; width: 60px; display: grid; justify-items: center; gap: 2px; padding: var(--space-2) 0; cursor: pointer; border-radius: var(--radius-md);
  border: 1px solid var(--color-line); background: var(--color-surface); color: var(--color-ink); font: inherit; transition: background var(--motion-base) var(--ease-out); }
.day__label { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .08em; }
.day__num { font-weight: 600; font-size: var(--step-1); }
.day__off { font-size: var(--step--2); color: var(--color-ink-muted); }
.day.is-off { opacity: .55; }
.day.is-selected { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); opacity: 1; }
.day.is-selected .day__off { color: inherit; }
.bar { display: flex; justify-content: space-between; align-items: center; gap: var(--space-4); margin-bottom: var(--space-4); flex-wrap: wrap; }
.bar p { margin: 0; }
.list { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-3); }
.skel { height: 96px; border-radius: var(--radius-md); }
.empty { text-align: center; }
.rdv { display: flex; gap: var(--space-4); padding: var(--space-4); border-radius: var(--radius-md); background: var(--color-surface); }
.rdv.is-done { opacity: .75; }
.rdv__time { display: grid; align-content: start; font-weight: 600; font-size: var(--step-1); min-width: 56px; }
.rdv__body { display: grid; gap: var(--space-1); flex: 1; min-width: 0; }
.rdv__top { display: flex; flex-wrap: wrap; align-items: center; gap: var(--space-2); }
.note { font-style: italic; }
.actions { display: flex; flex-wrap: wrap; gap: var(--space-2); align-items: center; margin-top: var(--space-2); }
.link { color: var(--color-primary); }
.link-danger { min-height: 44px; border: 0; background: none; color: var(--color-danger); font: inherit; font-weight: 500; cursor: pointer; }
.small { font-size: var(--step--1); }
.dialog { border: 0; border-radius: var(--radius-lg); padding: 0; width: min(560px, calc(100vw - 2 * var(--gutter))); background: var(--color-surface); color: var(--color-ink); }
.dialog::backdrop { background: rgb(0 0 0 / .4); }
.dialog__body { display: grid; gap: var(--space-4); padding: var(--space-6); max-height: 88vh; overflow-y: auto; }
.dialog__body h2, .dialog__body p { margin: 0; }
.field { display: grid; gap: var(--space-1); }
.label { font-size: var(--step--1); font-weight: 500; }
.grid2 { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-3); }
.slots { display: flex; flex-wrap: wrap; gap: var(--space-2); max-height: 180px; overflow-y: auto; }
.slot { min-height: 40px; padding: 0 var(--space-3); border-radius: var(--radius-pill); border: 1px solid var(--color-line); background: var(--color-bg); cursor: pointer; font: inherit; color: var(--color-ink); }
.slot.is-selected { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.dialog__actions { display: flex; justify-content: flex-end; gap: var(--space-2); flex-wrap: wrap; }
@media (max-width: 640px) { .grid2 { grid-template-columns: 1fr; } .bar .btn { width: 100%; } .dialog__actions .btn { flex: 1; } }
.beauty { display: grid; gap: 2px; padding: var(--space-2) var(--space-3); border-radius: var(--radius-sm); background: var(--color-bg); font-size: var(--step--1); }
.beauty__title { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .12em; color: var(--color-ink-muted); }
</style>
