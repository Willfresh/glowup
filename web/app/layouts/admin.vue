<script setup lang="ts">
/** Mise en page de l'espace admin : barre latérale (bureau), barre d'onglets (mobile). */
const route = useRoute()
const token = useAdminToken()
const { toast } = useToast()

const me = useState<{ name: string } | null>('admin-me', () => null)
const counts = useState<{ pending: number; refunds: number; reviews: number; messages: number }>('admin-counts', () => ({ pending: 0, refunds: 0, reviews: 0, messages: 0 }))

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
watch(() => route.fullPath, refreshCounts)
// Les pages signalent une action (validation, remboursement…) : on recompte.
watch(useAdminChanged(), refreshCounts)

const nav = computed(() => [
  { to: '/admin', label: 'Tableau de bord', icon: 'home' as const, exact: true },
  { to: '/admin/salons', label: 'Salons', icon: 'shop' as const, badge: counts.value.pending },
  { to: '/admin/comptes', label: 'Comptes', icon: 'users' as const },
  { to: '/admin/remboursements', label: 'Remboursements', icon: 'refund' as const, badge: counts.value.refunds },
  { to: '/admin/avis', label: 'Avis', icon: 'star' as const, badge: counts.value.reviews },
  { to: '/admin/messages', label: 'Messages', icon: 'mail' as const, badge: counts.value.messages },
  { to: '/admin/journal', label: 'Journal', icon: 'journal' as const },
])
const isActive = (item: { to: string; exact?: boolean }) =>
  item.exact ? route.path === item.to : route.path.startsWith(item.to)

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

    <main class="main">
      <slot />
    </main>

    <Transition name="toast">
      <div v-if="toast" :key="toast.id" class="toast" :class="`toast--${toast.tone}`" role="status">{{ toast.text }}</div>
    </Transition>
  </div>
</template>

<style scoped>
.shell { display: grid; grid-template-columns: 264px 1fr; min-height: 100vh; }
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
.main { padding: var(--space-8) var(--gutter) var(--space-16); max-width: 1240px; width: 100%; }

.toast {
  position: fixed; top: var(--space-4); left: 50%; transform: translateX(-50%); z-index: 50;
  padding: var(--space-3) var(--space-6); border-radius: var(--radius-pill);
  background: var(--color-ink); color: var(--color-on-ink); box-shadow: var(--shadow-soft);
}
.toast--error { background: var(--color-danger); color: var(--color-on-primary); }
.toast-enter-active, .toast-leave-active { transition: opacity var(--motion-base) var(--ease-out), transform var(--motion-base) var(--ease-out); }
.toast-enter-from, .toast-leave-to { opacity: 0; transform: translate(-50%, -16px); }

@media (max-width: 860px) {
  .shell { grid-template-columns: 1fr; }
  .side { position: sticky; z-index: 10; height: auto; flex-direction: row; align-items: center; gap: var(--space-3);
    padding: var(--space-3) var(--space-4); border-right: 0; border-bottom: 1px solid var(--color-line); overflow-x: auto; }
  .brand .eyebrow, .me__name, .nav__item span:not(.nav__badge) { display: none; }
  .brand__row { display: flex; align-items: center; gap: var(--space-2); }
.brand__name { font-size: var(--step-1); }
  .nav { display: flex; gap: var(--space-1); }
  .me { margin: 0 0 0 auto; padding: 0; }
  .me .btn { font-size: 0; gap: 0; padding: 0 var(--space-3); }
  .main { padding-top: var(--space-6); }
}
</style>
