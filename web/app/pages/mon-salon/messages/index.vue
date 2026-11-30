<script setup lang="ts">
/** Espace salon : conversations avec les clientes (CONCEPTION §16). */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Messages · Espace salon · GlowUp', robots: 'noindex' })

const items = ref<any[] | null>(null)
const error = ref('')
let poll: ReturnType<typeof setInterval> | undefined
async function load() {
  try {
    items.value = (await api<{ data: any[] }>('/pro/conversations')).data
  } catch (e: any) {
    error.value = e.status === 404 ? "Créez d'abord votre salon." : e.message
    items.value = []
  }
}
onMounted(() => {
  load()
  poll = setInterval(() => { if (!document.hidden) load() }, 30000)
})
onBeforeUnmount(() => clearInterval(poll))

function when(iso?: string) {
  if (!iso) return ''
  const d = new Date(iso)
  const sameDay = d.toDateString() === new Date().toDateString()
  return new Intl.DateTimeFormat('fr-FR', sameDay ? { hour: '2-digit', minute: '2-digit' } : { day: 'numeric', month: 'short' }).format(d)
}
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Messages" />
    <p v-if="error" class="card" role="alert">{{ error }}</p>
    <div v-if="items === null" class="list"><div v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <p v-else-if="!items.length && !error" class="card muted">Aucune conversation. Les questions de vos clientes arriveront ici ; vous pouvez aussi écrire à une cliente depuis son rendez-vous ou sa commande.</p>
    <div v-else class="list">
      <NuxtLink v-for="c in items" :key="c.id" :to="`/mon-salon/messages/${c.id}`" class="item" :class="{ 'is-unread': c.unread }">
        <span class="item__img" aria-hidden="true">{{ (c.client?.name ?? '?').charAt(0) }}</span>
        <span class="item__body">
          <span class="item__top"><strong>{{ c.client?.name }}</strong><span class="muted small">{{ when(c.last_message?.created_at) }}</span></span>
          <span class="item__preview">{{ c.last_message?.mine ? 'Vous : ' : '' }}{{ c.last_message?.body }}</span>
        </span>
        <span v-if="c.unread" class="badge num" :aria-label="`${c.unread} non lus`">{{ c.unread }}</span>
      </NuxtLink>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 820px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.list { display: grid; gap: var(--space-2); }
.skel { height: 84px; border-radius: var(--radius-lg); }
.item { display: flex; align-items: center; gap: var(--space-4); padding: var(--space-3); background: var(--color-surface); border-radius: var(--radius-lg); text-decoration: none; color: var(--color-ink); }
.item:hover { box-shadow: var(--shadow-soft); }
.item__img { width: 52px; height: 52px; flex: none; border-radius: var(--radius-pill); display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-weight: 600; font-size: var(--step-1); }
.item__body { display: grid; gap: 2px; flex: 1; min-width: 0; }
.item__top { display: flex; justify-content: space-between; gap: var(--space-3); }
.item__preview { color: var(--color-ink-muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; font-size: var(--step--1); }
.is-unread .item__preview { color: var(--color-ink); font-weight: 600; }
.badge { min-width: 24px; height: 24px; padding: 0 var(--space-2); border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink); display: grid; place-items: center; font-size: var(--step--1); }
.small { font-size: var(--step--1); }
</style>
