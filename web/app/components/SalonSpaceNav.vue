<script setup lang="ts">
/**
 * Titre d'une page de l'espace salon. Le menu (barre latérale, onglets du bas) est dans la
 * mise en page `layouts/salon.vue` ; ici, seulement le surtitre, le titre et d'éventuelles actions.
 */
defineProps<{ title: string; eyebrow?: string }>()
</script>

<template>
  <header class="space">
    <div class="space__text">
      <span class="eyebrow">{{ eyebrow ?? 'Espace salon' }}</span>
      <h1>{{ title }}</h1>
    </div>
    <div v-if="$slots.default" class="space__actions"><slot /></div>
  </header>
</template>

<style scoped>
.space { display: flex; align-items: flex-end; justify-content: space-between; gap: var(--space-4); flex-wrap: wrap; margin-bottom: var(--space-6); min-width: 0; }
.space__text { display: grid; gap: var(--space-2); min-width: 0; }
.space h1 { font-size: clamp(2rem, 4vw, 3rem); line-height: 1.05; margin: 0; overflow-wrap: anywhere; }
.space__actions { display: flex; gap: var(--space-2); flex-wrap: wrap; }
/* Téléphone : la barre du haut porte déjà le nom de la rubrique, le titre se fait plus discret. */
@media (max-width: 860px) {
  .space { margin-bottom: var(--space-4); }
  .space .eyebrow { display: none; }
  .space h1 { font-size: clamp(1.6rem, 7vw, 2.1rem); }
}
</style>
