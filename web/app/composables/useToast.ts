/** Toast en haut d'écran (même grammaire que l'app mobile). */
export const useToast = () => {
  const toast = useState<{ text: string; tone: 'ok' | 'error'; id: number } | null>('toast', () => null)
  const show = (text: string, tone: 'ok' | 'error' = 'ok') => {
    const id = Date.now()
    toast.value = { text, tone, id }
    setTimeout(() => { if (toast.value?.id === id) toast.value = null }, 3200)
  }
  return { toast, show, error: (t: string) => show(t, 'error') }
}

/** Compteur incrémenté après chaque action admin, pour rafraîchir les badges du menu. */
export const useAdminChanged = () => useState<number>('admin-changed', () => 0)
export const notifyAdminChanged = () => { useAdminChanged().value++ }
