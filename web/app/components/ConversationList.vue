<script setup lang="ts">
/** Liste des conversations (CONCEPTION §16 et §20), côté cliente ou salon : recherche, archivées, sourdine. */
const props = defineProps<{ pro?: boolean }>()

const base = computed(() => (props.pro ? '/pro/conversations' : '/conversations'))
const items = ref<any[] | null>(null)
const error = ref('')
const query = ref('')
const archived = ref(false)
let poll: ReturnType<typeof setInterval> | undefined

async function load() {
  try {
    items.value = (await api<{ data: any[] }>(base.value, { query: archived.value ? { archived: 1 } : undefined })).data
    error.value = ''
  } catch (e: any) {
    error.value = props.pro && e.status === 404 ? "Créez d'abord votre salon." : e.message
    items.value = []
  }
}
watch(archived, () => {
  items.value = null
  load()
})
onMounted(() => {
  load()
  poll = setInterval(() => { if (!document.hidden) load() }, 30000)
})
onBeforeUnmount(() => clearInterval(poll))

const shown = computed(() => searchConversations(items.value ?? [], query.value))
const who = (c: any) => (props.pro ? c.client : c.salon)
const link = (c: any) => (props.pro ? `/mon-salon/messages/${c.id}` : `/messages/${c.id}`)

function when(iso?: string) {
  if (!iso) return ''
  const d = new Date(iso)
  const sameDay = d.toDateString() === new Date().toDateString()
  return new Intl.DateTimeFormat('fr-FR', sameDay ? { hour: '2-digit', minute: '2-digit' } : { day: 'numeric', month: 'short' }).format(d)
}
</script>

<template>
  <div class="conv">
    <div class="tools">
      <label class="search">
        <AppIcon name="search" />
        <span class="sr-only">Rechercher</span>
        <input v-model="query" type="search" :placeholder="pro ? 'Rechercher une cliente, un message' : 'Rechercher un salon, un message'">
      </label>
      <div class="tabs" role="tablist">
        <button type="button" role="tab" :aria-selected="!archived" :class="{ 'is-on': !archived }" @click="archived = false">Messages</button>
        <button type="button" role="tab" :aria-selected="archived" :class="{ 'is-on': archived }" @click="archived = true"><AppIcon name="archive" />Archivées</button>
      </div>
      <NuxtLink v-if="pro" to="/mon-salon/reponses-rapides" class="btn btn--secondary btn--small">Réponses rapides</NuxtLink>
    </div>

    <p v-if="error" class="card" role="alert">{{ error }}</p>
    <div v-if="items === null" class="list"><div v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!shown.length && !error" class="card empty">
      <AppIcon :name="archived ? 'archive' : 'mail'" class="empty__icon" />
      <h2>{{ query.trim() ? 'Aucun résultat' : archived ? 'Aucune conversation archivée' : 'Aucune conversation' }}</h2>
      <p class="muted">
        <template v-if="query.trim()">Essayez un autre nom ou un autre mot.</template>
        <template v-else-if="archived">Archivez une conversation depuis son menu « … » pour la ranger ici. Un nouveau message la fait revenir.</template>
        <template v-else-if="pro">Les questions de vos clientes arriveront ici ; vous pouvez aussi écrire à une cliente depuis son rendez-vous ou sa commande.</template>
        <template v-else>Une question avant de réserver ? Écrivez au salon depuis sa fiche.</template>
      </p>
      <NuxtLink v-if="!pro && !archived && !query.trim()" to="/salons" class="btn">Trouver un salon</NuxtLink>
    </div>
    <div v-else class="list">
      <NuxtLink v-for="c in shown" :key="c.id" :to="link(c)" class="item" :class="{ 'is-unread': c.unread }">
        <img v-if="!pro && c.salon?.cover" :src="c.salon.cover" alt="" class="item__img">
        <img v-else-if="pro && c.client?.photo" :src="c.client.photo" alt="" class="item__img item__img--round">
        <span v-else class="item__img item__img--empty" :class="{ 'item__img--round': pro }" aria-hidden="true">{{ (who(c)?.name ?? '?').charAt(0) }}</span>
        <span class="item__body">
          <span class="item__top">
            <strong>{{ who(c)?.name }}</strong>
            <span class="item__when">
              <span v-if="c.muted" class="muted-icon" aria-label="En sourdine"><AppIcon name="bell-off" /></span>
              <span class="muted small">{{ when(c.last_message?.created_at) }}</span>
            </span>
          </span>
          <span class="item__preview">{{ c.last_message?.mine ? 'Vous : ' : '' }}{{ c.last_message?.body }}</span>
        </span>
        <span v-if="c.unread" class="badge num" :aria-label="`${c.unread} non lus`">{{ c.unread }}</span>
      </NuxtLink>
    </div>
  </div>
