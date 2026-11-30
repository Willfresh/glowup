<script setup lang="ts">
/** Fenêtre de confirmation avec motif (refus, suspension) ou note (remboursement). */
const props = defineProps<{
  title: string
  text?: string
  label: string
  placeholder?: string
  confirm: string
  danger?: boolean
  optional?: boolean
}>()
const emit = defineEmits<{ confirm: [value: string] }>()

const dialog = ref<HTMLDialogElement>()
const value = ref('')
const error = ref('')
const busy = ref(false)

function open() {
  value.value = ''
  error.value = ''
  dialog.value?.showModal()
}
function close() {
  dialog.value?.close()
}
function submit() {
  if (!props.optional && value.value.trim().length < 5) {
    error.value = 'Écrivez un motif clair (5 caractères minimum) : il sera lu par la personne concernée.'
    return
  }
  emit('confirm', value.value.trim())
}
defineExpose({ open, close, busy })
</script>

<template>
  <dialog ref="dialog" class="dialog" @click.self="close">
    <form method="dialog" class="dialog__body" @submit.prevent="submit">
      <h3>{{ title }}</h3>
      <p v-if="text" class="muted">{{ text }}</p>
      <div class="field">
        <label for="reason">{{ label }}</label>
        <textarea id="reason" v-model="value" class="input" :placeholder="placeholder" autofocus />
        <span v-if="error" class="error">{{ error }}</span>
      </div>
      <div class="dialog__actions">
        <button type="button" class="btn btn--secondary" @click="close">Retour</button>
        <button type="submit" class="btn" :class="{ 'btn--danger': danger }" :disabled="busy">{{ confirm }}</button>
      </div>
    </form>
  </dialog>
</template>

<style scoped>
.dialog { border: 0; padding: 0; border-radius: var(--radius-lg); width: min(520px, calc(100vw - 32px)); background: var(--color-surface); color: var(--color-ink); box-shadow: var(--shadow-soft); }
.dialog::backdrop { background: color-mix(in oklab, var(--color-ink) 45%, transparent); }
.dialog__body { display: grid; gap: var(--space-4); padding: var(--space-6); }
.dialog__body p { margin: 0; }
.dialog__actions { display: flex; justify-content: flex-end; gap: var(--space-3); flex-wrap: wrap; }
@media (max-width: 520px) { .dialog__body { padding: var(--space-4); } .dialog__actions { flex-direction: column-reverse; } .dialog__actions .btn { width: 100%; } }
</style>
