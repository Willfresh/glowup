<script setup lang="ts">
/**
 * Carte des salons (CONCEPTION §14). Leaflet n'existe que dans le navigateur :
 * chargé à la demande dans onMounted, jamais au rendu serveur (M5).
 * `mini` : aperçu fixe d'un seul salon (fiche salon).
 */
import 'leaflet/dist/leaflet.css'
import type { Map as LMap, LayerGroup } from 'leaflet'

const props = defineProps<{ salons: any[]; here?: [number, number] | null; mini?: boolean }>()

const el = ref<HTMLDivElement>()
const selected = ref<any | null>(null)
const split = computed(() => splitForMap(props.salons))
const notice = computed(() => hiddenText(split.value.hidden))

let map: LMap | undefined
let layer: LayerGroup | undefined
let L: typeof import('leaflet') | undefined

onMounted(async () => {
  L = (await import('leaflet')).default
  map = L.map(el.value!, {
    zoomControl: !props.mini,
    dragging: !props.mini,
    scrollWheelZoom: false, // le défilement de la page n'est jamais capturé
    doubleClickZoom: !props.mini,
    touchZoom: !props.mini,
    keyboard: !props.mini,
    attributionControl: true,
  })
  map.attributionControl.setPrefix(false)
  L.tileLayer(TILES.url, { attribution: TILES.attribution, maxZoom: TILES.maxZoom }).addTo(map)
  map.on('click', () => { selected.value = null })
  draw()
})
onBeforeUnmount(() => map?.remove())
watch(() => [props.salons, props.here], draw)

function draw() {
  if (!map || !L) return
  layer?.remove()
  layer = L.layerGroup().addTo(map)
  selected.value = null
  const points: [number, number][] = []
  for (const s of split.value.onMap) {
    const p: [number, number] = [s.latitude, s.longitude]
    points.push(p)
    const marker = L.marker(p, {
      icon: L.divIcon({ className: 'map-pin', html: '<span></span>', iconSize: [34, 34] }),
      title: s.name,
      alt: s.name,
      keyboard: !props.mini,
      interactive: !props.mini,
    }).addTo(layer)
    marker.on('click', (e) => {
      L!.DomEvent.stopPropagation(e)
      selected.value = s
    })
  }
  if (props.here) {
    L.marker(props.here, { icon: L.divIcon({ className: 'map-here', iconSize: [18, 18] }), interactive: false, keyboard: false }).addTo(layer)
    points.push(props.here)
  }
  if (points.length > 1) map.fitBounds(points, { padding: [48, 48], maxZoom: ZOOM.street })
  else map.setView(points[0] ?? [6.1319, 1.2228], points.length ? ZOOM.street : ZOOM.city)
}

const place = (s: any) => [s.district, s.city].filter(Boolean).join(', ')
</script>

<template>
  <div class="salon-map" :class="{ 'salon-map--mini': mini }">
    <div ref="el" class="salon-map__canvas" role="region" :aria-label="mini ? 'Plan d\'accès du salon' : 'Carte des salons'" />
    <p v-if="!mini && (notice || !split.onMap.length)" class="salon-map__notice">
      {{ split.onMap.length ? notice : "Aucun salon de cette zone n'a encore placé sa position exacte. Passez en liste pour les voir." }}
    </p>
    <NuxtLink v-if="selected" :to="`/salons/${selected.slug}`" class="salon-map__card">
      <img v-if="selected.cover" :src="selected.cover_thumb ?? selected.cover" alt="" class="salon-map__thumb">
      <span v-else class="salon-map__thumb salon-map__thumb--empty" aria-hidden="true">{{ selected.name.charAt(0) }}</span>
      <span class="salon-map__text">
        <span class="eyebrow">{{ salonTypes[selected.type] ?? selected.type }} · {{ place(selected) }}</span>
        <strong>{{ selected.name }}</strong>
        <span class="muted small">
          <template v-if="selected.rating_count">★ {{ String(selected.rating_avg).replace('.', ',') }} ({{ selected.rating_count }})</template>
          <template v-else>Nouveau</template>
          <template v-if="selected.price_from"> · dès {{ formatMoney(selected.price_from) }}</template>
        </span>
      </span>
      <AppIcon name="chevron" class="salon-map__go" />
    </NuxtLink>
  </div>
</template>

<style scoped>
.salon-map { position: relative; border-radius: var(--radius-lg); overflow: hidden; background: var(--color-surface); isolation: isolate; }
.salon-map__canvas { height: min(68dvh, 640px); }
.salon-map--mini .salon-map__canvas { height: 220px; }
.salon-map__notice { position: absolute; top: var(--space-3); left: 50%; transform: translateX(-50%); z-index: 500; margin: 0; max-width: calc(100% - 2 * var(--space-4));
  background: var(--color-surface); border-radius: var(--radius-pill); padding: var(--space-2) var(--space-4); font-size: var(--step--1); box-shadow: var(--shadow-soft); text-align: center; }
.salon-map__card { position: absolute; left: var(--space-3); right: var(--space-3); bottom: var(--space-6); z-index: 500; max-width: 440px; margin: 0 auto;
  display: flex; align-items: center; gap: var(--space-3); padding: var(--space-3); background: var(--color-surface); border-radius: var(--radius-md);
  box-shadow: var(--shadow-soft); text-decoration: none; color: var(--color-ink); }
.salon-map__thumb { width: 64px; height: 64px; border-radius: var(--radius-sm); object-fit: cover; flex: none; }
.salon-map__thumb--empty { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-2); }
.salon-map__text { display: grid; gap: 2px; flex: 1; min-width: 0; }
.salon-map__text strong { font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-1); }
.salon-map__go { transform: rotate(-90deg); color: var(--color-ink-muted); }
.small { font-size: var(--step--1); }

/* Éléments créés par Leaflet (hors du scope du composant). */
:global(.map-pin) { display: grid; place-items: center; }
:global(.map-pin span) { width: 26px; height: 26px; border-radius: var(--radius-pill); background: var(--color-ink); border: 3px solid var(--color-surface);
  box-shadow: var(--shadow-soft); transition: transform var(--motion-base) var(--ease-out); }
:global(.map-pin:hover span), :global(.map-pin:focus-visible span) { transform: scale(1.2); }
:global(.map-here) { border-radius: var(--radius-pill); background: var(--color-primary); border: 3px solid var(--color-surface); box-shadow: var(--shadow-soft); }
:global(.salon-map .leaflet-control-attribution) { font-size: var(--step--2); background: color-mix(in oklab, var(--color-surface) 85%, transparent); }
</style>
