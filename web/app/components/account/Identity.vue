<script setup lang="ts">
/** Carte d'identité du compte : photo (ajout, changement, retrait), nom, contacts, complétion (§20). */
defineProps<{ compact?: boolean }>()
const emit = defineEmits<{ go: [tab: string] }>()
const { user } = useSession()
const toast = useToast()
const file = ref<HTMLInputElement>()
const busy = ref(false)

const completion = computed(() => profileCompletion(user.value ?? {}))
const client = computed(() => user.value?.role !== 'salon')

async function onFile(e: Event) {
  const f = (e.target as HTMLInputElement).files?.[0]
  ;(e.target as HTMLInputElement).value = ''
  if (!f) return
  if (f.size > 5 * 1024 * 1024) return toast.error('Photo trop lourde : 5 Mo au plus.')
  busy.value = true
  try {
    const body = new FormData()
    body.append('image', f)
    user.value = (await api<{ data: any }>('/me/photo', { method: 'POST', body })).data
    toast.show('Photo de profil mise à jour.')
  } catch (err: any) {
    toast.error(err.message)
  } finally {
    busy.value = false
  }
}

async function remove() {
  busy.value = true
  try {
    user.value = (await api<{ data: any }>('/me/photo', { method: 'DELETE' })).data
    toast.show('Photo retirée.')
  } catch (err: any) {
    toast.error(err.message)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <section class="id card" :class="{ 'id--compact': compact }">
    <div class="id__photo">
      <button type="button" class="avatar" :disabled="busy" aria-label="Changer la photo de profil" @click="file?.click()">
        <img v-if="user?.photo_thumb || user?.photo" :src="user?.photo_thumb ?? user?.photo ?? ''" alt="">
        <span v-else aria-hidden="true">{{ (user?.name ?? '?').charAt(0) }}</span>
        <span class="avatar__badge" aria-hidden="true"><AppIcon name="camera" /></span>
      </button>
      <input ref="file" type="file" accept="image/jpeg,image/png,image/webp" class="sr-only" tabindex="-1" @change="onFile">
      <button v-if="user?.photo" type="button" class="link-btn" :disabled="busy" @click="remove">Retirer</button>
    </div>
    <div class="id__who">
      <h2>{{ user?.name }}</h2>
      <p class="muted">{{ [user?.phone, user?.email].filter(Boolean).join(' · ') }}</p>
      <span v-if="!client" class="pill pill--neutral">Compte professionnel</span>
    </div>
    <button v-if="client && completion.next" type="button" class="progress" @click="emit('go', completion.next.tab)">
      <span class="ring" :style="{ '--p': completion.done / completion.total }" aria-hidden="true"><span class="num">{{ completion.done }}/{{ completion.total }}</span></span>
      <span class="progress__text">
        <strong>Complétez votre profil</strong>
        <small>{{ completion.next.label }}</small>
      </span>
      <AppIcon name="arrow" />
    </button>
  </section>
</template>

<style scoped>
.id { display: grid; grid-template-columns: auto 1fr auto; gap: var(--space-6); align-items: center; }
.id__photo { display: grid; gap: var(--space-1); justify-items: center; }
.avatar { position: relative; width: 96px; height: 96px; border-radius: var(--radius-pill); border: 0; padding: 0; cursor: pointer; background: var(--color-primary-soft);
  color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-4); box-shadow: 0 0 0 3px var(--color-surface), 0 0 0 5px var(--color-decor-soft); }
.avatar img { width: 100%; height: 100%; object-fit: cover; border-radius: inherit; }
.avatar__badge { position: absolute; right: -2px; bottom: -2px; width: 32px; height: 32px; border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink);
  display: grid; place-items: center; border: 3px solid var(--color-surface); transition: transform var(--motion-base) var(--ease-out); }
.avatar__badge :deep(.icon) { width: 15px; height: 15px; }
.avatar:hover .avatar__badge { transform: scale(1.1); }
.id__who { display: grid; gap: var(--space-1); justify-items: start; min-width: 0; }
.id__who h2 { margin: 0; font-size: var(--step-3); }
.id__who p { margin: 0; overflow-wrap: anywhere; }
.progress { display: flex; align-items: center; gap: var(--space-4); padding: var(--space-4); border: 0; border-radius: var(--radius-lg); background: var(--color-ink); color: var(--color-on-ink);
  cursor: pointer; text-align: left; font: inherit; max-width: 360px; transition: transform var(--motion-base) var(--ease-out); }
.progress:hover { transform: translateY(-2px); }
.progress__text { display: grid; gap: 2px; }
.progress__text small { opacity: .75; font-size: var(--step--1); }
.ring { --p: 0; width: 52px; height: 52px; flex: none; border-radius: var(--radius-pill); display: grid; place-items: center;
  background: conic-gradient(var(--color-decor-soft) calc(var(--p) * 360deg), color-mix(in oklab, var(--color-on-ink) 18%, transparent) 0); }
.ring span { width: 42px; height: 42px; border-radius: var(--radius-pill); background: var(--color-ink); display: grid; place-items: center; font-size: var(--step--1); }
.link-btn { border: 0; background: none; color: var(--color-ink-muted); cursor: pointer; font: inherit; font-size: var(--step--1); text-decoration: underline; min-height: 32px; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
@media (max-width: 860px) {
  .id { grid-template-columns: auto 1fr; gap: var(--space-4); }
  .avatar { width: 76px; height: 76px; }
  .progress { grid-column: 1 / -1; max-width: none; }
  /* Sections de listes (rendez-vous, commandes, favoris) : carte resserrée, le contenu remonte. */
  .id--compact { gap: var(--space-2) var(--space-3); padding: var(--space-3) var(--space-4); }
  .id--compact .avatar { width: 52px; height: 52px; font-size: var(--step-2); }
  .id--compact .avatar__badge { width: 24px; height: 24px; border-width: 2px; }
  .id--compact .avatar__badge :deep(.icon) { width: 12px; height: 12px; }
  .id--compact .link-btn, .id--compact .pill { display: none; }
  .id--compact .id__who h2 { font-size: var(--step-1); }
  .id--compact .id__who p { font-size: var(--step--1); }
  .id--compact .progress { padding: var(--space-2) var(--space-3); gap: var(--space-3); border-radius: var(--radius-md); }
  .id--compact .progress small { display: none; }
  .id--compact .ring { width: 36px; height: 36px; }
  .id--compact .ring span { width: 30px; height: 30px; font-size: var(--step--2); }
}
</style>
