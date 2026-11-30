/** Messages non lus (pastille de l'en-tête) : ceux de la cliente, ou ceux du salon pour un compte salon. */
export function useUnread() {
  const count = useState('unread-messages', () => 0)
  const { user } = useSession()
  async function load() {
    if (!user.value) {
      count.value = 0
      return
    }
    const path = user.value.role === 'salon' ? '/pro/conversations/unread-count' : '/conversations/unread-count'
    try {
      count.value = (await api<{ data: { count: number } }>(path)).data.count
    } catch {
      // Facultatif (salon pas encore créé, réseau) : on garde la dernière valeur.
    }
  }
  return { count, load }
}

/** Notifications non lues (pastille de l'en-tête). */
export function useNotificationCount() {
  const count = useState('unread-notifications', () => 0)
  const { user } = useSession()
  async function load() {
    if (!user.value) {
      count.value = 0
      return
    }
    try {
      count.value = (await api<{ meta: { unread: number } }>('/me/notifications')).meta.unread
    } catch {
      // Facultatif : on garde la dernière valeur.
    }
  }
  return { count, load }
}
