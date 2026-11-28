<script setup lang="ts">
/** Page pour convaincre les salons : ce que l'espace pro fait vraiment, écrans réels à l'appui. */
useSeoMeta({
  title: 'GlowUp pour les salons · Agenda, réservations payées, revenus',
  description: 'Inscrivez votre salon de coiffure, barbier ou institut à Lomé : réservations payées d\'avance en T-Money ou Flooz, agenda, prestations et revenus dans une seule app.',
  ogImage: '/images/admin-cover.jpg',
})

const features = [
  {
    eyebrow: 'Agenda',
    title: 'Vos rendez-vous du jour, sans cahier.',
    text: 'Chaque réservation arrive payée, avec le nom et le téléphone de la cliente. Marquez « terminé » ou « absent » en un geste.',
    img: '/images/app/pro-agenda.webp',
  },
  {
    eyebrow: 'Prestations',
    title: 'Vos prix et vos durées, à jour en 10 secondes.',
    text: 'Ajoutez une prestation, changez un prix, masquez ce que vous ne faites plus. Les rendez-vous déjà pris gardent leur prix.',
    img: '/images/app/pro-services.webp',
  },
  {
    eyebrow: 'Revenus',
    title: 'Ce que vous avez gagné ce mois-ci, en clair.',
    text: 'Chiffre du jour, de la semaine et du mois, absences, prestations les plus demandées.',
    img: '/images/app/pro-stats.webp',
  },
]
const steps = [
  { title: 'Créez votre compte pro', text: 'Votre nom, votre téléphone, un mot de passe.' },
  { title: 'Présentez votre salon', text: 'Dans l\'app : photos, prestations et prix, horaires, adresse.' },
  { title: 'On vérifie, vous êtes en ligne', text: 'L\'équipe GlowUp valide chaque salon. Vous recevez vos premières réservations.' },
]
</script>

<template>
  <div>
    <section class="hero">
      <div class="hero__text">
        <span class="eyebrow">Pour les salons, barbiers et instituts</span>
        <h1>Des clientes qui <em>réservent et paient</em> avant de venir.</h1>
        <p class="lead">Moins d'appels, moins de rendez-vous oubliés, un agenda toujours à jour. Votre salon visible par toutes celles qui cherchent à Lomé.</p>
        <div class="hero__cta">
          <NuxtLink :to="{ path: '/inscription', query: { pro: '1' } }" class="btn">Inscrire mon salon</NuxtLink>
          <NuxtLink to="/connexion" class="link">J'ai déjà un compte</NuxtLink>
        </div>
      </div>
      <div class="hero__visual">
        <img src="/images/admin-cover.jpg" alt="Intérieur d'un institut de beauté" class="hero__img">
        <div class="phone hero__phone" aria-hidden="true"><img src="/images/app/pro-actions.webp" alt=""></div>
      </div>
    </section>

    <section v-for="(f, i) in features" :key="f.eyebrow" class="feature" :class="{ 'feature--flip': i % 2 }">
      <div class="phone"><img :src="f.img" :alt="`Écran ${f.eyebrow} de l'espace pro GlowUp`" loading="lazy"></div>
      <div class="feature__text">
        <span class="eyebrow">{{ f.eyebrow }}</span>
        <h2>{{ f.title }}</h2>
        <p>{{ f.text }}</p>
      </div>
    </section>

    <section class="join">
      <div class="join__inner">
        <h2>Trois étapes pour être <em>en ligne</em>.</h2>
        <ol class="join__steps">
          <li v-for="(s, i) in steps" :key="i">
            <span class="num join__num">0{{ i + 1 }}</span>
            <strong>{{ s.title }}</strong>
            <span>{{ s.text }}</span>
          </li>
        </ol>
        <NuxtLink :to="{ path: '/inscription', query: { pro: '1' } }" class="btn btn--light">Créer mon espace pro</NuxtLink>
      </div>
    </section>
  </div>
</template>

<style scoped>
em { font-style: italic; color: var(--color-primary); }
.hero { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) var(--space-16);
  display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-12); align-items: center; }
.hero__text { display: grid; gap: var(--space-6); justify-items: start; }
.hero h1 { font-size: clamp(2.6rem, 5.4vw, 4.8rem); line-height: 1; }
.lead { font-size: var(--step-1); color: var(--color-ink-muted); margin: 0; max-width: 40ch; }
.hero__cta { display: flex; align-items: center; gap: var(--space-6); flex-wrap: wrap; }
.link { color: var(--color-primary); font-weight: 500; }
.hero__visual { position: relative; }
.hero__img { width: 100%; aspect-ratio: 4 / 5; object-fit: cover; border-radius: var(--radius-lg); }
.hero__phone { position: absolute; width: 46%; left: calc(var(--space-8) * -1); bottom: calc(var(--space-8) * -1); }

.phone { aspect-ratio: 9 / 19.5; border-radius: calc(var(--radius-lg) * 1.6); background: var(--color-ink); padding: var(--space-2); box-shadow: var(--shadow-soft); }
.phone img { width: 100%; height: 100%; object-fit: cover; object-position: top; border-radius: calc(var(--radius-lg) * 1.2); }

.feature { max-width: 980px; margin: 0 auto; padding: var(--space-16) var(--gutter); display: grid; grid-template-columns: minmax(220px, 300px) 1fr; gap: var(--space-16); align-items: center; }
.feature--flip { grid-template-columns: 1fr minmax(220px, 300px); }
.feature--flip .phone { order: 2; }
.feature__text { display: grid; gap: var(--space-4); }
.feature h2 { font-size: clamp(1.8rem, 3.4vw, 3rem); line-height: 1.05; }
.feature p { font-size: var(--step-1); color: var(--color-ink-muted); margin: 0; }

.join { background: var(--color-primary); color: var(--color-on-primary); margin: var(--space-16) 0 calc(var(--space-24) * -1); }
.join__inner { max-width: var(--container); margin: 0 auto; padding: var(--space-16) var(--gutter); display: grid; gap: var(--space-8); justify-items: start; }
.join h2 { font-size: clamp(2rem, 4vw, 3.4rem); }
.join em { color: var(--color-decor-soft); }
.join__steps { list-style: none; padding: 0; margin: 0; display: grid; grid-template-columns: repeat(3, 1fr); gap: var(--space-8); width: 100%; }
.join__steps li { display: grid; gap: var(--space-2); border-top: 1px solid color-mix(in oklab, var(--color-on-primary) 30%, transparent); padding-top: var(--space-4); }
.join__num { color: var(--color-decor-soft); font-weight: 600; }
.join__steps span:last-child { opacity: .85; }
.btn--light { background: var(--color-bg); color: var(--color-ink); }

@media (max-width: 860px) {
  .hero { grid-template-columns: 1fr; }
  .hero__phone { left: auto; right: var(--space-4); width: 40%; }
  .feature, .feature--flip { grid-template-columns: 1fr; gap: var(--space-8); justify-items: center; }
  .feature .phone { width: min(260px, 70%); order: 0; }
  .join__steps { grid-template-columns: 1fr; }
}
</style>
