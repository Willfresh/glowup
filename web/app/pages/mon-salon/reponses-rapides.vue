<script setup lang="ts">
/** Espace salon : réponses rapides et message d'absence (CONCEPTION §20, H5). */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Réponses rapides · GlowUp', robots: 'noindex' })

const { load, set } = useProSalon()
const { error: toastError, show } = useToast()
const replies = ref<string[]>([])
const away = ref('')
const defaultAway = ref('')
const loading = ref(true)
const saving = ref(false)

onMounted(async () => {
  try {
    const [r, s] = await Promise.all([api<{ data: string[] }>('/pro/quick-replies'), load()])
    replies.value = [...r.data]
    away.value = s?.away_message ?? ''
    defaultAway.value = s?.default_away_message ?? ''
  } catch (e: any) {
    toastError(e.message)
  } finally {
    loading.value = false
  }
})

async function save() {
  saving.value = true
  try {
    replies.value = (await api<{ data: string[] }>('/pro/quick-replies', { method: 'PUT', body: { replies: replies.value.map((r) => r.trim()).filter(Boolean) } })).data
    const s = (await api<{ data: any }>('/pro/salon', { method: 'PATCH', body: { away_message: away.value.trim() || null } })).data
    set(s)
    show('Réponses enregistrées.')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    saving.value = false
  }
}
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Réponses rapides" />
    <div v-if="loading" class="skeleton skel" />
    <div v-else class="layout">
      <section class="card">
        <h2>Réponses rapides</h2>
        <p class="muted">Un clic pour répondre aux questions fréquentes : elles apparaissent au-dessus du champ de saisie de chaque conversation.</p>
        <ol class="replies">
          <li v-for="(_, i) in replies" :key="i" class="reply">
            <span class="reply__num num">{{ i + 1 }}</span>
            <input v-model="replies[i]" class="input" maxlength="200" :aria-label="`Réponse ${i + 1}`">
            <button type="button" class="icon-btn" :aria-label="`Retirer la réponse ${i + 1}`" @click="replies.splice(i, 1)"><AppIcon name="trash" /></button>
          </li>
        </ol>
        <button v-if="replies.length < 10" type="button" class="btn btn--secondary btn--small" @click="replies.push('')"><AppIcon name="plus" /> Ajouter une réponse</button>
      </section>
      <section class="card">
        <h2>Message d'absence</h2>
        <p class="muted">Envoyé automatiquement quand une cliente écrit alors que le salon est fermé (selon vos horaires), une fois toutes les 12 h par conversation, sans notification.</p>
        <textarea v-model="away" class="input" rows="4" maxlength="280" :placeholder="defaultAway" />
        <p class="small muted">{{ away.length }}/280 · laissé vide, le texte par défaut est utilisé.</p>
      </section>
      <div class="actions">
        <button class="btn" :disabled="saving" @click="save">{{ saving ? 'Enregistrement…' : 'Enregistrer' }}</button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: 1040px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.skel { height: 420px; border-radius: var(--radius-lg); }
.layout { display: grid; grid-template-columns: 1.2fr 1fr; gap: var(--space-6); align-items: start; }
.card { display: grid; gap: var(--space-3); }
h2 { font-size: var(--step-1); margin: 0; }
.card p { margin: 0; }
.replies { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.reply { display: flex; align-items: center; gap: var(--space-2); }
.reply .input { flex: 1; min-width: 0; }
.reply__num { width: 24px; color: var(--color-ink-muted); font-size: var(--step--1); flex: none; }
.icon-btn { width: 44px; height: 44px; border: 0; background: none; color: var(--color-ink-muted); border-radius: var(--radius-pill); display: grid; place-items: center; cursor: pointer; flex: none; }
.icon-btn:hover { background: var(--color-bg); color: var(--color-danger); }
.actions { grid-column: 1 / -1; display: flex; justify-content: flex-end; }
.small { font-size: var(--step--1); }
@media (max-width: 860px) { .layout { grid-template-columns: 1fr; } .actions .btn { width: 100%; } }
</style>
