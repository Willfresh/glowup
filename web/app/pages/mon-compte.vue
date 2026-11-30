<script setup lang="ts">
/** Espace client : rendez-vous à venir / passés, déconnexion. */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Mes rendez-vous · GlowUp', robots: 'noindex' })

const { user, logout } = useSession()
const bookings = ref<any[] | null>(null)
const tabsByQuery: Record<string, 'orders' | 'favorites'> = { commandes: 'orders', favoris: 'favorites' }
const tab = ref<'upcoming' | 'past' | 'orders' | 'favorites'>(tabsByQuery[String(useRoute().query.onglet)] ?? 'upcoming')
/** Commandes de la boutique des salons (CONCEPTION §18). */
const orders = ref<any[] | null>(null)
const favorites = ref<any[] | null>(null)

onMounted(async () => {
  api<{ data: any[] }>('/me/favorites').then((r) => { favorites.value = r.data }).catch(() => { favorites.value = [] })
  try {
    bookings.value = (await api<{ data: any[] }>('/bookings')).data
  } catch {
    bookings.value = []
  }
  try {
    orders.value = (await api<{ data: any[] }>('/orders')).data
  } catch {
    orders.value = []
  }
})

const list = computed(() => {
  const now = Date.now()
  const all = bookings.value ?? []
  const upcoming = all
    .filter((b) => new Date(b.starts_at).getTime() > now && ['confirmed', 'pending_payment'].includes(b.status))
    .sort((a, b) => a.starts_at.localeCompare(b.starts_at))
  // Historique (passés et annulés) : le plus récent d'abord.
  return tab.value === 'upcoming' ? upcoming : all.filter((b) => !upcoming.includes(b)).sort((a, b) => b.starts_at.localeCompare(a.starts_at))
})

const statuses: Record<string, { label: string; tone: string }> = {
  confirmed: { label: 'Confirmé', tone: 'success' },
  pending_payment: { label: 'À payer', tone: 'warning' },
  cancelled: { label: 'Annulé', tone: 'danger' },
  completed: { label: 'Terminé', tone: 'neutral' },
  no_show: { label: 'Absent', tone: 'danger' },
  expired: { label: 'Expiré', tone: 'neutral' },
}
const part = (iso: string, opts: Intl.DateTimeFormatOptions) =>
  new Intl.DateTimeFormat('fr-FR', { ...opts, timeZone: 'Africa/Lome' }).format(new Date(iso)).replace('.', '')

async function signOut() {
  await logout()
  await navigateTo('/')
}
</script>

