<script setup lang="ts">
/** Mise en page des pages légales (CONCEPTION §17, L1). */
defineProps<{ title: string; updated: string }>()
</script>

<template>
  <article class="legal">
    <header class="legal__head">
      <span class="eyebrow">Informations légales</span>
      <h1>{{ title }}</h1>
      <p class="muted">Dernière mise à jour : {{ updated }}</p>
      <nav class="legal__nav" aria-label="Pages légales">
        <NuxtLink to="/cgu">Conditions d'utilisation</NuxtLink>
        <NuxtLink to="/confidentialite">Confidentialité</NuxtLink>
        <NuxtLink to="/mentions-legales">Mentions légales</NuxtLink>
        <NuxtLink to="/supprimer-mon-compte">Supprimer mon compte</NuxtLink>
      </nav>
    </header>
    <div class="legal__body">
      <slot />
    </div>
  </article>
</template>

<style scoped>
.legal { max-width: 760px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; display: grid; grid-template-columns: minmax(0, 1fr); gap: var(--space-8); }
.legal__head { display: grid; gap: var(--space-2); }
.legal__head h1 { font-size: clamp(2.2rem, 5vw, 3.4rem); margin: 0; }
.legal__head p { margin: 0; }
.legal__nav { display: flex; flex-wrap: wrap; gap: 0 var(--space-4); margin-top: var(--space-2); font-size: var(--step--1); }
.legal__nav a { color: var(--color-primary); text-decoration: none; display: inline-flex; align-items: center; min-height: 44px; }
.legal__nav a.router-link-exact-active { color: var(--color-ink); font-weight: 600; }
.legal__body { line-height: 1.7; overflow-wrap: anywhere; }
.legal__body :deep(h2) { font-size: var(--step-2); margin: var(--space-8) 0 var(--space-3); }
.legal__body :deep(h3) { font-size: var(--step-1); margin: var(--space-6) 0 var(--space-2); }
.legal__body :deep(p), .legal__body :deep(li) { margin: 0 0 var(--space-3); }
.legal__body :deep(ul) { padding-left: var(--space-6); margin: 0 0 var(--space-4); }
.legal__body :deep(.todo) { background: var(--color-primary-soft); color: var(--color-ink); border-radius: var(--radius-sm); padding: 0 var(--space-1); }
.legal__body :deep(.note) { background: var(--color-surface); border-radius: var(--radius-md); padding: var(--space-4); }
</style>
