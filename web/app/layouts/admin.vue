<script setup lang="ts">
import { BRAND } from '~/design/brand'
/**
 * Mise en page de l'espace admin.
 * - Bureau : barre latérale complète.
 * - Téléphone : barre du haut (titre, compte) + onglets en bas (4 rubriques les plus
 *   utilisées + « Plus »), pastilles visibles partout ; installable sur l'écran d'accueil.
 */
const route = useRoute()
const token = useAdminToken()
const { toast } = useToast()

const me = useState<{ name: string } | null>('admin-me', () => null)
const counts = useState<{ pending: number; refunds: number; reviews: number; messages: number }>('admin-counts', () => ({ pending: 0, refunds: 0, reviews: 0, messages: 0 }))

// Écran d'accueil du téléphone : l'admin s'ouvre comme une appli (sans barre du navigateur).
useHead({
  link: [{ rel: 'manifest', href: '/admin.webmanifest' }],
  meta: [
    { name: 'theme-color', content: BRAND.bg },
    { name: 'apple-mobile-web-app-capable', content: 'yes' },
    { name: 'apple-mobile-web-app-title', content: 'GlowUp Admin' },
  ],
})

async function refreshCounts() {
  try {
    const s = await api<{ data: any }>('/admin/stats')
    counts.value = { pending: s.data.salons.pending, refunds: s.data.refunds_due.count + (s.data.duplicate_payments?.count ?? 0), reviews: s.data.reviews_reported ?? 0, messages: s.data.messages_reported ?? 0 }
  } catch {
    /* le bandeau d'erreur de la page suffit */
  }
}

onMounted(async () => {
  if (!me.value) {
    try {
      me.value = (await api<{ data: { name: string } }>('/me')).data
    } catch {}
  }
  refreshCounts()
})
watch(() => route.fullPath, () => { refreshCounts(); moreOpen.value = false })
// Les pages signalent une action (validation, remboursement…) : on recompte.
watch(useAdminChanged(), refreshCounts)

type Item = { to: string; label: string; short?: string; icon: 'home' | 'shop' | 'users' | 'refund' | 'star' | 'mail' | 'journal'; badge?: number; exact?: boolean }
const nav = computed<Item[]>(() => [
  { to: '/admin', label: 'Tableau de bord', short: 'Accueil', icon: 'home', exact: true },
  { to: '/admin/salons', label: 'Salons', icon: 'shop', badge: counts.value.pending },
  { to: '/admin/remboursements', label: 'Remboursements', short: 'Rembours.', icon: 'refund', badge: counts.value.refunds },
  { to: '/admin/messages', label: 'Messages', icon: 'mail', badge: counts.value.messages },
  { to: '/admin/comptes', label: 'Comptes', icon: 'users' },
  { to: '/admin/avis', label: 'Avis', icon: 'star', badge: counts.value.reviews },
  { to: '/admin/journal', label: 'Journal', icon: 'journal' },
])
/** Téléphone : 4 onglets en bas, le reste derrière « Plus ». */
const primary = computed(() => nav.value.slice(0, 4))
const secondary = computed(() => nav.value.slice(4))
const secondaryBadge = computed(() => secondary.value.reduce((n, i) => n + (i.badge ?? 0), 0))
const isActive = (item: { to: string; exact?: boolean }) =>
  item.exact ? route.path === item.to : route.path.startsWith(item.to)
const moreActive = computed(() => secondary.value.some(isActive))
const title = computed(() => nav.value.find(isActive)?.label ?? 'Administration')

const moreOpen = ref(false)

async function logout() {
  try {
    await api('/auth/logout', { method: 'POST' })
  } catch {}
  token.value = null
  me.value = null
  await navigateTo('/admin/connexion')
}
</script>

