<script setup lang="ts">
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Salons · Admin GlowUp' })

const route = useRoute()
const router = useRouter()

const tabs = [
  { value: 'pending', label: 'À valider' },
  { value: 'approved', label: 'En ligne' },
  { value: 'rejected', label: 'Refusés' },
  { value: 'suspended', label: 'Suspendus' },
  { value: 'deleted', label: 'Supprimés' },
  { value: '', label: 'Tous' },
]
const status = ref(String(route.query.statut ?? 'pending'))
const q = ref(String(route.query.q ?? ''))
const salons = ref<any[] | null>(null)
const error = ref('')

let timer: ReturnType<typeof setTimeout> | undefined
async function load() {
  error.value = ''
  try {
    salons.value = (await api<{ data: any[] }>('/admin/salons', { query: { status: status.value || undefined, q: q.value || undefined } })).data
  } catch (e: any) {
    error.value = e.message
    salons.value = []
  }
}
watch(status, () => { router.replace({ query: { statut: status.value, q: q.value || undefined } }); salons.value = null; load() })
watch(q, () => { clearTimeout(timer); timer = setTimeout(load, 300) })
onMounted(load)
</script>

<template>
  <div class="page">
    <header class="head">
      <div>
        <span class="eyebrow">Modération</span>
        <h1>Salons</h1>
      </div>
      <label class="search">
        <AppIcon name="search" />
        <input v-model="q" class="input" type="search" placeholder="Nom, quartier, propriétaire, téléphone…" aria-label="Rechercher un salon">
      </label>
    </header>

    <div class="tabs" role="tablist">
      <button v-for="t in tabs" :key="t.value" role="tab" class="tab" :class="{ 'is-active': status === t.value }"
              :aria-selected="status === t.value" @click="status = t.value">{{ t.label }}</button>
    </div>

    <p v-if="error" class="error" role="alert">{{ error }}</p>

    <div class="card list">
      <div v-if="salons === null" class="rows">
        <div v-for="i in 4" :key="i" class="skeleton row-skeleton" />
      </div>
      <p v-else-if="!salons.length" class="empty muted">
        {{ status === 'pending' ? 'Aucun salon en attente de validation.' : 'Aucun salon ne correspond.' }}
      </p>
      <table v-else class="table table--stack">
        <thead>
          <tr><th>Salon</th><th>Propriétaire</th><th>Fiche</th><th>Statut</th><th>Inscrit le</th></tr>
        </thead>
        <tbody>
          <tr v-for="(s, i) in salons" :key="s.id" class="reveal row" :style="{ '--i': i }" @click="navigateTo(`/admin/salons/${s.id}`)">
            <td>
              <NuxtLink :to="`/admin/salons/${s.id}`" class="salon">
                <img v-if="s.cover" :src="s.cover" alt="" class="thumb">
                <span v-else class="thumb thumb--empty">{{ s.name.charAt(0) }}</span>
                <span class="salon__text">
                  <strong>{{ s.name }}</strong>
                  <span class="muted">{{ salonTypes[s.type] }} · {{ s.district ? `${s.district}, ` : '' }}{{ s.city }}</span>
                </span>
              </NuxtLink>
            </td>
            <td data-label="Propriétaire">
              <div class="owner">
                <div>{{ s.owner.name }}</div>
                <div class="muted small">{{ s.owner.phone ?? s.owner.email }}</div>
              </div>
            </td>
            <td class="small" data-label="Fiche">
              <span :class="s.services_count ? '' : 'error'">{{ s.services_count }} prestation{{ s.services_count > 1 ? 's' : '' }}</span>
              <span class="muted"> · {{ s.photos_count }} photo{{ s.photos_count > 1 ? 's' : '' }}</span>
            </td>
            <td data-label="Statut"><StatusPill :tone="salonStatus[s.status]?.tone ?? 'neutral'" :label="salonStatus[s.status]?.label ?? s.status" /></td>
            <td class="muted small" data-label="Inscrit le">{{ formatDate(s.created_at) }}</td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.head { display: flex; align-items: end; justify-content: space-between; gap: var(--space-4); flex-wrap: wrap; }
.search { position: relative; width: min(380px, 100%); }
.search .icon { position: absolute; left: var(--space-4); top: 50%; transform: translateY(-50%); color: var(--color-ink-muted); }
.search .input { padding-left: calc(var(--space-4) * 2 + 20px); }
.tabs { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; }
.tab { flex: none; }
.owner { text-align: inherit; }
@media (max-width: 720px) { .owner { text-align: right; } .search { width: 100%; } .list { padding: 0; overflow: visible; } }
.tab { border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill);
  padding: var(--space-2) var(--space-4); cursor: pointer; transition: background var(--motion-base) var(--ease-out); }
.tab.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.list { padding: var(--space-2); overflow-x: auto; }
.rows { display: grid; gap: var(--space-3); padding: var(--space-3); }
.row-skeleton { height: 64px; }
.empty { padding: var(--space-8); text-align: center; margin: 0 auto; }
.row { cursor: pointer; }
.row:hover td { background: var(--color-bg); }
.salon { display: flex; align-items: center; gap: var(--space-3); text-decoration: none; }
.salon__text { display: grid; gap: var(--space-1); }
.thumb { width: 52px; height: 52px; border-radius: var(--radius-md); object-fit: cover; flex: none; }
.thumb--empty { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); }
.small { font-size: var(--step--1); }
</style>
