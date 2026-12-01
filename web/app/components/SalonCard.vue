<script setup lang="ts">
/** Carte salon du site public : photo en héros, encart blanc posé dessus (comme l'app). */
const props = defineProps<{ salon: any; size?: 'large' | 'normal' }>()
const place = computed(() => [props.salon.district, props.salon.city].filter(Boolean).join(', '))
/** Recherche « autour de moi » : distance à vol d'oiseau (« 1,2 km », « 180 km »). */
const distance = computed(() => {
  const d = props.salon.distance_km
  if (d == null) return ''
  return d < 10 ? `${d.toFixed(1).replace('.', ',')} km` : `${Math.round(d)} km`
})
</script>

<template>
  <NuxtLink v-tilt="4" :to="`/salons/${salon.slug}`" class="card-salon" :class="`card-salon--${size ?? 'normal'}`">
    <img v-if="salon.cover" :src="salon.cover_thumb ?? salon.cover" :alt="`Salon ${salon.name}`" loading="lazy" class="card-salon__img">
    <!-- Sans photo : pas d'image d'illustration (on croirait voir le salon), une composition sobre. -->
    <span v-else class="card-salon__img card-salon__img--empty" aria-hidden="true">
      <AppLogo :size="220" class="card-salon__mark" />
      <span class="card-salon__initial">{{ salon.name.charAt(0) }}</span>
      <span class="eyebrow card-salon__soon">Photos à venir</span>
    </span>
    <span class="card-salon__panel">
      <span class="eyebrow">{{ salonTypes[salon.type] ?? salon.type }} · {{ place }}<template v-if="distance"> · {{ distance }}</template></span>
      <span class="card-salon__name">{{ salon.name }}</span>
      <span class="card-salon__meta">
        <span v-if="salon.rating_count" class="rating"><span class="star" aria-hidden="true">★</span> {{ String(salon.rating_avg).replace('.', ',') }} <span class="muted">({{ salon.rating_count }})</span></span>
        <span v-else class="muted">Nouveau</span>
        <span v-if="salon.price_from" class="price num">dès {{ formatMoney(salon.price_from) }}</span>
      </span>
    </span>
  </NuxtLink>
</template>

<style scoped>
.card-salon { position: relative; display: block; border-radius: var(--radius-lg); overflow: hidden; text-decoration: none; aspect-ratio: 4 / 5; background: var(--color-primary-soft); isolation: isolate; }
.card-salon--large { aspect-ratio: 4 / 4.6; }
.card-salon__img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; transition: transform calc(var(--motion-base) * 2) var(--ease-out); }
.card-salon:hover .card-salon__img { transform: scale(1.04); }
.card-salon__img--empty { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: var(--space-1); padding-bottom: 30%; overflow: hidden;
  background: radial-gradient(120% 90% at 80% 10%, var(--color-decor-soft), var(--color-primary-soft)); color: var(--color-primary); }
.card-salon__mark { position: absolute; right: -18%; bottom: 8%; opacity: .12; }
.card-salon__initial { font-family: var(--font-display); font-size: var(--step-5); line-height: 1; }
.card-salon__soon { color: var(--color-primary); }
.card-salon__panel { position: absolute; left: var(--space-3); right: var(--space-3); bottom: var(--space-3); display: grid; gap: var(--space-1);
  background: var(--color-surface); border-radius: var(--radius-md); padding: var(--space-4); }
.card-salon__name { font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-2); line-height: 1.1; }
.card-salon__meta { display: flex; justify-content: space-between; align-items: center; gap: var(--space-2); font-size: var(--step--1); margin-top: var(--space-1); }
.star { color: var(--color-decor); }
.price { color: var(--color-primary); font-weight: 500; }
/* Téléphone : cartes moins hautes, on voit plus de salons sans faire défiler longtemps. */
@media (max-width: 600px) {
  .card-salon, .card-salon--large { aspect-ratio: 5 / 4; }
  .card-salon__panel { padding: var(--space-3) var(--space-4); }
  .card-salon__name { font-size: var(--step-1); }
}
</style>
