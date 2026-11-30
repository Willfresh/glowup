/** Espace salon du site : compte salon connecté uniquement (sinon connexion, puis retour ici). */
export default defineNuxtRouteMiddleware(async (to) => {
  if (import.meta.server) return
  const { user, loaded, refresh } = useSession()
  if (!loaded.value) await refresh()
  if (!user.value) return navigateTo({ path: '/connexion', query: { retour: to.fullPath } })
  // Une cliente n'a pas d'espace salon : elle retourne à son compte.
  if (user.value.role !== 'salon') return navigateTo('/mon-compte')
})
