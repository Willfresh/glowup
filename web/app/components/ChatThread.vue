<script setup lang="ts">
/**
 * Conversation (CONCEPTION §16 et §20), côté cliente ou côté salon : photos, cartes
 * prestation / article, créneau proposé (salon), ✓✓ lu, séparateurs par jour, copier,
 * signaler, sourdine, archive, réponses rapides (salon). Actualisée toutes les 5 s.
 * Texte brut : Vue l'échappe (C6).
 */
const props = defineProps<{ id: number; pro?: boolean }>()

const base = computed(() => (props.pro ? '/pro/conversations' : '/conversations'))
const listPath = computed(() => (props.pro ? '/mon-salon/messages' : '/messages'))
const route = useRoute()
const toast = useToast()
const { load: loadUnread } = useUnread()
const markRead = () => api(`${base.value}/${props.id}/read`, { method: 'POST' }).then(() => { if (!props.pro) loadUnread() }).catch(() => {})

const meta = ref<any>(null)
const messages = ref<ChatMessage[]>([])
const otherRead = ref(0)
const loading = ref(true)
const loadError = ref('')
// Début de message prérempli (question sur un article, CONCEPTION §18), modifiable.
const body = ref(String(route.query.brouillon ?? ''))
const sending = ref(false)
/** Rendez-vous dont on parle (?rdv=… depuis la page d'un RDV). */
const booking = ref<string | null>((route.query.rdv as string) || null)
const list = ref<HTMLElement>()
let poll: ReturnType<typeof setInterval> | undefined

const who = computed(() => (props.pro ? meta.value?.client : meta.value?.salon))
const wa = computed(() => whatsappUrl(who.value?.phone, props.pro
  ? (booking.value ? `Bonjour ${who.value?.name}, à propos de votre rendez-vous ${booking.value} (GlowUp) : ` : `Bonjour ${who.value?.name} : `)
  : (booking.value ? `Bonjour ${who.value?.name}, à propos de mon rendez-vous ${booking.value} (GlowUp) : ` : `Bonjour ${who.value?.name}, je vous contacte depuis GlowUp : `)))

async function scrollDown() {
  await nextTick()
  list.value?.scrollTo({ top: list.value.scrollHeight })
}

async function fetchPage(after = 0) {
  return api<{ data: ChatMessage[]; meta?: { other_read_id: number } }>(`${base.value}/${props.id}/messages`, { query: after ? { after } : undefined })
}

async function load() {
  try {
    const [page, convs, archived] = await Promise.all([
      fetchPage(),
      api<{ data: any[] }>(base.value),
      api<{ data: any[] }>(base.value, { query: { archived: 1 } }),
    ])
    otherRead.value = page.meta?.other_read_id ?? 0
    messages.value = applyRead(page.data, otherRead.value)
    meta.value = [...convs.data, ...archived.data].find((c) => c.id === props.id) ?? null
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
    const page = await fetchPage(messages.value.at(-1)?.id ?? 0)
    otherRead.value = page.meta?.other_read_id ?? otherRead.value
    // ✓✓ mis à jour à chaque actualisation, même sans nouveau message.
    messages.value = applyRead(mergeMessages(messages.value, page.data), otherRead.value)
    if (page.data.length) {
      markRead()
      scrollDown()
    }
  } catch { /* réseau instable : prochain essai dans 5 s */ }
}

/** Envoi : texte, ou pièce jointe (photo, carte, créneau). */
async function send(extra: { image?: File; service_id?: number; product_id?: number; slot_at?: string } = {}) {
  const text = body.value.trim()
  const attachment = Object.keys(extra).length > 0
  if (sending.value || (!attachment && !text)) return
  sending.value = true
  try {
    // La photo emporte le texte saisi ; une carte part seule (le texte reste dans le champ).
    const withText = !attachment || !!extra.image
    let payload: any
    if (extra.image) {
      payload = new FormData()
      payload.append('image', extra.image)
      if (text) payload.append('body', text)
      if (booking.value) payload.append('booking', booking.value)
    } else {
      payload = { ...extra, body: withText ? text : undefined, booking: booking.value || undefined }
    }
    const m = (await api<{ data: ChatMessage }>(`${base.value}/${props.id}/messages`, { method: 'POST', body: payload })).data
    messages.value = mergeMessages(messages.value, [m])
    if (withText) body.value = ''
    booking.value = null
    scrollDown()
    // Un message d'absence a pu partir : on le récupère tout de suite.
    refresh()
  } catch (e: any) {
    toast.error(e.message)
  } finally {
    sending.value = false
  }
}

