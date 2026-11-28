/** Pages du compte client : connexion requise (sinon retour à la connexion, puis ici). */
export default defineNuxtRouteMiddleware(async (to) => {
  if (import.meta.server) return
  const { user, loaded, refresh } = useSession()
  if (!loaded.value) await refresh()
  if (!user.value) return navigateTo({ path: '/connexion', query: { retour: to.fullPath } })
})