<template>
  <div class="page">
    <header class="head">
      <div>
        <!-- Prénom connu seulement dans le navigateur : rendu côté client (pas d'écart à l'hydratation). -->
        <span class="eyebrow"><ClientOnly>Bonjour {{ user?.name?.split(' ')[0] }}<template #fallback>Bonjour</template></ClientOnly></span>
        <h1>Mes rendez-vous</h1>
      </div>
      <button class="btn btn--secondary btn--small" @click="signOut"><AppIcon name="logout" /> Se déconnecter</button>
    </header>

    <!-- Nom et téléphone connus seulement dans le navigateur (session) : pas de rendu serveur. -->
    <ClientOnly><ProfileForm /><template #fallback><div class="skeleton profile-skel" /></template></ClientOnly>
    <p class="muted small danger-link"><NuxtLink to="/supprimer-mon-compte">Supprimer mon compte</NuxtLink></p>

    <div class="tabs" role="tablist">
      <button role="tab" class="tab" :class="{ 'is-active': tab === 'upcoming' }" :aria-selected="tab === 'upcoming'" @click="tab = 'upcoming'">À venir</button>
      <button role="tab" class="tab" :class="{ 'is-active': tab === 'past' }" :aria-selected="tab === 'past'" @click="tab = 'past'">Historique</button>
      <button role="tab" class="tab" :class="{ 'is-active': tab === 'orders' }" :aria-selected="tab === 'orders'" @click="tab = 'orders'">Commandes</button>
      <button role="tab" class="tab" :class="{ 'is-active': tab === 'favorites' }" :aria-selected="tab === 'favorites'" @click="tab = 'favorites'">Favoris</button>
    </div>

    <template v-if="tab === 'favorites'">
      <div v-if="favorites === null" class="list"><div v-for="i in 2" :key="i" class="skeleton skel" /></div>
      <div v-else-if="!favorites.length" class="empty">
        <h2>Aucun favori</h2>
        <p class="muted">Touchez le cœur sur la fiche d'un salon pour le retrouver ici.</p>
        <NuxtLink to="/salons" class="btn">Trouver un salon</NuxtLink>
      </div>
      <div v-else class="favs">
        <SalonCard v-for="s in favorites" :key="s.slug" :salon="s" />
      </div>
    </template>
    <template v-else-if="tab === 'orders'">
      <div v-if="orders === null" class="list"><div v-for="i in 2" :key="i" class="skeleton skel" /></div>
      <div v-else-if="!orders.length" class="empty">
        <h2>Aucune commande</h2>
        <p class="muted">Les salons vendent mèches, produits capillaires et soins dans leur boutique.</p>
        <NuxtLink to="/articles" class="btn">Trouver un article</NuxtLink>
      </div>
      <div v-else class="list">
        <NuxtLink v-for="(o, i) in orders" :key="o.reference" :to="`/commandes/${o.reference}`" class="item item--order reveal" :style="{ '--i': i }">
          <span class="item__body">
            <strong>{{ o.salon?.name }}</strong>
            <span class="muted">{{ o.items.map((x: any) => `${x.quantity} × ${x.name}`).join(', ') }}</span>
            <span class="muted small num">{{ formatMoney(o.total) }} · {{ o.fulfillment === 'delivery' ? 'Livraison' : 'Retrait au salon' }}</span>
          </span>
          <StatusPill :tone="orderStatusTone(o.status)" :label="orderStatusLabel(o)" />
        </NuxtLink>
      </div>
    </template>
    <div v-else-if="bookings === null" class="list"><div v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!list.length" class="empty">
      <h2>{{ tab === 'upcoming' ? 'Aucun rendez-vous à venir' : "Aucun rendez-vous dans l'historique" }}</h2>
      <NuxtLink v-if="tab === 'upcoming'" to="/salons" class="btn">Trouver un salon</NuxtLink>
    </div>
    <div v-else class="list">
      <div v-for="(b, i) in list" :key="b.reference" class="row reveal" :style="{ '--i': i }">
      <NuxtLink :to="`/rdv/${b.reference}`" class="item">
        <span class="date">
          <span class="date__month">{{ part(b.starts_at, { month: 'short' }) }}</span>
          <span class="date__day num">{{ part(b.starts_at, { day: 'numeric' }) }}</span>
          <span class="date__time num">{{ part(b.starts_at, { hour: '2-digit', minute: '2-digit' }) }}</span>
        </span>
        <span class="item__body">
          <strong>{{ b.salon.name }}</strong>
          <span class="muted">{{ b.service.name }} · {{ formatMoney(b.price) }}</span>
        </span>
        <StatusPill :tone="statuses[b.status]?.tone ?? 'neutral'" :label="statuses[b.status]?.label ?? b.status" />
      </NuxtLink>
      <!-- Rendez-vous passé : même salon, même prestation, nouveau créneau. -->
      <NuxtLink v-if="tab === 'past' && b.service?.id" class="rebook" :to="{ path: `/salons/${b.salon.slug}`, query: { prestation: b.service.id } }">
        Reprendre ce rendez-vous →
      </NuxtLink>
      </div>
    </div>
  </div>
</template>

<style scoped>
.danger-link { margin: calc(var(--space-4) * -1) 0 0; text-align: right; }
.danger-link a { color: var(--color-ink-muted); }
.page { max-width: 820px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; display: grid; grid-template-columns: minmax(0, 1fr); gap: var(--space-6); }
.head { display: flex; justify-content: space-between; align-items: end; gap: var(--space-4); flex-wrap: wrap; }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.6rem); }
.tabs { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; }
.tabs .tab { flex: none; min-height: 44px; }
.tab { border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); cursor: pointer; }
.tab.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.list { display: grid; gap: var(--space-3); }
.skel { height: 96px; border-radius: var(--radius-lg); }
.item { display: grid; grid-template-columns: 72px 1fr auto; gap: var(--space-4); align-items: center; padding: var(--space-3); border-radius: var(--radius-lg);
  background: var(--color-surface); text-decoration: none; transition: transform var(--motion-base) var(--ease-out); }
.item:hover { transform: translateY(-2px); }
.date { display: grid; justify-items: center; padding: var(--space-2) 0; border-radius: var(--radius-md); background: var(--color-ink); color: var(--color-on-ink); }
.date__month { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .1em; }
.date__day { font-size: var(--step-2); font-weight: 600; line-height: 1.1; }
.date__time { font-size: var(--step--1); }
.item__body { display: grid; gap: var(--space-1); min-width: 0; }
.empty { text-align: center; padding: var(--space-12) 0; display: grid; gap: var(--space-4); justify-items: center; }
.row { display: grid; gap: var(--space-1); }
.item--order { grid-template-columns: 1fr auto; }
.profile-skel { height: 88px; border-radius: var(--radius-lg); }
.favs { display: grid; grid-template-columns: repeat(auto-fill, minmax(240px, 1fr)); gap: var(--space-4); }
.small { font-size: var(--step--1); }
.rebook { justify-self: start; margin-left: var(--space-4); color: var(--color-primary); font-weight: 500; text-decoration: none; font-size: var(--step--1); }
</style>
