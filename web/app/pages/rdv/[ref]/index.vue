<script setup lang="ts">
/** Rendez-vous : confirmation après paiement, détail, annulation (gratuite jusqu'à 24 h avant). */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Mon rendez-vous · GlowUp', robots: 'noindex' })

const route = useRoute()
const reference = String(route.params.ref)
const { show, error: toastError } = useToast()
const booking = ref<any>(null)
const loadError = ref('')
const cancelDialog = ref()

onMounted(async () => {
  try {
    booking.value = (await api<{ data: any }>(`/bookings/${reference}`)).data
  } catch (e: any) {
    loadError.value = e.message
  }
})

const statuses: Record<string, { label: string; tone: string }> = {
  confirmed: { label: 'Confirmé', tone: 'success' },
  pending_payment: { label: 'À payer', tone: 'warning' },
  cancelled: { label: 'Annulé', tone: 'danger' },
  completed: { label: 'Terminé', tone: 'neutral' },
  no_show: { label: 'Absent', tone: 'danger' },
  expired: { label: 'Expiré', tone: 'neutral' },
}
const status = computed(() => statuses[booking.value?.status] ?? { label: '', tone: 'neutral' })
const time = (iso: string) => formatDateTime(iso).split(', ')[1]

async function cancel(reason: string) {
  cancelDialog.value.busy = true
  try {
    booking.value = (await api<{ data: any }>(`/bookings/${reference}/cancel`, { method: 'POST', body: { reason: reason || undefined } })).data
    cancelDialog.value.close()
    show(booking.value.payment_status === 'refund_due' ? 'Rendez-vous annulé. GlowUp vous rembourse.' : 'Rendez-vous annulé.')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    cancelDialog.value.busy = false
  }
}

// ---------- Avis (après un RDV honoré, un seul par RDV) ----------
const rating = ref(0)
const comment = ref('')
const reviewing = ref(false)
async function sendReview() {
  reviewing.value = true
  try {
    await api('/bookings/' + reference + '/review', { method: 'POST', body: { rating: rating.value, comment: comment.value.trim() || undefined } })
    booking.value = (await api<{ data: any }>('/bookings/' + reference)).data
    show('Merci ! Votre avis aide les autres clientes.')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    reviewing.value = false
  }
}
</script>

