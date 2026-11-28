<script setup lang="ts">
/** Après l'inscription pro : la suite se passe dans l'app (fiche, prestations, horaires). */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Bienvenue · GlowUp pro', robots: 'noindex' })
const { user } = useSession()
</script>

<template>
  <div class="page">
    <AppLogo :size="72" animate />
    <span class="eyebrow">Compte pro créé</span>
    <h1>Bienvenue, {{ user?.name?.split(' ')[0] }}.</h1>
    <p class="lead">Ouvrez l'app GlowUp et connectez-vous avec <strong>{{ user?.phone ?? user?.email }}</strong> : votre espace salon vous attend pour présenter votre salon.</p>
    <ol class="next">
      <li>Ajoutez une photo de couverture et quelques photos de vos réalisations.</li>
      <li>Renseignez vos prestations avec leur prix et leur durée.</li>
      <li>Indiquez vos horaires. L'équipe GlowUp vérifie votre fiche, puis votre salon passe en ligne.</li>
    </ol>
    <NuxtLink to="/" class="btn btn--secondary">Retour à l'accueil</NuxtLink>
  </div>
</template>

<style scoped>
.page { max-width: 640px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-8)) var(--gutter) 0; display: grid; gap: var(--space-4); justify-items: start; }
.page h1 { font-size: clamp(2.4rem, 6vw, 4rem); }
.lead { font-size: var(--step-1); margin: 0; }
.next { margin: var(--space-2) 0 var(--space-4); padding-left: var(--space-6); display: grid; gap: var(--space-3); color: var(--color-ink-muted); }
</style>
