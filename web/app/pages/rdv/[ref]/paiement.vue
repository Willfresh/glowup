<script setup lang="ts">
/** Paiement d'une réservation : T-Money ou Flooz, attente de validation, démo simulable. */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Paiement · GlowUp', robots: 'noindex' })

const route = useRoute()
const reference = String(route.params.ref)
const { user } = useSession()
const { error: toastError } = useToast()

const booking = ref<any>(null)
const loadError = ref('')
// Mobile money par défaut du profil (§20), sinon T-Money et le numéro du compte.
const method = ref<'tmoney' | 'flooz'>(user.value?.payment_provider ?? 'tmoney')
const phone = ref(user.value?.payment_phone ?? user.value?.phone ?? '')
const busy = ref(false)
const now = ref(Date.now())
let tick: ReturnType<typeof setInterval> | undefined
let poll: ReturnType<typeof setInterval> | undefined

async function load() {
  try {
    booking.value = (await api<{ data: any }>(`/bookings/${reference}`)).data
    if (booking.value.status === 'confirmed') {
      clearInterval(poll)
      await navigateTo(`/rdv/${reference}`, { replace: true })
    }
  } catch (e: any) {
    loadError.value = e.message
  }
}
onMounted(() => {
  load()
  tick = setInterval(() => { now.value = Date.now() }, 1000)
})
onBeforeUnmount(() => { clearInterval(tick); clearInterval(poll) })

const remaining = computed(() => {
  if (!booking.value?.expires_at) return 0
  return Math.max(0, Math.floor((new Date(booking.value.expires_at).getTime() - now.value) / 1000))
})
const countdown = computed(() => `${String(Math.floor(remaining.value / 60)).padStart(2, '0')}:${String(remaining.value % 60).padStart(2, '0')}`)
const waiting = computed(() => booking.value?.payment?.status === 'pending')
const time = (iso: string) => formatDateTime(iso).split(', ')[1]

async function pay() {
  busy.value = true
  try {
    await api(`/bookings/${reference}/pay`, { method: 'POST', body: { method: method.value, phone: phone.value } })
    await load()
    clearInterval(poll)
    poll = setInterval(async () => {
      await load()
      if (booking.value?.payment?.status === 'failed') clearInterval(poll)
    }, 3000)
  } catch (e: any) {
    toastError(e.message)
  } finally {
    busy.value = false
  }
}

/** Démo uniquement (passerelle « fake ») : simule la réponse de l'opérateur. */
async function simulate(ok: boolean) {
  try {
    await api(`/dev/payments/${booking.value.payment.id}/simulate`, { method: 'POST', body: { status: ok ? 'succeeded' : 'failed' } })
    await load()
  } catch (e: any) {
    toastError(e.message)
  }
}
const methods = [{ v: 'tmoney', l: 'T-Money' }, { v: 'flooz', l: 'Flooz' }] as const
</script>