<template>
  <div class="page">
    <p v-if="loadError" class="card error">{{ loadError }}</p>
    <div v-else-if="!booking" class="skeleton skel" />
    <template v-else>
      <header class="head">
        <AppLogo v-if="booking.status === 'confirmed'" :size="64" animate />
        <StatusPill :tone="status.tone" :label="status.label" />
        <h1>{{ booking.status === 'confirmed' ? 'C\'est réservé !' : booking.service.name }}</h1>
        <p class="muted">Référence <strong class="num">{{ booking.reference }}</strong></p>
      </header>

      <section class="card detail">
        <img v-if="booking.salon.cover" :src="booking.salon.cover" alt="" class="detail__img">
        <div class="detail__body">
          <p class="when">{{ formatDate(booking.starts_at) }} · <span class="num">{{ time(booking.starts_at) }}</span></p>
          <h2>{{ booking.service.name }}</h2>
          <p>{{ booking.salon.name }} · {{ [booking.salon.district, booking.salon.city].filter(Boolean).join(', ') }}</p>
          <p v-if="booking.salon.address" class="muted">{{ booking.salon.address }}</p>
          <p v-if="booking.salon.phone"><a :href="`tel:${booking.salon.phone}`" class="link">{{ booking.salon.phone }}</a></p>
          <p class="price num">{{ formatMoney(booking.price) }}</p>
          <p v-if="booking.note" class="muted">Votre note au salon : « {{ booking.note }} »</p>
          <p v-if="booking.payment_status === 'refund_due'" class="warn">Remboursement en cours par GlowUp.</p>
        </div>
      </section>

      <section v-if="booking.can_review" class="card review">
        <h2>Comment s'est passé votre rendez-vous ?</h2>
        <div class="stars" role="radiogroup" aria-label="Note sur 5">
          <button v-for="i in 5" :key="i" type="button" role="radio" :aria-checked="rating === i" :aria-label="i + ' sur 5'" class="star" :class="{ 'is-on': i <= rating }" @click="rating = i">★</button>
        </div>
        <textarea v-model="comment" class="input" rows="3" maxlength="1000" placeholder="Accueil, résultat, ponctualité… (facultatif)" />
        <button class="btn" :disabled="!rating || reviewing" @click="sendReview">{{ reviewing ? 'Envoi…' : 'Publier mon avis' }}</button>
      </section>
      <section v-else-if="booking.review" class="card review">
        <h2>Votre avis</h2>
        <p class="stars stars--static" :aria-label="booking.review.rating + ' sur 5'"><span v-for="i in 5" :key="i" :class="{ 'is-on': i <= booking.review.rating }" aria-hidden="true">★</span></p>
        <p v-if="booking.review.comment">{{ booking.review.comment }}</p>
      </section>

      <ContactSalon :slug="booking.salon.slug" :name="booking.salon.name" :phone="booking.salon.phone" :booking="booking.reference" />
      <div class="actions">
        <NuxtLink v-if="booking.status === 'pending_payment'" :to="`/rdv/${booking.reference}/paiement`" class="btn">Payer</NuxtLink>
        <NuxtLink to="/mon-compte" class="btn btn--secondary">Mes rendez-vous</NuxtLink>
        <button v-if="booking.can_cancel" class="btn btn--danger" @click="cancelDialog.open()">Annuler</button>
      </div>
      <p v-if="booking.status === 'confirmed' && !booking.can_cancel" class="muted small center">
        Moins de 24 h avant le rendez-vous : pour annuler, appelez directement le salon.
      </p>
    </template>

    <ReasonDialog ref="cancelDialog" title="Annuler ce rendez-vous ?"
                  :text="booking?.payment_status === 'paid' ? 'Votre paiement vous sera remboursé par GlowUp.' : 'Le créneau sera libéré.'"
                  label="Un mot pour le salon (facultatif)" placeholder="Empêchement de dernière minute…"
                  confirm="Annuler le rendez-vous" danger optional @confirm="cancel" />
  </div>
</template>

<style scoped>
.page { max-width: 720px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; display: grid; gap: var(--space-6); }
.skel { height: 420px; border-radius: var(--radius-lg); }
.head { display: grid; gap: var(--space-3); justify-items: center; text-align: center; }
.head h1 { font-size: clamp(2.4rem, 6vw, 4rem); }
.head p { margin: 0; }
.detail { display: grid; grid-template-columns: 200px 1fr; gap: var(--space-6); align-items: center; }
.detail__img { width: 100%; aspect-ratio: 1; object-fit: cover; border-radius: var(--radius-md); }
.detail__body { display: grid; gap: var(--space-1); }
.detail__body p { margin: 0; }
.detail h2 { font-size: var(--step-2); }
.when { color: var(--color-primary); font-weight: 500; }
.when::first-letter { text-transform: uppercase; }
.price { font-weight: 600; }
.warn { color: var(--color-warning); }
.link { color: var(--color-primary); }
.actions { display: flex; gap: var(--space-3); justify-content: center; flex-wrap: wrap; }
.small { font-size: var(--step--1); }
.center { text-align: center; margin: 0; }
.review { display: grid; gap: var(--space-3); }
.review h2 { font-size: var(--step-1); margin: 0; }
.review p { margin: 0; }
.stars { display: flex; gap: var(--space-1); color: var(--color-line); font-size: var(--step-3); }
.star { width: 48px; height: 48px; border: 0; background: none; padding: 0; color: inherit; font-size: inherit; cursor: pointer; transition: transform var(--motion-base) var(--ease-out); }
.star:hover { transform: scale(1.12); }
.star.is-on, .stars--static .is-on { color: var(--color-decor); }
@media (max-width: 560px) { .detail { grid-template-columns: 1fr; } }
</style>