<template>
  <div class="shell">
    <!-- Bureau : barre latérale -->
    <aside class="side">
      <NuxtLink to="/admin" class="brand">
        <span class="brand__row"><AppLogo :size="34" /><span class="brand__name">GlowUp</span></span>
        <span class="eyebrow">Administration</span>
      </NuxtLink>
      <nav class="nav" aria-label="Administration">
        <NuxtLink v-for="item in nav" :key="item.to" :to="item.to" class="nav__item" :class="{ 'is-active': isActive(item) }">
          <AppIcon :name="item.icon" />
          <span>{{ item.label }}</span>
          <span v-if="item.badge" class="nav__badge num">{{ item.badge }}</span>
        </NuxtLink>
      </nav>
      <div class="me">
        <div class="me__name">{{ me?.name ?? '…' }}</div>
        <button class="btn btn--secondary btn--small" @click="logout"><AppIcon name="logout" /> Se déconnecter</button>
      </div>
    </aside>

    <!-- Téléphone : barre du haut -->
    <header class="top">
      <NuxtLink to="/admin" class="top__brand" aria-label="Tableau de bord"><AppLogo :size="28" /></NuxtLink>
      <div class="top__title">
        <span class="eyebrow">Admin GlowUp</span>
        <strong>{{ title }}</strong>
      </div>
      <button type="button" class="top__me" :aria-label="`Compte ${me?.name ?? ''}`" @click="moreOpen = true">
        {{ (me?.name ?? '?').charAt(0) }}
      </button>
    </header>

    <main class="main">
      <slot />
    </main>

    <!-- Téléphone : onglets du bas -->
    <nav class="tabbar" aria-label="Administration">
      <NuxtLink v-for="item in primary" :key="item.to" :to="item.to" class="tabbar__item" :class="{ 'is-active': isActive(item) }">
        <span class="tabbar__icon"><AppIcon :name="item.icon" /><span v-if="item.badge" class="tabbar__badge num">{{ item.badge }}</span></span>
        <span class="tabbar__label">{{ item.short ?? item.label }}</span>
      </NuxtLink>
      <button type="button" class="tabbar__item" :class="{ 'is-active': moreActive || moreOpen }" :aria-expanded="moreOpen" @click="moreOpen = !moreOpen">
        <span class="tabbar__icon"><AppIcon name="menu" /><span v-if="secondaryBadge" class="tabbar__badge num">{{ secondaryBadge }}</span></span>
        <span class="tabbar__label">Plus</span>
      </button>
    </nav>

    <!-- Téléphone : feuille « Plus » (autres rubriques + compte) -->
    <Transition name="sheet">
      <div v-if="moreOpen" class="sheet" @click.self="moreOpen = false">
        <div class="sheet__panel" role="dialog" aria-label="Plus">
          <span class="sheet__handle" aria-hidden="true" />
          <NuxtLink v-for="item in secondary" :key="item.to" :to="item.to" class="sheet__item" :class="{ 'is-active': isActive(item) }">
            <AppIcon :name="item.icon" />
            <span>{{ item.label }}</span>
            <span v-if="item.badge" class="nav__badge num">{{ item.badge }}</span>
          </NuxtLink>
          <div class="sheet__me">
            <span class="muted">Connecté : <strong>{{ me?.name ?? '…' }}</strong></span>
            <button class="btn btn--secondary" @click="logout"><AppIcon name="logout" /> Se déconnecter</button>
          </div>
        </div>
      </div>
    </Transition>

    <Transition name="toast">
      <div v-if="toast" :key="toast.id" class="toast" :class="`toast--${toast.tone}`" role="status">{{ toast.text }}</div>
    </Transition>
  </div>
</template>

<style scoped>
.shell { display: grid; grid-template-columns: 264px minmax(0, 1fr); min-height: 100vh; align-content: start; }
.side {
  position: sticky; top: 0; height: 100vh; display: flex; flex-direction: column; gap: var(--space-8);
  padding: var(--space-8) var(--space-4); border-right: 1px solid var(--color-line); background: var(--color-bg);
}
.brand { display: grid; gap: var(--space-1); padding: 0 var(--space-3); text-decoration: none; }
.brand__row { display: flex; align-items: center; gap: var(--space-2); }
.brand__name { font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-3); line-height: 1; }
.nav { display: grid; gap: var(--space-1); }
.nav__item {
  display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3);
  border-radius: var(--radius-pill); text-decoration: none; color: var(--color-ink-muted);
  transition: background var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out);
}
.nav__item:hover { background: var(--color-surface); color: var(--color-ink); }
.nav__item.is-active { background: var(--color-ink); color: var(--color-on-ink); }
.nav__badge {
  margin-left: auto; min-width: 24px; padding: 0 var(--space-2); border-radius: var(--radius-pill);
  background: var(--color-decor-soft); color: var(--color-ink); font-size: var(--step--1); text-align: center;
}
.nav__item.is-active .nav__badge { background: var(--color-surface); }
.me { margin-top: auto; display: grid; gap: var(--space-3); padding: 0 var(--space-3); }
.me__name { font-weight: 500; }
.main { padding: var(--space-8) var(--gutter) var(--space-16); max-width: 1240px; width: 100%; min-width: 0; }

/* Éléments du téléphone, masqués sur ordinateur. */
.top, .tabbar, .sheet { display: none; }

.toast {
  position: fixed; top: var(--space-4); left: 50%; transform: translateX(-50%); z-index: 60;
  padding: var(--space-3) var(--space-6); border-radius: var(--radius-pill); max-width: calc(100vw - 32px);
  background: var(--color-ink); color: var(--color-on-ink); box-shadow: var(--shadow-soft);
}
.toast--error { background: var(--color-danger); color: var(--color-on-primary); }
.toast-enter-active, .toast-leave-active { transition: opacity var(--motion-base) var(--ease-out), transform var(--motion-base) var(--ease-out); }
.toast-enter-from, .toast-leave-to { opacity: 0; transform: translate(-50%, -16px); }

