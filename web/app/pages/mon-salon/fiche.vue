<script setup lang="ts">
/** Espace salon : création (première fois) ou modification de la fiche, photos, position exacte. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Fiche du salon · GlowUp', robots: 'noindex' })

const config = useRuntimeConfig()
const { salon, load, set } = useProSalon()
const { error: toastError, show } = useToast()
const { data: citiesRes } = await useFetch<{ data: any[] }>('/cities', { baseURL: config.public.apiBase, key: 'cities-all', query: { all: 1 } })
const cities = computed(() => citiesRes.value?.data ?? [])

const form = reactive({ name: '', type: 'coiffure', description: '', phone: '', city: 'Lomé', district: '', address: '', seats: 1 })
const errors = ref<Record<string, string>>({})
const saving = ref(false)
const creating = computed(() => salon.value === null)

function fill(s: any) {
  Object.assign(form, {
    name: s.name, type: s.type, description: s.description ?? '', phone: s.phone ?? '', city: s.city,
    district: s.district ?? '', address: s.address ?? '', seats: s.seats ?? 1,
  })
}
onMounted(async () => {
  const s = await load()
  if (s) fill(s)
})

async function save() {
  saving.value = true
  errors.value = {}
  try {
    const body = { ...form, description: form.description.trim() || null, phone: form.phone.trim() || null, district: form.district.trim() || null, address: form.address.trim() || null }
    const s = (await api<{ data: any }>('/pro/salon', { method: creating.value ? 'POST' : 'PATCH', body })).data
    set(s)
    fill(s)
    show(creating.value ? 'Salon créé : ajoutez maintenant vos prestations et vos horaires.' : 'Fiche enregistrée')
  } catch (e: any) {
    errors.value = e.fields ?? {}
    if (!Object.keys(errors.value).length) toastError(e.message)
  } finally {
    saving.value = false
  }
}

// ---------- Photos ----------
const uploading = ref('')
async function upload(e: Event, kind: 'cover' | 'photos') {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (!file) return
  if (file.size > 5 * 1024 * 1024) return toastError('Photo trop lourde : 5 Mo au plus.')
  uploading.value = kind
  try {
    const data = new FormData()
    data.append('image', file)
    await api(`/pro/salon/${kind}`, { method: 'POST', body: data })
    await load(true)
    show(kind === 'cover' ? 'Photo de couverture mise à jour' : 'Photo ajoutée')
  } catch (err: any) {
    toastError(err.message)
  } finally {
    uploading.value = ''
  }
}
async function removePhoto(id: number) {
  if (!confirm('Retirer cette photo de votre fiche ?')) return
  try {
    await api(`/pro/salon/photos/${id}`, { method: 'DELETE' })
    await load(true)
  } catch (e: any) {
    toastError(e.message)
  }
}

// ---------- Position exacte (relevée au salon) ----------
const locating = ref(false)
function locate() {
  if (!navigator.geolocation) return toastError("Votre navigateur ne donne pas la position.")
  locating.value = true
  navigator.geolocation.getCurrentPosition(async (p) => {
    // Comme dans l'appli : une position trop vague placerait le salon au mauvais endroit.
    if (p.coords.accuracy > 150) {
      locating.value = false
      return toastError(`Position trop imprécise (± ${Math.round(p.coords.accuracy)} m). Réessayez sur un téléphone, au salon, près d'une fenêtre.`)
    }
    try {
      const s = (await api<{ data: any }>('/pro/salon', { method: 'PATCH', body: { latitude: p.coords.latitude, longitude: p.coords.longitude } })).data
      set(s)
      show('Position du salon enregistrée')
    } catch (e: any) {
      toastError(e.message)
    } finally {
      locating.value = false
    }
  }, () => {
    locating.value = false
    toastError('Position refusée ou indisponible. Autorisez la localisation pour ce site, puis réessayez.')
  }, { enableHighAccuracy: true, timeout: 20000 })
}
</script>

<template>
  <div class="page">
    <SalonSpaceNav :title="creating ? 'Créer mon salon' : 'Fiche & photos'" />
    <div v-if="salon === undefined" class="skeleton skel" />
    <div v-else class="layout">
      <form class="card form" @submit.prevent="save">
        <h2>Informations</h2>
        <div class="field">
          <label for="s-name">Nom du salon</label>
          <input id="s-name" v-model="form.name" class="input" maxlength="120" required>
          <span v-if="errors.name" class="error small">{{ errors.name }}</span>
        </div>
        <div class="grid2">
          <div class="field">
            <label for="s-type">Type</label>
            <select id="s-type" v-model="form.type" class="input">
              <option v-for="(label, k) in salonTypes" :key="k" :value="k">{{ label }}</option>
            </select>
          </div>
          <div class="field">
            <label for="s-seats">Postes (clientes en même temps)</label>
            <input id="s-seats" v-model.number="form.seats" class="input" type="number" min="1" max="30">
            <span v-if="errors.seats" class="error small">{{ errors.seats }}</span>
          </div>
        </div>
        <div class="field">
          <label for="s-desc">Présentation</label>
          <textarea id="s-desc" v-model="form.description" class="input" rows="4" maxlength="2000" placeholder="Votre spécialité, l'ambiance, ce qui vous distingue…" />
        </div>
        <div class="grid2">
          <div class="field">
            <label for="s-city">Ville</label>
            <select id="s-city" v-model="form.city" class="input">
              <option v-for="c in cities" :key="c.slug" :value="c.name">{{ c.name }}</option>
            </select>
            <span v-if="errors.city" class="error small">{{ errors.city }}</span>
          </div>
          <div class="field">
            <label for="s-district">Quartier</label>
            <input id="s-district" v-model="form.district" class="input" maxlength="80" placeholder="Bè, Tokoin…">
          </div>
        </div>
        <div class="field">
          <label for="s-address">Adresse</label>
          <input id="s-address" v-model="form.address" class="input" maxlength="255" placeholder="Rue, repère">
        </div>
        <div class="field">
          <label for="s-phone">Téléphone du salon</label>
          <input id="s-phone" v-model="form.phone" class="input" type="tel" placeholder="+228 90 00 00 00">
          <span v-if="errors.phone" class="error small">{{ errors.phone }}</span>
        </div>
        <button class="btn" :disabled="saving">{{ saving ? 'Enregistrement…' : creating ? 'Créer mon salon' : 'Enregistrer' }}</button>
      </form>

      <div v-if="salon" class="col">
        <section class="card">
          <h2>Photo de couverture</h2>
          <div class="cover">
            <img v-if="salon.cover" :src="salon.cover" alt="Couverture du salon">
            <span v-else class="muted small">Pas encore de photo : c'est la première chose que voient les clientes.</span>
          </div>
          <label class="btn btn--secondary btn--small pick">
            {{ uploading === 'cover' ? 'Envoi…' : salon.cover ? 'Changer la couverture' : 'Ajouter une couverture' }}
            <input type="file" accept="image/jpeg,image/png,image/webp" class="sr-only" :disabled="!!uploading" @change="upload($event, 'cover')">
          </label>
        </section>

        <section class="card">
          <h2>Galerie <span class="muted small">({{ salon.photos.length }}/12)</span></h2>
          <div class="gallery">
            <figure v-for="p in salon.photos" :key="p.id" class="gallery__item">
              <img v-if="p.url" :src="p.url" alt="">
              <button type="button" class="gallery__del" :aria-label="'Retirer la photo'" @click="removePhoto(p.id)">×</button>
            </figure>
            <label v-if="salon.photos.length < 12" class="gallery__add">
              {{ uploading === 'photos' ? 'Envoi…' : '+ Photo' }}
              <input type="file" accept="image/jpeg,image/png,image/webp" class="sr-only" :disabled="!!uploading" @change="upload($event, 'photos')">
            </label>
          </div>
        </section>

        <section class="card">
          <h2>Position sur la carte</h2>
          <p class="muted small">{{ salon.location_exact ? 'Position exacte enregistrée : les clientes voient votre salon sur la carte et l\'itinéraire.' : 'Pour l\'instant, votre salon est placé au centre de la ville. Relevez sa position depuis le salon.' }}</p>
          <ClientOnly><SalonMap v-if="salon.location_exact" :salons="[salon]" mini class="map" /></ClientOnly>
          <button type="button" class="btn btn--secondary" :disabled="locating" @click="locate">{{ locating ? 'Localisation…' : 'Je suis au salon : enregistrer la position' }}</button>
        </section>
      </div>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 1040px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.skel { height: 420px; border-radius: var(--radius-lg); }
.layout { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-6); align-items: start; }
.col { display: grid; gap: var(--space-4); }
.form { display: grid; gap: var(--space-4); }
h2 { font-size: var(--step-1); margin: 0 0 var(--space-3); }
.form h2 { margin: 0; }
.field { display: grid; gap: var(--space-1); }
.grid2 { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-3); }
.cover { aspect-ratio: 16 / 9; border-radius: var(--radius-md); overflow: hidden; background: var(--color-bg); display: grid; place-items: center; padding: var(--space-4); margin-bottom: var(--space-3); text-align: center; }
.cover img { width: calc(100% + 2 * var(--space-4)); height: calc(100% + 2 * var(--space-4)); object-fit: cover; }
.pick { cursor: pointer; }
.gallery { display: grid; grid-template-columns: repeat(auto-fill, minmax(96px, 1fr)); gap: var(--space-2); }
.gallery__item { position: relative; margin: 0; aspect-ratio: 1; border-radius: var(--radius-sm); overflow: hidden; background: var(--color-bg); }
.gallery__item img { width: 100%; height: 100%; object-fit: cover; }
.gallery__del { position: absolute; top: 4px; right: 4px; width: 32px; height: 32px; border-radius: var(--radius-pill); border: 0; background: rgb(0 0 0 / .6); color: #fff; font-size: 18px; cursor: pointer; }
.gallery__add { aspect-ratio: 1; border-radius: var(--radius-sm); border: 1px dashed var(--color-line); display: grid; place-items: center; cursor: pointer; font-size: var(--step--1); font-weight: 500; }
.map { margin: var(--space-3) 0; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }
.small { font-size: var(--step--1); }
@media (max-width: 860px) { .layout { grid-template-columns: 1fr; } }
@media (max-width: 520px) { .grid2 { grid-template-columns: 1fr; } }
</style>
