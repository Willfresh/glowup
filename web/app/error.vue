<script setup lang="ts">
/** Page d'erreur aux couleurs GlowUp (404 et erreurs serveur). */
import type { NuxtError } from '#app'

const props = defineProps<{ error: NuxtError }>()
const notFound = computed(() => props.error.statusCode === 404)
useSeoMeta({ title: () => (notFound.value ? 'Page introuvable · GlowUp' : 'Erreur · GlowUp'), robots: 'noindex' })
</script>

<template>
  <NuxtLayout>
    <div class="page">
      <AppLogo :size="80" animate />
      <span class="eyebrow">{{ error.statusCode }}</span>
      <h1>{{ notFound ? 'Cette page n\'existe pas.' : 'Quelque chose s\'est mal passé.' }}</h1>
      <p class="muted">{{ notFound ? 'Le lien est peut-être ancien. Les salons, eux, sont toujours là.' : 'Réessayez dans un instant.' }}</p>
      <div class="actions">
        <button class="btn" @click="clearError({ redirect: '/salons' })">Trouver un salon</button>
        <button class="btn btn--secondary" @click="clearError({ redirect: '/' })">Accueil</button>
      </div>
    </div>
  </NuxtLayout>
</template>

<style scoped>
.page { min-height: 70vh; max-width: 640px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-8)) var(--gutter) 0; display: grid; gap: var(--space-4); justify-items: center; text-align: center; align-content: start; }
.page h1 { font-size: clamp(2.2rem, 5vw, 3.6rem); }
.page p { margin: 0; }
.actions { display: flex; gap: var(--space-3); flex-wrap: wrap; justify-content: center; margin-top: var(--space-2); }
</style>
