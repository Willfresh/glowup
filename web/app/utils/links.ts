/**
 * Les notifications portent un lien de l'appli (« /booking/GU… », « /pro/orders/GC… ») :
 * on l'ouvre sur la page équivalente du site. Module pur, testé avec node --test.
 */
export function webLink(link: string | null | undefined, role: string | undefined): string | null {
  if (!link) return null
  const salon = role === 'salon'
  const [, a, b] = link.split('/')
  switch (a) {
    case 'booking': return salon ? '/mon-salon/agenda' : `/rdv/${b}`
    case 'orders': return `/commandes/${b}`
    case 'messages': return salon ? `/mon-salon/messages/${b}` : `/messages/${b}`
    case 'salon': return `/salons/${b}`
    case 'pro': {
      const pro: Record<string, string> = { orders: '/mon-salon/commandes', messages: '/mon-salon/messages', reviews: '/mon-salon/avis', agenda: '/mon-salon/agenda', salon: '/mon-salon' }
      const base = pro[b] ?? '/mon-salon'
      const id = link.split('/')[3]
      return id && (b === 'orders' || b === 'messages') ? `${base}/${id}` : base
    }
    default: return link
  }
}

/**
 * Page de retour après connexion (`?retour=`) : un chemin du site, jamais une autre adresse (audit X8).
 * Refuse « //x », « /\x » (que les navigateurs lisent comme « //x »), les schémas, les caractères de contrôle.
 */
export function safeReturn(value: unknown, fallback = '/mon-compte'): string {
  if (typeof value !== 'string') return fallback
  let decoded = value
  try { decoded = decodeURIComponent(value) } catch { return fallback }
  const backslash = String.fromCharCode(92)
  const second = value.charAt(1)
  const hasControl = [...decoded].some((ch) => ch === backslash || ch.charCodeAt(0) < 32 || ch.charCodeAt(0) === 127)
  const ok = value.startsWith('/') && second !== '/' && second !== backslash && !hasControl
  return ok ? value : fallback
}
