<script setup lang="ts">
/** Espace salon : articles de la boutique (ajout, photo, prix, disponible / en vente). CONCEPTION §18. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Mes articles · GlowUp', robots: 'noindex' })

const { error: toastError, show } = useToast()
const products = ref<any[] | null>(null)
const loadError = ref('')

async function load() {
  try {
    products.value = (await api<{ data: any[] }>('/pro/products')).data
    loadError.value = ''
  } catch (e: any) {
    loadError.value = e.message
  }
}
onMounted(load)

// ---------- Fiche d'édition ----------
const dialog = ref<HTMLDialogElement>()
const editing = ref<any | null>(null)
const form = reactive({ name: '', price: '', category: 'meches', description: '', in_stock: true, is_active: true })
const photo = ref<File | null>(null)
const preview = ref<string | null>(null)
const fieldErrors = ref<Record<string, string>>({})
const saving = ref(false)

function openEditor(p: any = null) {
  editing.value = p
  Object.assign(form, p
    ? { name: p.name, price: String(p.price), category: p.category, description: p.description ?? '', in_stock: p.in_stock, is_active: p.is_active }
    : { name: '', price: '', category: 'meches', description: '', in_stock: true, is_active: true })
  photo.value = null
  preview.value = p?.photo_thumb ?? p?.photo ?? null
  fieldErrors.value = {}
  dialog.value?.showModal()
}

function pickPhoto(e: Event) {
  const file = (e.target as HTMLInputElement).files?.[0]
  if (!file) return
  if (file.size > 5 * 1024 * 1024) return toastError('Photo trop lourde : 5 Mo au plus.')
  photo.value = file
  preview.value = URL.createObjectURL(file)
}

async function save() {
  saving.value = true
  fieldErrors.value = {}
  try {
    const body = {
      name: form.name.trim(),
      price: Number(String(form.price).replace(/\D/g, '')) || 0,
      category: form.category,
      description: form.description.trim() || null,
      in_stock: form.in_stock,
      is_active: form.is_active,
    }
    const saved = (await api<{ data: any }>(editing.value ? `/pro/products/${editing.value.id}` : '/pro/products', {
      method: editing.value ? 'PATCH' : 'POST', body,
    })).data
    if (photo.value) {
      const data = new FormData()
      data.append('image', photo.value)
      await api(`/pro/products/${saved.id}/photo`, { method: 'POST', body: data })
    }
    dialog.value?.close()
    show(editing.value ? 'Article enregistré' : 'Article ajouté à la boutique')
    await load()
  } catch (e: any) {
    fieldErrors.value = e.fields ?? {}
    if (!Object.keys(fieldErrors.value).length) toastError(e.message)
  } finally {
    saving.value = false
  }
}

async function remove() {
  if (!editing.value || !confirm('Supprimer cet article ? Les commandes déjà passées gardent son nom et son prix.')) return
  try {
    await api(`/pro/products/${editing.value.id}`, { method: 'DELETE' })
    dialog.value?.close()
    show('Article supprimé')
    await load()
  } catch (e: any) {
    toastError(e.message)
  }
}

/** Disponible / épuisé en un geste, sans ouvrir la fiche. */
async function toggleStock(p: any) {
  const next = !p.in_stock
  p.in_stock = next
  try {
    await api(`/pro/products/${p.id}`, { method: 'PATCH', body: { in_stock: next } })
  } catch (e: any) {
    p.in_stock = !next
    toastError(e.message)
  }
}
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Mes articles" />

    <div class="bar">
      <p class="muted">{{ products ? `${products.filter((p) => p.is_active).length} en vente` : '' }}</p>
      <button class="btn" type="button" @click="openEditor()">+ Ajouter un article</button>
    </div>

    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!products" class="list"><span v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!products.length" class="card empty">
      <h2>Aucun article</h2>
      <p class="muted">Vendez vos mèches, produits capillaires et soins : ils apparaissent sur votre fiche et dans la recherche.</p>
      <button class="btn" type="button" @click="openEditor()">Ajouter un article</button>
    </div>
    <ul v-else class="list">
      <li v-for="(p, i) in products" :key="p.id" class="row reveal" :style="{ '--i': Math.min(i, 8) }">
        <button type="button" class="row__main" @click="openEditor(p)">
          <span class="row__img">
            <img v-if="p.photo_thumb" :src="p.photo_thumb" alt="">
            <span v-else aria-hidden="true">{{ categoryLabel(p.category).charAt(0) }}</span>
          </span>
          <span class="row__text">
            <strong>{{ p.name }}</strong>
            <span class="muted small">
              <span class="num">{{ formatMoney(p.price) }}</span> · {{ categoryLabel(p.category) }}
              <template v-if="!p.is_active"> · <span class="warn">masqué</span></template>
            </span>
          </span>
        </button>
        <label class="switch">
          <input type="checkbox" :checked="p.in_stock" @change="toggleStock(p)">
          <span class="switch__track" aria-hidden="true" />
          <span class="small switch__label">{{ p.in_stock ? 'Disponible' : 'Épuisé' }}</span>
        </label>
      </li>
    </ul>

    <dialog ref="dialog" class="dialog" @click.self="dialog?.close()">
      <form class="dialog__body" @submit.prevent="save">
        <h2>{{ editing ? "Modifier l'article" : 'Nouvel article' }}</h2>
        <div class="photo">
          <span class="photo__preview">
            <img v-if="preview" :src="preview" alt="">
            <span v-else class="muted small">Pas de photo</span>
          </span>
          <label class="btn btn--secondary btn--small photo__pick">
            {{ preview ? 'Changer la photo' : 'Ajouter une photo' }}
            <input type="file" accept="image/jpeg,image/png,image/webp" class="sr-only" @change="pickPhoto">
          </label>
        </div>
        <div class="field">
          <label for="p-name">Nom de l'article</label>
          <input id="p-name" v-model="form.name" class="input" maxlength="120" required>
          <span v-if="fieldErrors.name" class="error small">{{ fieldErrors.name }}</span>
        </div>
        <div class="grid2">
          <div class="field">
            <label for="p-price">Prix (FCFA)</label>
            <input id="p-price" v-model="form.price" class="input" inputmode="numeric" required>
            <span v-if="fieldErrors.price" class="error small">{{ fieldErrors.price }}</span>
          </div>
          <div class="field">
            <label for="p-cat">Catégorie</label>
            <select id="p-cat" v-model="form.category" class="input">
              <option v-for="(label, k) in productCategories" :key="k" :value="k">{{ label }}</option>
            </select>
          </div>
        </div>
        <div class="field">
          <label for="p-desc">Description (facultatif)</label>
          <textarea id="p-desc" v-model="form.description" class="input" rows="3" maxlength="1000" placeholder="Couleur, taille, contenance…" />
        </div>
        <label class="check"><input v-model="form.in_stock" type="checkbox"> Disponible <span class="muted small">(sinon « épuisé », impossible à commander)</span></label>
        <label class="check"><input v-model="form.is_active" type="checkbox"> En vente <span class="muted small">(décochez pour masquer sans supprimer)</span></label>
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
.skel { height: 88px; border-radius: var(--radius-md); }
.empty { display: grid; gap: var(--space-3); justify-items: center; text-align: center; }
.empty h2, .empty p { margin: 0; }
.row { display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3); border-radius: var(--radius-md); background: var(--color-surface); }
.row__main { flex: 1; min-width: 0; display: flex; align-items: center; gap: var(--space-3); border: 0; background: none; padding: 0; text-align: left; font: inherit; color: inherit; cursor: pointer; }
.row__img { flex: none; width: 64px; height: 64px; border-radius: var(--radius-sm); overflow: hidden; display: grid; place-items: center;
  background: radial-gradient(120% 120% at 20% 15%, var(--color-decor-soft), var(--color-primary-soft)); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); }
