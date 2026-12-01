<script setup lang="ts">
/** Passer commande : articles, retrait au salon ou livraison (position), paiement au retrait ou en ligne. */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Ma commande · GlowUp', robots: 'noindex' })

const config = useRuntimeConfig()
const route = useRoute()
const slug = String(route.params.slug)
const { error: toastError } = useToast()
const { data: salonRes } = await useFetch<{ data: any }>(`/salons/${slug}`, { baseURL: config.public.apiBase, key: `salon-${slug}` })
const salon = computed(() => salonRes.value?.data)

const { cart, count, total, set, clear } = useCart(slug)
const lines = computed(() => Object.values(cart.value))

const delivery = ref(false)
const payOnline = ref(false)
const position = ref<{ lat: number; lng: number } | null>(null)
const locating = ref(false)
const address = ref('')
/** Adresses enregistrées dans le profil (§20) : un clic pour les reprendre. */
const saved = ref<any[]>([])
onMounted(() => api<{ data: any[] }>('/me/addresses').then((r) => { saved.value = r.data }).catch(() => {}))
function useSaved(a: any) {
  address.value = a.address
  if (a.lat != null) position.value = { lat: a.lat, lng: a.lng }
}
const note = ref('')
const sending = ref(false)

function locate() {
  if (!navigator.geolocation) return toastError('Votre navigateur ne donne pas la position. Décrivez l\'adresse ci-dessous.')
  locating.value = true
  navigator.geolocation.getCurrentPosition(
    (p) => { position.value = { lat: p.coords.latitude, lng: p.coords.longitude }; locating.value = false },
    () => { locating.value = false; toastError("Position refusée ou indisponible. Décrivez l'adresse ci-dessous : le salon vous appellera si besoin.") },
    { enableHighAccuracy: true, timeout: 20000 },
  )
}

async function submit() {
  if (delivery.value && !position.value && address.value.trim().length < 10) return toastError("Envoyez votre position, ou décrivez l'adresse (quartier, rue, repère).")
  sending.value = true
  try {
    const res = await api<{ data: { reference: string } }>('/orders', {
      method: 'POST',
      body: {
        salon: slug,
        items: cartLines(cart.value),
        fulfillment: delivery.value ? 'delivery' : 'pickup',
        ...(delivery.value ? { delivery_lat: position.value?.lat, delivery_lng: position.value?.lng, delivery_address: address.value.trim() || undefined } : {}),
        payment_mode: payOnline.value ? 'online' : 'on_site',
        note: note.value.trim() || undefined,
      },
    })
    clear()
    await navigateTo(`/commandes/${res.data.reference}`, { replace: true })
  } catch (e: any) {
    toastError(e.message)
  } finally {
    sending.value = false
  }
}
</script>

<template>
  <div class="page">
    <NuxtLink :to="`/boutique/${slug}`" class="back">← Boutique{{ salon ? ` de ${salon.name}` : '' }}</NuxtLink>
    <h1>Ma commande</h1>

    <ClientOnly>
      <div v-if="!count" class="card empty">
        <p>Votre panier est vide.</p>
        <NuxtLink :to="`/boutique/${slug}`" class="btn">Voir la boutique</NuxtLink>
      </div>
      <div v-else class="layout">
        <div class="steps">
          <section class="card">
            <h2>Articles</h2>
            <ul class="lines">
              <li v-for="l in lines" :key="l.product.id" class="line">
                <span class="line__name">{{ l.product.name }}<span class="muted small num"> · {{ formatMoney(l.product.price) }}</span></span>
                <span class="qty" role="group" :aria-label="`Quantité de ${l.product.name}`">
                  <button type="button" :aria-label="`Retirer un ${l.product.name}`" @click="set(l.product.id, l.quantity - 1)">−</button>
                  <span class="num">{{ l.quantity }}</span>
                  <button type="button" :aria-label="`Ajouter un ${l.product.name}`" :disabled="l.quantity >= MAX_PER_ITEM" @click="set(l.product.id, l.quantity + 1)">+</button>
                </span>
                <span class="num line__total">{{ formatMoney(l.product.price * l.quantity) }}</span>
              </li>
            </ul>
          </section>

          <section class="card">
            <h2>Comment recevoir vos articles ?</h2>
            <div class="choices" role="radiogroup" aria-label="Retrait ou livraison">
              <button type="button" role="radio" class="choice" :class="{ 'is-on': !delivery }" :aria-checked="!delivery" @click="delivery = false">
                <strong>Je passe au salon</strong><span class="muted small">{{ salon?.address ?? 'Retrait quand c\'est prêt' }}</span>
              </button>
              <button type="button" role="radio" class="choice" :class="{ 'is-on': delivery }" :aria-checked="delivery" @click="delivery = true">
                <strong>Livraison</strong><span class="muted small">Vous envoyez votre position. Le salon vous dit s'il y a des frais.</span>
              </button>
            </div>
            <Transition name="fold">
              <div v-if="delivery" class="delivery">
                <p :class="position ? 'ok' : 'muted'">{{ position ? '✓ Position enregistrée' : 'Position conseillée, pas encore envoyée' }}</p>
                <button type="button" class="btn btn--secondary" :disabled="locating" @click="locate">
                  {{ locating ? 'Localisation…' : position ? 'Mettre à jour ma position' : 'Envoyer ma position' }}
                </button>
                <div v-if="saved.length" class="choices" aria-label="Mes adresses">
                  <button v-for="a in saved" :key="a.id" type="button" class="choice" :aria-pressed="address === a.address" @click="useSaved(a)">{{ a.label }}</button>
                </div>
                <div class="field">
                  <label for="addr">Adresse ou repère pour le livreur</label>
                  <input id="addr" v-model="address" class="input" maxlength="255" placeholder="Quartier, repère, couleur du portail…">
                </div>
              </div>
            </Transition>
          </section>

          <section class="card">
            <h2>Paiement</h2>
            <div class="choices" role="radiogroup" aria-label="Paiement">
              <button type="button" role="radio" class="choice" :class="{ 'is-on': !payOnline }" :aria-checked="!payOnline" @click="payOnline = false">
                <strong>{{ delivery ? 'À la livraison' : 'Au retrait' }}</strong><span class="muted small">{{ delivery ? 'En espèces ou mobile money, au livreur.' : 'En espèces ou mobile money, directement au salon.' }}</span>
              </button>
              <button type="button" role="radio" class="choice" :class="{ 'is-on': payOnline }" :aria-checked="payOnline" @click="payOnline = true">
                <strong>En ligne</strong><span class="muted small">T-Money ou Flooz, une fois que le salon a confirmé avoir vos articles.</span>
              </button>
            </div>
            <div class="field">
              <label for="note">Note pour le salon (facultatif)</label>
              <textarea id="note" v-model="note" class="input" rows="2" maxlength="280" placeholder="Couleur, longueur, moment de livraison…" />
            </div>
          </section>
        </div>

        <aside class="card summary">
          <h2>Total</h2>
          <p class="sum"><span class="muted">{{ count }} article{{ count > 1 ? 's' : '' }}</span> <strong class="num">{{ formatMoney(total) }}</strong></p>
          <p v-if="delivery" class="muted small">Hors frais de livraison éventuels, annoncés par le salon.</p>
          <button class="btn" :disabled="sending" @click="submit">{{ sending ? 'Envoi…' : 'Envoyer la commande' }}</button>
          <p class="muted small">Le salon confirme qu'il a vos articles. Vous êtes prévenue à chaque étape.</p>
        </aside>
      </div>
    </ClientOnly>
  </div>
