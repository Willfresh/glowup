<script setup lang="ts">
/** Adresses de livraison (§20, H10) : proposées au moment de la livraison d'une commande. */
const toast = useToast()
const items = ref<any[] | null>(null)
const editing = ref<any | null>(null)
const label = ref('')
const address = ref('')
const position = ref<{ lat: number; lng: number } | null>(null)
const errors = ref<Record<string, string>>({})
const busy = ref(false)
const locating = ref(false)
const dialog = ref<HTMLDialogElement>()

async function load() {
  try { items.value = (await api<{ data: any[] }>('/me/addresses')).data } catch { items.value = [] }
}
onMounted(load)

function open(a: any | null = null) {
  editing.value = a
  label.value = a?.label ?? ''
  address.value = a?.address ?? ''
  position.value = a?.lat != null ? { lat: a.lat, lng: a.lng } : null
  errors.value = {}
  dialog.value?.showModal()
}

function locate() {
  if (!navigator.geolocation) return toast.error('Position indisponible dans ce navigateur.')
  locating.value = true
  navigator.geolocation.getCurrentPosition(
    (p) => { position.value = { lat: +p.coords.latitude.toFixed(6), lng: +p.coords.longitude.toFixed(6) }; locating.value = false },
    () => { locating.value = false; toast.error('Position refusée : décrivez simplement l\'adresse.') },
    { enableHighAccuracy: true, timeout: 15000 },
  )
}

async function save() {
  busy.value = true
  errors.value = {}
  try {
    const body = { label: label.value, address: address.value, lat: position.value?.lat ?? null, lng: position.value?.lng ?? null }
    await api(editing.value ? `/me/addresses/${editing.value.id}` : '/me/addresses', { method: editing.value ? 'PATCH' : 'POST', body })
    dialog.value?.close()
    toast.show('Adresse enregistrée.')
    load()
  } catch (e: any) {
    errors.value = e.fields ?? {}
    if (!Object.keys(errors.value).length) toast.error(e.message)
  } finally {
    busy.value = false
  }
}

async function remove(a: any) {
  if (!window.confirm(`Supprimer l'adresse « ${a.label} » ?`)) return
  try {
    await api(`/me/addresses/${a.id}`, { method: 'DELETE' })
    toast.show('Adresse supprimée.')
    load()
  } catch (e: any) {
    toast.error(e.message)
  }
}
</script>

<template>
  <section class="sec">
    <header class="sec__head">
      <div>
        <h2>Mes adresses</h2>
        <p class="muted">Proposées quand vous vous faites livrer une commande. Dix au plus.</p>
      </div>
      <button v-if="(items?.length ?? 0) < 10" type="button" class="btn btn--small" @click="open()"><AppIcon name="plus" /> Ajouter</button>
    </header>
    <div v-if="items === null" class="skeleton skel" />
    <div v-else-if="!items.length" class="card empty">
      <AppIcon name="pin" class="empty__icon" />
      <h3>Aucune adresse</h3>
      <p class="muted">Ajoutez la maison, le bureau… pour vous faire livrer en un geste.</p>
    </div>
    <div v-else class="set-list">
      <div v-for="a in items" :key="a.id" class="set-row">
        <span class="set-row__icon"><AppIcon :name="a.label.toLowerCase().includes('bureau') ? 'shop' : 'home'" /></span>
        <span class="set-row__text">
          <strong>{{ a.label }} <span v-if="a.lat != null" class="pos" title="Position enregistrée"><AppIcon name="pin" /></span></strong>
          <small>{{ a.address }}</small>
        </span>
        <button type="button" class="btn btn--secondary btn--small" @click="open(a)">Modifier</button>
        <button type="button" class="icon-btn" :aria-label="`Supprimer ${a.label}`" @click="remove(a)"><AppIcon name="trash" /></button>
      </div>
    </div>

    <dialog ref="dialog" class="dialog" @click.self="dialog?.close()">
      <form class="dialog__body" @submit.prevent="save">
        <h2>{{ editing ? 'Modifier l\'adresse' : 'Nouvelle adresse' }}</h2>
        <div class="choices">
          <button v-for="l in ['Maison', 'Bureau', 'Famille']" :key="l" type="button" class="choice" :aria-pressed="label === l" @click="label = l">{{ l }}</button>
        </div>
        <label class="field"><span>Nom</span><input v-model="label" class="input" maxlength="40" placeholder="Maison, Bureau…"><span v-if="errors.label" class="error">{{ errors.label }}</span></label>
        <label class="field"><span>Adresse ou repère</span><textarea v-model="address" class="input" rows="3" maxlength="255" placeholder="Quartier, rue, repère, couleur du portail…" /><span v-if="errors.address" class="error">{{ errors.address }}</span></label>
        <div class="locate">
          <span class="muted small"><AppIcon name="pin" /> {{ position ? 'Position enregistrée' : 'Position facultative : utile au livreur' }}</span>
          <button type="button" class="link-btn" :disabled="locating" @click="locate">{{ locating ? 'Localisation…' : position ? 'Mettre à jour' : 'Je suis ici' }}</button>
        </div>
        <div class="dialog__actions">
          <button type="button" class="btn btn--secondary" @click="dialog?.close()">Annuler</button>
          <button class="btn" :disabled="busy">{{ busy ? 'Enregistrement…' : 'Enregistrer' }}</button>
        </div>
      </form>
    </dialog>
  </section>
