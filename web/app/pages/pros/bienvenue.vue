<script setup lang="ts">
/**
 * Après l'inscription pro : le salon se crée tout de suite sur le site (ou dans l'app, au choix).
 * La session n'est connue que dans le navigateur : le prénom est rendu côté client.
 */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Bienvenue · GlowUp pro', robots: 'noindex' })
const { user } = useSession()
const first = computed(() => user.value?.name?.split(' ')[0] ?? '')

const steps = [
  { to: '/mon-salon/fiche', title: 'Votre fiche', text: 'Nom, adresse, position sur la carte, photo de couverture et photos de vos réalisations.' },
  { to: '/mon-salon/prestations', title: 'Vos prestations', text: 'Chaque prestation avec son prix et sa durée : les clientes réservent dessus.' },
  { to: '/mon-salon/horaires', title: 'Vos horaires', text: "Sans horaires, aucun créneau n'est proposé. L'équipe GlowUp vérifie ensuite votre fiche, puis votre salon passe en ligne." },
] as const
</script>

<template>
  <div class="page">
    <AppLogo :size="72" animate />
    <span class="eyebrow">Compte pro créé</span>
    <h1>Bienvenue<ClientOnly><template v-if="first">, {{ first }}</template></ClientOnly>.</h1>
    <p class="lead">Votre espace salon est prêt, ici même sur le site. Trois étapes, quelques minutes :</p>
    <ol class="steps">
      <li v-for="(s, i) in steps" :key="s.to">
        <NuxtLink :to="s.to" class="step">
          <span class="step__num num">{{ i + 1 }}</span>
          <span class="step__text"><strong>{{ s.title }}</strong><span class="muted">{{ s.text }}</span></span>
          <AppIcon name="chevron" class="step__go" />
        </NuxtLink>
      </li>
    </ol>
    <div class="actions">
      <NuxtLink to="/mon-salon/fiche" class="btn">Créer mon salon</NuxtLink>
      <NuxtLink to="/mon-salon" class="btn btn--secondary">Ouvrir mon espace salon</NuxtLink>
    </div>
    <p class="muted small">Vous préférez votre téléphone ? Connectez-vous dans l'app GlowUp<ClientOnly><template v-if="user"> avec <strong>{{ user.phone ?? user.email }}</strong></template></ClientOnly> : c'est le même espace salon.</p>
  </div>
</template>

<style scoped>
.page { max-width: 680px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-8)) var(--gutter) var(--space-16); display: grid; gap: var(--space-4); justify-items: start; }
.page h1 { font-size: clamp(2.4rem, 6vw, 4rem); margin: 0; }
.lead { font-size: var(--step-1); margin: 0; }
.steps { list-style: none; margin: var(--space-2) 0; padding: 0; display: grid; gap: var(--space-2); width: 100%; }
.step {
  display: flex; align-items: center; gap: var(--space-4); padding: var(--space-4); border-radius: var(--radius-md);
  background: var(--color-surface); color: var(--color-ink); text-decoration: none; box-shadow: var(--shadow-soft);
  transition: transform var(--motion-base) var(--ease-out);
}
.step:hover { transform: translateY(-2px); }
.step__num { width: 40px; height: 40px; flex: none; display: grid; place-items: center; border-radius: var(--radius-pill); background: var(--color-ink); color: var(--color-on-ink); font-weight: 600; }
.step__text { display: grid; gap: 2px; flex: 1; min-width: 0; }
.step__text .muted { font-size: var(--step--1); }
.step__go { flex: none; color: var(--color-ink-muted); transform: rotate(-90deg); }
.actions { display: flex; gap: var(--space-3); flex-wrap: wrap; }
.small { font-size: var(--step--1); margin: 0; }
@media (max-width: 520px) { .actions { width: 100%; flex-direction: column; } .actions .btn { width: 100%; } }
@media (prefers-reduced-motion: reduce) { .step { transition: none; } .step:hover { transform: none; } }
</style>