.row__img img { width: 100%; height: 100%; object-fit: cover; }
.row__text { display: grid; gap: var(--space-1); min-width: 0; }
.row__text strong { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.warn { color: var(--color-danger); }
.small { font-size: var(--step--1); }
@media (max-width: 480px) { .switch__label { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); } }
.switch { flex: none; display: inline-flex; align-items: center; gap: var(--space-2); min-height: 44px; cursor: pointer; }
.switch input { position: absolute; opacity: 0; width: 1px; height: 1px; }
.switch__track { width: 44px; height: 26px; border-radius: var(--radius-pill); background: var(--color-line); position: relative; transition: background var(--motion-base) var(--ease-out); }
.switch__track::after { content: ""; position: absolute; top: 3px; left: 3px; width: 20px; height: 20px; border-radius: var(--radius-pill); background: var(--color-surface);
  transition: transform var(--motion-base) var(--ease-out); }
.switch input:checked + .switch__track { background: var(--color-success); }
.switch input:checked + .switch__track::after { transform: translateX(18px); }
.switch input:focus-visible + .switch__track { outline: 2px solid var(--color-ink); outline-offset: 2px; }
.dialog { border: 0; border-radius: var(--radius-lg); padding: 0; width: min(560px, calc(100vw - 2 * var(--gutter))); background: var(--color-surface); color: var(--color-ink); }
.dialog::backdrop { background: rgb(0 0 0 / .4); }
.dialog__body { display: grid; gap: var(--space-4); padding: var(--space-6); max-height: 85vh; overflow-y: auto; }
.dialog__body h2 { margin: 0; font-size: var(--step-2); }
.photo { display: flex; align-items: center; gap: var(--space-4); }
.photo__preview { width: 80px; height: 80px; border-radius: var(--radius-md); overflow: hidden; display: grid; place-items: center; background: var(--color-bg); font-size: var(--step-2); }
.photo__preview img { width: 100%; height: 100%; object-fit: cover; }
.photo__pick { cursor: pointer; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }
.field { display: grid; gap: var(--space-1); }
.grid2 { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-3); }
.check { display: flex; flex-wrap: wrap; align-items: center; gap: var(--space-2); min-height: 44px; }
.dialog__actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: var(--space-2); align-items: center; }
.link-danger { margin-right: auto; min-height: 44px; border: 0; background: none; color: var(--color-danger); font: inherit; font-weight: 500; cursor: pointer; }
@media (max-width: 640px) {
  .grid2 { grid-template-columns: 1fr; }
  .bar { flex-direction: column; align-items: stretch; }
  .dialog__actions .btn { flex: 1; }
}
</style>
