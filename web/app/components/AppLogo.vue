<script setup lang="ts">
/**
 * Logo GlowUp « peigne-soleil » (même géométrie que tool/glowup_logo.py).
 * Le peigne prend la couleur du texte ; l'horizon, le rose décoratif.
 * `animate` : les dents montent une à une (désactivé si « réduire les animations »).
 */
withDefaults(defineProps<{ size?: number; animate?: boolean }>(), { size: 40, animate: false })
const teeth = [[26, 40], [34, 30], [42, 24], [50, 20], [58, 24], [66, 30], [74, 40]] as const
</script>

<template>
  <svg class="logo" :class="{ 'logo--animate': animate }" viewBox="16 14 68 71" :width="size" :height="size * 71 / 68" role="img" aria-label="GlowUp">
    <line class="logo__head" x1="26" y1="62" x2="74" y2="62" stroke="currentColor" stroke-width="12" stroke-linecap="round" />
    <line v-for="([x, y], i) in teeth" :key="x" class="logo__tooth" :style="{ '--i': Math.abs(i - 3) }"
          :x1="x" :y1="60" :x2="x" :y2="y" stroke="currentColor" stroke-width="5" stroke-linecap="round" />
    <line class="logo__bar" x1="27" y1="78" x2="73" y2="78" stroke="var(--color-decor)" stroke-width="6" stroke-linecap="round" />
  </svg>
</template>

<style scoped>
.logo { display: block; flex: none; overflow: visible; }
.logo--animate .logo__tooth { transform-box: fill-box; transform-origin: bottom; animation: rise calc(var(--motion-base) * 1.6) var(--ease-out) both; animation-delay: calc(var(--i) * var(--motion-base) * .25); }
.logo--animate .logo__head { transform-box: fill-box; transform-origin: center; animation: grow var(--motion-base) var(--ease-out) both; }
.logo--animate .logo__bar { transform-box: fill-box; transform-origin: center; animation: grow calc(var(--motion-base) * 1.4) var(--ease-out) both; animation-delay: calc(var(--motion-base) * 1.2); }
@keyframes rise { from { transform: scaleY(0); } to { transform: none; } }
@keyframes grow { from { transform: scaleX(0); } to { transform: none; } }
</style>
