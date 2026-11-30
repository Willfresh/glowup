<script setup lang="ts">
/** Espace salon : avis des clientes et réponse publique du salon. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Avis · GlowUp', robots: 'noindex' })

const { error: toastError, show } = useToast()
const reviews = ref<any[] | null>(null)
const loadError = ref('')
const drafts = reactive<Record<number, string>>({})
const editing = ref<number | null>(null)
const sending = ref(false)

onMounted(async () => {
  try {
    reviews.value = (await api<{ data: any[] }>('/pro/reviews')).data
  } catch (e: any) {
    loadError.value = e.status === 404 ? "Créez d'abord votre salon." : e.message
  }
})

function edit(r: any) {
  drafts[r.id] = r.reply ?? ''
  editing.value = r.id
}
async function reply(r: any) {
  sending.value = true
  try {
    const res = (await api<{ data: any }>(`/pro/reviews/${r.id}/reply`, { method: 'POST', body: { reply: drafts[r.id] } })).data
    reviews.value = reviews.value!.map((x) => (x.id === r.id ? res : x))
    editing.value = null
    show('Réponse publiée sur votre fiche')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    sending.value = false
  }
}
const date = (iso: string) => new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' }).format(new Date(iso))
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Avis" />
    <p v-if="loadError" class="card">{{ loadError }}</p>
    <div v-else-if="!reviews" class="list"><span v-for="i in 3" :key="i" class="skeleton skel" /></div>
    <p v-else-if="!reviews.length" class="card muted">Pas encore d'avis. Ils arrivent après un rendez-vous honoré, réservé sur GlowUp.</p>
    <ul v-else class="list">
      <li v-for="r in reviews" :key="r.id" class="card review">
        <div class="review__head">
          <strong>{{ r.author }}</strong>
          <span class="stars" :aria-label="`${r.rating} sur 5`"><span v-for="i in 5" :key="i" :class="{ 'is-on': i <= r.rating }" aria-hidden="true">★</span></span>
        </div>
        <span class="muted small">{{ r.service }} · {{ date(r.created_at) }}</span>
        <p v-if="r.comment" class="review__text">{{ r.comment }}</p>
        <div v-if="r.reply && editing !== r.id" class="review__reply">
          <span class="eyebrow">Votre réponse</span>
          <p>{{ r.reply }}</p>
          <button type="button" class="link-btn" @click="edit(r)">Modifier</button>
        </div>
        <form v-else-if="editing === r.id" class="reply" @submit.prevent="reply(r)">
          <label class="sr-only" :for="`reply-${r.id}`">Votre réponse</label>
          <textarea :id="`reply-${r.id}`" v-model="drafts[r.id]" class="input" rows="3" maxlength="1000" placeholder="Merci pour votre visite…" />
          <span class="reply__actions">
            <button type="button" class="btn btn--secondary btn--small" @click="editing = null">Annuler</button>
            <button class="btn btn--small" :disabled="sending || (drafts[r.id] ?? '').trim().length < 2">{{ sending ? 'Envoi…' : 'Publier la réponse' }}</button>
          </span>
          <span class="muted small">Visible par tous sur votre fiche ; la cliente est prévenue.</span>
        </form>
        <button v-else type="button" class="link-btn" @click="edit(r)">Répondre</button>
      </li>
    </ul>
  </div>
</template>

<style scoped>
.page { max-width: 820px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.list { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-3); }
.skel { height: 120px; border-radius: var(--radius-md); }
.review { display: grid; gap: var(--space-2); }
.review__head { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); }
.stars { letter-spacing: .1em; color: var(--color-line); }
.stars .is-on { color: var(--color-decor); }
.review__text { margin: 0; }
.review__reply { padding: var(--space-3) var(--space-4); background: var(--color-bg); border-radius: var(--radius-md); }
.review__reply p { margin: var(--space-1) 0 0; }
.reply { display: grid; gap: var(--space-2); }
.reply__actions { display: flex; gap: var(--space-2); justify-content: flex-end; }
.link-btn { justify-self: start; min-height: 44px; border: 0; background: none; padding: 0; color: var(--color-primary); font: inherit; font-weight: 500; cursor: pointer; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }
.small { font-size: var(--step--1); }
</style>
