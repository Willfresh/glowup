<script setup lang="ts">
/**
 * Conversation avec un salon (CONCEPTION §16). Actualisée toutes les 5 s tant
 * que la page est ouverte. Texte brut : Vue l'échappe (C6).
 */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Conversation · GlowUp', robots: 'noindex' })

const route = useRoute()
const id = Number(route.params.id)
const { error: toastError } = useToast()
const { load: loadUnread } = useUnread()
/** Marque lu, puis met à jour la pastille de l'en-tête. */
const markRead = () => api(`/conversations/${id}/read`, { method: 'POST' }).then(loadUnread).catch(() => {})

const meta = ref<any>(null)
const messages = ref<ChatMessage[]>([])
const loading = ref(true)
const loadError = ref('')
// Début de message prérempli (question sur un article, CONCEPTION §18), modifiable.
const body = ref(String(route.query.brouillon ?? ''))
const sending = ref(false)
/** Rendez-vous dont on parle (?rdv=… depuis la page d'un RDV). */
const booking = ref<string | null>((route.query.rdv as string) || null)
const list = ref<HTMLElement>()
let poll: ReturnType<typeof setInterval> | undefined

const wa = computed(() => whatsappUrl(meta.value?.salon?.phone,
  booking.value ? `Bonjour ${meta.value?.salon?.name}, à propos de mon rendez-vous ${booking.value} (GlowUp) : ` : `Bonjour ${meta.value?.salon?.name}, je vous contacte depuis GlowUp : `))

async function scrollDown() {
  await nextTick()
  list.value?.scrollTo({ top: list.value.scrollHeight })
}

async function load() {
  try {
    const [msgs, convs] = await Promise.all([
      api<{ data: ChatMessage[] }>(`/conversations/${id}/messages`),
      api<{ data: any[] }>('/conversations'),
    ])
    messages.value = msgs.data
    meta.value = convs.data.find((c) => c.id === id) ?? null
    loadError.value = ''
    markRead()
    scrollDown()
  } catch (e: any) {
    loadError.value = e.message
  } finally {
    loading.value = false
  }
}

async function refresh() {
  if (loading.value || document.hidden) return
  try {
    const after = messages.value.at(-1)?.id ?? 0
    const fresh = (await api<{ data: ChatMessage[] }>(`/conversations/${id}/messages`, { query: { after } })).data
    if (!fresh.length) return
    messages.value = mergeMessages(messages.value, fresh)
    markRead()
    scrollDown()
  } catch { /* réseau instable : prochain essai dans 5 s */ }
}

async function send() {
  const text = body.value.trim()
  if (!text || sending.value) return
  sending.value = true
  try {
    const m = (await api<{ data: ChatMessage }>(`/conversations/${id}/messages`, {
      method: 'POST', body: { body: text, booking: booking.value || undefined },
    })).data
    messages.value = mergeMessages(messages.value, [m])
    body.value = ''
    booking.value = null
    scrollDown()
  } catch (e: any) {
    toastError(e.message)
  } finally {
    sending.value = false
  }
}

onMounted(() => {
  load()
  poll = setInterval(refresh, CHAT_POLL_MS)
})
onBeforeUnmount(() => clearInterval(poll))

/** Signaler un message reçu (CONCEPTION §17, M1) : examiné par l'équipe GlowUp. */
async function report(m: any) {
  const reason = window.prompt('Pourquoi signalez-vous ce message ? (facultatif)', '')
  if (reason === null) return
  try {
    const res = (await api<{ data: any }>(`/conversations/${id}/messages/${m.id}/report`, { method: 'POST', body: { reason: reason.trim() || undefined } })).data
    messages.value = messages.value.map((x) => (x.id === m.id ? res : x))
    useToast().show('Merci : le message a été signalé à l\'équipe GlowUp.')
  } catch (e: any) {
    toastError(e.message)
  }
}

const time = (iso: string) => new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }).format(new Date(iso))
</script>