</template>

<style scoped>
.conv { display: grid; gap: var(--space-4); }
.tools { display: flex; gap: var(--space-3); align-items: center; flex-wrap: wrap; }
.search { flex: 1 1 260px; display: flex; align-items: center; gap: var(--space-2); background: var(--color-surface); border: 1px solid var(--color-line); border-radius: var(--radius-pill); padding: 0 var(--space-4); min-height: 48px; color: var(--color-ink-muted); }
.search:focus-within { border-color: var(--color-ink); }
.search input { border: 0; background: transparent; outline: none; flex: 1; min-width: 0; font: inherit; color: var(--color-ink); }
.tabs { display: inline-flex; background: var(--color-surface); border-radius: var(--radius-pill); padding: 4px; border: 1px solid var(--color-line); }
.tabs button { display: inline-flex; align-items: center; gap: var(--space-2); border: 0; background: none; padding: var(--space-2) var(--space-4); border-radius: var(--radius-pill); font: inherit; font-size: var(--step--1); cursor: pointer; color: var(--color-ink); min-height: 40px; }
.tabs .is-on { background: var(--color-ink); color: var(--color-on-ink); }
.tabs :deep(.icon) { width: 16px; height: 16px; }
.list { display: grid; gap: var(--space-2); }
.skel { height: 84px; border-radius: var(--radius-lg); }
.empty { text-align: center; display: grid; gap: var(--space-3); justify-items: center; padding: var(--space-8) var(--space-6); }
.empty h2, .empty p { margin: 0; }
.empty p { max-width: 44ch; }
.empty__icon { width: 40px; height: 40px; color: var(--color-primary); }
.item { display: flex; align-items: center; gap: var(--space-4); padding: var(--space-3); background: var(--color-surface); border-radius: var(--radius-lg); text-decoration: none; color: var(--color-ink); transition: box-shadow var(--motion-base) var(--ease-out); }
.item:hover { box-shadow: var(--shadow-soft); }
.item__img { width: 56px; height: 56px; border-radius: var(--radius-sm); object-fit: cover; flex: none; }
.item__img--round { border-radius: var(--radius-pill); }
.item__img--empty { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); }
.item__body { display: grid; gap: 2px; flex: 1; min-width: 0; }
.item__top { display: flex; justify-content: space-between; gap: var(--space-3); }
.item__top strong { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.item__when { display: inline-flex; align-items: center; gap: var(--space-1); flex: none; }
.muted-icon { color: var(--color-ink-muted); display: inline-grid; }
.muted-icon :deep(.icon) { width: 14px; height: 14px; }
.item__preview { color: var(--color-ink-muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; font-size: var(--step--1); }
.is-unread .item__preview { color: var(--color-ink); font-weight: 600; }
.badge { min-width: 24px; height: 24px; padding: 0 var(--space-2); border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink); display: grid; place-items: center; font-size: var(--step--1); }
.small { font-size: var(--step--1); }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
</style>
