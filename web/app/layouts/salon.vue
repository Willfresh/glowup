<script setup lang="ts">
import { BRAND } from '~/design/brand'
/**
 * Mise en page de l'espace salon du site : un outil de travail, pas une page du site public.
 * - Ordinateur : barre latérale groupée (activité, mon salon, suivi) + compte en bas.
 * - Téléphone : barre du haut (titre, compte) + onglets en bas (Accueil, Agenda, Commandes,
 *   Messages, Plus), pastilles visibles partout. Même organisation que l'administration.
 */
const route = useRoute()
const { user, logout: endSession } = useSession()
const { salon, load: loadSalon } = useProSalon()
const { count: unread, load: loadUnread } = useUnread()
const { count: alerts, load: loadAlerts } = useNotificationCount()
const pendingOrders = useState('pro-pending-orders', () => 0)

useHead({ meta: [{ name: 'theme-color', content: BRAND.bg }] })

async function loadOrders() {
  try {
    const r = await api<{ data: any[] }>('/pro/orders', { query: { status: 'open' } })
    pendingOrders.value = r.data.filter((o) => o.status === 'pending').length
  } catch {
    // Salon pas encore créé ou réseau : on garde la dernière valeur.
  }
}
const refreshBadges = () => { loadUnread(); loadAlerts(); loadOrders() }
let timer: ReturnType<typeof setInterval> | undefined
onMounted(() => {
  loadSalon().catch(() => {})
  refreshBadges()
  timer = setInterval(refreshBadges, 60_000)
})
onBeforeUnmount(() => clearInterval(timer))
watch(() => route.fullPath, () => { refreshBadges(); moreOpen.value = false })

type Icon = 'home' | 'calendar' | 'bag' | 'mail' | 'scissor' | 'shop' | 'clock' | 'image' | 'send' | 'star' | 'chart'
type Item = { to: string; label: string; icon: Icon; badge?: number; exact?: boolean }
const groups = computed<{ title: string; items: Item[] }[]>(() => [
  { title: 'Activité', items: [
    { to: '/mon-salon', label: 'Accueil', icon: 'home', exact: true },
    { to: '/mon-salon/agenda', label: 'Agenda', icon: 'calendar' },
    { to: '/mon-salon/commandes', label: 'Commandes', icon: 'bag', badge: ready.value ? pendingOrders.value : 0 },
    { to: '/mon-salon/messages', label: 'Messages', icon: 'mail', badge: ready.value ? unread.value : 0 },
  ] },
  { title: 'Mon salon', items: [
    { to: '/mon-salon/prestations', label: 'Prestations', icon: 'scissor' },
    { to: '/mon-salon/articles', label: 'Articles', icon: 'shop' },
    { to: '/mon-salon/horaires', label: 'Horaires', icon: 'clock' },
    { to: '/mon-salon/fiche', label: 'Fiche & photos', icon: 'image' },
    { to: '/mon-salon/reponses-rapides', label: 'Réponses rapides', icon: 'send' },
  ] },
  { title: 'Suivi', items: [
    { to: '/mon-salon/avis', label: 'Avis', icon: 'star' },
    { to: '/mon-salon/statistiques', label: 'Statistiques', icon: 'chart' },
  ] },
])
const all = computed(() => groups.value.flatMap((g) => g.items))
/** Téléphone : les 4 rubriques du quotidien en bas, le reste derrière « Plus ». */
const primary = computed(() => all.value.slice(0, 4))
const secondary = computed(() => all.value.slice(4))
const isActive = (item: { to: string; exact?: boolean }) => (item.exact ? route.path === item.to : route.path.startsWith(item.to))
const moreActive = computed(() => secondary.value.some(isActive))
const title = computed(() => all.value.find(isActive)?.label ?? 'Mon salon')
/**
 * Le compte n'est connu que dans le navigateur : avant le montage, on affiche les valeurs neutres
 * du rendu serveur (pas d'écart à l'hydratation), puis le salon et la personne connectée.
 */
const ready = ref(false)
onMounted(() => { ready.value = true })
const salonName = computed(() => (ready.value ? salon.value?.name : null) ?? null)
const userName = computed(() => (ready.value ? user.value?.name : null) ?? '')
const publicLink = computed(() => (ready.value && salon.value?.slug && salon.value?.status === 'approved' ? `/salons/${salon.value.slug}` : null))
const initial = computed(() => (salonName.value ?? userName.value ?? '').charAt(0).toUpperCase() || '·')

