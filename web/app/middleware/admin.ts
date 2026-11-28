/** Pages admin : connexion requise (le rôle est revérifié par l'API à chaque appel). */
export default defineNuxtRouteMiddleware((to) => {
  if (to.path === '/admin/connexion') return
  if (!useAdminToken().value) return navigateTo('/admin/connexion')
})
