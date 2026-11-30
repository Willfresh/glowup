/** Messages non lus de la cliente (pastille de l'en-tête), partagés par toutes les pages. */
export function useUnread() {
  const count = useState('unread-messages', () => 0)
  const { user } = useSession()
  async function load() {
    if (!user.value) {
      count.value = 0
      return
    }
    try {
      count.value = (await api<{ data: { count: number } }>('/conversations/unread-count')).data.count
    } catch {
      // Facultatif : on garde la dernière valeur.
    }
  }
  return { count, load }
}
