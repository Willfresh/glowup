<script setup lang="ts">
/** Espace salon : commandes reçues, en cours ou terminées (CONCEPTION §18). */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Commandes · GlowUp', robots: 'noindex' })

const route = useRoute()
const router = useRouter()
const open = computed(() => route.query.vue !== 'terminees')
const orders = ref<any[] | null>(null)
const loadError = ref('')
let poll: ReturnType<typeof setInterval> | undefined

async function load() {
  try {
    orders.value = (await api<{ data: any[] }>('/pro/orders', { query: { status: open.value ? 'open' : 'done' } })).data
    loadError.value = ''
  } catch (e: any) {
    loadError.value = e.message
  }
}
watch(open, () => { orders.value = null; load() })
onMounted(() => {
  load()
  // Une nouvelle commande apparaît sans recharger la page.
  poll = setInterval(() => { if (open.value && document.visibilityState === 'visible') load() }, 30000)
})
onBeforeUnmount(() => clearInterval(poll))

const when = (iso: string) => new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'Africa/Lome' }).format(new Date(iso))
const setView = (v: 'en-cours' | 'terminees') => router.replace({ query: v === 'en-cours' ? {} : { vue: v } })
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Commandes" />

    <div class="tabs" role="tablist">
      <button role="tab" class="tab" :class="{ 'is-active': open }" :aria-selected="open" @click="setView('en-cours')">En cours</button>
      <button role="tab" class="tab" :class="{ 'is-active': !open }" :aria-selected="!open" @click="setView('terminees')">Terminées</button>
    </div>

    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!orders" class="list"><span v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!orders.length" class="card empty">
      <h2>{{ open ? 'Aucune commande en cours' : 'Aucune commande terminée' }}</h2>
      <p v-if="open" class="muted">Les commandes de vos clientes s'afficheront ici. Pensez à mettre vos articles en vente.</p>
      <NuxtLink v-if="open" to="/mon-salon/articles" class="btn btn--secondary">Mes articles</NuxtLink>
    </div>
    <div v-else class="list">
      <NuxtLink v-for="(o, i) in orders" :key="o.reference" :to="`/mon-salon/commandes/${o.reference}`" class="order reveal" :style="{ '--i': Math.min(i, 8) }">
        <span class="order__top">
          <strong>{{ o.client?.name ?? o.reference }}</strong>
          <StatusPill :tone="orderStatusTone(o.status)" :label="orderStatusLabel(o)" />
        </span>
        <span class="muted">{{ o.items.map((x: any) => `${x.quantity} × ${x.name}`).join(', ') }}</span>
        <span class="order__meta small">
          <span class="num">{{ formatMoney(o.total) }}</span>
          · {{ o.fulfillment === 'delivery' ? 'À livrer' : 'Retrait au salon' }}
          · {{ paymentLabel(o) }}
          <template v-if="o.created_at"> · {{ when(o.created_at) }}</template>
        </span>
      </NuxtLink>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 880px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.tabs { display: flex; gap: var(--space-2); margin-bottom: var(--space-4); }
.tab { min-height: 44px; border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: 0 var(--space-4); cursor: pointer; font: inherit; color: var(--color-ink); }
.tab.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.list { display: grid; gap: var(--space-3); }
.skel { height: 104px; border-radius: var(--radius-md); }
.empty { display: grid; gap: var(--space-3); justify-items: center; text-align: center; }
.empty h2, .empty p { margin: 0; }
.order { display: grid; gap: var(--space-1); padding: var(--space-4); border-radius: var(--radius-md); background: var(--color-surface); text-decoration: none; color: inherit;
  transition: transform var(--motion-base) var(--ease-out), box-shadow var(--motion-base) var(--ease-out); }
.order:hover { transform: translateY(-2px); box-shadow: var(--shadow-soft); }
.order__top { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); flex-wrap: wrap; }
.order__meta { color: var(--color-ink-muted); }
.small { font-size: var(--step--1); }
@media (prefers-reduced-motion: reduce) { .order { transition: none; } .order:hover { transform: none; } }
</style>
