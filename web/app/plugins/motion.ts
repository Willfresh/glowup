/**
 * Motion design du site (CONCEPTION §8) :
 * - v-reveal : entrée à l'écran (« up » par défaut, « clip » pour une image, « lines » pour un titre) ;
 * - v-magnetic : le bouton suit légèrement la souris ;
 * - v-tilt : la carte s'incline sous la souris ;
 * - défilement doux (Lenis) sur ordinateur, synchronisé avec GSAP ScrollTrigger.
 * Tout est coupé si « réduire les animations » ; tilt, aimant et défilement doux seulement à la souris.
 */
import type { Directive } from 'vue'

const reduced = () => typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches
const finePointer = () => typeof window !== 'undefined' && window.matchMedia('(hover: hover) and (pointer: fine)').matches

let observer: IntersectionObserver | null = null
function revealObserver() {
  observer ??= new IntersectionObserver((entries) => {
    for (const e of entries) {
      if (!e.isIntersecting) continue
      e.target.classList.add('rv-in')
      observer!.unobserve(e.target)
    }
  }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 })
  return observer
}

/**
 * `v-reveal`, `v-reveal="'clip'"`, `v-reveal="'lines'"` ; délai : style `--rv-i`.
 * « lines » : le titre contient des <span class="rv-line"><span>…</span></span> écrits dans
 * la page (pas de découpe automatique : Vue garde la main sur le texte).
 */
const reveal: Directive<HTMLElement, string | undefined> = {
  mounted(el, binding) {
    if (reduced()) return
    // Déjà visible au chargement : on ne le cache pas (pas de clignotement après le rendu serveur).
    if (el.getBoundingClientRect().top < window.innerHeight * 0.92) return
    el.classList.add('rv')
    if (binding.value) el.classList.add(`rv--${binding.value}`)
    revealObserver().observe(el)
  },
  unmounted(el) {
    observer?.unobserve(el)
  },
}

const magnetic: Directive<HTMLElement, number | undefined> = {
  mounted(el, binding) {
    if (reduced() || !finePointer()) return
    const strength = binding.value ?? 0.28
    el.style.transition = 'transform var(--motion-base) var(--ease-out)'
    const move = (e: PointerEvent) => {
      const r = el.getBoundingClientRect()
      el.style.transform = `translate(${(e.clientX - r.left - r.width / 2) * strength}px, ${(e.clientY - r.top - r.height / 2) * strength}px)`
    }
    const leave = () => { el.style.transform = '' }
    el.addEventListener('pointermove', move)
    el.addEventListener('pointerleave', leave)
  },
}

const tilt: Directive<HTMLElement, number | undefined> = {
  mounted(el, binding) {
    if (reduced() || !finePointer()) return
    const max = binding.value ?? 5
    el.classList.add('tilt')
    el.addEventListener('pointermove', (e) => {
      const r = el.getBoundingClientRect()
      el.style.setProperty('--tilt-y', `${((e.clientX - r.left) / r.width - 0.5) * 2 * max}deg`)
      el.style.setProperty('--tilt-x', `${-((e.clientY - r.top) / r.height - 0.5) * 2 * max}deg`)
    })
    el.addEventListener('pointerleave', () => {
      el.style.setProperty('--tilt-x', '0deg')
      el.style.setProperty('--tilt-y', '0deg')
    })
  },
}

export default defineNuxtPlugin(async (nuxtApp) => {
  nuxtApp.vueApp.directive('reveal', reveal)
  nuxtApp.vueApp.directive('magnetic', magnetic)
  nuxtApp.vueApp.directive('tilt', tilt)

  if (import.meta.server || reduced() || !finePointer()) return
  // Défilement doux : ordinateur uniquement (sur téléphone, le défilement natif est meilleur).
  const [{ default: Lenis }, { gsap }, { ScrollTrigger }] = await Promise.all([import('lenis'), import('gsap'), import('gsap/ScrollTrigger')])
  gsap.registerPlugin(ScrollTrigger)
  const lenis = new Lenis({
    lerp: 0.11,
    allowNestedScroll: true,
    // Fenêtres, cartes et listes internes gardent leur défilement propre.
    prevent: (node) => !!node.closest('dialog, .leaflet-container, [data-lenis-prevent]'),
  })
  lenis.on('scroll', ScrollTrigger.update)
  gsap.ticker.add((time) => lenis.raf(time * 1000))
  gsap.ticker.lagSmoothing(0)
  // Après un changement de page, les hauteurs changent : on remesure.
  nuxtApp.hook('page:finish', () => {
    lenis.resize()
    ScrollTrigger.refresh()
  })
})