<template>
  <div class="page">
    <header class="head">
      <NuxtLink to="/messages" class="back" aria-label="Retour aux messages"><AppIcon name="back" /></NuxtLink>
      <div class="head__title">
        <span class="eyebrow">Salon</span>
        <h1>{{ meta?.salon?.name ?? 'Conversation' }}</h1>
      </div>
      <div class="head__actions">
        <a v-if="wa" :href="wa" target="_blank" rel="noopener" class="btn btn--secondary btn--small">WhatsApp</a>
        <NuxtLink v-if="meta?.salon?.slug" :to="`/salons/${meta.salon.slug}`" class="btn btn--secondary btn--small">Voir le salon</NuxtLink>
      </div>
    </header>

    <section class="chat card">
      <div ref="list" class="chat__list" aria-live="polite">
        <p v-if="loading" class="muted center">Chargement…</p>
        <p v-else-if="loadError" class="error center">{{ loadError }}</p>
        <p v-else-if="!messages.length" class="muted center">Posez votre question : le salon vous répond ici, et vous serez prévenue dès qu'il répond.</p>
        <div v-for="m in messages" :key="m.id" class="bubble" :class="{ 'bubble--mine': m.mine }">
          <span v-if="m.booking" class="bubble__ref">RDV {{ m.booking }}</span>
          <p>{{ m.body }}</p>
          <span class="bubble__time">{{ time(m.created_at) }}
            <button v-if="!m.mine && !m.hidden && !m.reported" type="button" class="report" @click="report(m)">Signaler</button>
            <span v-else-if="!m.mine && m.reported && !m.hidden"> · signalé</span>
          </span>
        </div>
      </div>
      <p v-if="booking" class="about">À propos du rendez-vous {{ booking }} <button type="button" class="link-btn" @click="booking = null">retirer</button></p>
      <form class="composer" @submit.prevent="send">
        <label class="sr-only" for="msg">Votre message</label>
        <textarea id="msg" v-model="body" class="input" rows="2" maxlength="1000" placeholder="Votre message…" @keydown.enter.exact.prevent="send" />
        <button class="btn" type="submit" :disabled="sending || !body.trim()">{{ sending ? 'Envoi…' : 'Envoyer' }}</button>
      </form>
    </section>
  </div>
</template>

<style scoped>
.page { max-width: 760px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-2)) var(--gutter) 0; display: grid; gap: var(--space-4); }
.head { display: flex; align-items: center; gap: var(--space-3); flex-wrap: wrap; }
.head h1 { font-size: clamp(1.8rem, 4vw, 2.6rem); margin: var(--space-1) 0 0; }
.head__title { flex: 1; min-width: 200px; }
.head__actions { display: flex; gap: var(--space-2); }
.back { width: 44px; height: 44px; border-radius: var(--radius-pill); display: grid; place-items: center; background: var(--color-surface); color: var(--color-ink); }
.chat { display: grid; gap: var(--space-3); padding: var(--space-4); }
.chat__list { display: flex; flex-direction: column; gap: var(--space-2); height: min(60dvh, 560px); overflow-y: auto; padding: var(--space-2); }
.center { text-align: center; margin: auto; max-width: 40ch; }
.bubble { align-self: flex-start; max-width: 78%; background: var(--color-bg); border-radius: var(--radius-md); padding: var(--space-2) var(--space-4); }
.bubble p { margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; }
.bubble--mine { align-self: flex-end; background: var(--color-ink); color: var(--color-on-ink); }
.bubble__ref, .bubble__time { display: block; font-size: var(--step--2); opacity: .7; }
.bubble__time { text-align: right; margin-top: 2px; }
/* Petit texte, mais zone de toucher de 44 px (marges négatives : la bulle ne grandit pas). */
.report { border: 0; background: none; padding: var(--space-3) var(--space-2); margin: calc(var(--space-3) * -1) calc(var(--space-2) * -1) calc(var(--space-3) * -1) 0; color: inherit; font: inherit; text-decoration: underline; cursor: pointer; }
.about { margin: 0; font-size: var(--step--1); color: var(--color-ink-muted); }
.link-btn { border: 0; background: none; color: var(--color-primary); cursor: pointer; font: inherit; text-decoration: underline; }
.composer { display: flex; gap: var(--space-2); align-items: flex-end; }
.composer textarea { flex: 1; resize: vertical; min-height: 52px; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
</style>
