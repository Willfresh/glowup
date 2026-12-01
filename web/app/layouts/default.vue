<script setup lang="ts">
/** Mise en page du site public : en-tête qui se pose au défilement, pied de page éditorial. */
const route = useRoute()
const { user } = useSession()
const scrolled = ref(false)
const menuOpen = ref(false)

/** Sur l'accueil, l'en-tête est transparent au-dessus du hero. */
const overHero = computed(() => route.path === '/' && !scrolled.value && !menuOpen.value)

/** L'en-tête s'efface quand on descend (plus de place pour le contenu), revient dès qu'on remonte. */
const hidden = ref(false)
let lastY = 0
function onScroll() {
  const y = window.scrollY
  scrolled.value = y > 24
  if (Math.abs(y - lastY) > 6) {
    hidden.value = y > lastY && y > 320 && !menuOpen.value
    lastY = y
  }
}
onMounted(() => {
  onScroll()
  window.addEventListener('scroll', onScroll, { passive: true })
})
onBeforeUnmount(() => window.removeEventListener('scroll', onScroll))
watch(() => route.fullPath, () => { menuOpen.value = false })

const year = new Date().getFullYear()

/** Messages non lus (pastille), relus à chaque changement de page et toutes les 60 s. */
const { count: unread, load: loadUnread } = useUnread()
const { count: alerts, load: loadAlerts } = useNotificationCount()
const loadBadges = () => { loadUnread(); loadAlerts() }
let unreadTimer: ReturnType<typeof setInterval> | undefined
onMounted(() => { loadBadges(); unreadTimer = setInterval(loadBadges, 60_000) })
onBeforeUnmount(() => clearInterval(unreadTimer))
watch([() => route.fullPath, user], loadBadges)

/** Pied de page : les villes qui ont des salons (référentiel en base, CONCEPTION §13). */
const { data: cities } = await useCities()
const footerCities = computed(() => (cities.value?.data ?? []).filter((c) => c.salons_count > 0).slice(0, 8))
</script>

<template>
  <div class="site">
    <a href="#contenu" class="skip">Aller au contenu</a>
    <header class="header" :class="{ 'header--solid': !overHero, 'header--hidden': hidden }">
      <div class="header__inner">
        <NuxtLink to="/" class="lockup" aria-label="GlowUp, accueil">
          <AppLogo :size="30" />
          <span>GlowUp</span>
        </NuxtLink>
        <nav class="nav" :class="{ 'nav--open': menuOpen }" aria-label="Navigation principale">
          <NuxtLink to="/salons">Trouver un salon</NuxtLink>
          <NuxtLink to="/articles">Boutiques</NuxtLink>
          <!-- La session n'est connue que dans le navigateur : pas d'écart au rendu serveur. -->
          <ClientOnly>
            <NuxtLink v-if="!user" to="/pros">Vous avez un salon ?</NuxtLink>
            <NuxtLink v-if="user?.role === 'salon'" to="/mon-salon">Mon salon</NuxtLink>
            <NuxtLink v-if="user" :to="user.role === 'salon' ? '/mon-salon/messages' : '/messages'">Messages<span v-if="unread" class="nav__badge num">{{ unread }}</span></NuxtLink>
            <NuxtLink v-if="user" to="/notifications">Notifications<span v-if="alerts" class="nav__badge num">{{ alerts }}</span></NuxtLink>
            <NuxtLink v-if="user" to="/mon-compte">Mon compte</NuxtLink>
            <NuxtLink v-else to="/connexion">Se connecter</NuxtLink>
            <template #fallback>
              <NuxtLink to="/pros">Vous avez un salon ?</NuxtLink>
              <NuxtLink to="/connexion">Se connecter</NuxtLink>
            </template>
          </ClientOnly>
        </nav>
        <NuxtLink to="/salons" class="btn header__cta">Réserver</NuxtLink>
        <button class="burger" :aria-expanded="menuOpen" aria-label="Menu" @click="menuOpen = !menuOpen">
          <span /><span />
        </button>
      </div>
    </header>

    <main id="contenu">
      <slot />
    </main>
    <AppToast />

    <footer class="footer">
      <div class="footer__inner">
        <div class="footer__brand">
          <NuxtLink to="/" class="lockup lockup--light"><AppLogo :size="36" /><span>GlowUp</span></NuxtLink>
          <p>Les salons de coiffure, barbiers et instituts partout au Togo, réservés et payés en mobile money.</p>
        </div>
        <div class="footer__col">
          <h2 class="eyebrow">Par ville</h2>
          <NuxtLink v-for="c in footerCities" :key="c.slug" :to="{ path: '/salons', query: { ville: c.slug } }">{{ c.name }}</NuxtLink>
        </div>
        <div class="footer__col">
          <h2 class="eyebrow">GlowUp</h2>
          <NuxtLink to="/salons">Tous les salons</NuxtLink>
          <NuxtLink to="/pros">Inscrire mon salon</NuxtLink>
          <NuxtLink to="/connexion">Mon compte</NuxtLink>
        </div>
        <div class="footer__col">
          <h2 class="eyebrow">Informations</h2>
          <NuxtLink to="/cgu">Conditions d'utilisation</NuxtLink>
          <NuxtLink to="/confidentialite">Confidentialité</NuxtLink>
          <NuxtLink to="/mentions-legales">Mentions légales</NuxtLink>
          <NuxtLink to="/supprimer-mon-compte">Supprimer mon compte</NuxtLink>
        </div>
      </div>
      <p class="footer__legal">© {{ year }} GlowUp · Lomé, Togo</p>
    </footer>
  </div>
