<script setup lang="ts">
/** Messages signalés (CONCEPTION §17, M1) : retirer le message, ou classer le signalement. */
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Messages signalés · Admin GlowUp' })

const { show, error: toastError } = useToast()
const items = ref<any[] | null>(null)
const error = ref('')

async function load() {
  try {
    items.value = (await api<{ data: any[] }>('/admin/messages')).data
  } catch (e: any) {
    error.value = e.message
    items.value = []
  }
}
onMounted(load)

async function act(m: any, action: 'hide' | 'dismiss') {
  try {
    await api(`/admin/messages/${m.id}/${action}`, { method: 'POST' })
    items.value = items.value!.filter((x) => x.id !== m.id)
    notifyAdminChanged()
    show(action === 'hide' ? 'Message retiré de la conversation.' : 'Signalement classé : le message reste.')
  } catch (e: any) {
    toastError(e.message)
  }
}
const sideLabel = (s: string) => (s === 'salon' ? 'le salon' : 'la cliente')
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Modération</span>
      <h1>Messages signalés</h1>
      <p class="muted">Messages signalés par une cliente ou un salon. Retirez ceux qui enfreignent les règles (insultes, arnaque, demande de paiement hors de GlowUp) ; un compte récidiviste peut être suspendu depuis « Comptes ».</p>
    </header>
    <p v-if="error" class="error" role="alert">{{ error }}</p>
    <div v-if="items === null" class="list"><div v-for="i in 2" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!items.length" class="card empty"><p><strong>Aucun message signalé.</strong></p></div>
    <div v-else class="list">
      <article v-for="m in items" :key="m.id" class="card item">
        <a v-if="m.photo" :href="m.photo" target="_blank" rel="noopener" class="item__photo"><img :src="m.photo" alt="Photo signalée"></a>
        <blockquote v-if="m.body" class="item__body">{{ m.body }}</blockquote>
        <p class="small">
          Envoyé par {{ sideLabel(m.sender.side) }} <strong>{{ m.sender.name }}</strong>
          <template v-if="m.sender.phone"> · <a :href="`tel:${m.sender.phone}`">{{ m.sender.phone }}</a></template>
          — conversation {{ m.client.name }} ↔ {{ m.salon.name }}
        </p>
        <p class="small muted">Signalé le {{ formatDateTime(m.reported_at) }}<template v-if="m.report_reason"> : « {{ m.report_reason }} »</template></p>
        <div class="item__actions">
          <button class="btn btn--danger btn--small" @click="act(m, 'hide')">Retirer le message</button>
          <button class="btn btn--secondary btn--small" @click="act(m, 'dismiss')">Classer</button>
        </div>
      </article>
    </div>
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.head { display: grid; gap: var(--space-2); }
.head p { margin: 0; max-width: 70ch; }
.list { display: grid; gap: var(--space-4); }
.skel { height: 140px; border-radius: var(--radius-lg); }
.empty { text-align: center; }
.empty p { margin: 0; }
.item { display: grid; gap: var(--space-2); }
.item p { margin: 0; }
.item__body { margin: 0; padding: var(--space-3) var(--space-4); background: var(--color-bg); border-radius: var(--radius-md); white-space: pre-wrap; overflow-wrap: anywhere; }
.item__actions { display: flex; gap: var(--space-2); margin-top: var(--space-2); }
.small { font-size: var(--step--1); }
.item__photo img { max-width: 220px; max-height: 220px; border-radius: var(--radius-md); object-fit: cover; display: block; }
</style>
