<script setup lang="ts">
/** Cadre des pages connexion / inscription : photo d'un côté, formulaire de l'autre. */
defineProps<{ image: string; quote: string }>()
</script>

<template>
  <div class="auth">
    <section class="auth__visual" aria-hidden="true">
      <img :src="image" alt="">
      <div class="auth__veil" />
      <p class="auth__quote">{{ quote }}</p>
    </section>
    <section class="auth__form">
      <div class="auth__inner reveal">
        <slot />
      </div>
    </section>
  </div>
</template>

<style scoped>
.auth { display: grid; grid-template-columns: 1fr 1fr; min-height: 100svh; }
.auth__visual { position: relative; overflow: hidden; }
.auth__visual img { width: 100%; height: 100%; object-fit: cover; }
.auth__veil { position: absolute; inset: 0; background: linear-gradient(to top, color-mix(in oklab, var(--color-primary) 85%, transparent), transparent 55%); }
.auth__quote { position: absolute; left: var(--space-12); right: var(--space-12); bottom: var(--space-12); margin: 0; color: var(--color-on-primary);
  font-family: var(--font-display); font-size: var(--step-4); line-height: 1.08; max-width: 14ch; }
.auth__form { display: grid; place-items: center; padding: calc(var(--space-24) + var(--space-2)) var(--gutter) var(--space-12); }
.auth__inner { width: min(420px, 100%); display: grid; gap: var(--space-4); }
.auth__inner :deep(h1) { font-size: var(--step-4); }
.auth__inner :deep(p) { margin: 0; }
@media (max-width: 860px) {
  .auth { grid-template-columns: 1fr; }
  .auth__visual { display: none; }
}
</style>