onMounted(() => {
  load()
  poll = setInterval(refresh, CHAT_POLL_MS)
})
onBeforeUnmount(() => clearInterval(poll))

// ---------- Actions sur un message ----------

async function copy(m: ChatMessage) {
  try {
    await navigator.clipboard.writeText(m.body ?? '')
    toast.show('Texte copié.')
  } catch { toast.error('Copie impossible dans ce navigateur.') }
}

/** Signaler un message reçu (CONCEPTION §17, M1) : examiné par l'équipe GlowUp. */
async function report(m: ChatMessage) {
  const reason = window.prompt('Pourquoi signalez-vous ce message ? (facultatif)', '')
  if (reason === null) return
  try {
    const res = (await api<{ data: ChatMessage }>(`${base.value}/${props.id}/messages/${m.id}/report`, { method: 'POST', body: { reason: reason.trim() || undefined } })).data
    messages.value = messages.value.map((x) => (x.id === m.id ? res : x))
    toast.show('Merci : le message a été signalé à l\'équipe GlowUp.')
  } catch (e: any) {
    toast.error(e.message)
  }
}

/** Cliente : réserver la prestation ou le créneau proposé (la réservation revérifie, H4). */
function bookLink(m: ChatMessage) {
  const slug = meta.value?.salon?.slug
  const service = m.slot?.service_id ?? m.service?.id
  if (props.pro || !slug || !service) return null
  // Même format que la fiche salon : le créneau est présélectionné s'il est encore libre.
  return { path: `/salons/${slug}`, query: { prestation: service, ...(m.slot ? { jour: m.slot.starts_at.slice(0, 10), heure: m.slot.starts_at } : {}) }, hash: '#reserver' }
}

// ---------- Sourdine, archive ----------

const menuOpen = ref(false)
async function toggle(kind: 'mute' | 'archive') {
  menuOpen.value = false
  const on = kind === 'mute' ? !meta.value?.muted : !meta.value?.archived
  try {
    const res = (await api<{ data: any }>(`${base.value}/${props.id}/${kind}`, { method: 'POST', body: kind === 'mute' ? { muted: on } : { archived: on } })).data
    meta.value = { ...meta.value, muted: res.muted, archived: res.archived }
    toast.show(kind === 'mute'
      ? (on ? 'En sourdine : plus de notification pour cette conversation.' : 'Notifications réactivées.')
      : (on ? 'Conversation archivée. Un nouveau message la fera revenir.' : 'Conversation désarchivée.'))
    if (kind === 'archive' && on) navigateTo(listPath.value)
  } catch (e: any) {
    toast.error(e.message)
  }
}

// ---------- Pièces jointes ----------

const attachOpen = ref(false)
const fileInput = ref<HTMLInputElement>()
function pickPhoto() {
  attachOpen.value = false
  fileInput.value?.click()
}
function onFile(e: Event) {
  const file = (e.target as HTMLInputElement).files?.[0]
  ;(e.target as HTMLInputElement).value = ''
  if (!file) return
  if (file.size > 5 * 1024 * 1024) return toast.error('Photo trop lourde : 5 Mo au plus.')
  send({ image: file })
}

const picker = ref<HTMLDialogElement>()
const pickerMode = ref<'service' | 'product' | 'slot'>('service')
const pickerItems = ref<ChatCard[] | null>(null)
const slotService = ref<number | null>(null)
const slotDay = ref('')
const slotList = ref<any[] | null>(null)
const today = new Date().toISOString().slice(0, 10)
const maxDay = new Date(Date.now() + 59 * 86_400_000).toISOString().slice(0, 10)

