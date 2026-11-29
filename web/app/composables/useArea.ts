/**
 * Zone de recherche partagée par tout le site (CONCEPTION §13).
 * Gardée dans le navigateur seulement ; jamais mise dans l'URL de la page (L1).
 * Illisible ou absente → « Tout le Togo ».
 */
const KEY = 'glowup_area'

export function useArea() {
  const area = useState<Area | null>('area', () => null)
  const ready = useState('area-ready', () => false)

  /** À appeler dans onMounted : la zone n'est connue que côté navigateur. */
  function restore() {
    if (ready.value) return
    try {
      area.value = parseArea(localStorage.getItem(KEY))
    } catch {
      // Stockage bloqué (navigation privée…) : on continue sans.
    }
    ready.value = true
  }

  function choose(next: Area | null) {
    area.value = next
    try {
      if (next) localStorage.setItem(KEY, JSON.stringify(next))
      else localStorage.removeItem(KEY)
    } catch {
      // Stockage bloqué : la zone vaut pour cette visite seulement.
    }
  }

  /** « Autour de moi » : position approximative du navigateur (L1, L2). */
  function locate(): Promise<Area> {
    return new Promise((resolve, reject) => {
      if (!('geolocation' in navigator)) {
        reject(new Error('Votre navigateur ne sait pas vous localiser.'))
        return
      }
      navigator.geolocation.getCurrentPosition(
        (p) => {
          const a = nearArea(p.coords.latitude, p.coords.longitude)
          choose(a)
          resolve(a)
        },
        (e) => reject(new Error(
          e.code === e.PERMISSION_DENIED
            ? "Vous n'avez pas autorisé la localisation."
            : 'Impossible de trouver votre position pour le moment.',
        )),
        { enableHighAccuracy: false, timeout: 12000, maximumAge: 10 * 60 * 1000 },
      )
    })
  }

  return { area, ready, restore, choose, locate }
}

/** Référentiel des villes (toutes, avec leur nombre de salons), villes fournies d'abord. */
export function useCities() {
  const config = useRuntimeConfig()
  return useFetch<{ data: City[] }>('/cities', {
    baseURL: config.public.apiBase,
    query: { all: 1 },
    key: 'cities-all',
    transform: (r) => ({ data: sortCities(r.data) }),
  })
}
