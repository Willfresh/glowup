/**
 * Cartes des salons (CONCEPTION §14). Module pur : testé avec node --test.
 */

/**
 * M2 : tuiles publiques OpenStreetMap par défaut (usage modéré seulement).
 * Avant le lancement, passer à un fournisseur (MapTiler, Stadia…) : changer ces valeurs.
 */
export const TILES = {
  url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  attribution: '© <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">contributeurs OpenStreetMap</a>',
  maxZoom: 19,
}

export const ZOOM = { street: 16, city: 12 }

export interface Placeable {
  latitude?: number | null
  longitude?: number | null
  location_exact?: boolean
}

/** M1 : un salon au centre de sa ville n'a pas sa place sur une carte. */
export function splitForMap<T extends Placeable>(salons: T[]): { onMap: T[]; hidden: number } {
  const onMap = salons.filter((s) => s.location_exact && s.latitude != null && s.longitude != null)
  return { onMap, hidden: salons.length - onMap.length }
}

export function hiddenText(n: number): string | null {
  if (n <= 0) return null
  return n === 1
    ? "1 salon sans position précise n'est pas sur la carte."
    : `${n} salons sans position précise ne sont pas sur la carte.`
}

export function directionsUrl(lat: number, lng: number): string {
  return `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`
}
