<script setup lang="ts">
/** Espace salon : accueil (état du salon, aujourd'hui, à traiter). Même contenu que l'appli. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Mon salon · GlowUp', robots: 'noindex' })

const { salon, load } = useProSalon()
const loadError = ref('')
const stats = ref<any>(null)
const upcoming = ref<any[] | null>(null)
const pendingOrders = ref(0)
const unread = ref(0)

onMounted(async () => {
  try {
    const s = await load(true)
    if (!s) return
    const [st, bk, od, un] = await Promise.all([
      api<{ data: any }>('/pro/stats'),
      api<{ data: any[] }>('/pro/bookings'),
      api<{ data: any[] }>('/pro/orders', { query: { status: 'open' } }),
      api<{ data: { count: number } }>('/pro/conversations/unread-count'),
    ])
    stats.value = st.data
    upcoming.value = bk.data.filter((b) => b.status === 'confirmed' && new Date(b.ends_at).getTime() > Date.now()).slice(0, 5)
    pendingOrders.value = od.data.filter((o) => o.status === 'pending').length
    unread.value = un.data.count
  } catch (e: any) {
    loadError.value = e.message
  }
})

const status = computed(() => salonStatusLabels[salon.value?.status] ?? null)
const time = (iso: string) => new Intl.DateTimeFormat('fr-FR', { weekday: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit', timeZone: 'Africa/Lome' }).format(new Date(iso))
/** Fiche incomplète : ce qui empêche une bonne visibilité. */
const todo = computed(() => {
  const s = salon.value
  if (!s) return []
  return [
    !s.services?.length && { to: '/mon-salon/prestations', label: 'Ajoutez vos prestations : les clientes réservent dessus.' },
    !s.opening_hours?.length && { to: '/mon-salon/horaires', label: 'Indiquez vos horaires : sans eux, aucun créneau.' },
    !s.cover && { to: '/mon-salon/fiche', label: 'Ajoutez une photo de couverture.' },
    !s.location_exact && { to: '/mon-salon/fiche', label: 'Placez votre salon précisément sur la carte.' },
  ].filter(Boolean) as { to: string; label: string }[]
})
</script>

<template>
  <div class="page">
    <SalonSpaceNav :title="salon?.name ?? 'Mon salon'" />

    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="salon === undefined" class="skeleton skel" />

    <section v-else-if="salon === null" class="card welcome">
      <h2>Créez votre salon</h2>
      <p class="muted">Nom, adresse, prestations et horaires : quelques minutes suffisent. L'équipe GlowUp le valide ensuite, puis les clientes peuvent réserver.</p>
      <NuxtLink to="/mon-salon/fiche" class="btn">Créer mon salon</NuxtLink>
    </section>

    <template v-else>
      <section v-if="status" class="card status" :class="`status--${status.tone}`">
        <StatusPill :tone="status.tone" :label="status.label" />
        <p>{{ status.text }}</p>
        <p v-if="salon.status === 'rejected' && salon.rejection_reason" class="reason">Motif : {{ salon.rejection_reason }}</p>
        <NuxtLink v-if="salon.status === 'approved'" :to="`/salons/${salon.slug}`" class="link">Voir ma fiche publique →</NuxtLink>
      </section>

      <ul v-if="todo.length" class="todo">
        <li v-for="t in todo" :key="t.label"><NuxtLink :to="t.to">{{ t.label }} →</NuxtLink></li>
      </ul>

      <div class="tiles">
        <NuxtLink to="/mon-salon/agenda" class="tile">
          <span class="eyebrow">Aujourd'hui</span>
          <strong class="num">{{ stats?.today.bookings ?? '–' }}</strong>
          <span class="muted small">rendez-vous · <span class="num">{{ stats ? formatMoney(stats.today.revenue) : '' }}</span></span>
        </NuxtLink>
        <NuxtLink to="/mon-salon/commandes" class="tile" :class="{ 'tile--alert': pendingOrders }">
          <span class="eyebrow">Commandes</span>
          <strong class="num">{{ pendingOrders }}</strong>
          <span class="muted small">à confirmer</span>
        </NuxtLink>
        <NuxtLink to="/mon-salon/messages" class="tile" :class="{ 'tile--alert': unread }">
          <span class="eyebrow">Messages</span>
          <strong class="num">{{ unread }}</strong>
          <span class="muted small">non lus</span>
        </NuxtLink>
        <NuxtLink to="/mon-salon/statistiques" class="tile">
          <span class="eyebrow">Ce mois-ci</span>
          <strong class="num">{{ stats ? formatMoney(stats.month.revenue) : '–' }}</strong>
          <span class="muted small">{{ stats?.month.bookings ?? 0 }} rendez-vous</span>
        </NuxtLink>
      </div>

      <section class="card">
        <div class="section-head">
          <h2>Prochains rendez-vous</h2>
          <NuxtLink to="/mon-salon/agenda" class="link">Agenda →</NuxtLink>
        </div>
        <div v-if="!upcoming" class="skeleton line" />
        <p v-else-if="!upcoming.length" class="muted">Aucun rendez-vous à venir pour l'instant.</p>
        <ul v-else class="next">
          <li v-for="b in upcoming" :key="b.reference">
            <span class="next__time num">{{ time(b.starts_at) }}</span>
            <span><strong>{{ b.client?.name }}</strong> <span class="muted">· {{ b.service?.name }}</span></span>
          </li>
        </ul>
      </section>
    </template>
  </div>
