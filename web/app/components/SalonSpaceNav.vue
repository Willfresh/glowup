<script setup lang="ts">
/** En-tête de l'espace salon du site : titre + onglets (même contenu que l'espace salon de l'appli). */
defineProps<{ title: string; eyebrow?: string }>()

const tabs = [
  { to: '/mon-salon', label: 'Accueil', exact: true },
  { to: '/mon-salon/agenda', label: 'Agenda' },
  { to: '/mon-salon/commandes', label: 'Commandes' },
  { to: '/mon-salon/messages', label: 'Messages' },
  { to: '/mon-salon/prestations', label: 'Prestations' },
  { to: '/mon-salon/articles', label: 'Articles' },
  { to: '/mon-salon/horaires', label: 'Horaires' },
  { to: '/mon-salon/fiche', label: 'Fiche & photos' },
  { to: '/mon-salon/avis', label: 'Avis' },
  { to: '/mon-salon/statistiques', label: 'Statistiques' },
]
const route = useRoute()
const active = (t: { to: string; exact?: boolean }) => (t.exact ? route.path === t.to : route.path.startsWith(t.to))
const nav = ref<HTMLElement>()
// L'onglet actif reste visible sur téléphone (barre défilante).
onMounted(() => nav.value?.querySelector('.is-active')?.scrollIntoView({ inline: 'center', block: 'nearest' }))
</script>

<template>
  <header class="space">
    <span class="eyebrow">{{ eyebrow ?? 'Espace salon' }}</span>
    <h1>{{ title }}</h1>
    <nav ref="nav" class="space__tabs" aria-label="Espace salon">
      <NuxtLink v-for="t in tabs" :key="t.to" :to="t.to" class="space__tab" :class="{ 'is-active': active(t) }" :aria-current="active(t) ? 'page' : undefined">
        {{ t.label }}
      </NuxtLink>
    </nav>
  </header>
</template>

<style scoped>
.space { display: grid; gap: var(--space-3); margin-bottom: var(--space-6); min-width: 0; }
.space h1 { font-size: clamp(2.2rem, 5vw, 3.4rem); line-height: 1; margin: 0; }
.space__tabs { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; margin: 0 calc(var(--gutter) * -1); padding: 0 var(--gutter); }
.space__tabs::-webkit-scrollbar { display: none; }
.space__tab { flex: none; display: inline-flex; align-items: center; min-height: 44px; padding: 0 var(--space-4); border-radius: var(--radius-pill);
  border: 1px solid var(--color-line); background: var(--color-surface); color: var(--color-ink); text-decoration: none; font-size: var(--step--1); font-weight: 500;
  transition: background var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out); }
.space__tab:hover { border-color: var(--color-ink); }
.space__tab.is-active { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
</style>
