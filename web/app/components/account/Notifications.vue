<script setup lang="ts">
/** Réglages des notifications par catégorie (§20, H9) : la liste dans l'appli garde tout. */
const { user } = useSession()
const toast = useToast()
const saving = ref<string | null>(null)
const icons: Record<string, any> = { bookings: 'calendar', messages: 'mail', orders: 'bag', reviews: 'star' }
const on = (key: string) => user.value?.notification_prefs?.[key] !== false

async function set(key: string, value: boolean) {
  saving.value = key
  try {
    user.value = (await api<{ data: any }>('/me', { method: 'PATCH', body: { notification_prefs: { [key]: value } } })).data
  } catch (e: any) {
    toast.error(e.message)
  } finally {
    saving.value = null
  }
}
</script>

<template>
  <section class="sec">
    <header class="sec__head">
      <h2>Notifications</h2>
      <p class="muted">Ce qui vous est envoyé sur le téléphone, par e-mail et par SMS. Tout reste visible dans vos notifications GlowUp.</p>
    </header>
    <div class="set-list">
      <div v-for="[key, label, hint] in notificationCategories" :key="key" class="set-row">
        <span class="set-row__icon"><AppIcon :name="icons[key]" /></span>
        <span class="set-row__text"><strong>{{ label }}</strong><small>{{ hint }}</small></span>
        <label class="switch">
          <input type="checkbox" :checked="on(key)" :disabled="saving !== null" :aria-label="`Notifications : ${label}`" @change="set(key, ($event.target as HTMLInputElement).checked)">
          <span class="switch__track" />
        </label>
      </div>
    </div>
    <p class="note muted"><AppIcon name="shield" /> Les remboursements et la validation de votre compte vous sont toujours envoyés.</p>
  </section>
</template>

<style scoped>
.sec { display: grid; gap: var(--space-4); }
.sec__head h2 { margin: 0; font-size: var(--step-2); }
.sec__head p { margin: var(--space-1) 0 0; }
.note { display: flex; align-items: center; gap: var(--space-2); margin: 0; font-size: var(--step--1); }
</style>
