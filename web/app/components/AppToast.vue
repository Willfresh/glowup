<script setup lang="ts">
/** Toast en haut d'écran du site public (même grammaire que l'app et l'admin). */
const { toast } = useToast()
</script>

<template>
  <Transition name="toast">
    <div v-if="toast" :key="toast.id" class="toast" :class="`toast--${toast.tone}`" role="status">{{ toast.text }}</div>
  </Transition>
</template>

<style scoped>
.toast { position: fixed; top: var(--space-4); left: 50%; transform: translateX(-50%); z-index: 60; max-width: calc(100vw - 32px);
  padding: var(--space-3) var(--space-6); border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink); box-shadow: var(--shadow-soft); }
.toast--error { background: var(--color-danger); color: var(--color-on-primary); }
.toast-enter-active, .toast-leave-active { transition: opacity var(--motion-base) var(--ease-out), transform var(--motion-base) var(--ease-out); }
.toast-enter-from, .toast-leave-to { opacity: 0; transform: translate(-50%, -16px); }
</style>