</template>

<style scoped>
.sec { display: grid; gap: var(--space-4); }
.sec__head { display: flex; justify-content: space-between; align-items: end; gap: var(--space-4); flex-wrap: wrap; }
.sec__head h2 { margin: 0; font-size: var(--step-2); }
.sec__head p { margin: var(--space-1) 0 0; }
.skel { height: 120px; border-radius: var(--radius-lg); }
.empty { text-align: center; display: grid; gap: var(--space-2); justify-items: center; padding: var(--space-8); }
.empty h3, .empty p { margin: 0; }
.empty__icon { width: 36px; height: 36px; color: var(--color-primary); }
.pos { color: var(--color-success); display: inline-grid; vertical-align: middle; }
.pos :deep(.icon) { width: 14px; height: 14px; }
.icon-btn { width: 40px; height: 40px; border: 0; background: none; color: var(--color-ink-muted); border-radius: var(--radius-pill); display: grid; place-items: center; cursor: pointer; flex: none; }
.icon-btn:hover { background: var(--color-bg); color: var(--color-danger); }
.dialog { border: 0; padding: 0; border-radius: var(--radius-lg); width: min(520px, calc(100vw - 32px)); background: var(--color-surface); color: var(--color-ink); box-shadow: var(--shadow-soft); }
.dialog::backdrop { background: color-mix(in oklab, var(--color-ink) 45%, transparent); }
.dialog__body { display: grid; gap: var(--space-4); padding: var(--space-6); }
.dialog__body h2 { margin: 0; }
.field span:first-child { font-weight: 500; font-size: var(--step--1); }
.locate { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); flex-wrap: wrap; }
.locate .muted { display: inline-flex; align-items: center; gap: var(--space-1); }
.link-btn { border: 0; background: none; color: var(--color-primary); cursor: pointer; font: inherit; font-weight: 500; min-height: 40px; }
.dialog__actions { display: flex; justify-content: flex-end; gap: var(--space-3); }
.small { font-size: var(--step--1); }
@media (max-width: 600px) {
  .set-row { flex-wrap: wrap; padding: var(--space-4); }
  .set-row__text { flex-basis: calc(100% - 56px); }
  .set-row .btn { margin-left: 56px; }
  .dialog__body { padding: var(--space-4); }
  .dialog__actions { flex-direction: column-reverse; }
  .dialog__actions .btn { width: 100%; }
}
</style>