@media (max-width: 860px) {
  .shell { grid-template-columns: minmax(0, 1fr); }
  .side { display: none; }

  .top {
    display: flex; align-items: center; gap: var(--space-3); position: sticky; top: 0; z-index: 30;
    padding: var(--space-3) var(--space-4); padding-top: calc(var(--space-3) + env(safe-area-inset-top));
    background: color-mix(in oklab, var(--color-bg) 92%, transparent); backdrop-filter: blur(12px);
    border-bottom: 1px solid var(--color-line);
  }
  .top__brand { display: grid; flex: none; }
  .top__title { display: grid; flex: 1; min-width: 0; line-height: 1.2; }
  .top__title .eyebrow { font-size: var(--step--2); }
  .top__title strong { font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-1); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .top__me {
    width: 40px; height: 40px; flex: none; border-radius: var(--radius-pill); border: 0; cursor: pointer;
    background: var(--color-ink); color: var(--color-on-ink); font: inherit; font-weight: 600;
  }

  .main { padding: var(--space-6) var(--space-4) calc(96px + env(safe-area-inset-bottom)); }
  .main :deep(h1) { font-size: clamp(1.8rem, 7vw, 2.4rem); }

  .tabbar {
    display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); position: fixed; left: 0; right: 0; bottom: 0; z-index: 40;
    padding: var(--space-2) var(--space-2) calc(var(--space-2) + env(safe-area-inset-bottom));
    background: var(--color-surface); border-top: 1px solid var(--color-line); box-shadow: var(--shadow-soft);
  }
  .tabbar__item {
    display: grid; justify-items: center; gap: 2px; padding: var(--space-1) 0; min-height: 52px; align-content: center;
    border: 0; background: none; font: inherit; cursor: pointer; text-decoration: none; color: var(--color-ink-muted);
    border-radius: var(--radius-md);
  }
  .tabbar__item.is-active { color: var(--color-ink); }
  .tabbar__item.is-active .tabbar__icon { background: var(--color-ink); color: var(--color-on-ink); }
  .tabbar__icon { position: relative; display: grid; place-items: center; width: 48px; height: 30px; border-radius: var(--radius-pill); }
  .tabbar__label { font-size: var(--step--2); font-weight: 500; white-space: nowrap; }
  .tabbar__badge {
    position: absolute; top: -4px; right: 2px; min-width: 18px; height: 18px; padding: 0 5px; border-radius: var(--radius-pill);
    background: var(--color-danger); color: var(--color-on-primary); font-size: var(--step--2); display: grid; place-items: center;
  }

  .sheet { display: block; position: fixed; inset: 0; z-index: 50; background: color-mix(in oklab, var(--color-ink) 40%, transparent); }
  .sheet__panel {
    position: absolute; left: 0; right: 0; bottom: 0; display: grid; gap: var(--space-1);
    padding: var(--space-3) var(--space-4) calc(var(--space-6) + env(safe-area-inset-bottom));
    background: var(--color-bg); border-radius: var(--radius-lg) var(--radius-lg) 0 0; box-shadow: var(--shadow-soft);
  }
  .sheet__handle { justify-self: center; width: 40px; height: 4px; border-radius: var(--radius-pill); background: var(--color-line); margin-bottom: var(--space-2); }
  .sheet__item {
    display: flex; align-items: center; gap: var(--space-3); min-height: 52px; padding: 0 var(--space-4);
    border-radius: var(--radius-md); text-decoration: none; color: var(--color-ink); background: var(--color-surface);
  }
  .sheet__item.is-active { background: var(--color-ink); color: var(--color-on-ink); }
  .sheet__me { display: grid; gap: var(--space-3); margin-top: var(--space-4); }
  .sheet__me .btn { width: 100%; }
  .sheet-enter-active, .sheet-leave-active { transition: opacity var(--motion-base) var(--ease-out); }
  .sheet-enter-active .sheet__panel, .sheet-leave-active .sheet__panel { transition: transform var(--motion-base) var(--ease-out); }
  .sheet-enter-from, .sheet-leave-to { opacity: 0; }
  .sheet-enter-from .sheet__panel, .sheet-leave-to .sheet__panel { transform: translateY(100%); }

  .toast { top: auto; bottom: calc(88px + env(safe-area-inset-bottom)); }
  /* Un élément amené à l'écran (clavier, lien, focus) ne finit jamais sous la barre du bas ni sous celle du haut. */
  :global(html) { scroll-padding-top: 80px; scroll-padding-bottom: calc(96px + env(safe-area-inset-bottom)); }
}
</style>