async function openPicker(mode: 'service' | 'product' | 'slot') {
  attachOpen.value = false
  pickerMode.value = mode
  pickerItems.value = null
  slotList.value = null
  slotService.value = null
  slotDay.value = today
  picker.value?.showModal()
  try {
    if (mode === 'product') {
      const res = props.pro
        ? await api<{ data: any[] }>('/pro/products')
        : await api<{ data: any[] }>(`/salons/${meta.value?.salon?.slug}/products`)
      pickerItems.value = res.data.filter((p) => p.is_active !== false).map((p) => ({ id: p.id, name: p.name, price: p.price, image: p.photo_thumb ?? p.photo, in_stock: p.in_stock }))
    } else {
      const res = props.pro ? await api<{ data: any }>('/pro/salon') : await api<{ data: any }>(`/salons/${meta.value?.salon?.slug}`)
      pickerItems.value = (res.data.services ?? []).filter((s: any) => s.is_active !== false).map((s: any) => ({ id: s.id, name: s.name, price: s.price, duration_min: s.duration_min }))
    }
  } catch (e: any) {
    picker.value?.close()
    toast.error(e.message)
  }
}

async function loadSlots() {
  slotList.value = null
  if (!slotService.value || !slotDay.value) return
  try {
    slotList.value = (await api<{ data: { slots: any[] } }>('/pro/slots', { query: { service_id: slotService.value, date: slotDay.value } })).data.slots
  } catch { slotList.value = [] }
}
watch([slotService, slotDay], loadSlots)

function choose(item: ChatCard) {
  if (pickerMode.value === 'slot') {
    slotService.value = item.id
    return
  }
  picker.value?.close()
  send(pickerMode.value === 'service' ? { service_id: item.id } : { product_id: item.id })
}
function chooseSlot(s: any) {
  picker.value?.close()
  send({ service_id: slotService.value!, slot_at: s.starts_at })
}

// ---------- Réponses rapides (salon) ----------

const quick = ref<string[]>([])
onMounted(async () => {
  if (!props.pro) return
  try { quick.value = (await api<{ data: string[] }>('/pro/quick-replies')).data } catch { /* facultatif */ }
})
function useQuick(text: string) {
  body.value = text
  nextTick(() => document.getElementById('msg')?.focus())
}

// ---------- Photo en grand ----------

const viewer = ref<HTMLDialogElement>()
const viewing = ref<string | null>(null)
function view(url: string) {
  viewing.value = url
  viewer.value?.showModal()
}

