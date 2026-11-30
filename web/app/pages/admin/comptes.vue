<script setup lang="ts">
/** Statut d'un compte : actif, suspendu par l'équipe, ou supprimé par son titulaire (§17). */
const userStatus: Record<string, { label: string; tone: string }> = {
  active: { label: 'Actif', tone: 'success' },
  suspended: { label: 'Suspendu', tone: 'danger' },
  deleted: { label: 'Supprimé', tone: 'neutral' },
}
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Comptes · Admin GlowUp' })

const { show, error: toastError } = useToast()
const users = ref<any[] | null>(null)
const q = ref('')
const role = ref('')
const status = ref('')
const error = ref('')
const target = ref<any>(null)
const suspendDialog = ref()

let timer: ReturnType<typeof setTimeout> | undefined
async function load() {
  error.value = ''
  try {
    users.value = (await api<{ data: any[] }>('/admin/users', {
      query: { q: q.value || undefined, role: role.value || undefined, status: status.value || undefined },
    })).data
  } catch (e: any) {
    error.value = e.message
    users.value = []
  }
}
watch(q, () => { clearTimeout(timer); timer = setTimeout(load, 300) })
watch([role, status], load)
onMounted(load)

function replace(u: any) {
  users.value = users.value!.map((x) => (x.id === u.id ? u : x))
}
function askSuspend(u: any) {
  target.value = u
  suspendDialog.value.open()
}
async function suspend(reason: string) {
  suspendDialog.value.busy = true
  try {
    replace((await api<{ data: any }>(`/admin/users/${target.value.id}/suspend`, { method: 'POST', body: { reason } })).data)
    suspendDialog.value.close()
    show(`${target.value.name} est suspendu : ses sessions ont été fermées.`)
  } catch (e: any) {
    toastError(e.message)
  } finally {
    suspendDialog.value.busy = false
  }
}
async function reactivate(u: any) {
  try {
    replace((await api<{ data: any }>(`/admin/users/${u.id}/reactivate`, { method: 'POST' })).data)
    show(`${u.name} peut de nouveau se connecter.`)
  } catch (e: any) {
    toastError(e.message)
  }
}
</script>

<template>
  <div class="page">
    <header class="head">
      <div>
        <span class="eyebrow">Utilisateurs</span>
        <h1>Comptes</h1>
      </div>
    </header>

    <div class="filters">
      <label class="search">
        <AppIcon name="search" />
        <input v-model="q" class="input" type="search" placeholder="Nom, e-mail ou téléphone…" aria-label="Rechercher un compte">
      </label>
      <select v-model="role" class="input select" aria-label="Rôle">
        <option value="">Rôle : tous</option>
        <option value="client">Clients</option>
        <option value="salon">Professionnels</option>
        <option value="admin">Admins</option>
      </select>
      <select v-model="status" class="input select" aria-label="Statut">
        <option value="">Statut : tous</option>
        <option value="active">Actifs</option>
        <option value="suspended">Suspendus</option>
        <option value="deleted">Supprimés</option>
      </select>
    </div>

    <p v-if="error" class="error" role="alert">{{ error }}</p>

    <div class="card list">
      <div v-if="users === null" class="rows"><div v-for="i in 5" :key="i" class="skeleton row-skeleton" /></div>
      <p v-else-if="!users.length" class="empty muted">Aucun compte ne correspond.</p>
      <table v-else class="table table--stack">
        <thead><tr><th>Nom</th><th>Contact</th><th>Rôle</th><th>RDV</th><th>Statut</th><th /></tr></thead>
        <tbody>
          <tr v-for="(u, i) in users" :key="u.id" class="reveal" :style="{ '--i': i }">
            <td><strong>{{ u.name }}</strong><div class="muted small">depuis le {{ formatDate(u.created_at) }}</div></td>
            <td class="small" data-label="Contact"><div class="contact"><div>{{ u.phone ?? '—' }}</div><div class="muted">{{ u.email ?? '' }}</div></div></td>
            <td data-label="Rôle">{{ roleLabels[u.role] }}</td>
            <td class="num" data-label="RDV">{{ u.bookings_count }}</td>
            <td data-label="Statut">
              <StatusPill :tone="userStatus[u.status]?.tone ?? 'neutral'" :label="userStatus[u.status]?.label ?? u.status" />
            </td>
            <td class="action table__actions">
              <template v-if="u.role !== 'admin' && u.status !== 'deleted'">
                <button v-if="u.status === 'active'" class="btn btn--danger btn--small" @click="askSuspend(u)">Suspendre</button>
                <button v-else class="btn btn--secondary btn--small" @click="reactivate(u)">Réactiver</button>
              </template>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <ReasonDialog ref="suspendDialog" :title="`Suspendre ${target?.name ?? 'ce compte'} ?`"
                  text="La personne est déconnectée de tous ses appareils et ne peut plus se connecter."
                  label="Motif" placeholder="Ex. : tentative de fraude au paiement."
                  confirm="Suspendre le compte" danger @confirm="suspend" />
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.filters { display: flex; gap: var(--space-3); flex-wrap: wrap; }
.search { position: relative; flex: 1 1 320px; }
.search .icon { position: absolute; left: var(--space-4); top: 50%; transform: translateY(-50%); color: var(--color-ink-muted); }
.search .input { padding-left: calc(var(--space-4) * 2 + 20px); }
.select { width: auto; min-width: 180px; }
@media (max-width: 720px) { .select { flex: 1 1 140px; min-width: 0; } .list { padding: 0; overflow: visible; } .contact { text-align: right; } }
.list { padding: var(--space-2); overflow-x: auto; }
.rows { display: grid; gap: var(--space-3); padding: var(--space-3); }
.row-skeleton { height: 56px; }
.empty { padding: var(--space-8); text-align: center; margin: 0 auto; }
.small { font-size: var(--step--1); }
.action { text-align: right; }
</style>
