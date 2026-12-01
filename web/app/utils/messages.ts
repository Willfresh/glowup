/** Messagerie (CONCEPTION §16 et §20) : fonctions pures, testées avec node --test. */

export interface ChatCard { id: number; name: string; price: number; duration_min?: number; image?: string | null; photo?: string | null; in_stock?: boolean }

export interface ChatMessage {
  id: number
  body: string | null
  mine: boolean
  created_at: string
  kind?: 'text' | 'photo' | 'service' | 'product' | 'slot' | 'auto'
  photo?: string | null
  photo_thumb?: string | null
  read?: boolean
  booking?: string | null
  service?: ChatCard | null
  product?: ChatCard | null
  slot?: { service_id: number; starts_at: string } | null
  hidden?: boolean
  reported?: boolean
}

/** Lien « Écrire sur WhatsApp » : numéro international sans « + », texte prérempli. */
export function whatsappUrl(phone: string | null | undefined, text: string): string | null {
  const digits = (phone ?? '').replace(/\D/g, '')
  if (digits.length < 8) return null
  return `https://wa.me/${digits}?text=${encodeURIComponent(text)}`
}

/** Ajoute les nouveaux messages (actualisation toutes les 5 s) sans doublon, dans l'ordre. */
export function mergeMessages(current: ChatMessage[], incoming: ChatMessage[]): ChatMessage[] {
  const known = new Set(current.map((m) => m.id))
  return [...current, ...incoming.filter((m) => !known.has(m.id))].sort((a, b) => a.id - b.id)
}

/** ✓✓ : mes messages jusqu'au « lu jusqu'à » de l'autre côté. */
export function applyRead(messages: ChatMessage[], otherReadId: number): ChatMessage[] {
  return messages.map((m) => (m.mine ? { ...m, read: m.id <= otherReadId } : m))
}

const dayKey = (d: Date) => `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`

/** Séparateur : « Aujourd'hui », « Hier », sinon « lundi 7 décembre ». */
export function dayLabel(iso: string, now: Date = new Date()): string {
  const d = new Date(iso)
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate())
  const day = new Date(d.getFullYear(), d.getMonth(), d.getDate())
  const diff = Math.round((today.getTime() - day.getTime()) / 86_400_000)
  if (diff === 0) return "Aujourd'hui"
  if (diff === 1) return 'Hier'
  return new Intl.DateTimeFormat('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', ...(d.getFullYear() !== now.getFullYear() ? { year: 'numeric' } : {}) }).format(d)
}

/** Faut-il un séparateur de jour avant le message [i] ? */
export function startsNewDay(messages: ChatMessage[], i: number): boolean {
  return i === 0 || dayKey(new Date(messages[i - 1]!.created_at)) !== dayKey(new Date(messages[i]!.created_at))
}

/** Minuscules sans accents (« Élégance » → « elegance »). */
export function foldText(s: string): string {
  return s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()
}

/** Recherche dans les conversations : nom (salon ou cliente) ou dernier message. */
export function searchConversations<T extends { salon?: { name: string } | null; client?: { name: string } | null; last_message?: { body?: string | null } | null }>(items: T[], query: string): T[] {
  const q = foldText(query.trim())
  if (!q) return items
  return items.filter((c) => foldText(c.salon?.name ?? c.client?.name ?? '').includes(q) || foldText(c.last_message?.body ?? '').includes(q))
}

/** « Répond en général en moins d'une heure » (§20) ; null s'il n'y a pas assez de réponses. */
export function responseTimeLabel(minutes: number | null | undefined): string | null {
  if (minutes == null) return null
  if (minutes <= 15) return 'Répond en général en quelques minutes'
  if (minutes < 60) return "Répond en général en moins d'une heure"
  if (minutes < 180) return 'Répond en général en 1 à 3 heures'
  if (minutes < 24 * 60) return 'Répond en général dans la journée'
  return 'Répond en général en quelques jours'
}

/** Durée lisible : « 45 min », « 1 h 30 ». */
export function durationText(min: number): string {
  const h = Math.floor(min / 60)
  const m = min % 60
  if (!h) return `${m} min`
  return m ? `${h} h ${String(m).padStart(2, '0')}` : `${h} h`
}

/** Intervalle d'actualisation d'une conversation ouverte (pas de temps réel au MVP). */
export const CHAT_POLL_MS = 5000
