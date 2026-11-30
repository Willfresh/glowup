<script setup lang="ts">
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Remboursements · Admin GlowUp' })

const { show, error: toastError } = useToast()
const refunds = ref<any[] | null>(null)
const error = ref('')
const target = ref<any>(null)
const dialog = ref()

async function load() {
  error.value = ''
  try {
    refunds.value = (await api<{ data: any[] }>('/admin/refunds')).data
  } catch (e: any) {
    error.value = e.message
    refunds.value = []
  }
}
onMounted(load)

/** U5 : paiements reçus en double (réseau faible). Le RDV reste payé ; le doublon est à rendre. */
const duplicates = ref<any[]>([])
const dupTarget = ref<any>(null)
const dupDialog = ref()
async function loadDuplicates() {
  try {
    duplicates.value = (await api<{ data: any[] }>('/admin/duplicate-payments')).data
  } catch { duplicates.value = [] }
}
onMounted(loadDuplicates)
function askDup(d: any) {
  dupTarget.value = d
  dupDialog.value.open()
}
async function confirmDup(note: string) {
  dupDialog.value.busy = true
  try {
    await api(`/admin/payments/${dupTarget.value.id}/refunded`, { method: 'POST', body: { note: note || undefined } })
    duplicates.value = duplicates.value.filter((d) => d.id !== dupTarget.value.id)
    notifyAdminChanged()
    dupDialog.value.close()
    show(`Doublon de ${formatMoney(dupTarget.value.amount)} remboursé.`)
  } catch (e: any) {
    toastError(e.message)
  } finally {
    dupDialog.value.busy = false
  }
}

/** Boutique (CONCEPTION §18, B5) : commandes payées en ligne puis annulées par le salon. */
const orderRefunds = ref<any[]>([])
const orderTarget = ref<any>(null)
const orderDialog = ref()
onMounted(async () => {
  try {
    orderRefunds.value = (await api<{ data: any[] }>('/admin/order-refunds')).data
  } catch { orderRefunds.value = [] }
})
function askOrder(o: any) {
  orderTarget.value = o
  orderDialog.value.open()
}
async function confirmOrder(note: string) {
  orderDialog.value.busy = true
  try {
    await api(`/admin/orders/${orderTarget.value.reference}/refunded`, { method: 'POST', body: { note: note || undefined } })
    orderRefunds.value = orderRefunds.value.filter((o) => o.reference !== orderTarget.value.reference)
    notifyAdminChanged()
    orderDialog.value.close()
    show(`Remboursement de ${formatMoney(orderTarget.value.amount)} enregistré.`)
  } catch (e: any) {
    toastError(e.message)
  } finally {
    orderDialog.value.busy = false
  }
}
/** Doublon d'un RDV ou d'une commande : qui rembourser. */
const dupWho = (d: any) => d.order?.client ?? d.booking.client
const dupWhat = (d: any) => (d.order ? `Commande ${d.order.reference} chez ${d.order.salon}` : `${d.booking.service} chez ${d.booking.salon} · prévu le ${formatDateTime(d.booking.starts_at)}`)

const total = computed(() => (refunds.value ?? []).reduce((s, r) => s + r.price, 0))

