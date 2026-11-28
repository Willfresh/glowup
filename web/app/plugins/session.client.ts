// Restaure la session du client au chargement du site public.
export default defineNuxtPlugin(async () => {
  if (useRoute().path.startsWith('/admin')) return
  await useSession().refresh()
})
