/** Messagerie (CONCEPTION §16) : fonctions pures, testées avec node --test. */

export interface ChatMessage { id: number; body: string; mine: boolean; booking?: string | null; created_at: string }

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

/** Intervalle d'actualisation d'une conversation ouverte (pas de temps réel au MVP). */
export const CHAT_POLL_MS = 5000
