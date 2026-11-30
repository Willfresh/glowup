<script setup lang="ts">
/** Messages de la cliente : une conversation par salon (CONCEPTION §16). */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Messages · GlowUp', robots: 'noindex' })

const items = ref<any[] | null>(null)
const error = ref('')
onMounted(async () => {
  try {
    items.value = (await api<{ data: any[] }>('/conversations')).data
  } catch (e: any) {
    error.value = e.message
    items.value = []
  }
})

function when(iso?: string) {
  if (!iso) return ''
  const d = new Date(iso)
  const sameDay = d.toDateString() === new Date().toDateString()
  return new Intl.DateTimeFormat('fr-FR', sameDay ? { hour: '2-digit', minute: '2-digit' } : { day: 'numeric', month: 'short' }).format(d)
}
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Vos salons</span>
      <h1>Messages</h1>
    </header>
    <p v-if="error" class="error" role="alert">{{ error }}</p>
    <div v-if="items === null" class="list"><div v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!items.length" class="card empty">
      <h2>Aucune conversation</h2>
      <p class="muted">Une question avant de réserver ? Écrivez au salon depuis sa fiche.</p>
      <NuxtLink to="/salons" class="btn">Trouver un salon</NuxtLink>
    </div>
    <div v-else class="list">
      <NuxtLink v-for="c in items" :key="c.id" :to="`/messages/${c.id}`" class="item" :class="{ 'is-unread': c.unread }">
        <img v-if="c.salon.cover" :src="c.salon.cover" alt="" class="item__img">
        <span v-else class="item__img item__img--empty" aria-hidden="true">{{ c.salon.name.charAt(0) }}</span>
        <span class="item__body">
          <span class="item__top"><strong>{{ c.salon.name }}</strong><span class="muted small">{{ when(c.last_message?.created_at) }}</span></span>
          <span class="item__preview">{{ c.last_message?.mine ? 'Vous : ' : '' }}{{ c.last_message?.body }}</span>
        </span>
        <span v-if="c.unread" class="badge num" :aria-label="`${c.unread} non lus`">{{ c.unread }}</span>
      </NuxtLink>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 760px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; display: grid; gap: var(--space-6); }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.4rem); margin: var(--space-2) 0 0; }
.list { display: grid; gap: var(--space-2); }
.skel { height: 84px; border-radius: var(--radius-lg); }
.empty { text-align: center; display: grid; gap: var(--space-3); justify-items: center; }
.empty h2, .empty p { margin: 0; }
.item { display: flex; align-items: center; gap: var(--space-4); padding: var(--space-3); background: var(--color-surface); border-radius: var(--radius-lg); text-decoration: none; color: var(--color-ink); }
.item:hover { box-shadow: var(--shadow-soft); }
.item__img { width: 56px; height: 56px; border-radius: var(--radius-sm); object-fit: cover; flex: none; }
.item__img--empty { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); }
.item__body { display: grid; gap: 2px; flex: 1; min-width: 0; }
.item__top { display: flex; justify-content: space-between; gap: var(--space-3); }
.item__preview { color: var(--color-ink-muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; font-size: var(--step--1); }
.is-unread .item__preview { color: var(--color-ink); font-weight: 600; }
.badge { min-width: 24px; height: 24px; padding: 0 var(--space-2); border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink); display: grid; place-items: center; font-size: var(--step--1); }
.small { font-size: var(--step--1); }
</style>