const time = (iso: string) => new Intl.DateTimeFormat('fr-FR', { hour: '2-digit', minute: '2-digit' }).format(new Date(iso))
const slotWhen = (iso: string) => new Intl.DateTimeFormat('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }).format(new Date(iso))
</script>

<template>
  <div class="page" :class="{ 'page--pro': pro }">
    <header class="head">
      <NuxtLink :to="listPath" class="round" aria-label="Retour aux messages"><AppIcon name="back" /></NuxtLink>
      <img v-if="!pro && who?.cover" :src="who.cover" alt="" class="head__img">
      <img v-else-if="pro && who?.photo" :src="who.photo" alt="" class="head__img head__img--round">
      <span v-else class="head__img" :class="{ 'head__img--round': pro }" aria-hidden="true">{{ (who?.name ?? '?').charAt(0) }}</span>
      <div class="head__title">
        <span class="eyebrow">{{ pro ? 'Cliente' : 'Salon' }}<template v-if="meta?.muted"> · en sourdine</template></span>
        <h1>{{ who?.name ?? 'Conversation' }}</h1>
      </div>
      <div class="head__actions">
        <a v-if="wa" :href="wa" target="_blank" rel="noopener" class="btn btn--secondary btn--small"><WhatsAppIcon />WhatsApp</a>
        <a v-if="pro && who?.phone" :href="`tel:${who.phone}`" class="btn btn--secondary btn--small">Appeler</a>
        <NuxtLink v-if="!pro && who?.slug" :to="`/salons/${who.slug}`" class="btn btn--secondary btn--small">Voir le salon</NuxtLink>
        <div v-if="meta" class="menu">
          <button type="button" class="round" :aria-expanded="menuOpen" aria-label="Options de la conversation" @click="menuOpen = !menuOpen"><AppIcon name="more" /></button>
          <div v-if="menuOpen" class="menu__list" role="menu">
            <button type="button" role="menuitem" @click="toggle('mute')"><AppIcon :name="meta.muted ? 'bell' : 'bell-off'" />{{ meta.muted ? 'Réactiver les notifications' : 'Mettre en sourdine' }}</button>
            <button type="button" role="menuitem" @click="toggle('archive')"><AppIcon name="archive" />{{ meta.archived ? 'Désarchiver' : 'Archiver' }}</button>
          </div>
        </div>
      </div>
    </header>

    <section class="chat card">
      <div ref="list" class="chat__list" aria-live="polite">
        <div v-if="loading" class="chat__skel" role="status" aria-label="Chargement de la conversation">
          <span v-for="(w, i) in [62, 48, 72, 40, 56]" :key="i" class="skeleton" :class="{ 'is-mine': i % 2 }" :style="{ width: `${w}%` }" />
        </div>
        <p v-else-if="loadError" class="error center">{{ loadError }}</p>
        <p v-else-if="!messages.length" class="muted center">
          {{ pro ? 'Écrivez votre message : la cliente est prévenue.' : 'Posez votre question, joignez une photo du modèle voulu : le salon vous répond ici, et vous êtes prévenue dès qu\'il répond.' }}
        </p>
        <template v-for="(m, i) in messages" :key="m.id">
          <div v-if="startsNewDay(messages, i)" class="day"><span>{{ dayLabel(m.created_at) }}</span></div>
          <div v-if="m.kind === 'auto'" class="auto">
            <span class="small muted">Réponse automatique · {{ time(m.created_at) }}</span>
            <p>{{ m.body }}</p>
          </div>
          <div v-else class="bubble" :class="{ 'bubble--mine': m.mine, 'bubble--photo': m.photo }">
            <span v-if="m.booking" class="bubble__ref">RDV {{ m.booking }}</span>
            <button v-if="m.photo" type="button" class="bubble__photo" aria-label="Voir la photo en grand" @click="view(m.photo!)">
              <img :src="m.photo_thumb ?? m.photo!" alt="Photo envoyée" loading="lazy">
            </button>
            <div v-if="m.kind === 'slot' && m.slot" class="cardlet">
              <span class="cardlet__icon"><AppIcon name="calendar" /></span>
              <span class="cardlet__text">
                <span class="cardlet__eyebrow">Créneau proposé</span>
                <strong>{{ slotWhen(m.slot.starts_at) }}</strong>
                <span v-if="m.service">{{ m.service.name }} · {{ formatMoney(m.service.price) }}</span>
              </span>
              <NuxtLink v-if="bookLink(m)" :to="bookLink(m)!" class="btn btn--small cardlet__btn">Réserver ce créneau</NuxtLink>
            </div>
            <div v-else-if="m.service" class="cardlet">
              <span class="cardlet__icon"><AppIcon name="scissor" /></span>
              <span class="cardlet__text">
                <span class="cardlet__eyebrow">Prestation</span>
                <strong>{{ m.service.name }}</strong>
                <span>{{ formatMoney(m.service.price) }}<template v-if="m.service.duration_min"> · {{ durationText(m.service.duration_min) }}</template></span>
              </span>
              <NuxtLink v-if="bookLink(m)" :to="bookLink(m)!" class="btn btn--small cardlet__btn">Réserver</NuxtLink>
            </div>
            <div v-if="m.product" class="cardlet">
              <img v-if="m.product.photo" :src="m.product.photo" alt="" class="cardlet__img">
              <span v-else class="cardlet__icon"><AppIcon name="bag" /></span>
              <span class="cardlet__text">
                <span class="cardlet__eyebrow">Article</span>
                <strong>{{ m.product.name }}</strong>
                <span>{{ formatMoney(m.product.price) }}<template v-if="m.product.in_stock === false"> · épuisé</template></span>
              </span>
              <NuxtLink v-if="!pro" :to="`/articles/${m.product.id}`" class="btn btn--small cardlet__btn">Voir l'article</NuxtLink>
            </div>
            <p v-if="m.body" :class="{ 'is-hidden': m.hidden }">{{ m.body }}</p>
            <span class="bubble__meta">
              <span class="bubble__tools">
                <button v-if="m.body && !m.hidden" type="button" class="tool" @click="copy(m)">Copier</button>
                <button v-if="!m.mine && !m.hidden && !m.reported" type="button" class="tool" @click="report(m)">Signaler</button>
              </span>
              <span v-if="!m.mine && m.reported && !m.hidden">signalé · </span>{{ time(m.created_at) }}
              <span v-if="m.mine" class="tick" :class="{ 'tick--read': m.read }" :aria-label="m.read ? 'Lu' : 'Envoyé'"><AppIcon :name="m.read ? 'checks' : 'check'" /></span>
            </span>
          </div>
        </template>
      </div>

      <p v-if="booking" class="about">À propos du rendez-vous {{ booking }} <button type="button" class="link-btn" @click="booking = null">retirer</button></p>
      <div v-if="pro && quick.length" class="quick" aria-label="Réponses rapides">
        <button v-for="(q, i) in quick" :key="i" type="button" class="chip" :title="q" @click="useQuick(q)">{{ q.length > 40 ? q.slice(0, 38) + '…' : q }}</button>
        <NuxtLink to="/mon-salon/reponses-rapides" class="chip chip--ghost">Modifier</NuxtLink>
      </div>
      <form class="composer" @submit.prevent="send()">
        <div class="attach">
          <button type="button" class="round round--ink" :aria-expanded="attachOpen" aria-label="Joindre une photo, une prestation…" :disabled="sending" @click="attachOpen = !attachOpen"><AppIcon name="plus" /></button>
          <div v-if="attachOpen" class="menu__list menu__list--up" role="menu">
            <button type="button" role="menuitem" @click="pickPhoto"><AppIcon name="image" />Une photo</button>
            <button type="button" role="menuitem" @click="openPicker('service')"><AppIcon name="scissor" />Une prestation</button>
            <button type="button" role="menuitem" @click="openPicker('product')"><AppIcon name="bag" />Un article de la boutique</button>
            <button v-if="pro" type="button" role="menuitem" @click="openPicker('slot')"><AppIcon name="calendar" />Proposer un créneau</button>
          </div>
          <input ref="fileInput" type="file" accept="image/jpeg,image/png,image/webp" class="sr-only" tabindex="-1" @change="onFile">
        </div>
        <label class="sr-only" for="msg">Votre message</label>
        <textarea id="msg" v-model="body" class="input" rows="1" maxlength="1000" placeholder="Votre message…" @keydown.enter.exact.prevent="send()" />
        <button class="round round--ink" type="submit" :disabled="sending || !body.trim()" aria-label="Envoyer"><AppIcon name="send" /></button>
      </form>
    </section>

    <dialog ref="picker" class="dialog" @click.self="picker?.close()">
      <div class="dialog__body">
        <h2>{{ pickerMode === 'product' ? 'Quel article ?' : pickerMode === 'slot' ? 'Proposer un créneau' : 'Quelle prestation ?' }}</h2>
        <div v-if="pickerItems === null" class="picklist" role="status" aria-label="Chargement">
          <span v-for="i in 4" :key="i" class="skeleton pick__skel" />
        </div>
        <p v-else-if="!pickerItems.length" class="muted">{{ pickerMode === 'product' ? 'Pas encore d\'article en vente.' : 'Aucune prestation.' }}</p>
        <template v-else-if="pickerMode !== 'slot' || !slotService">
          <p v-if="pickerMode === 'slot'" class="muted small">Pour quelle prestation ?</p>
          <div class="picklist">
            <button v-for="item in pickerItems" :key="item.id" type="button" class="pick" @click="choose(item)">
              <img v-if="item.image" :src="item.image" alt="" class="pick__img">
              <span class="pick__text"><strong>{{ item.name }}</strong><span class="muted small">{{ formatMoney(item.price) }}<template v-if="item.duration_min"> · {{ durationText(item.duration_min) }}</template><template v-if="item.in_stock === false"> · épuisé</template></span></span>
              <AppIcon name="arrow" />
            </button>
          </div>
        </template>
        <template v-else>
          <p class="muted small">{{ pickerItems.find((s) => s.id === slotService)?.name }} · <button type="button" class="link-btn" @click="slotService = null">changer</button></p>
          <label class="field"><span>Quel jour ?</span><input v-model="slotDay" type="date" class="input" :min="today" :max="maxDay"></label>
          <p v-if="slotList === null" class="muted small">Recherche des créneaux libres…</p>
          <p v-else-if="!slotList.length" class="muted small">Aucun créneau libre ce jour-là.</p>
          <div v-else class="slots">
            <button v-for="s in slotList" :key="s.starts_at" type="button" class="chip" @click="chooseSlot(s)">{{ s.time }}</button>
          </div>
        </template>
        <div class="dialog__actions"><button type="button" class="btn btn--secondary" @click="picker?.close()">Fermer</button></div>
      </div>
    </dialog>

    <dialog ref="viewer" class="viewer" @click="viewer?.close()">
      <img v-if="viewing" :src="viewing" alt="Photo en grand">
      <button type="button" class="round viewer__close" aria-label="Fermer"><AppIcon name="close" /></button>
    </dialog>
  </div>
</template>

<style scoped>
.page { max-width: 820px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-2)) var(--gutter) 0; display: grid; gap: var(--space-4); }
.page--pro { max-width: 860px; margin: 0; padding: 0; }
.head { display: flex; align-items: center; gap: var(--space-3); flex-wrap: wrap; }
.head h1 { font-size: clamp(1.6rem, 4vw, 2.4rem); margin: var(--space-1) 0 0; line-height: 1.1; }
.head__title { flex: 1; min-width: 160px; }
.head__img { width: 52px; height: 52px; border-radius: var(--radius-sm); object-fit: cover; display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); flex: none; }
.head__img--round { border-radius: var(--radius-pill); }
.head__actions { display: flex; gap: var(--space-2); align-items: center; flex-wrap: wrap; }
.round { width: 44px; height: 44px; border-radius: var(--radius-pill); display: grid; place-items: center; background: var(--color-surface); color: var(--color-ink); border: 1px solid var(--color-line); cursor: pointer; flex: none; }
.round--ink { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.round:disabled { opacity: .45; cursor: not-allowed; }
.menu, .attach { position: relative; }
.menu__list { position: absolute; right: 0; top: calc(100% + var(--space-2)); z-index: 5; min-width: 240px; background: var(--color-surface); border-radius: var(--radius-md); box-shadow: var(--shadow-soft); padding: var(--space-2); display: grid; }
.menu__list--up { top: auto; bottom: calc(100% + var(--space-2)); left: 0; right: auto; }
.menu__list button { display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3); border: 0; background: none; text-align: left; border-radius: var(--radius-sm); cursor: pointer; font: inherit; color: var(--color-ink); min-height: 44px; }
.menu__list button:hover { background: var(--color-bg); }

