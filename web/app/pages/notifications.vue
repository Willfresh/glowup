<script setup lang="ts">
/** Notifications (RDV confirmé, rappel, commande prête, nouvel avis…), pour la cliente comme pour le salon. */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Notifications · GlowUp', robots: 'noindex' })

const { user } = useSession()
const { load: loadCount } = useNotificationCount()
const items = ref<any[] | null>(null)
const loadError = ref('')

onMounted(async () => {
  try {
    items.value = (await api<{ data: any[] }>('/me/notifications')).data
    // Ouvrir la page vaut lecture : la pastille de l'en-tête disparaît.
    if (items.value.some((n) => !n.read_at)) {
      await api('/me/notifications/read', { method: 'POST' })
      loadCount()
    }
  } catch (e: any) {
    loadError.value = e.message
  }
})

const when = (iso: string) => new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }).format(new Date(iso))
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Votre activité</span>
      <h1>Notifications</h1>
    </header>
    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!items" class="list"><span v-for="i in 4" :key="i" class="skeleton skel" /></div>
    <p v-else-if="!items.length" class="card muted">Rien de nouveau. Vous serez prévenue ici à chaque étape de vos rendez-vous et commandes.</p>
    <ul v-else class="list">
      <li v-for="(n, i) in items" :key="n.id" class="reveal" :style="{ '--i': Math.min(i, 8) }">
        <component :is="webLink(n.link, user?.role) ? 'NuxtLink' : 'div'" :to="webLink(n.link, user?.role) ?? undefined" class="item" :class="{ 'is-unread': !n.read_at }">
          <span class="item__dot" aria-hidden="true" />
          <span class="item__body">
            <strong>{{ n.title }}</strong>
            <span class="muted">{{ n.body }}</span>
            <span class="muted small">{{ when(n.created_at) }}</span>
          </span>
        </component>
      </li>
    </ul>
  </div>
</template>

<style scoped>
.page { max-width: 760px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); display: grid; gap: var(--space-6); }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.4rem); margin: var(--space-2) 0 0; }
.list { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.skel { height: 84px; border-radius: var(--radius-lg); }
.item { display: flex; gap: var(--space-3); padding: var(--space-4); border-radius: var(--radius-lg); background: var(--color-surface); text-decoration: none; color: var(--color-ink); }
a.item:hover { box-shadow: var(--shadow-soft); }
.item__dot { flex: none; width: 10px; height: 10px; margin-top: 7px; border-radius: var(--radius-pill); background: transparent; }
.is-unread .item__dot { background: var(--color-primary); }
.item__body { display: grid; gap: 2px; }
.small { font-size: var(--step--1); }
</style>
