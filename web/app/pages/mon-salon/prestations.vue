<script setup lang="ts">
/** Espace salon : prestations (nom, prix, durée, catégorie), masquer plutôt que supprimer si déjà réservée. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Prestations · GlowUp', robots: 'noindex' })

const config = useRuntimeConfig()
const { error: toastError, show } = useToast()
const { data: catRes } = await useFetch<{ data: any[] }>('/categories', { baseURL: config.public.apiBase, key: 'categories' })
const categories = computed(() => catRes.value?.data ?? [])
const services = ref<any[] | null>(null)
const loadError = ref('')

async function load() {
  try {
    services.value = (await api<{ data: any[] }>('/pro/services')).data
  } catch (e: any) {
    loadError.value = e.status === 404 ? "Créez d'abord votre salon." : e.message
  }
}
onMounted(load)

/** Durées proposées : multiples de 15 min (pas des créneaux), 8 h au plus. */
const durations = [15, 30, 45, 60, 75, 90, 120, 150, 180, 210, 240, 300, 360, 420, 480]
const durationLabel = (m: number) => (m < 60 ? `${m} min` : `${Math.floor(m / 60)} h${m % 60 ? ` ${String(m % 60).padStart(2, '0')}` : ''}`)

const dialog = ref<HTMLDialogElement>()
const editing = ref<any | null>(null)
const form = reactive({ name: '', price: '', duration_min: 60, category_id: null as number | null, description: '', is_active: true })
const errors = ref<Record<string, string>>({})
const saving = ref(false)

function open(s: any = null) {
  editing.value = s
  Object.assign(form, s
    ? { name: s.name, price: String(s.price), duration_min: s.duration_min, category_id: s.category_id ?? null, description: s.description ?? '', is_active: s.is_active }
    : { name: '', price: '', duration_min: 60, category_id: categories.value[0]?.id ?? null, description: '', is_active: true })
  errors.value = {}
  dialog.value?.showModal()
}

async function save() {
  saving.value = true
  errors.value = {}
  try {
    const body = { ...form, price: Number(String(form.price).replace(/\D/g, '')) || 0, description: form.description.trim() || null }
    await api(editing.value ? `/pro/services/${editing.value.id}` : '/pro/services', { method: editing.value ? 'PATCH' : 'POST', body })
    dialog.value?.close()
    show(editing.value ? 'Prestation enregistrée' : 'Prestation ajoutée')
    await load()
  } catch (e: any) {
    errors.value = e.fields ?? {}
    if (!Object.keys(errors.value).length) toastError(e.message)
  } finally {
    saving.value = false
  }
}

