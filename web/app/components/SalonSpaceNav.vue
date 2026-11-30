<script setup lang="ts">
/** En-tête de l'espace salon du site : titre + onglets Commandes / Mes articles. */
defineProps<{ title: string; eyebrow?: string }>()
</script>

<template>
  <header class="space">
    <span class="eyebrow">{{ eyebrow ?? 'Espace salon · Boutique' }}</span>
    <h1>{{ title }}</h1>
    <nav class="space__tabs" aria-label="Espace salon">
      <NuxtLink to="/mon-salon/commandes" class="space__tab">Commandes</NuxtLink>
      <NuxtLink to="/mon-salon/articles" class="space__tab">Mes articles</NuxtLink>
    </nav>
    <p class="muted small">Agenda, prestations et horaires se gèrent dans l'appli GlowUp.</p>
  </header>
</template>

<style scoped>
.space { display: grid; gap: var(--space-3); margin-bottom: var(--space-6); }
.space h1 { font-size: clamp(2.2rem, 5vw, 3.4rem); line-height: 1; margin: 0; }
.space p { margin: 0; }
.space__tabs { display: flex; gap: var(--space-2); }
.space__tab { display: inline-flex; align-items: center; min-height: 44px; padding: 0 var(--space-4); border-radius: var(--radius-pill);
  border: 1px solid var(--color-line); background: var(--color-surface); color: var(--color-ink); text-decoration: none; font-size: var(--step--1); font-weight: 500;
  transition: background var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out); }
.space__tab.router-link-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.small { font-size: var(--step--1); }
</style>
