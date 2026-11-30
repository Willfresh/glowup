/** Erreur d'API lisible : message principal + erreurs par champ (format Laravel). */
export class ApiError extends Error {
  constructor(message: string, public status?: number, public fields: Record<string, string> = {}) {
    super(message)
  }
}

/** Jeton Sanctum de l'admin, gardé dans un cookie de session (navigateur). */
export const useAdminToken = () =>
  useCookie<string | null>('glowup_admin', { sameSite: 'strict', secure: !import.meta.dev, maxAge: 60 * 60 * 12 })

/** Jeton Sanctum du client (site public), 30 jours. */
export const useClientToken = () =>
  useCookie<string | null>('glowup_session', { sameSite: 'lax', secure: !import.meta.dev, maxAge: 60 * 60 * 24 * 30 })

/** Appel à l'API Laravel avec le jeton ; 401 → retour à la connexion. */
export async function api<T = any>(path: string, opts: { method?: string; body?: unknown; query?: Record<string, unknown> } = {}): Promise<T> {
  const config = useRuntimeConfig()
  // L'admin et le site public ont chacun leur session.
  const isAdmin = useRoute().path.startsWith('/admin')
  const token = isAdmin ? useAdminToken() : useClientToken()
  // Jeton utilisé par CETTE requête : une réponse tardive d'une ancienne session
  // ne doit pas effacer la nouvelle (connexion entre-temps).
  const sent = token.value
  try {
    return await $fetch<T>(path, {
      baseURL: config.public.apiBase,
      method: (opts.method ?? 'GET') as any,
      body: opts.body as any,
      query: opts.query,
      headers: { Accept: 'application/json', ...(sent ? { Authorization: `Bearer ${sent}` } : {}) },
    })
  } catch (e: any) {
    const status: number | undefined = e?.response?.status
    const data = e?.data ?? {}
    if (status === 401 && sent && token.value === sent) {
      token.value = null
      if (isAdmin) await navigateTo('/admin/connexion')
    }
    const fields: Record<string, string> = {}
    for (const [k, v] of Object.entries(data.errors ?? {})) fields[k] = Array.isArray(v) ? String(v[0]) : String(v)
    const message = Object.values(fields)[0]
      ?? (typeof data.message === 'string' && data.message ? data.message : status ? `Erreur ${status}.` : 'Serveur injoignable. Vérifiez la connexion.')
    throw new ApiError(message, status, fields)
  }
}