const moreOpen = ref(false)
async function logout() {
  await endSession()
  await navigateTo('/')
}
</script>

<template>
  <div class="shell">
    <a href="#contenu" class="skip">Aller au contenu</a>
    <!-- Ordinateur : barre latérale -->
    <aside class="side">
      <NuxtLink to="/mon-salon" class="brand">
        <span class="brand__row"><AppLogo :size="34" /><span class="brand__name">GlowUp</span></span>
        <span class="eyebrow">Espace salon</span>
      </NuxtLink>
      <nav class="nav" aria-label="Espace salon">
        <div v-for="g in groups" :key="g.title" class="nav__group">
          <span class="nav__title">{{ g.title }}</span>
          <NuxtLink v-for="item in g.items" :key="item.to" :to="item.to" class="nav__item" :class="{ 'is-active': isActive(item) }" :aria-current="isActive(item) ? 'page' : undefined">
            <AppIcon :name="item.icon" />
            <span>{{ item.label }}</span>
            <span v-if="item.badge" class="nav__badge num">{{ item.badge }}</span>
          </NuxtLink>
        </div>
      </nav>
      <div class="me">
        <NuxtLink to="/notifications" class="me__link"><AppIcon name="bell" /> Notifications<span v-if="ready && alerts" class="nav__badge num">{{ alerts }}</span></NuxtLink>
        <NuxtLink v-if="publicLink" :to="publicLink" class="me__link"><AppIcon name="arrow" /> Ma fiche publique</NuxtLink>
        <NuxtLink to="/mon-compte?onglet=profil" class="me__link"><AppIcon name="user" /> Mon compte</NuxtLink>
        <div class="me__card">
          <span class="me__avatar" aria-hidden="true">{{ initial }}</span>
          <span class="me__who"><strong>{{ salonName ?? 'Mon salon' }}</strong><span class="muted">{{ userName }}</span></span>
          <button type="button" class="me__out" aria-label="Se déconnecter" title="Se déconnecter" @click="logout"><AppIcon name="logout" /></button>
        </div>
      </div>
    </aside>

    <!-- Téléphone : barre du haut -->
    <header class="top">
      <NuxtLink to="/mon-salon" class="top__brand" aria-label="Accueil de l'espace salon"><AppLogo :size="28" /></NuxtLink>
      <div class="top__title">
        <span class="eyebrow">{{ salonName ?? 'Espace salon' }}</span>
        <strong>{{ title }}</strong>
      </div>
      <NuxtLink to="/notifications" class="top__icon" aria-label="Notifications">
        <AppIcon name="bell" /><span v-if="ready && alerts" class="dot num">{{ alerts }}</span>
      </NuxtLink>
      <button type="button" class="top__me" aria-label="Mon compte et autres rubriques" @click="moreOpen = true">{{ initial }}</button>
    </header>

    <main id="contenu" class="main">
      <slot />
    </main>

    <!-- Téléphone : onglets du bas -->
    <nav class="tabbar" aria-label="Espace salon">
      <NuxtLink v-for="item in primary" :key="item.to" :to="item.to" class="tabbar__item" :class="{ 'is-active': isActive(item) }" :aria-current="isActive(item) ? 'page' : undefined">
        <span class="tabbar__icon"><AppIcon :name="item.icon" /><span v-if="item.badge" class="dot num">{{ item.badge }}</span></span>
        <span class="tabbar__label">{{ item.label }}</span>
      </NuxtLink>
      <button type="button" class="tabbar__item" :class="{ 'is-active': moreActive || moreOpen }" :aria-expanded="moreOpen" @click="moreOpen = !moreOpen">
        <span class="tabbar__icon"><AppIcon name="menu" /></span>
        <span class="tabbar__label">Plus</span>
      </button>
    </nav>

    <!-- Téléphone : feuille « Plus » -->
    <Transition name="sheet">
      <div v-if="moreOpen" class="sheet" @click.self="moreOpen = false">
        <div class="sheet__panel" role="dialog" aria-modal="true" aria-label="Plus">
          <span class="sheet__handle" aria-hidden="true" />
          <div class="sheet__grid">
            <NuxtLink v-for="item in secondary" :key="item.to" :to="item.to" class="sheet__tile" :class="{ 'is-active': isActive(item) }">
              <AppIcon :name="item.icon" />
              <span>{{ item.label }}</span>
            </NuxtLink>
          </div>
          <div class="sheet__links">
            <NuxtLink v-if="publicLink" :to="publicLink" class="sheet__row"><AppIcon name="arrow" /> Voir ma fiche publique</NuxtLink>
            <NuxtLink to="/mon-compte?onglet=profil" class="sheet__row"><AppIcon name="user" /> Mon compte</NuxtLink>
            <button type="button" class="sheet__row sheet__row--out" @click="logout"><AppIcon name="logout" /> Se déconnecter</button>
          </div>
        </div>
      </div>
    </Transition>

    <AppToast />
  </div>
