/** Catégories du site public (alignées sur la base : slugs identiques). Les villes viennent de l'API. */
export const categories = [
  { slug: 'tresses', name: 'Tresses', plural: 'tresses', blurb: 'Box braids, nattes collées, vanilles : les mains qui savent tresser.' },
  { slug: 'coiffure', name: 'Coupe & coiffure', plural: 'coiffeuses', blurb: 'Brushing, défrisage, coiffures de cérémonie.' },
  { slug: 'barbier', name: 'Barbier', plural: 'barbiers', blurb: 'Dégradés nets, taille de barbe, coupe homme.' },
  { slug: 'ongles', name: 'Ongles', plural: 'onglerie', blurb: 'Gel, semi-permanent, nail art.' },
  { slug: 'soins-visage', name: 'Soins visage', plural: 'soins visage', blurb: 'Hydratation, éclat, gommage.' },
  { slug: 'maquillage', name: 'Maquillage', plural: 'maquilleuses', blurb: 'Jour, soirée, mariage.' },
  { slug: 'spa', name: 'Massage & spa', plural: 'spas', blurb: 'Massages relaxants, pierres chaudes, soins du corps.' },
] as const

export const categoryImage = (slug: string) => `/images/categories/${slug}.webp`

/**
 * « tresses-lome » → { category, city } ; null si la combinaison n'existe pas.
 * Les villes viennent du référentiel en base (CONCEPTION §13, L7).
 */
export function parseLanding(slug: string, cities: readonly { slug: string; name: string }[]) {
  for (const c of categories) {
    if (!slug.startsWith(`${c.slug}-`)) continue
    const city = cities.find((v) => slug === `${c.slug}-${v.slug}`)
    if (city) return { category: c, city }
  }
  return null
}

/** Photos d'inspiration (même sélection que l'app) avec leur catégorie. */
export const inspirations = [
  { src: '/images/inspiration/01.webp', category: 'tresses', label: 'Box braids', ratio: 0.67 },
  { src: '/images/inspiration/02.webp', category: 'coiffure', label: 'Afro naturel', ratio: 0.67 },
  { src: '/images/inspiration/03.webp', category: 'maquillage', label: 'Teint lumineux', ratio: 0.67 },
  { src: '/images/inspiration/04.webp', category: 'barbier', label: 'Dégradé net', ratio: 0.75 },
  { src: '/images/inspiration/05.webp', category: 'soins-visage', label: 'Peau sublimée', ratio: 0.71 },
  { src: '/images/inspiration/06.webp', category: 'tresses', label: 'Tresses dorées', ratio: 0.67 },
  { src: '/images/inspiration/07.webp', category: 'coiffure', label: 'Mise en beauté', ratio: 1.25 },
  { src: '/images/inspiration/08.webp', category: 'spa', label: 'Pierres chaudes', ratio: 1.5 },
  { src: '/images/inspiration/09.webp', category: 'maquillage', label: 'Regard intense', ratio: 0.68 },
  { src: '/images/inspiration/10.webp', category: 'tresses', label: 'Tresses et sourire', ratio: 0.8 },
  { src: '/images/inspiration/11.webp', category: 'ongles', label: 'Vernis soigné', ratio: 0.67 },
  { src: '/images/inspiration/12.webp', category: 'soins-visage', label: 'Rituel douceur', ratio: 1.5 },
  { src: '/images/inspiration/13.webp', category: 'barbier', label: 'Au barbershop', ratio: 0.71 },
  { src: '/images/inspiration/14.webp', category: 'maquillage', label: 'Palette nude', ratio: 1.5 },
]