.chat { display: grid; gap: var(--space-3); padding: var(--space-4); }
.chat__list { display: flex; flex-direction: column; gap: var(--space-2); height: min(62dvh, 600px); overflow-y: auto; padding: var(--space-2); }
.center { text-align: center; margin: auto; max-width: 42ch; }
.day { display: flex; justify-content: center; margin: var(--space-2) 0; }
.day span { font-size: var(--step--2); color: var(--color-ink-muted); background: var(--color-bg); border-radius: var(--radius-pill); padding: 4px var(--space-3); }
.auto { align-self: center; text-align: center; max-width: 80%; }
.auto p { margin: 2px 0 0; font-style: italic; color: var(--color-ink-muted); font-size: var(--step--1); }
.chat__skel { display: flex; flex-direction: column; gap: var(--space-3); }
.chat__skel .skeleton { height: 44px; align-self: flex-start; }
.chat__skel .skeleton.is-mine { align-self: flex-end; }
.pick__skel { height: 64px; }
.bubble { align-self: flex-start; max-width: 78%; background: var(--color-bg); border-radius: var(--radius-md); padding: var(--space-2) var(--space-4); display: grid; gap: var(--space-2); }
.bubble p { margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; }
.bubble .is-hidden { font-style: italic; }
.bubble--mine { align-self: flex-end; background: var(--color-ink); color: var(--color-on-ink); }
.bubble--photo { padding: 4px 4px var(--space-2); }
.bubble--photo p, .bubble--photo .bubble__meta { padding: 0 var(--space-3); }
.bubble__photo { border: 0; padding: 0; background: none; cursor: zoom-in; display: block; }
.bubble__photo img { width: min(320px, 60vw); aspect-ratio: 4 / 5; object-fit: cover; border-radius: calc(var(--radius-md) - 4px); }
.bubble__ref { font-size: var(--step--2); opacity: .7; }
.bubble__meta { display: flex; justify-content: flex-end; align-items: center; gap: 4px; font-size: var(--step--2); opacity: .75; }
.bubble__tools { margin-right: auto; display: flex; gap: var(--space-2); opacity: 0; transition: opacity var(--motion-base) var(--ease-out); }
.bubble:hover .bubble__tools, .bubble:focus-within .bubble__tools { opacity: 1; }
@media (hover: none) { .bubble__tools { opacity: 1; } }
/* Petit texte, mais zone de toucher de 44 px (marges négatives : la bulle ne grandit pas). */
.tool { border: 0; background: none; padding: var(--space-3) var(--space-1); margin: calc(var(--space-3) * -1) 0; color: inherit; font: inherit; text-decoration: underline; cursor: pointer; }
.tick { display: inline-grid; }
.tick :deep(.icon) { width: 16px; height: 16px; }
.tick--read { color: var(--color-decor-soft); }

