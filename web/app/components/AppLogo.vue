<script setup lang="ts">
/**
 * Logo GlowUp « peigne-soleil » (même géométrie que tool/glowup_logo.py) : le peigne seul,
 * sans barre d'horizon depuis le 30/11. Il prend la couleur du texte.
 * `animate` : la tête s'étire, puis les dents montent une à une (désactivé si « réduire les animations »).
 */
withDefaults(defineProps<{ size?: number; animate?: boolean }>(), { size: 40, animate: false })
const teeth = [[26, 40], [34, 30], [42, 24], [50, 20], [58, 24], [66, 30], [74, 40]] as const
</script>

<template>
  <!-- Le peigne occupe x 20..80, y 17.5..68 : carré recadré, centré dessus. -->
  <svg class="logo" :class="{ 'logo--animate': animate }" viewBox="16 9 68 68" :width="size" :height="size" role="img" aria-label="GlowUp">
    <line class="logo__head" x1="26" y1="62" x2="74" y2="62" stroke="currentColor" stroke-width="12" stroke-linecap="round" />
    <line v-for="([x, y], i) in teeth" :key="x" class="logo__tooth" :style="{ '--i': Math.abs(i - 3) }"
          :x1="x" :y1="60" :x2="x" :y2="y" stroke="currentColor" stroke-width="5" stroke-linecap="round" />
  </svg>
</template>

<style scoped>
.logo { display: block; flex: none; overflow: visible; }
.logo--animate .logo__tooth { transform-box: fill-box; transform-origin: bottom; animation: rise calc(var(--motion-base) * 1.6) var(--ease-out) both; animation-delay: calc(var(--motion-base) * .3 + var(--i) * var(--motion-base) * .25); }
.logo--animate .logo__head { transform-box: fill-box; transform-origin: center; animation: grow var(--motion-base) var(--ease-out) both; }
@keyframes rise { from { transform: scaleY(0); } to { transform: none; } }
@keyframes grow { from { transform: scaleX(0); } to { transform: none; } }
@media (prefers-reduced-motion: reduce) { .logo--animate .logo__tooth, .logo--animate .logo__head { animation: none; } }
</style>
