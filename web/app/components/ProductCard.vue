<script setup lang="ts">
/** Carte d'article (boutique d'un salon, recherche). Sans photo : initiale de la catégorie, jamais une fausse photo. */
const props = defineProps<{ product: any; showSalon?: boolean; inCart?: number }>()
const label = computed(() => categoryLabel(props.product.category))
</script>

<template>
  <NuxtLink v-tilt="5" :to="`/articles/${product.id}`" class="product" :class="{ 'is-out': !product.in_stock }">
    <div class="product__media">
      <img v-if="product.photo_thumb || product.photo" :src="product.photo_thumb ?? product.photo" :alt="product.name" loading="lazy">
      <span v-else class="product__ph" aria-hidden="true">{{ label.charAt(0) }}</span>
      <span v-if="!product.in_stock" class="product__tag">Épuisé</span>
      <span v-else-if="inCart" class="product__tag product__tag--cart num">× {{ inCart }}</span>
    </div>
    <div class="product__body">
      <span class="product__name">{{ product.name }}</span>
      <span class="product__price num">{{ formatMoney(product.price) }}</span>
      <span v-if="showSalon && product.salon" class="product__salon">{{ product.salon.name }} · {{ product.salon.city }}</span>
    </div>
  </NuxtLink>
</template>

<style scoped>
.product { display: grid; grid-template-rows: auto 1fr; background: var(--color-surface); border-radius: var(--radius-md); overflow: hidden;
  text-decoration: none; color: inherit; transition: transform var(--motion-base) var(--ease-out), translate var(--motion-base) var(--ease-out), box-shadow var(--motion-base) var(--ease-out); }
.product:hover { translate: 0 -3px; box-shadow: var(--shadow-soft); }
.product:focus-visible { outline: 2px solid var(--color-ink); outline-offset: 2px; }
.product__media { position: relative; aspect-ratio: 1; background: radial-gradient(120% 120% at 20% 15%, var(--color-decor-soft), var(--color-primary-soft)); }
.product__media img { width: 100%; height: 100%; object-fit: cover; transition: transform calc(var(--motion-base) * 2) var(--ease-out); }
.product:hover .product__media img { transform: scale(1.04); }
.product__ph { position: absolute; inset: 0; display: grid; place-items: center; font-family: var(--font-display); font-size: var(--step-4); color: var(--color-primary); opacity: .6; }
.product__tag { position: absolute; top: var(--space-2); left: var(--space-2); padding: 2px var(--space-2); border-radius: var(--radius-pill);
  background: var(--color-ink); color: var(--color-on-ink); font-size: var(--step--2); font-weight: 600; }
.product__tag--cart { left: auto; right: var(--space-2); background: var(--color-primary); }
.product__body { display: grid; gap: var(--space-1); padding: var(--space-3) var(--space-4) var(--space-4); align-content: start; }
.product__name { font-weight: 500; line-height: 1.3; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; }
.product__price { font-weight: 600; color: var(--color-primary); }
.is-out .product__price { color: var(--color-ink-muted); }
.product__salon { font-size: var(--step--1); color: var(--color-ink-muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
@media (prefers-reduced-motion: reduce) { .product, .product__media img { transition: none; } .product:hover { translate: none; } }
</style>
