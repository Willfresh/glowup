<script setup lang="ts">
/** Espace salon : une commande, l'action suivante et le contact de la cliente. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Commande · GlowUp', robots: 'noindex' })

const route = useRoute()
const reference = String(route.params.ref)
const { error: toastError, show } = useToast()
const order = ref<any>(null)
const loadError = ref('')
const busy = ref(false)
const cancelDialog = ref<{ open: () => void; close: () => void } | null>(null)

async function load() {
  try {
    order.value = (await api<{ data: any }>(`/pro/orders/${reference}`)).data
  } catch (e: any) {
    loadError.value = e.message
  }
}
onMounted(load)

const next = computed(() => (order.value ? nextOrderAction(order.value) : null))
const wa = computed(() => whatsappUrl(order.value?.client?.phone, `Bonjour, à propos de votre commande ${reference} (GlowUp) : `))

/** Écrire à la cliente dans la messagerie GlowUp, message prérempli avec la référence. */
async function write() {
  try {
    const c = (await api<{ data: { id: number } }>(`/pro/orders/${reference}/conversation`, { method: 'POST' })).data
    await navigateTo({ path: `/mon-salon/messages/${c.id}`, query: { brouillon: `À propos de votre commande ${reference} : ` } })
  } catch (e: any) {
    toastError(e.message)
  }
}

async function act(action: string, body?: Record<string, unknown>) {
  busy.value = true
  try {
    order.value = (await api<{ data: any }>(`/pro/orders/${reference}/${action}`, { method: 'POST', body })).data
    show(action === 'cancel' ? 'Commande annulée, la cliente est prévenue.' : 'C\'est noté, la cliente est prévenue.')
    cancelDialog.value?.close()
  } catch (e: any) {
    toastError(e.message)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <div class="page">
    <NuxtLink to="/mon-salon/commandes" class="back">← Commandes</NuxtLink>
    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!order" class="skeleton skel" />
    <template v-else>
      <header class="head">
        <span class="eyebrow">Commande {{ order.reference }}</span>
        <h1>{{ order.client?.name ?? 'Cliente' }}</h1>
        <span class="head__pills">
          <StatusPill :tone="orderStatusTone(order.status)" :label="orderStatusLabel(order)" />
          <span class="muted small">{{ paymentLabel(order) }}</span>
        </span>
      </header>

      <div class="layout">
        <div class="col">
          <section class="card">
            <h2>Articles</h2>
            <ul class="lines">
              <li v-for="(i, k) in order.items" :key="k"><span><strong class="num">{{ i.quantity }} ×</strong> {{ i.name }}</span><span class="num">{{ formatMoney(i.unit_price * i.quantity) }}</span></li>
            </ul>
            <p class="sum"><span>Total</span><strong class="num">{{ formatMoney(order.total) }}</strong></p>
          </section>
          <section v-if="order.note" class="card note">
            <h2>Note de la cliente</h2>
            <p>« {{ order.note }} »</p>
          </section>
          <section v-if="order.cancel_reason" class="card">
            <h2>Motif d'annulation</h2>
            <p>{{ order.cancel_reason }}</p>
          </section>
        </div>

        <aside class="col">
          <section class="card">
            <h2>{{ order.fulfillment === 'delivery' ? 'À livrer' : 'Retrait au salon' }}</h2>
            <p v-if="order.delivery?.address">{{ order.delivery.address }}</p>
            <a v-if="order.delivery?.lat != null" class="btn btn--secondary" :href="mapsUrl(order.delivery.lat, order.delivery.lng)" target="_blank" rel="noopener">Itinéraire vers la cliente</a>
            <p v-if="order.fulfillment === 'delivery' && !order.delivery && order.status !== 'cancelled'" class="muted small">Adresse retirée une fois la commande terminée.</p>
            <div class="contact">
              <a v-if="order.client?.phone" class="btn btn--secondary btn--small" :href="`tel:${order.client.phone}`">Appeler</a>
              <a v-if="wa" class="btn btn--secondary btn--small" :href="wa" target="_blank" rel="noopener">WhatsApp</a>
              <button type="button" class="btn btn--secondary btn--small" @click="write">Message</button>
            </div>
          </section>

          <button v-if="next" class="btn cta" :disabled="busy" @click="act(next.action)">{{ busy ? 'Un instant…' : next.label }}</button>
          <button v-if="order.can_cancel" type="button" class="cancel" :disabled="busy" @click="cancelDialog?.open()">
            {{ order.payment_status === 'paid' ? 'Annuler (la cliente sera remboursée)' : 'Annuler la commande' }}
          </button>
        </aside>
      </div>

      <ReasonDialog ref="cancelDialog" title="Annuler la commande ?" text="La cliente est prévenue avec votre motif."
                    label="Motif pour la cliente" placeholder="Article en rupture, livraison impossible…" confirm="Annuler la commande"
                    danger optional @confirm="(reason: string) => act('cancel', reason ? { reason } : undefined)" />
    </template>
  </div>
</template>

<style scoped>
.page { max-width: 960px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.back { display: inline-flex; align-items: center; min-height: 44px; color: var(--color-primary); text-decoration: none; font-weight: 500; }
.skel { height: 320px; border-radius: var(--radius-lg); }
.head { display: grid; gap: var(--space-2); margin: var(--space-2) 0 var(--space-6); }
.head h1 { font-size: clamp(2rem, 5vw, 3.2rem); line-height: 1; margin: 0; }
.head__pills { display: flex; flex-wrap: wrap; align-items: center; gap: var(--space-3); }
.layout { display: grid; grid-template-columns: 1fr 340px; gap: var(--space-6); align-items: start; }
.col { display: grid; gap: var(--space-4); }
h2 { font-size: var(--step-1); margin: 0 0 var(--space-3); }
.card p { margin: 0 0 var(--space-3); }
.card p:last-child { margin-bottom: 0; }
.lines { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.lines li { display: flex; justify-content: space-between; gap: var(--space-4); }
.sum { display: flex; justify-content: space-between; margin: var(--space-4) 0 0; padding-top: var(--space-3); border-top: 1px solid var(--color-line); }
.note p { font-style: italic; }
.contact { display: flex; flex-wrap: wrap; gap: var(--space-2); margin-top: var(--space-3); }
.cta { width: 100%; min-height: 52px; }
.cancel { min-height: 44px; border: 0; background: none; color: var(--color-danger); font: inherit; font-weight: 500; cursor: pointer; }
.small { font-size: var(--step--1); }
@media (max-width: 860px) { .layout { grid-template-columns: 1fr; } }
</style>