function ask(r: any) {
  target.value = r
  dialog.value.open()
}
async function confirm(note: string) {
  dialog.value.busy = true
  try {
    await api(`/admin/bookings/${target.value.reference}/refunded`, { method: 'POST', body: { note: note || undefined } })
    refunds.value = refunds.value!.filter((r) => r.reference !== target.value.reference)
    notifyAdminChanged()
    dialog.value.close()
    show(`Remboursement de ${formatMoney(target.value.price)} enregistré.`)
  } catch (e: any) {
    toastError(e.message)
  } finally {
    dialog.value.busy = false
  }
}
const methodLabel = (m?: string) => ({ tmoney: 'T-Money', flooz: 'Flooz', card: 'Carte' } as Record<string, string>)[m ?? ''] ?? '—'
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Paiements</span>
      <h1>Remboursements</h1>
      <p class="muted">
        Rendez-vous payés puis annulés. Remboursez le client par mobile money, puis marquez l'opération ici :
        elle est enregistrée dans le journal.
      </p>
    </header>

    <p v-if="error" class="error" role="alert">{{ error }}</p>

    <div v-if="refunds === null" class="list"><div v-for="i in 2" :key="i" class="skeleton card-skeleton" /></div>
    <div v-else-if="!refunds.length" class="card empty">
      <p><strong>Aucun remboursement en attente.</strong></p>
      <p class="muted">Les annulations de rendez-vous payés apparaîtront ici.</p>
    </div>
    <template v-else>
      <p class="total">À rembourser : <strong class="num">{{ formatMoney(total) }}</strong> · {{ refunds.length }} client{{ refunds.length > 1 ? 's' : '' }}</p>
      <div class="list">
        <article v-for="(r, i) in refunds" :key="r.reference" class="card refund reveal" :style="{ '--i': i }">
          <div class="refund__amount">
            <span class="eyebrow">À rembourser</span>
            <strong class="num">{{ formatMoney(r.price) }}</strong>
            <span class="muted small">{{ methodLabel(r.payment?.method) }}</span>
          </div>
          <div class="refund__body">
            <p><strong>{{ r.client.name }}</strong> · <a :href="`tel:${r.client.phone}`">{{ r.client.phone }}</a></p>
            <p class="muted">{{ r.service }} chez {{ r.salon.name }} · prévu le {{ formatDateTime(r.starts_at) }}</p>
            <p class="small">
              Annulé {{ r.cancelled_by === 'salon' ? 'par le salon' : 'par le client' }} le {{ formatDateTime(r.cancelled_at) }}
              <template v-if="r.cancel_reason"> : « {{ r.cancel_reason }} »</template>
            </p>
            <p class="muted small">Réservation {{ r.reference }}<template v-if="r.payment?.provider_ref"> · paiement {{ r.payment.provider_ref }}</template></p>
          </div>
          <button class="btn" @click="ask(r)"><AppIcon name="check" /> Marquer remboursé</button>
        </article>
      </div>
    </template>

    <section v-if="duplicates.length" class="dups">
      <h2>Paiements en double</h2>
      <p class="muted">Le client a payé deux fois le même rendez-vous (réseau coupé pendant le paiement). Le rendez-vous reste payé : rendez le second paiement.</p>
      <div class="list">
        <article v-for="d in duplicates" :key="d.id" class="card refund">
          <div class="refund__amount">
            <span class="eyebrow">Doublon</span>
            <strong class="num">{{ formatMoney(d.amount) }}</strong>
            <span class="muted small">{{ methodLabel(d.method) }}</span>
          </div>
          <div class="refund__body">
            <p><strong>{{ dupWho(d).name }}</strong> · <a :href="`tel:${dupWho(d).phone}`">{{ dupWho(d).phone }}</a></p>
            <p class="muted">{{ dupWhat(d) }}</p>
            <p class="muted small">{{ d.order ? '' : `Réservation ${d.booking.reference} · ` }}paiement {{ d.provider_ref }} reçu le {{ formatDateTime(d.paid_at) }}</p>
          </div>
          <button class="btn" @click="askDup(d)"><AppIcon name="check" /> Marquer remboursé</button>
        </article>
      </div>
    </section>
    <section v-if="orderRefunds.length" class="dups">
      <h2>Commandes de la boutique</h2>
      <p class="muted">Payées en ligne puis annulées par le salon (article absent, livraison impossible) : rendez le montant à la cliente.</p>
      <div class="list">
        <article v-for="o in orderRefunds" :key="o.reference" class="card refund">
          <div class="refund__amount">
            <span class="eyebrow">À rembourser</span>
            <strong class="num">{{ formatMoney(o.amount) }}</strong>
          </div>
          <div class="refund__body">
            <p><strong>{{ o.client.name }}</strong> · <a :href="`tel:${o.client.phone}`">{{ o.client.phone }}</a></p>
            <p class="muted">{{ o.items.join(', ') }} · chez {{ o.salon }}</p>
            <p class="small">Annulée le {{ formatDateTime(o.cancelled_at) }}<template v-if="o.cancel_reason"> : « {{ o.cancel_reason }} »</template></p>
            <p class="muted small">Commande {{ o.reference }}</p>
          </div>
          <button class="btn" @click="askOrder(o)"><AppIcon name="check" /> Marquer remboursé</button>
        </article>
      </div>
    </section>
    <ReasonDialog ref="orderDialog" title="Confirmer le remboursement de la commande ?"
                  :text="orderTarget ? `${formatMoney(orderTarget.amount)} à ${orderTarget.client.name} (${orderTarget.client.phone}).` : ''"
                  label="Référence de l'opération (facultatif)" placeholder="Ex. : T-Money réf. 8841…"
                  confirm="C'est remboursé" optional @confirm="confirmOrder" />

    <ReasonDialog ref="dupDialog" title="Confirmer le remboursement du doublon ?"
                  :text="dupTarget ? `${formatMoney(dupTarget.amount)} à ${dupWho(dupTarget).name} (${dupWho(dupTarget).phone}).` : ''"
                  label="Référence de l'opération (facultatif)" placeholder="Ex. : Flooz réf. 1207…"
                  confirm="C'est remboursé" optional @confirm="confirmDup" />

    <ReasonDialog ref="dialog" title="Confirmer le remboursement ?"
                  :text="target ? `${formatMoney(target.price)} à ${target.client.name} (${target.client.phone}).` : ''"
                  label="Référence de l'opération (facultatif)" placeholder="Ex. : T-Money réf. 8841…"
                  confirm="C'est remboursé" optional @confirm="confirm" />
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.head { display: grid; gap: var(--space-2); }
.head p { margin: 0; }
.total { margin: 0; }
.list { display: grid; gap: var(--space-4); }
.card-skeleton { height: 140px; border-radius: var(--radius-lg); }
.empty { text-align: center; }
.empty p { margin: 0 auto var(--space-2); }
.refund { display: grid; grid-template-columns: 180px 1fr auto; gap: var(--space-6); align-items: center; }
.refund__amount { display: grid; gap: var(--space-1); padding-right: var(--space-6); border-right: 1px solid var(--color-line); }
.refund__amount strong { font-size: var(--step-2); }
.refund__body p { margin: 0 0 var(--space-1); }
.small { font-size: var(--step--1); }
.dups { display: grid; gap: var(--space-3); }
.dups h2, .dups > p { margin: 0; }
@media (max-width: 860px) {
  .refund { grid-template-columns: 1fr; gap: var(--space-4); }
  .refund__amount { border-right: 0; padding: 0; }
}
</style>