<template>
  <div class="page">
    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!booking" class="skeleton skel" />
    <div v-else class="grid">
      <section class="recap">
        <img v-if="booking.salon.cover" :src="booking.salon.cover" alt="" class="recap__img">
        <div class="recap__body">
          <span class="eyebrow">Récapitulatif</span>
          <h1>{{ booking.service.name }}</h1>
          <p>chez <strong>{{ booking.salon.name }}</strong></p>
          <p class="when">{{ formatDate(booking.starts_at) }} à <span class="num">{{ time(booking.starts_at) }}</span></p>
          <p class="total"><span class="muted">Total</span> <strong class="num">{{ formatMoney(booking.price) }}</strong></p>
        </div>
      </section>

      <section class="card pay">
        <template v-if="booking.status === 'pending_payment' && remaining > 0">
          <p class="hold"><span class="hold__dot" /> Créneau gardé <strong class="num">{{ countdown }}</strong></p>

          <template v-if="!waiting">
            <h2>Payer</h2>
            <div class="methods" role="radiogroup" aria-label="Moyen de paiement">
              <button v-for="m in methods" :key="m.v" role="radio" class="method" :class="{ 'is-selected': method === m.v }"
                      :aria-checked="method === m.v" @click="method = m.v">{{ m.l }}</button>
              <button class="method" disabled>Carte · bientôt</button>
            </div>
            <div class="field">
              <label for="phone">Numéro {{ method === 'tmoney' ? 'T-Money' : 'Flooz' }}</label>
              <input id="phone" v-model="phone" class="input" type="tel" placeholder="+228 90 00 00 00" autocomplete="tel">
            </div>
            <p class="muted small">{{ cancellationNote(booking.starts_at) }}</p>
            <button class="btn" :disabled="busy || !phone" @click="pay">{{ busy ? 'Envoi…' : `Payer ${formatMoney(booking.price)}` }}</button>
            <p v-if="booking.payment?.status === 'failed'" class="error">Le paiement n'a pas abouti. Vous pouvez réessayer.</p>
          </template>

          <template v-else>
            <h2>Validez sur votre téléphone</h2>
            <p class="muted">{{ booking.payment.instructions ?? 'Une demande de paiement a été envoyée sur votre numéro. Composez votre code secret pour valider.' }}</p>
            <div class="loader" aria-hidden="true"><span /><span /><span /></div>
            <p class="muted small">Cette page se met à jour toute seule.</p>
            <div v-if="booking.payment.is_demo" class="demo">
              <span class="eyebrow">Mode démo</span>
              <button class="btn btn--small" @click="simulate(true)">Simuler la validation</button>
              <button class="btn btn--secondary btn--small" @click="simulate(false)">Simuler un refus</button>
            </div>
          </template>
        </template>
        <template v-else>
          <h2>Délai dépassé</h2>
          <p class="muted">Le créneau n'est plus gardé. Refaites une réservation, c'est rapide.</p>
          <NuxtLink :to="`/salons/${booking.salon.slug}`" class="btn">Choisir un autre créneau</NuxtLink>
        </template>
      </section>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 1040px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; }
.skel { height: 360px; border-radius: var(--radius-lg); }
.grid { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-8); align-items: start; }
.recap { display: grid; gap: var(--space-6); }
.recap__img { width: 100%; aspect-ratio: 16 / 10; object-fit: cover; border-radius: var(--radius-lg); }
.recap__body { display: grid; gap: var(--space-2); }
.recap h1 { font-size: var(--step-4); line-height: 1.05; }
.recap p { margin: 0; }
.when::first-letter { text-transform: uppercase; }
.total { display: flex; justify-content: space-between; align-items: baseline; padding-top: var(--space-4); border-top: 1px solid var(--color-line); }
.total strong { font-size: var(--step-2); }
.pay { display: grid; gap: var(--space-4); }
.pay h2 { font-size: var(--step-2); }
.pay p { margin: 0; }
.hold { display: flex; align-items: center; gap: var(--space-2); font-size: var(--step--1); color: var(--color-warning); }
.hold__dot { width: 8px; height: 8px; border-radius: var(--radius-pill); background: var(--color-warning); animation: pulse calc(var(--motion-base) * 3) ease-in-out infinite; }
@keyframes pulse { 50% { opacity: .3; } }
.methods { display: grid; grid-template-columns: repeat(3, 1fr); gap: var(--space-2); }
.method { padding: var(--space-4) var(--space-2); border-radius: var(--radius-md); border: 1px solid var(--color-line); background: var(--color-surface); cursor: pointer; font-weight: 500; }
.method.is-selected { border-color: var(--color-ink); box-shadow: inset 0 0 0 1px var(--color-ink); }
.method:disabled { opacity: .45; cursor: not-allowed; font-weight: 400; font-size: var(--step--1); }
.loader { display: flex; gap: var(--space-2); }
.loader span { width: 10px; height: 10px; border-radius: var(--radius-pill); background: var(--color-primary); animation: pulse calc(var(--motion-base) * 2) ease-in-out infinite; }
.loader span:nth-child(2) { animation-delay: calc(var(--motion-base) * .3); }
.loader span:nth-child(3) { animation-delay: calc(var(--motion-base) * .6); }
.demo { display: flex; flex-wrap: wrap; gap: var(--space-2); align-items: center; padding-top: var(--space-4); border-top: 1px dashed var(--color-line); }
.demo .eyebrow { width: 100%; }
.small { font-size: var(--step--1); }
@media (max-width: 860px) { .grid { grid-template-columns: 1fr; } }
</style>
