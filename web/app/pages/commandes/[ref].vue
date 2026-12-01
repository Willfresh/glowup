<script setup lang="ts">
/** Suivi d'une commande : étapes, articles, paiement en ligne une fois confirmée, annulation. */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Ma commande · GlowUp', robots: 'noindex' })

const route = useRoute()
const reference = String(route.params.ref)
const { user } = useSession()
const { error: toastError, show } = useToast()

const order = ref<any>(null)
const loadError = ref('')
const payment = ref<any>(null)
// Mobile money par défaut du profil (§20), sinon T-Money et le numéro du compte.
const method = ref<'tmoney' | 'flooz'>(user.value?.payment_provider ?? 'tmoney')
const phone = ref(user.value?.payment_phone ?? user.value?.phone ?? '')
const busy = ref(false)
let poll: ReturnType<typeof setInterval> | undefined

async function load() {
  try {
    order.value = (await api<{ data: any }>(`/orders/${reference}`)).data
    if (order.value.payment_status === 'paid' && payment.value) {
      payment.value = null
      clearInterval(poll)
      show('Paiement reçu. Merci !')
    }
  } catch (e: any) {
    loadError.value = e.message
  }
}
onMounted(load)
onBeforeUnmount(() => clearInterval(poll))

const steps = computed(() => {
  const delivery = order.value?.fulfillment === 'delivery'
  return [
    { label: 'Envoyée', hint: "Le salon vérifie qu'il a vos articles." },
    { label: 'Confirmée', hint: 'Le salon prépare votre commande.' },
    { label: delivery ? 'En livraison' : 'Prête', hint: delivery ? 'Le livreur est en route.' : 'Passez la récupérer au salon.' },
    { label: delivery ? 'Livrée' : 'Retirée', hint: 'Merci pour votre achat !' },
  ]
})
const current = computed(() => ({ pending: 0, confirmed: 1, ready: 2 } as Record<string, number>)[order.value?.status] ?? 3)

async function pay() {
  busy.value = true
  try {
    payment.value = (await api<{ data: any }>(`/orders/${reference}/pay`, { method: 'POST', body: { method: method.value, phone: phone.value } })).data
    clearInterval(poll)
    poll = setInterval(load, 3000)
  } catch (e: any) {
    toastError(e.message)
  } finally {
    busy.value = false
  }
}

/** Démo uniquement (passerelle « fake ») : simule la réponse de l'opérateur. */
async function simulate(ok: boolean) {
  try {
    await api(`/dev/payments/${payment.value.id}/simulate`, { method: 'POST', body: { status: ok ? 'succeeded' : 'failed' } })
    if (!ok) {
      payment.value = null
      clearInterval(poll)
      toastError('Le paiement a été refusé. Vous pouvez réessayer.')
    }
    await load()
  } catch (e: any) {
    toastError(e.message)
  }
}

async function cancel() {
  if (!confirm('Annuler cette commande ? Le salon sera prévenu.')) return
  busy.value = true
  try {
    order.value = (await api<{ data: any }>(`/orders/${reference}/cancel`, { method: 'POST' })).data
  } catch (e: any) {
    toastError(e.message)
  } finally {
    busy.value = false
  }
}
const methods = [{ v: 'tmoney', l: 'T-Money' }, { v: 'flooz', l: 'Flooz' }] as const
</script>

<template>
  <div class="page">
    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!order" class="skeleton skel" />
    <template v-else>
      <header class="head">
        <span class="eyebrow">Commande {{ order.reference }}</span>
        <h1>{{ order.salon?.name }}</h1>
        <StatusPill :tone="orderStatusTone(order.status)" :label="orderStatusLabel(order)" />
      </header>

      <div class="layout">
        <div class="col">
          <section class="card">
            <p v-if="order.status === 'cancelled'" class="cancelled">
              {{ order.cancelled_by === 'salon' ? 'Annulée par le salon' : 'Commande annulée' }}<template v-if="order.cancel_reason"> : {{ order.cancel_reason }}</template>
            </p>
            <ol v-else class="steps">
              <li v-for="(s, i) in steps" :key="s.label" class="step" :class="{ 'is-done': i < current || current === 3, 'is-now': i === current }">
                <span class="step__dot" aria-hidden="true" />
                <span class="step__text"><strong>{{ s.label }}</strong><span v-if="i === current" class="muted small">{{ s.hint }}</span></span>
              </li>
            </ol>
          </section>

          <section v-if="order.can_pay" class="card pay">
            <h2>Le salon a confirmé&nbsp;: vous pouvez payer</h2>
            <template v-if="!payment">
              <div class="methods" role="radiogroup" aria-label="Moyen de paiement">
                <button v-for="m in methods" :key="m.v" role="radio" class="method" :class="{ 'is-selected': method === m.v }" :aria-checked="method === m.v" @click="method = m.v">{{ m.l }}</button>
              </div>
              <div class="field">
                <label for="phone">Numéro {{ method === 'tmoney' ? 'T-Money' : 'Flooz' }}</label>
                <input id="phone" v-model="phone" class="input" type="tel" placeholder="+228 90 00 00 00" autocomplete="tel">
              </div>
              <button class="btn" :disabled="busy || !phone" @click="pay">{{ busy ? 'Envoi…' : `Payer ${formatMoney(order.total)}` }}</button>
            </template>
            <template v-else>
              <p class="muted">{{ payment.instructions ?? 'Une demande de paiement a été envoyée sur votre numéro. Composez votre code secret pour valider.' }}</p>
              <div class="loader" aria-hidden="true"><span /><span /><span /></div>
              <div v-if="payment.is_demo" class="demo">
                <span class="eyebrow">Mode démo</span>
                <button class="btn btn--small" @click="simulate(true)">Simuler la validation</button>
                <button class="btn btn--secondary btn--small" @click="simulate(false)">Simuler un refus</button>
              </div>
            </template>
          </section>

          <section class="card">
            <h2>Articles</h2>
            <ul class="lines">
              <li v-for="(i, k) in order.items" :key="k"><span><strong class="num">{{ i.quantity }} ×</strong> {{ i.name }}</span><span class="num">{{ formatMoney(i.unit_price * i.quantity) }}</span></li>
            </ul>
            <p class="sum"><span>Total</span><strong class="num">{{ formatMoney(order.total) }}</strong></p>
            <p v-if="order.fulfillment === 'delivery'" class="muted small">Hors frais de livraison éventuels, annoncés par le salon.</p>
          </section>
        </div>

        <aside class="col">
          <section class="card info">
            <dl>
              <dt>{{ order.fulfillment === 'delivery' ? 'Livraison' : 'Retrait au salon' }}</dt>
              <dd>{{ order.fulfillment === 'delivery' ? (order.delivery?.address ?? 'À la position envoyée') : (order.salon?.address ?? order.salon?.name) }}</dd>
              <dt>Paiement</dt>
              <dd>{{ paymentLabel(order) }}</dd>
              <template v-if="order.note"><dt>Votre note</dt><dd>{{ order.note }}</dd></template>
            </dl>
          </section>
          <ContactSalon v-if="order.salon" :slug="order.salon.slug" :name="order.salon.name" :phone="order.salon.phone" />
          <button v-if="order.can_cancel" type="button" class="cancel" :disabled="busy" @click="cancel">Annuler la commande</button>
        </aside>
      </div>
    </template>
  </div>
