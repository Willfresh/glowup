<script setup lang="ts">
/**
 * Mon compte (CONCEPTION §16, §20) : rendez-vous, commandes, favoris, et tous les réglages
 * du profil (informations, beauté, mobile money, adresses, notifications, sécurité, aide).
 */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Mon compte · GlowUp', robots: 'noindex' })

const { user, logout } = useSession()
const route = useRoute()
const router = useRouter()

/** Sections, regroupées comme dans l'appli. `?onglet=` donne une adresse à chaque section. */
const groups: { title: string; items: [string, string, any][] }[] = [
  { title: 'Mes activités', items: [['rdv', 'Rendez-vous', 'calendar'], ['commandes', 'Commandes', 'bag'], ['favoris', 'Favoris', 'heart']] },
  { title: 'Mon profil', items: [['profil', 'Informations', 'user'], ['beaute', 'Profil beauté', 'sparkle'], ['paiement', 'Mobile money', 'wallet'], ['adresses', 'Adresses', 'pin']] },
  { title: 'Réglages', items: [['notifications', 'Notifications', 'bell'], ['securite', 'Sécurité', 'lock'], ['aide', 'Aide', 'help']] },
]
const keys = groups.flatMap((g) => g.items.map((i) => i[0]))
const section = computed(() => (keys.includes(String(route.query.onglet)) ? String(route.query.onglet) : 'rdv'))
const title = computed(() => groups.flatMap((g) => g.items).find((i) => i[0] === section.value)?.[1] ?? 'Mon compte')
function go(s: string) {
  router.replace({ query: { ...route.query, onglet: s === 'rdv' ? undefined : s } })
}

const bookings = ref<any[] | null>(null)
/** Rendez-vous : à venir, ou historique beauté (à refaire en un geste). */
const tab = ref<'upcoming' | 'past'>('upcoming')
/** Commandes de la boutique des salons (CONCEPTION §18). */
const orders = ref<any[] | null>(null)
const favorites = ref<any[] | null>(null)

onMounted(async () => {
  api<{ data: any[] }>('/me/favorites').then((r) => { favorites.value = r.data }).catch(() => { favorites.value = [] })
  api<{ data: any[] }>('/orders').then((r) => { orders.value = r.data }).catch(() => { orders.value = [] })
  try {
    bookings.value = (await api<{ data: any[] }>('/bookings')).data
  } catch {
    bookings.value = []
  }
})

