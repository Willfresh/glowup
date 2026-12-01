/** Session du client sur le site public (même API et mêmes comptes que l'app). */
export interface ClientUser {
  id: number
  name: string
  email?: string | null
  phone?: string | null
  role: string
  photo?: string | null
  photo_thumb?: string | null
  /** Profil haut de gamme (CONCEPTION §20). */
  notification_prefs?: Record<string, boolean>
  beauty_profile?: Record<string, string>
  share_beauty_profile?: boolean
  payment_provider?: 'tmoney' | 'flooz' | null
  payment_phone?: string | null
}

export const useSession = () => {
  const token = useClientToken()
  const user = useState<ClientUser | null>('client-user', () => null)
  const loaded = useState<boolean>('client-user-loaded', () => false)

  async function refresh() {
    if (!token.value) {
      user.value = null
      loaded.value = true
      return null
    }
    try {
      user.value = (await api<{ data: ClientUser }>('/me')).data
    } catch {
      user.value = null
    }
    loaded.value = true
    return user.value
  }

  async function authenticate(path: string, body: Record<string, unknown>) {
    const res = await api<{ data: { token: string; user: ClientUser } }>(path, { method: 'POST', body: { ...body, device_name: 'web' } })
    token.value = res.data.token
    user.value = res.data.user
    loaded.value = true
    return res.data.user
  }

  const login = (login: string, password: string) => authenticate('/auth/login', { login: login.trim(), password })
  const register = (data: { name: string; phone: string; email?: string; password: string; pro?: boolean }) =>
    authenticate('/auth/register', {
      name: data.name.trim(),
      phone: data.phone.trim(),
      email: data.email?.trim() || undefined,
      password: data.password,
      account_type: data.pro ? 'salon' : 'client',
    })

  async function logout() {
    try {
      await api('/auth/logout', { method: 'POST' })
    } catch {}
    token.value = null
    user.value = null
  }

  return { user, loaded, isLoggedIn: computed(() => !!user.value), refresh, login, register, logout }
}
