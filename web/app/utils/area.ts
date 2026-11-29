/**
 * Zone de recherche du site (CONCEPTION §13) : « autour de moi » ou une ville.
 * Logique pure, testée dans test/area.test.ts.
 */
export type Area =
  | { mode: 'near'; lat: number; lng: number }
  | { mode: 'city'; slug: string; name: string; center?: [number, number] }

export interface City {
  name: string
  slug: string
  region: string
  latitude: number
  longitude: number
  salons_count: number
}

/** L1 : ~1 km de précision, assez pour trier les salons, pas pour situer un domicile. */
export const roundCoord = (v: number) => Math.round(v * 100) / 100

export const nearArea = (lat: number, lng: number): Area => ({ mode: 'near', lat: roundCoord(lat), lng: roundCoord(lng) })

/** Ville sans salon : on cherche autour de son centre (les plus proches, L3). */
export const cityArea = (c: City): Area => ({
  mode: 'city',
  slug: c.slug,
  name: c.name,
  ...(c.salons_count === 0 ? { center: [roundCoord(c.latitude), roundCoord(c.longitude)] as [number, number] } : {}),
})

/** Paramètres d'API pour la zone (jamais mis dans l'URL de la page : L1). */
export function areaQuery(area: Area | null): Record<string, string | number> {
  if (!area) return {}
  if (area.mode === 'near') return { lat: area.lat, lng: area.lng }
  if (area.center) return { lat: area.center[0], lng: area.center[1] }
  return { city: area.slug }
}

export function areaLabel(area: Area | null) {
  if (!area) return 'Tout le Togo'
  return area.mode === 'near' ? 'Autour de moi' : area.name
}

/** Relit une zone sauvegardée ; null si absente ou abîmée. */
export function parseArea(raw: string | null | undefined): Area | null {
  if (!raw) return null
  try {
    const j = JSON.parse(raw)
    if (j?.mode === 'near' && typeof j.lat === 'number' && typeof j.lng === 'number') return nearArea(j.lat, j.lng)
    if (j?.mode === 'city' && typeof j.slug === 'string' && typeof j.name === 'string') {
      const c = Array.isArray(j.center) && j.center.length === 2 && j.center.every((n: unknown) => typeof n === 'number')
      return { mode: 'city', slug: j.slug, name: j.name, ...(c ? { center: [j.center[0], j.center[1]] as [number, number] } : {}) }
    }
  } catch { /* zone illisible : on repart de zéro */ }
  return null
}

/** « Kpalimé » ≈ « kpalime » pour filtrer la liste des villes. */
export const fold = (s: string) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()

/** Villes avec salons d'abord (les plus fournies), puis les autres par ordre alphabétique. */
export function sortCities(cities: City[]) {
  return [...cities].sort((a, b) => (b.salons_count - a.salons_count) || a.name.localeCompare(b.name, 'fr'))
}