</template>

<style scoped>
.shell { display: grid; grid-template-columns: 272px minmax(0, 1fr); min-height: 100vh; align-content: start; background: var(--color-bg); }
.skip { position: absolute; left: -9999px; }
.skip:focus { left: var(--space-4); top: var(--space-4); z-index: 70; background: var(--color-ink); color: var(--color-on-ink); padding: var(--space-2) var(--space-4); border-radius: var(--radius-pill); }

.side {
  position: sticky; top: 0; height: 100vh; overflow-y: auto; display: flex; flex-direction: column; gap: var(--space-6);
  padding: var(--space-8) var(--space-4) var(--space-6); border-right: 1px solid var(--color-line); background: var(--color-bg);
}
.brand { display: grid; gap: var(--space-1); padding: 0 var(--space-3); text-decoration: none; }
.brand__row { display: flex; align-items: center; gap: var(--space-2); }
.brand__name { font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-3); line-height: 1; }
.nav { display: grid; gap: var(--space-6); }
.nav__group { display: grid; gap: 2px; }
.nav__title { padding: 0 var(--space-3) var(--space-1); font-size: var(--step--2); letter-spacing: .14em; text-transform: uppercase; color: var(--color-ink-muted); }
.nav__item, .me__link {
  display: flex; align-items: center; gap: var(--space-3); min-height: 44px; padding: 0 var(--space-3);
  border-radius: var(--radius-pill); text-decoration: none; color: var(--color-ink-muted);
  transition: background var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out);
}
.nav__item:hover, .me__link:hover { background: var(--color-surface); color: var(--color-ink); }
.nav__item.is-active { background: var(--color-ink); color: var(--color-on-ink); }
.nav__badge {
  margin-left: auto; min-width: 24px; padding: 0 var(--space-2); border-radius: var(--radius-pill);
  background: var(--color-danger); color: var(--color-on-primary); font-size: var(--step--1); text-align: center;
}
.me { margin-top: auto; display: grid; gap: 2px; }
.me__card { display: flex; align-items: center; gap: var(--space-3); margin-top: var(--space-3); padding: var(--space-3); border-radius: var(--radius-md); background: var(--color-surface); }
.me__avatar { width: 40px; height: 40px; flex: none; display: grid; place-items: center; border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink); font-weight: 600; }
.me__who { display: grid; min-width: 0; line-height: 1.3; font-size: var(--step--1); }
.me__who strong, .me__who span { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.me__out { margin-left: auto; width: 40px; height: 40px; flex: none; display: grid; place-items: center; border: 0; border-radius: var(--radius-pill); background: none; color: var(--color-ink-muted); cursor: pointer; }
.me__out:hover { background: var(--color-bg); color: var(--color-danger); }

.main { padding: var(--space-8) var(--space-12) var(--space-16); width: 100%; max-width: 1120px; min-width: 0; }
.dot {
  position: absolute; top: -4px; right: 2px; min-width: 18px; height: 18px; padding: 0 5px; border-radius: var(--radius-pill);
  background: var(--color-danger); color: var(--color-on-primary); font-size: var(--step--2); display: grid; place-items: center;
}

/* Éléments du téléphone, masqués sur ordinateur. */
.top, .tabbar, .sheet { display: none; }

@media (max-width: 860px) {
  .shell { grid-template-columns: minmax(0, 1fr); }
  .side { display: none; }

  .top {
    display: flex; align-items: center; gap: var(--space-3); position: sticky; top: 0; z-index: 30;
    padding: var(--space-3) var(--space-4); padding-top: calc(var(--space-3) + env(safe-area-inset-top));
    background: color-mix(in oklab, var(--color-bg) 92%, transparent); backdrop-filter: blur(12px);
    border-bottom: 1px solid var(--color-line);
  }
  .top__brand { display: grid; place-items: center; flex: none; min-width: 44px; min-height: 44px; }
  .top__title { display: grid; flex: 1; min-width: 0; line-height: 1.2; }
  .top__title .eyebrow { font-size: var(--step--2); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .top__title strong { font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-1); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .top__icon { position: relative; width: 44px; height: 44px; flex: none; display: grid; place-items: center; border-radius: var(--radius-pill); color: var(--color-ink); }
  .top__me {
    width: 40px; height: 40px; flex: none; border-radius: var(--radius-pill); border: 0; cursor: pointer;
    background: var(--color-ink); color: var(--color-on-ink); font: inherit; font-weight: 600;
  }

  .main { padding: var(--space-6) var(--space-4) calc(96px + env(safe-area-inset-bottom)); }

  .tabbar {
    display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); position: fixed; left: 0; right: 0; bottom: 0; z-index: 40;
    padding: var(--space-2) var(--space-2) calc(var(--space-2) + env(safe-area-inset-bottom));
    background: var(--color-surface); border-top: 1px solid var(--color-line); box-shadow: var(--shadow-soft);
  }
  .tabbar__item {
    display: grid; justify-items: center; gap: 2px; padding: var(--space-1) 0; min-height: 52px; align-content: center;
    border: 0; background: none; font: inherit; cursor: pointer; text-decoration: none; color: var(--color-ink-muted);
  }
  .tabbar__item.is-active { color: var(--color-ink); }
  .tabbar__item.is-active .tabbar__icon { background: var(--color-ink); color: var(--color-on-ink); }
  .tabbar__icon { position: relative; display: grid; place-items: center; width: 48px; height: 30px; border-radius: var(--radius-pill); }
  .tabbar__label { font-size: var(--step--2); font-weight: 500; white-space: nowrap; }

  .sheet { display: block; position: fixed; inset: 0; z-index: 50; background: color-mix(in oklab, var(--color-ink) 40%, transparent); }
  .sheet__panel {
    position: absolute; left: 0; right: 0; bottom: 0; display: grid; gap: var(--space-4); max-height: 85dvh; overflow-y: auto;
    padding: var(--space-3) var(--space-4) calc(var(--space-6) + env(safe-area-inset-bottom));
    background: var(--color-bg); border-radius: var(--radius-lg) var(--radius-lg) 0 0; box-shadow: var(--shadow-soft);
  }
  .sheet__handle { justify-self: center; width: 40px; height: 4px; border-radius: var(--radius-pill); background: var(--color-line); }
  .sheet__grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: var(--space-2); }
  .sheet__tile {
    display: grid; justify-items: center; align-content: center; gap: var(--space-2); min-height: 84px; padding: var(--space-2);
    border-radius: var(--radius-md); background: var(--color-surface); color: var(--color-ink); text-decoration: none;
    font-size: var(--step--1); font-weight: 500; text-align: center;
  }
  .sheet__tile.is-active { background: var(--color-ink); color: var(--color-on-ink); }
  .sheet__links { display: grid; border-radius: var(--radius-md); background: var(--color-surface); overflow: hidden; }
  .sheet__row {
    display: flex; align-items: center; gap: var(--space-3); min-height: 52px; padding: 0 var(--space-4); border: 0;
    border-bottom: 1px solid var(--color-line); background: none; font: inherit; color: var(--color-ink); text-decoration: none; cursor: pointer; text-align: left;
  }
  .sheet__row:last-child { border-bottom: 0; }
  .sheet__row--out { color: var(--color-danger); }
  .sheet-enter-active, .sheet-leave-active { transition: opacity var(--motion-base) var(--ease-out); }
  .sheet-enter-active .sheet__panel, .sheet-leave-active .sheet__panel { transition: transform var(--motion-base) var(--ease-out); }
  .sheet-enter-from, .sheet-leave-to { opacity: 0; }
  .sheet-enter-from .sheet__panel, .sheet-leave-to .sheet__panel { transform: translateY(100%); }

  :global(html) { scroll-padding-top: 80px; scroll-padding-bottom: calc(96px + env(safe-area-inset-bottom)); }
}
</style>