.cardlet { display: grid; grid-template-columns: auto 1fr; align-items: center; gap: var(--space-2) var(--space-3); padding: var(--space-3); border-radius: var(--radius-sm); background: var(--color-surface); color: var(--color-ink); min-width: min(280px, 60vw); }
.bubble--mine .cardlet { background: color-mix(in oklab, var(--color-on-ink) 12%, transparent); color: var(--color-on-ink); }
.cardlet__icon, .cardlet__img { width: 44px; height: 44px; border-radius: var(--radius-sm); display: grid; place-items: center; background: var(--color-bg); object-fit: cover; }
.bubble--mine .cardlet__icon { background: color-mix(in oklab, var(--color-on-ink) 15%, transparent); }
.cardlet__text { display: grid; gap: 2px; font-size: var(--step--1); min-width: 0; }
.cardlet__text strong { font-size: var(--step-0); }
.cardlet__eyebrow { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .12em; opacity: .7; }
.cardlet__btn { grid-column: 1 / -1; width: 100%; }
.bubble--mine .cardlet__btn { background: var(--color-on-ink); color: var(--color-ink); }

.about { margin: 0; font-size: var(--step--1); color: var(--color-ink-muted); }
.link-btn { border: 0; background: none; color: var(--color-primary); cursor: pointer; font: inherit; text-decoration: underline; padding: 0; }
.quick { display: flex; gap: var(--space-2); overflow-x: auto; padding-bottom: 2px; scrollbar-width: none; }
.chip { flex: none; border: 1px solid var(--color-line); background: var(--color-surface); color: var(--color-ink); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); font: inherit; font-size: var(--step--1); cursor: pointer; text-decoration: none; min-height: 40px; display: inline-flex; align-items: center; }
.chip:hover { border-color: var(--color-ink); }
.chip--ghost { color: var(--color-primary); }
.composer { display: flex; gap: var(--space-2); align-items: flex-end; }
.composer textarea { flex: 1; resize: none; min-height: 44px; max-height: 160px; field-sizing: content; }