async function remove() {
  if (!editing.value || !confirm('Supprimer cette prestation ?')) return
  try {
    await api(`/pro/services/${editing.value.id}`, { method: 'DELETE' })
    dialog.value?.close()
    show('Prestation supprimée')
    await load()
  } catch (e: any) {
    // Déjà réservée (S5) : on propose de la masquer.
    toastError(e.message)
  }
}
const catName = (id: number | null) => categories.value.find((c) => c.id === id)?.name
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Prestations" />
    <div class="bar">
      <p class="muted">{{ services ? `${services.filter((s) => s.is_active).length} en ligne` : '' }}</p>
      <button v-if="!loadError" class="btn" type="button" @click="open()">+ Ajouter une prestation</button>
    </div>
    <p v-if="loadError" class="card">{{ loadError }} <NuxtLink to="/mon-salon/fiche" class="link">Créer mon salon →</NuxtLink></p>
    <div v-else-if="!services" class="list"><span v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!services.length" class="card empty">
      <h2>Aucune prestation</h2>
      <p class="muted">Ajoutez ce que vous proposez, avec le prix et la durée : les clientes réservent dessus.</p>
      <button class="btn" type="button" @click="open()">Ajouter une prestation</button>
    </div>
    <ul v-else class="list">
      <li v-for="(s, i) in services" :key="s.id" class="reveal" :style="{ '--i': Math.min(i, 8) }">
        <button type="button" class="row" :class="{ 'is-off': !s.is_active }" @click="open(s)">
          <span class="row__text">
            <strong>{{ s.name }}</strong>
            <span class="muted small">{{ durationLabel(s.duration_min) }}<template v-if="catName(s.category_id)"> · {{ catName(s.category_id) }}</template><template v-if="!s.is_active"> · masquée</template></span>
          </span>
          <span class="num price">{{ formatMoney(s.price) }}</span>
        </button>
      </li>
    </ul>

    <dialog ref="dialog" class="dialog" @click.self="dialog?.close()">
      <form class="dialog__body" @submit.prevent="save">
        <h2>{{ editing ? 'Modifier la prestation' : 'Nouvelle prestation' }}</h2>
        <div class="field">
          <label for="sv-name">Nom</label>
          <input id="sv-name" v-model="form.name" class="input" maxlength="120" required placeholder="Tresses box braids">
          <span v-if="errors.name" class="error small">{{ errors.name }}</span>
        </div>
        <div class="grid2">
          <div class="field">
            <label for="sv-price">Prix (FCFA)</label>
            <input id="sv-price" v-model="form.price" class="input" inputmode="numeric" required>
            <span v-if="errors.price" class="error small">{{ errors.price }}</span>
          </div>
          <div class="field">
            <label for="sv-dur">Durée</label>
            <select id="sv-dur" v-model.number="form.duration_min" class="input">
              <option v-for="d in durations" :key="d" :value="d">{{ durationLabel(d) }}</option>
            </select>
          </div>
        </div>
        <div class="field">
          <label for="sv-cat">Catégorie</label>
          <select id="sv-cat" v-model="form.category_id" class="input">
            <option :value="null">Aucune</option>
            <option v-for="c in categories" :key="c.id" :value="c.id">{{ c.name }}</option>
          </select>
        </div>
        <div class="field">
          <label for="sv-desc">Description (facultatif)</label>
          <textarea id="sv-desc" v-model="form.description" class="input" rows="3" maxlength="1000" />
        </div>
        <label class="check"><input v-model="form.is_active" type="checkbox"> En ligne <span class="muted small">(décochez pour la masquer sans la supprimer)</span></label>
        <div class="dialog__actions">
          <button v-if="editing" type="button" class="link-danger" @click="remove">Supprimer</button>
          <button type="button" class="btn btn--secondary" @click="dialog?.close()">Annuler</button>
          <button class="btn" :disabled="saving">{{ saving ? 'Enregistrement…' : 'Enregistrer' }}</button>
        </div>
      </form>
    </dialog>
  </div>
</template>

<style scoped>
.page { max-width: 880px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.bar { display: flex; justify-content: space-between; align-items: center; gap: var(--space-4); margin-bottom: var(--space-4); }
.bar p { margin: 0; }
.list { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-3); }
.skel { height: 76px; border-radius: var(--radius-md); }
.empty { display: grid; gap: var(--space-3); justify-items: center; text-align: center; }
.empty h2, .empty p { margin: 0; }
.row { width: 100%; display: flex; justify-content: space-between; align-items: center; gap: var(--space-4); padding: var(--space-4); border: 0; border-radius: var(--radius-md);
  background: var(--color-surface); font: inherit; color: inherit; text-align: left; cursor: pointer; transition: box-shadow var(--motion-base) var(--ease-out); }
.row:hover { box-shadow: var(--shadow-soft); }
.row.is-off { opacity: .6; }
.row__text { display: grid; gap: var(--space-1); }
.price { font-weight: 600; color: var(--color-primary); white-space: nowrap; }
.dialog { border: 0; border-radius: var(--radius-lg); padding: 0; width: min(520px, calc(100vw - 2 * var(--gutter))); background: var(--color-surface); color: var(--color-ink); }
.dialog::backdrop { background: rgb(0 0 0 / .4); }
.dialog__body { display: grid; gap: var(--space-4); padding: var(--space-6); max-height: 85vh; overflow-y: auto; }
.dialog__body h2 { margin: 0; font-size: var(--step-2); }
.field { display: grid; gap: var(--space-1); }
.grid2 { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-3); }
.check { display: flex; flex-wrap: wrap; align-items: center; gap: var(--space-2); min-height: 44px; }
.dialog__actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: var(--space-2); align-items: center; }
.link-danger { margin-right: auto; min-height: 44px; border: 0; background: none; color: var(--color-danger); font: inherit; font-weight: 500; cursor: pointer; }
.link { color: var(--color-primary); font-weight: 500; }
.small { font-size: var(--step--1); }
@media (max-width: 640px) { .grid2 { grid-template-columns: 1fr; } .bar { flex-direction: column; align-items: stretch; } .dialog__actions .btn { flex: 1; } }
</style>