</template>

<style scoped>
.page { max-width: 1080px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.back { display: inline-flex; align-items: center; min-height: 44px; color: var(--color-primary); text-decoration: none; font-weight: 500; }
h1 { font-size: clamp(2rem, 5vw, 3.2rem); margin: var(--space-2) 0 var(--space-8); }
h2 { font-size: var(--step-1); margin: 0 0 var(--space-4); }
.layout { display: grid; grid-template-columns: 1fr 340px; gap: var(--space-6); align-items: start; }
.steps { display: grid; gap: var(--space-4); }
.empty { display: grid; gap: var(--space-4); justify-items: center; text-align: center; }
.lines { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-3); }
.line { display: grid; grid-template-columns: 1fr auto auto; gap: var(--space-4); align-items: center; }
.line__total { min-width: 90px; text-align: right; font-weight: 600; }
.qty { display: inline-flex; align-items: center; border: 1px solid var(--color-line); border-radius: var(--radius-pill); }
.qty button { width: 44px; height: 44px; border: 0; background: none; font-size: var(--step-1); cursor: pointer; color: var(--color-ink); }
.qty button:disabled { color: var(--color-line); cursor: not-allowed; }
.qty span { min-width: 24px; text-align: center; font-weight: 600; }
.choices { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-3); }
.choice { display: grid; gap: var(--space-1); text-align: left; padding: var(--space-4); border-radius: var(--radius-md); border: 1px solid var(--color-line);
  background: var(--color-bg); color: var(--color-ink); font: inherit; cursor: pointer; transition: border-color var(--motion-base) var(--ease-out), box-shadow var(--motion-base) var(--ease-out); }
.choice.is-on { border-color: var(--color-ink); box-shadow: inset 0 0 0 1px var(--color-ink); background: var(--color-surface); }
.delivery { display: grid; gap: var(--space-3); margin-top: var(--space-4); }
.delivery p { margin: 0; }
.ok { color: var(--color-success); font-weight: 500; }
.field { display: grid; gap: var(--space-1); margin-top: var(--space-4); }
.small { font-size: var(--step--1); }
.summary { position: sticky; top: calc(var(--space-16) + var(--space-8)); display: grid; gap: var(--space-3); }
.summary p { margin: 0; }
.sum { display: flex; justify-content: space-between; align-items: baseline; }
.sum strong { font-size: var(--step-2); }
.fold-enter-active, .fold-leave-active { transition: opacity var(--motion-base) var(--ease-out), transform var(--motion-base) var(--ease-out); }
.fold-enter-from, .fold-leave-to { opacity: 0; transform: translateY(-6px); }
@media (max-width: 860px) {
  .layout { grid-template-columns: 1fr; }
  .summary { position: static; }
  .choices { grid-template-columns: 1fr; }
  .line { grid-template-columns: 1fr auto; }
  .line__total { grid-column: 2; }
}
</style>
