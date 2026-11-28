<script setup lang="ts">
/** Modération des avis : signalés d'abord ; masquer (motif), remettre en ligne, garder. */
definePageMeta({ layout: 'admin', middleware: 'admin' })
useHead({ title: 'Avis · Admin GlowUp' })

const { show, error: toastError } = useToast()
const tabs = [
  { value: 'reported', label: 'Signalés' },
  { value: 'visible', label: 'En ligne' },
  { value: 'hidden', label: 'Masqués' },
]
const status = ref('reported')
const reviews = ref<any[] | null>(null)
const error = ref('')
const target = ref<any>(null)
const hideDialog = ref()

async function load() {
  error.value = ''
  reviews.value = null
  try {
    reviews.value = (await api<{ data: any[] }>('/admin/reviews', { query: { status: status.value } })).data
  } catch (e: any) {
    error.value = e.message
    reviews.value = []
  }
}
watch(status, load)
onMounted(load)

function drop(id: number) {
  reviews.value = reviews.value!.filter((r) => r.id !== id)
  notifyAdminChanged()
}
function askHide(r: any) {
  target.value = r
  hideDialog.value.open()
}
async function hide(reason: string) {
  hideDialog.value.busy = true
  try {
    await api(`/admin/reviews/${target.value.id}/hide`, { method: 'POST', body: { reason } })
    hideDialog.value.close()
    drop(target.value.id)
    show('Avis masqué. La note du salon est recalculée.')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    hideDialog.value.busy = false
  }
}
async function act(r: any, action: 'restore' | 'dismiss') {
  try {
    await api(`/admin/reviews/${r.id}/${action}`, { method: 'POST' })
    drop(r.id)
    show(action === 'restore' ? 'Avis remis en ligne.' : 'Signalement classé : l\'avis reste en ligne.')
  } catch (e: any) {
    toastError(e.message)
  }
}
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Modération</span>
      <h1>Avis clients</h1>
      <p class="muted">Un avis n'est jamais supprimé par un salon : il est signalé, et vous décidez. La note du salon se recalcule à chaque décision.</p>
    </header>

    <div class="tabs" role="tablist">
      <button v-for="t in tabs" :key="t.value" role="tab" class="tab" :class="{ 'is-active': status === t.value }"
              :aria-selected="status === t.value" @click="status = t.value">{{ t.label }}</button>
    </div>

    <p v-if="error" class="error" role="alert">{{ error }}</p>

    <div v-if="reviews === null" class="list"><div v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <div v-else-if="!reviews.length" class="card empty">
      <p><strong>{{ status === 'reported' ? 'Aucun avis signalé.' : 'Aucun avis ici.' }}</strong></p>
    </div>
    <div v-else class="list">
      <article v-for="(r, i) in reviews" :key="r.id" class="card review reveal" :style="{ '--i': i }">
        <div class="review__main">
          <div class="review__head">
            <span class="stars" :aria-label="`${r.rating} sur 5`"><span v-for="n in 5" :key="n" :class="{ 'is-on': n <= r.rating }">★</span></span>
            <strong>{{ r.salon.name }}</strong>
            <span class="muted small">· {{ r.service }} · {{ formatDate(r.created_at) }}</span>
          </div>
          <p class="review__text">{{ r.comment ?? '(sans commentaire)' }}</p>
          <p class="muted small">Par {{ r.author.name }} · {{ r.author.phone }}</p>
          <p v-if="r.report_reason" class="flag"><strong>Signalé :</strong> {{ r.report_reason }}</p>
          <p v-if="r.moderation_reason" class="flag"><strong>Masqué :</strong> {{ r.moderation_reason }}</p>
          <p v-if="r.reply" class="muted small">Réponse du salon : « {{ r.reply }} »</p>
        </div>
        <div class="review__actions">
          <template v-if="r.status === 'visible'">
            <button class="btn btn--danger btn--small" @click="askHide(r)">Masquer</button>
            <button v-if="r.reported_at" class="btn btn--secondary btn--small" @click="act(r, 'dismiss')">Garder en ligne</button>
          </template>
          <button v-else class="btn btn--secondary btn--small" @click="act(r, 'restore')">Remettre en ligne</button>
        </div>
      </article>
    </div>

    <ReasonDialog ref="hideDialog" title="Masquer cet avis ?" text="Il disparaît de la fiche du salon et la note est recalculée. Vous pourrez le remettre en ligne."
                  label="Motif" placeholder="Ex. : propos injurieux, avis sans rapport avec le salon."
                  confirm="Masquer l'avis" danger @confirm="hide" />
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.head { display: grid; gap: var(--space-2); }
.head p { margin: 0; max-width: 70ch; }
.tabs { display: flex; gap: var(--space-2); }
.tab { border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); cursor: pointer; }
.tab.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.list { display: grid; gap: var(--space-4); }
.skel { height: 140px; border-radius: var(--radius-lg); }
.empty { text-align: center; }
.empty p { margin: 0; }
.review { display: grid; grid-template-columns: 1fr auto; gap: var(--space-6); align-items: start; }
.review__main p { margin: var(--space-2) 0 0; }
.review__head { display: flex; align-items: center; gap: var(--space-2); flex-wrap: wrap; }
.stars { color: var(--color-line); letter-spacing: .08em; }
.stars .is-on { color: var(--color-decor); }
.review__text { font-size: var(--step-1); }
.flag { padding: var(--space-2) var(--space-3); border-radius: var(--radius-md); background: var(--color-decor-soft); }
.review__actions { display: grid; gap: var(--space-2); }
.small { font-size: var(--step--1); }
@media (max-width: 760px) { .review { grid-template-columns: 1fr; } .review__actions { display: flex; } }
</style>
