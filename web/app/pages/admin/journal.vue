<script setup lang="ts">
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Journal · Admin GlowUp' })

const logs = ref<any[] | null>(null)
const error = ref('')
onMounted(async () => {
  try {
    logs.value = (await api<{ data: any[] }>('/admin/logs')).data
  } catch (e: any) {
    error.value = e.message
    logs.value = []
  }
})

const link = (l: any) => (l.subject_type === 'salon' ? `/admin/salons/${l.subject_id}` : null)
const detail = (l: any) => {
  const d = l.details ?? {}
  if (l.action === 'booking.refunded') return [d.reference, d.amount != null ? formatMoney(d.amount) : null, d.note].filter(Boolean).join(' · ')
  return d.reason ? `« ${d.reason} »` : ''
}
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Traçabilité</span>
      <h1>Journal</h1>
      <p class="muted">Chaque décision de l'équipe est enregistrée ici et ne peut pas être modifiée.</p>
    </header>

    <p v-if="error" class="error" role="alert">{{ error }}</p>

    <div class="card">
      <div v-if="logs === null" class="rows"><div v-for="i in 5" :key="i" class="skeleton row-skeleton" /></div>
      <p v-else-if="!logs.length" class="muted empty">Aucune action pour l'instant.</p>
      <ol v-else class="timeline">
        <li v-for="(l, i) in logs" :key="l.id" class="reveal" :style="{ '--i': i }">
          <span class="dot" />
          <div>
            <p>
              <strong>{{ actionLabels[l.action] ?? l.action }}</strong>
              <NuxtLink v-if="link(l)" :to="link(l)!" class="ref">#{{ l.subject_id }}</NuxtLink>
              <span v-else class="muted"> · {{ subjectLabels[l.subject_type] ?? l.subject_type }} #{{ l.subject_id }}</span>
            </p>
            <p v-if="detail(l)" class="small">{{ detail(l) }}</p>
            <p class="muted small">{{ l.admin.name }} · {{ formatDateTime(l.created_at) }}</p>
          </div>
        </li>
      </ol>
    </div>
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.head { display: grid; gap: var(--space-2); }
.head p { margin: 0; }
.rows { display: grid; gap: var(--space-3); }
.row-skeleton { height: 48px; }
.empty { text-align: center; margin: 0 auto; }
.timeline { list-style: none; margin: 0; padding: 0; }
.timeline li { display: grid; grid-template-columns: 20px 1fr; gap: var(--space-3); padding: var(--space-3) 0; position: relative; }
.timeline li:not(:last-child)::before { content: ""; position: absolute; left: 5px; top: calc(var(--space-3) + 14px); bottom: calc(var(--space-3) * -1 + 2px); width: 1px; background: var(--color-line); }
.dot { width: 11px; height: 11px; border-radius: var(--radius-pill); background: var(--color-decor); margin-top: 6px; }
.timeline p { margin: 0 0 var(--space-1); }
.ref { margin-left: var(--space-2); color: var(--color-primary); text-decoration: none; }
.small { font-size: var(--step--1); }
</style>