</template>

<style scoped>
.page { max-width: 1040px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.skel { height: 360px; border-radius: var(--radius-lg); }
.head { display: grid; gap: var(--space-2); justify-items: start; margin-bottom: var(--space-6); }
.head h1 { font-size: clamp(2rem, 5vw, 3.2rem); line-height: 1; margin: 0; }
.layout { display: grid; grid-template-columns: 1fr 340px; gap: var(--space-6); align-items: start; }
.col { display: grid; gap: var(--space-4); }
h2 { font-size: var(--step-1); margin: 0 0 var(--space-4); }
.steps { list-style: none; margin: 0; padding: 0; display: grid; }
.step { position: relative; display: flex; gap: var(--space-3); padding-bottom: var(--space-5, 1.25rem); }
.step:last-child { padding-bottom: 0; }
.step::before { content: ""; position: absolute; left: 10px; top: 22px; bottom: 0; width: 2px; background: var(--color-line); }
.step:last-child::before { display: none; }
.step.is-done::before { background: var(--color-ink); }
.step__dot { flex: none; width: 22px; height: 22px; border-radius: var(--radius-pill); border: 2px solid var(--color-line); background: var(--color-surface);
  transition: background var(--motion-base) var(--ease-out), border-color var(--motion-base) var(--ease-out); }
.is-done .step__dot, .is-now .step__dot { background: var(--color-ink); border-color: var(--color-ink); }
.step__text { display: grid; }
.step:not(.is-done):not(.is-now) strong { color: var(--color-ink-muted); font-weight: 500; }
.cancelled { margin: 0; color: var(--color-danger); font-weight: 500; }
.pay { display: grid; gap: var(--space-3); }
.pay h2 { margin: 0; }
.methods { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-2); }
.method { padding: var(--space-4) var(--space-2); border-radius: var(--radius-md); border: 1px solid var(--color-line); background: var(--color-surface); cursor: pointer; font-weight: 500; }
.method.is-selected { border-color: var(--color-ink); box-shadow: inset 0 0 0 1px var(--color-ink); }
.field { display: grid; gap: var(--space-1); }
.loader { display: flex; gap: var(--space-2); }
.loader span { width: 10px; height: 10px; border-radius: var(--radius-pill); background: var(--color-primary); animation: pulse calc(var(--motion-base) * 2) ease-in-out infinite; }
.loader span:nth-child(2) { animation-delay: calc(var(--motion-base) * .3); }
.loader span:nth-child(3) { animation-delay: calc(var(--motion-base) * .6); }
@keyframes pulse { 50% { opacity: .3; } }
.demo { display: flex; flex-wrap: wrap; gap: var(--space-2); align-items: center; padding-top: var(--space-3); border-top: 1px dashed var(--color-line); }
.demo .eyebrow { width: 100%; }
.lines { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.lines li { display: flex; justify-content: space-between; gap: var(--space-4); }
.sum { display: flex; justify-content: space-between; margin: var(--space-4) 0 0; padding-top: var(--space-3); border-top: 1px solid var(--color-line); }
.info dl { margin: 0; display: grid; gap: var(--space-1); }
.info dt { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .08em; color: var(--color-ink-muted); margin-top: var(--space-2); }
.info dt:first-child { margin-top: 0; }
.info dd { margin: 0; }
.cancel { min-height: 44px; border: 0; background: none; color: var(--color-danger); font: inherit; font-weight: 500; cursor: pointer; }
.small { font-size: var(--step--1); }
@media (max-width: 860px) { .layout { grid-template-columns: 1fr; } }
@media (prefers-reduced-motion: reduce) { .loader span { animation: none; } }
</style>