.dialog { border: 0; padding: 0; border-radius: var(--radius-lg); width: min(520px, calc(100vw - 32px)); background: var(--color-surface); color: var(--color-ink); box-shadow: var(--shadow-soft); }
.dialog::backdrop, .viewer::backdrop { background: color-mix(in oklab, var(--color-ink) 70%, transparent); }
.dialog__body { display: grid; gap: var(--space-4); padding: var(--space-6); }
.dialog__body h2 { margin: 0; }
.dialog__actions { display: flex; justify-content: flex-end; }
.picklist { display: grid; gap: var(--space-2); max-height: 50dvh; overflow-y: auto; }
.pick { display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3); border: 1px solid var(--color-line); border-radius: var(--radius-md); background: var(--color-surface); text-align: left; cursor: pointer; font: inherit; color: var(--color-ink); }
.pick:hover { border-color: var(--color-ink); }
.pick__img { width: 44px; height: 44px; border-radius: var(--radius-sm); object-fit: cover; }
.pick__text { flex: 1; display: grid; gap: 2px; min-width: 0; }
.field { display: grid; gap: var(--space-2); font-size: var(--step--1); font-weight: 500; }
.slots { display: flex; flex-wrap: wrap; gap: var(--space-2); }
.viewer { border: 0; padding: 0; background: transparent; max-width: 100vw; max-height: 100dvh; }
.viewer img { max-width: min(92vw, 1100px); max-height: 88dvh; border-radius: var(--radius-md); display: block; }
.viewer__close { position: fixed; top: var(--space-4); right: var(--space-4); }
.small { font-size: var(--step--1); }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
@media (max-width: 600px) {
  .page:not(.page--pro) { padding-top: calc(var(--space-16) + var(--space-4)); }
  .head__actions { width: 100%; }
  .bubble { max-width: 88%; }
  .chat { padding: var(--space-2); }
  .dialog__body { padding: var(--space-4); }
}
</style>