</template>

<style scoped>
/* Rien ne dépasse sur les côtés (halos, décors) : sur téléphone la page garde la largeur de l'écran. */
.site { overflow-x: clip; }
.skip { position: absolute; left: -999px; top: 0; }
.skip:focus { left: var(--space-4); top: var(--space-4); z-index: 100; background: var(--color-surface); padding: var(--space-2) var(--space-4); border-radius: var(--radius-pill); }

.header { position: fixed; inset: 0 0 auto; z-index: 40; transition: background var(--motion-base) var(--ease-out), box-shadow var(--motion-base) var(--ease-out), transform calc(var(--motion-base) * 1.2) var(--ease-out); }
.header--hidden { transform: translateY(-100%); }
.header:focus-within { transform: none; }
.header--solid { background: color-mix(in oklab, var(--color-bg) 92%, transparent); backdrop-filter: blur(12px); box-shadow: 0 1px 0 var(--color-line); }
.header__inner { max-width: var(--container); margin: 0 auto; padding: var(--space-4) var(--gutter); display: flex; align-items: center; gap: var(--space-8); }
.lockup { display: flex; align-items: center; gap: var(--space-2); text-decoration: none; font-family: var(--font-display); font-weight: var(--display-weight); font-size: var(--step-2); line-height: 1; }
.lockup--light { color: var(--color-on-ink); }
.nav { display: flex; gap: var(--space-6); margin-left: auto; }
.nav a { text-decoration: none; font-size: var(--step--1); font-weight: 500; position: relative; }
.nav a::after { content: ""; position: absolute; left: 0; right: 0; bottom: -6px; height: 2px; border-radius: var(--radius-pill); background: var(--color-decor);
  transform: scaleX(0); transform-origin: left; transition: transform var(--motion-base) var(--ease-out); }
.nav a:hover::after, .nav a.router-link-active::after { transform: scaleX(1); }
.header__cta { min-height: 40px; }
.nav__badge { display: inline-grid; place-items: center; min-width: 18px; height: 18px; padding: 0 5px; margin-left: 6px; border-radius: var(--radius-pill);
  background: var(--color-ink); color: var(--color-on-ink); font-size: var(--step--2); vertical-align: middle; }
.burger { display: none; width: 44px; height: 44px; border: 0; background: var(--color-surface); border-radius: var(--radius-pill); cursor: pointer; flex-direction: column; justify-content: center; align-items: center; gap: 6px; }
.burger span { display: block; width: 18px; height: 2px; background: var(--color-ink); border-radius: var(--radius-pill); }

.footer { background: var(--color-ink); color: var(--color-on-ink); margin-top: var(--space-24); }
.footer__inner { max-width: var(--container); margin: 0 auto; padding: var(--space-16) var(--gutter) var(--space-8); display: grid; grid-template-columns: 1.4fr 1fr 1fr 1fr; gap: var(--space-12); }
.footer__brand p { color: color-mix(in oklab, var(--color-on-ink) 70%, transparent); max-width: 36ch; margin-top: var(--space-4); }
.footer__col { display: grid; gap: var(--space-3); align-content: start; }
.footer__col .eyebrow { color: color-mix(in oklab, var(--color-on-ink) 60%, transparent); margin: 0 0 var(--space-2); font-family: var(--font-body); font-weight: 500; }
.footer__col a { text-decoration: none; color: var(--color-on-ink); }
.footer__col a:hover { color: var(--color-decor-soft); }
.footer__legal { max-width: var(--container); margin: 0 auto; padding: var(--space-6) var(--gutter); border-top: 1px solid color-mix(in oklab, var(--color-on-ink) 12%, transparent); font-size: var(--step--1); color: color-mix(in oklab, var(--color-on-ink) 55%, transparent); }

@media (max-width: 900px) {
  .header__inner { gap: var(--space-3); }
  .header__cta { margin-left: auto; }
  .burger { display: flex; }
  .nav { position: absolute; top: 100%; left: 0; right: 0; flex-direction: column; gap: 0; background: var(--color-bg); padding: var(--space-2) var(--gutter) var(--space-6);
    box-shadow: 0 1px 0 var(--color-line); display: none; }
  .nav--open { display: flex; }
  .nav a { padding: var(--space-4) 0; font-size: var(--step-1); border-bottom: 1px solid var(--color-line); }
  .nav a::after { display: none; }
  .footer { margin-top: var(--space-16); }
  .footer__inner { grid-template-columns: 1fr 1fr; gap: var(--space-8) var(--space-6); padding-top: var(--space-12); }
  .footer__brand { grid-column: 1 / -1; }
}
</style>