const list = computed(() => {
  const now = Date.now()
  const items = bookings.value ?? []
  const upcoming = items
    .filter((b) => new Date(b.starts_at).getTime() > now && ['confirmed', 'pending_payment'].includes(b.status))
    .sort((a, b) => a.starts_at.localeCompare(b.starts_at))
  // Historique (passés et annulés) : le plus récent d'abord.
  return tab.value === 'upcoming' ? upcoming : items.filter((b) => !upcoming.includes(b)).sort((a, b) => b.starts_at.localeCompare(a.starts_at))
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
        <h1>Mon compte</h1>
      </div>
      <button class="btn btn--secondary btn--small" @click="signOut"><AppIcon name="logout" /> Se déconnecter</button>
    </header>

    <ClientOnly>
      <AccountIdentity :compact="['rdv', 'commandes', 'favoris'].includes(section)" @go="go" />
      <template #fallback><div class="skeleton id-skel" /></template>
    </ClientOnly>

    <div class="layout">
      <nav class="side" aria-label="Sections du compte">
        <div v-for="g in groups" :key="g.title" class="side__group">
          <span class="side__title">{{ g.title }}</span>
          <button v-for="[key, label, icon] in g.items" :key="key" type="button" class="side__item" :class="{ 'is-active': section === key }"
                  :aria-current="section === key ? 'page' : undefined" @click="go(key)">
            <AppIcon :name="icon" />{{ label }}
          </button>
        </div>
      </nav>

      <div class="content">
        <!-- Les sections de réglages ont leur propre titre ; les listes prennent celui du menu. -->
        <h2 v-if="['rdv', 'commandes', 'favoris', 'profil'].includes(section)" class="content__title">{{ title }}</h2>
        <ClientOnly>
          <ProfileForm v-if="section === 'profil'" />
          <AccountBeauty v-else-if="section === 'beaute'" />
          <AccountPayment v-else-if="section === 'paiement'" />
          <AccountAddresses v-else-if="section === 'adresses'" />
          <AccountNotifications v-else-if="section === 'notifications'" />
          <AccountSecurity v-else-if="section === 'securite'" />
          <AccountHelp v-else-if="section === 'aide'" />

          <template v-else-if="section === 'favoris'">
            <div v-if="favorites === null" class="list"><div v-for="i in 2" :key="i" class="skeleton skel" /></div>
            <div v-else-if="!favorites.length" class="empty">
              <AppIcon name="heart" class="empty__icon" />
              <h3>Aucun favori</h3>
              <p class="muted">Touchez le cœur sur la fiche d'un salon pour le retrouver ici.</p>
              <NuxtLink to="/salons" class="btn">Trouver un salon</NuxtLink>
            </div>
            <div v-else class="favs"><SalonCard v-for="s in favorites" :key="s.slug" :salon="s" /></div>
          </template>

          <template v-else-if="section === 'commandes'">
            <div v-if="orders === null" class="list"><div v-for="i in 2" :key="i" class="skeleton skel" /></div>
            <div v-else-if="!orders.length" class="empty">
              <AppIcon name="bag" class="empty__icon" />
              <h3>Aucune commande</h3>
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

          <template v-else>
            <div class="tabs" role="tablist">
              <button role="tab" class="tab" :class="{ 'is-active': tab === 'upcoming' }" :aria-selected="tab === 'upcoming'" @click="tab = 'upcoming'">À venir</button>
              <button role="tab" class="tab" :class="{ 'is-active': tab === 'past' }" :aria-selected="tab === 'past'" @click="tab = 'past'">Historique beauté</button>
            </div>
            <div v-if="bookings === null" class="list"><div v-for="i in 3" :key="i" class="skeleton skel" /></div>
            <div v-else-if="!list.length" class="empty">
              <AppIcon name="calendar" class="empty__icon" />
              <h3>{{ tab === 'upcoming' ? 'Aucun rendez-vous à venir' : "Aucun rendez-vous dans l'historique" }}</h3>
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
                  Refaire la même →
                </NuxtLink>
              </div>
            </div>
          </template>
          <template #fallback><div class="skeleton skel" /></template>
        </ClientOnly>
      </div>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 1120px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; display: grid; grid-template-columns: minmax(0, 1fr); gap: var(--space-6); }
.head { display: flex; justify-content: space-between; align-items: end; gap: var(--space-4); flex-wrap: wrap; }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.6rem); }
.id-skel { height: 140px; border-radius: var(--radius-lg); }
.layout { display: grid; grid-template-columns: 240px minmax(0, 1fr); gap: var(--space-8); align-items: start; }
.side { position: sticky; top: calc(var(--space-24) + var(--space-2)); display: grid; gap: var(--space-6); }
.side__group { display: grid; gap: 2px; }
.side__title { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .14em; color: var(--color-ink-muted); padding: 0 var(--space-3) var(--space-2); }
.side__item { display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3); border: 0; background: none; border-radius: var(--radius-md); font: inherit;
  color: var(--color-ink); cursor: pointer; text-align: left; min-height: 44px; transition: background var(--motion-base) var(--ease-out); }
.side__item:hover { background: var(--color-surface); }
.side__item.is-active { background: var(--color-ink); color: var(--color-on-ink); }
.content { display: grid; gap: var(--space-6); min-width: 0; }
.content__title { margin: 0; font-size: var(--step-3); }
.tabs { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; }
.tabs .tab { flex: none; min-height: 44px; }
.tab { border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); cursor: pointer; font: inherit; }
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
.empty { text-align: center; padding: var(--space-12) var(--space-4); display: grid; gap: var(--space-3); justify-items: center; background: var(--color-surface); border-radius: var(--radius-lg); }
.empty h3, .empty p { margin: 0; }
.empty__icon { width: 36px; height: 36px; color: var(--color-primary); }
.row { display: grid; gap: var(--space-1); }
.item--order { grid-template-columns: 1fr auto; }
.favs { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: var(--space-4); }
.small { font-size: var(--step--1); }
.rebook { justify-self: start; margin-left: var(--space-4); color: var(--color-primary); font-weight: 500; text-decoration: none; font-size: var(--step--1); min-height: 32px; display: inline-flex; align-items: center; }
@media (max-width: 860px) {
  .layout { grid-template-columns: minmax(0, 1fr); gap: var(--space-4); }
  .side { position: static; display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; margin: 0 calc(var(--gutter) * -1); padding: 0 var(--gutter) var(--space-1); }
  .side__group { display: contents; }
  .side__title { display: none; }
  .side__item { flex: none; border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); }
  .content__title { display: none; }
}
</style>