</template>

<style scoped>
.page { max-width: 960px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.skel { height: 240px; border-radius: var(--radius-lg); }
.welcome { display: grid; gap: var(--space-3); justify-items: start; }
.welcome h2, .welcome p { margin: 0; }
.status { display: grid; gap: var(--space-2); justify-items: start; margin-bottom: var(--space-4); }
.status p { margin: 0; }
.reason { color: var(--color-danger); }
.todo { list-style: none; margin: 0 0 var(--space-4); padding: 0; display: grid; gap: var(--space-2); }
.todo a { display: flex; align-items: center; min-height: 44px; padding: 0 var(--space-4); border-radius: var(--radius-md); background: var(--color-primary-soft);
  color: var(--color-ink); text-decoration: none; font-size: var(--step--1); font-weight: 500; }
.tiles { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: var(--space-3); margin-bottom: var(--space-4); }
.tile { display: grid; gap: var(--space-1); padding: var(--space-4); border-radius: var(--radius-md); background: var(--color-surface); text-decoration: none; color: inherit;
  transition: transform var(--motion-base) var(--ease-out), box-shadow var(--motion-base) var(--ease-out); }
.tile:hover { transform: translateY(-2px); box-shadow: var(--shadow-soft); }
.tile strong { font-size: clamp(1.05rem, 4.4vw, var(--step-3)); line-height: 1.1; white-space: nowrap; }
.tile--alert { box-shadow: inset 0 0 0 2px var(--color-warning); }
.section-head { display: flex; justify-content: space-between; align-items: baseline; gap: var(--space-3); }
.section-head h2 { margin: 0 0 var(--space-3); font-size: var(--step-1); }
.next { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.next li { display: flex; gap: var(--space-4); align-items: baseline; padding: var(--space-2) 0; border-bottom: 1px solid var(--color-line); }
.next li:last-child { border-bottom: 0; }
.next__time { min-width: 110px; font-weight: 600; text-transform: capitalize; }
.line { height: 120px; border-radius: var(--radius-md); }
.link { color: var(--color-primary); font-weight: 500; text-decoration: none; display: inline-flex; align-items: center; min-height: 44px; white-space: nowrap; }
.small { font-size: var(--step--1); }
@media (max-width: 760px) { .tiles { grid-template-columns: repeat(2, minmax(0, 1fr)); } }
@media (prefers-reduced-motion: reduce) { .tile { transition: none; } .tile:hover { transform: none; } }
</style>
