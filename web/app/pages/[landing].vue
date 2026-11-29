<script setup lang="ts">
/**
 * Pages catégorie × ville pour le référencement : /tresses-lome, /barbier-sokode…
 * Toutes les villes du référentiel en base.
 * Toute autre adresse à ce niveau renvoie une vraie 404.
 */
const route = useRoute()
const config = useRuntimeConfig()
const { data: cities } = await useCities()
const match = parseLanding(String(route.params.landing), cities.value?.data ?? [])
if (!match) throw createError({ statusCode: 404, statusMessage: 'Page introuvable' })
const { category, city } = match

const { data } = await useFetch<{ data: any[] }>('/salons', {
  baseURL: config.public.apiBase,
  query: { category: category.slug, city: city.slug },
  key: `landing-${category.slug}-${city.slug}`,
})
const salons = computed(() => data.value?.data ?? [])

const title = `${category.name} à ${city.name}`
useSeoMeta({
  title: `${title} : salons vérifiés, réservation en ligne · GlowUp`,
  description: `${salons.value.length} salon${salons.value.length > 1 ? 's' : ''} pour ${category.name.toLowerCase()} à ${city.name}. Choisissez votre créneau et payez en T-Money ou Flooz.`,
  ogImage: categoryImage(category.slug),
})
const others = categories.filter((c) => c.slug !== category.slug)
</script>

<template>
  <div>
    <section class="hero">
      <img :src="categoryImage(category.slug)" :alt="category.name" class="hero__img">
      <div class="hero__text">
        <span class="eyebrow">{{ city.name }} · {{ salons.length }} salon{{ salons.length > 1 ? 's' : '' }}</span>
        <h1>{{ category.name }} à <em>{{ city.name }}</em></h1>
        <p class="lead">{{ category.blurb }}</p>
        <NuxtLink :to="{ path: '/salons', query: { categorie: category.slug, ville: city.slug } }" class="btn">Voir les créneaux</NuxtLink>
      </div>
    </section>

    <section class="list">
      <div v-if="salons.length" class="grid">
        <SalonCard v-for="(s, i) in salons" :key="s.slug" :salon="s" class="reveal" :style="{ '--i': i }" />
      </div>
      <div v-else class="empty">
        <h2>Pas encore de salon ici</h2>
        <p class="muted">Les salons de {{ city.name }} arrivent. En attendant, regardez les autres prestations.</p>
      </div>
    </section>

    <section class="more">
      <h2 class="eyebrow">Autres envies à {{ city.name }}</h2>
      <div class="more__links">
        <NuxtLink v-for="c in others" :key="c.slug" :to="`/${c.slug}-${city.slug}`" class="chip">{{ c.name }}</NuxtLink>
      </div>
    </section>
  </div>
</template>

<style scoped>
em { font-style: italic; color: var(--color-primary); }
.hero { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) var(--space-12);
  display: grid; grid-template-columns: 0.8fr 1.2fr; gap: var(--space-12); align-items: center; }
.hero__img { width: 100%; aspect-ratio: 3 / 4; object-fit: cover; border-radius: var(--radius-lg); }
.hero__text { display: grid; gap: var(--space-6); justify-items: start; }
.hero h1 { font-size: clamp(2.6rem, 6vw, 5.2rem); line-height: 0.98; }
.lead { font-size: var(--step-1); color: var(--color-ink-muted); margin: 0; }
.list { max-width: var(--container); margin: 0 auto; padding: 0 var(--gutter); }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: var(--space-4); }
.empty { text-align: center; padding: var(--space-12) 0; }
.more { max-width: var(--container); margin: 0 auto; padding: var(--space-16) var(--gutter) 0; }
.more__links { display: flex; gap: var(--space-2); flex-wrap: wrap; margin-top: var(--space-4); }
.chip { border: 1px solid var(--color-line); background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); text-decoration: none; }
.chip:hover { border-color: var(--color-ink); }
@media (max-width: 860px) {
  .hero { grid-template-columns: 1fr; padding-top: calc(var(--space-16) + var(--space-8)); }
  .hero__img { aspect-ratio: 16 / 10; }
}
</style>
