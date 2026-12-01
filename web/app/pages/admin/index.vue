<script setup lang="ts">
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Tableau de bord · Admin GlowUp' })

const stats = ref<any>(null)
const pending = ref<any[]>([])
const logs = ref<any[]>([])
const error = ref('')

async function load() {
  error.value = ''
  try {
    const [s, p, l] = await Promise.all([
      api<{ data: any }>('/admin/stats'),
      api<{ data: any[] }>('/admin/salons', { query: { status: 'pending' } }),
      api<{ data: any[] }>('/admin/logs'),
    ])
    stats.value = s.data
    pending.value = p.data.slice(0, 4)
    logs.value = l.data.slice(0, 6)
  } catch (e: any) {
    error.value = e.message
  }
}
onMounted(load)

const today = new Intl.DateTimeFormat('fr-FR', { timeZone: 'Africa/Lome', weekday: 'long', day: 'numeric', month: 'long' }).format(new Date())
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">{{ today }}</span>
      <h1>Tableau de bord</h1>
    </header>

    <p v-if="error" class="card error" role="alert">{{ error }} <button class="btn btn--small btn--secondary" @click="load">Réessayer</button></p>

    <!-- Indicateurs : la carte héros met en avant ce qui attend une action. -->
    <section class="kpis">
      <template v-if="stats">
        <NuxtLink to="/admin/salons" class="kpi kpi--hero reveal" style="--i: 0">
          <span class="eyebrow">À valider</span>
          <strong class="kpi__value num">{{ stats.salons.pending }}</strong>
          <span>salon{{ stats.salons.pending > 1 ? 's' : '' }} en attente →</span>
        </NuxtLink>
        <NuxtLink to="/admin/remboursements" class="kpi reveal" style="--i: 1">
          <span class="eyebrow">Remboursements</span>
          <strong class="kpi__value num">{{ formatMoney(stats.refunds_due.amount + (stats.duplicate_payments?.amount ?? 0)) }}</strong>
          <span class="muted">{{ stats.refunds_due.count + (stats.duplicate_payments?.count ?? 0) }} à effectuer<template v-if="stats.duplicate_payments?.count"> (dont {{ stats.duplicate_payments.count }} doublon{{ stats.duplicate_payments.count > 1 ? 's' : '' }})</template></span>
        </NuxtLink>
        <div class="kpi reveal" style="--i: 2">
          <span class="eyebrow">Chiffre du mois</span>
          <strong class="kpi__value num">{{ formatMoney(stats.revenue.month) }}</strong>
          <span class="muted">{{ stats.bookings.month }} RDV payés · {{ stats.bookings.today }} aujourd'hui</span>
        </div>
        <div class="kpi reveal" style="--i: 3">
          <span class="eyebrow">Communauté</span>
          <strong class="kpi__value num">{{ stats.salons.approved }}</strong>
          <span class="muted">salons en ligne · {{ stats.users.clients }} clients · {{ stats.users.pros }} pros</span>
        </div>
      </template>
      <div v-else v-for="i in 4" :key="i" class="skeleton kpi-skeleton" />
    </section>

    <div class="grid">
      <section class="card">
        <div class="section-head">
          <h2>File de validation</h2>
          <NuxtLink to="/admin/salons" class="link">Tout voir</NuxtLink>
        </div>
        <p v-if="stats && !pending.length" class="muted">Aucun salon en attente. Tout est à jour.</p>
        <ul class="queue">
          <li v-for="(s, i) in pending" :key="s.id" class="reveal" :style="{ '--i': i }">
            <NuxtLink :to="`/admin/salons/${s.id}`" class="queue__item">
              <img v-if="s.cover" :src="s.cover" alt="" class="queue__thumb">
              <span v-else class="queue__thumb queue__thumb--empty">{{ s.name.charAt(0) }}</span>
              <span class="queue__text">
                <strong>{{ s.name }}</strong>
                <span class="muted">{{ salonTypes[s.type] }} · {{ s.district ? `${s.district}, ` : '' }}{{ s.city }}</span>
              </span>
              <span class="muted queue__date">{{ formatDate(s.created_at) }}</span>
            </NuxtLink>
          </li>
        </ul>
      </section>

      <section class="card">
        <div class="section-head">
          <h2>Dernières actions</h2>
          <NuxtLink to="/admin/journal" class="link">Journal</NuxtLink>
        </div>
        <p v-if="stats && !logs.length" class="muted">Aucune action pour l'instant.</p>
        <ul class="logs">
          <li v-for="l in logs" :key="l.id">
            <span>{{ actionLabels[l.action] ?? l.action }}</span>
            <span class="muted">{{ l.admin.name }} · {{ formatDateTime(l.created_at) }}</span>
          </li>
        </ul>
      </section>
    </div>
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-8); }
.head { display: grid; gap: var(--space-2); }
.head .eyebrow::first-letter { text-transform: uppercase; }
.kpis { display: grid; grid-template-columns: 1.3fr repeat(3, 1fr); gap: var(--space-4); }
.kpi { display: grid; align-content: start; gap: var(--space-2); padding: var(--space-6); border-radius: var(--radius-lg);
  background: var(--color-surface); text-decoration: none; box-shadow: var(--shadow-soft); }
.kpi__value { font-size: var(--step-3); font-weight: 600; line-height: 1.1; }
.kpi--hero { background: var(--color-ink); color: var(--color-on-ink); }
.kpi--hero .eyebrow { color: var(--color-on-ink); opacity: .8; }
.kpi--hero .kpi__value { font-family: var(--font-display); font-size: var(--step-5); }
.kpi-skeleton { height: 148px; border-radius: var(--radius-lg); }
.grid { display: grid; grid-template-columns: 1.4fr 1fr; gap: var(--space-4); align-items: start; }
.section-head { display: flex; align-items: baseline; justify-content: space-between; margin-bottom: var(--space-4); }
.link { color: var(--color-primary); font-weight: 500; text-decoration: none; }
.queue, .logs { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.queue__item { display: flex; align-items: center; gap: var(--space-4); padding: var(--space-2); border-radius: var(--radius-md); text-decoration: none; }
.queue__item:hover { background: var(--color-bg); }
.queue__thumb { width: 56px; height: 56px; border-radius: var(--radius-md); object-fit: cover; flex: none; }
.queue__thumb--empty { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); }
.queue__text { display: grid; gap: var(--space-1); min-width: 0; }
.queue__date { margin-left: auto; font-size: var(--step--1); white-space: nowrap; }
.logs li { display: grid; gap: var(--space-1); padding: var(--space-3) 0; border-bottom: 1px solid var(--color-line); }
.logs li:last-child { border-bottom: 0; }
.logs .muted { font-size: var(--step--1); }
@media (max-width: 1100px) { .kpis { grid-template-columns: repeat(2, 1fr); } .grid { grid-template-columns: 1fr; } }
@media (max-width: 560px) { .kpis { grid-template-columns: 1fr; } .queue__date { display: none; } }
</style>
