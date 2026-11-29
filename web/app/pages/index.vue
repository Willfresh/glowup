<script setup lang="ts">
import { gsap } from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'
import { duration, ease, stagger } from '~/design/motion'

const config = useRuntimeConfig()
const router = useRouter()

useSeoMeta({
  title: 'GlowUp · Réservez coiffure, tresses, barbier et soins au Togo',
  description: 'Trouvez un salon vérifié près de chez vous au Togo, choisissez votre créneau et payez en T-Money ou Flooz. Tresses, coupe, barbier, ongles, soins du visage.',
  ogTitle: 'GlowUp · Votre prochain glow-up, réservé en 2 minutes',
  ogDescription: 'Salons de coiffure, barbiers et instituts vérifiés partout au Togo. Paiement T-Money et Flooz.',
  ogImage: '/images/inspiration/01.webp',
})

// Zone choisie (navigateur) : « autour de moi » ou une ville (CONCEPTION §13).
const { area, restore } = useArea()
const picker = ref()
const { data: cities } = await useCities()
const { data: salons } = await useFetch<{ data: any[] }>('/salons', {
  baseURL: config.public.apiBase,
  query: computed(() => areaQuery(area.value)),
})
const featured = computed(() => (salons.value?.data ?? []).slice(0, 6))
const served = computed(() => (cities.value?.data ?? []).filter((c) => c.salons_count > 0))
const salonCount = computed(() => served.value.reduce((n, c) => n + c.salons_count, 0))
const featuredTitle = computed(() => {
  const a = area.value
  if (!a) return { eyebrow: 'À la une', lead: 'Les salons', em: 'les mieux notés' }
  if (a.mode === 'near') return { eyebrow: 'Autour de vous', lead: 'Les salons', em: 'les plus proches' }
  return a.center
    ? { eyebrow: `Près de ${a.name}`, lead: 'Les salons', em: 'les plus proches' }
    : { eyebrow: a.name, lead: 'Les mieux notés', em: `à ${a.name}` }
})

// Recherche du hero : prestation + quartier → page de résultats.
const what = ref('')
const where = ref('')
function search() {
  router.push({ path: '/salons', query: { categorie: what.value || undefined, q: where.value.trim() || undefined } })
}

// Mur de photos du hero : trois colonnes qui défilent doucement (vitesses différentes).
const wall = [
  [inspirations[0], inspirations[3], inspirations[6], inspirations[9], inspirations[12]],
  [inspirations[1], inspirations[4], inspirations[7], inspirations[10], inspirations[13]],
  [inspirations[2], inspirations[5], inspirations[8], inspirations[11], inspirations[0]],
]

// Le peigne-soleil fait de photos : hauteurs des dents du logo (repère 100).
const teeth = [40, 30, 24, 20, 24, 30, 40].map((top, i) => ({
  h: (60 - top) / 40, // 0.5 … 1
  img: inspirations[[0, 3, 6, 1, 9, 12, 2][i]].src,
}))

// Comment ça marche : l'écran du téléphone suit l'étape lue.
const steps = [
  { title: 'Choisissez votre créneau', text: 'Prestation, jour, heure : seuls les créneaux vraiment libres sont proposés. Le salon ne peut pas être réservé deux fois.', img: '/images/app/creneaux-clair.webp' },
  { title: 'Payez en mobile money', text: 'T-Money ou Flooz, validés sur votre téléphone. Le créneau est gardé 15 minutes le temps de payer.', img: '/images/app/paiement-clair.webp' },
  { title: 'Venez, on vous attend', text: 'Confirmation immédiate avec votre référence. Empêchement ? Annulation gratuite jusqu\'à 24 h avant.', img: '/images/app/reservation-confirmee.webp' },
]
const activeStep = ref(0)

const lever = ref<HTMLElement>()
let ctx: gsap.Context | undefined
let observer: IntersectionObserver | undefined

onMounted(() => {
  restore()
  // Étapes : l'étape la plus visible pilote l'écran.
  observer = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) activeStep.value = Number((e.target as HTMLElement).dataset.step)
  }, { rootMargin: '-45% 0px -45% 0px' })
  document.querySelectorAll('[data-step]').forEach((el) => observer!.observe(el))

  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
  gsap.registerPlugin(ScrollTrigger)
  ctx = gsap.context(() => {
    // Entrée du hero
    gsap.from('.hero__text > *', { y: 28, opacity: 0, duration: duration.page, ease: ease.out, stagger })

    // Le moment spectaculaire : la section est épinglée, les dents-photos montent
    // du centre vers les bords, puis la tête du peigne et l'horizon apparaissent.
    const tl = gsap.timeline({
      scrollTrigger: { trigger: lever.value, start: 'top top', end: '+=140%', scrub: 0.6, pin: true },
    })
    tl.from('.tooth', { scaleY: 0, transformOrigin: 'bottom', duration: duration.scene, ease: ease.out, stagger: { each: stagger * 2, from: 'center' } })
      .from('.comb-head', { scaleX: 0, duration: duration.enter, ease: ease.out }, '<0.2')
      .from('.comb-horizon', { scaleX: 0, duration: duration.enter, ease: ease.out }, '>-0.3')
      .from('.lever__line', { y: 30, opacity: 0, duration: duration.enter, stagger: stagger * 3 }, '>-0.4')

    // Révélations discrètes ailleurs (une seule fois)
    gsap.utils.toArray<HTMLElement>('[data-reveal]').forEach((el) => {
      gsap.from(el, { y: 32, opacity: 0, duration: duration.enter, ease: ease.out, scrollTrigger: { trigger: el, start: 'top 85%' } })
    })
  })
})
onBeforeUnmount(() => {
  ctx?.revert()
  observer?.disconnect()
})
</script>

<template>
  <div>
    <!-- 1. Hero : titre, recherche, mur de photos -->
    <section class="hero">
      <div class="hero__text">
        <span class="eyebrow">{{ served.length > 1 ? `${served.length} villes` : 'Togo' }} · Salons vérifiés</span>
        <h1>Votre prochain <em>glow-up</em>, réservé en 2&nbsp;minutes.</h1>
        <p class="hero__lead">Tresses, coupe, barbier, ongles, soins : trouvez un salon près de chez vous, choisissez l'heure, payez en T-Money ou Flooz.</p>
        <form class="search" role="search" @submit.prevent="search">
          <label class="search__field">
            <span class="search__label">Prestation</span>
            <select v-model="what" aria-label="Prestation">
              <option value="">Tout</option>
              <option v-for="c in categories" :key="c.slug" :value="c.slug">{{ c.name }}</option>
            </select>
          </label>
          <label class="search__field">
            <span class="search__label">Quartier ou salon</span>
            <input v-model="where" type="search" placeholder="Bè, Tokoin…" aria-label="Quartier ou salon">
          </label>
          <button class="btn search__btn" type="submit">Voir les salons</button>
        </form>
        <p v-if="salonCount" class="hero__proof muted"><strong class="num">{{ salonCount }}</strong> salons vérifiés un par un par l'équipe GlowUp.</p>
      </div>

      <div class="wall" aria-hidden="true">
        <div v-for="(col, i) in wall" :key="i" class="wall__col" :style="{ '--speed': `${[46, 58, 52][i]}s`, '--dir': i === 1 ? 'reverse' : 'normal' }">
          <div class="wall__track">
            <img v-for="(p, k) in [...col, ...col]" :key="k" :src="p.src" alt="" :style="{ aspectRatio: String(p.ratio) }" :loading="k < 3 ? 'eager' : 'lazy'">
          </div>
        </div>
      </div>
    </section>

    <!-- 2. Le lever du peigne-soleil (moment spectaculaire) -->
    <section ref="lever" class="lever" aria-labelledby="lever-title">
      <div class="lever__stage">
        <div class="comb" aria-hidden="true">
          <div class="comb-teeth">
            <span v-for="(t, i) in teeth" :key="i" class="tooth" :style="{ height: `${t.h * 100}%`, backgroundImage: `url(${t.img})` }" />
          </div>
          <span class="comb-head" />
          <span class="comb-horizon" />
        </div>
        <div class="lever__text">
          <h2 id="lever-title" class="lever__line">Chaque salon, <em>vérifié</em>.</h2>
          <p class="lever__line">Photos réelles, prestations et prix affichés, horaires à jour : l'équipe GlowUp valide chaque salon avant qu'il soit visible.</p>
        </div>
      </div>
    </section>

    <!-- 3. Catégories -->
    <section class="section">
      <div class="section__head" data-reveal>
        <span class="eyebrow">Par envie</span>
        <h2>Qu'est-ce qu'on vous fait <em>aujourd'hui</em>&nbsp;?</h2>
      </div>
      <div class="cats">
        <NuxtLink v-for="c in categories" :key="c.slug" :to="{ path: '/salons', query: { categorie: c.slug } }" class="cat">
          <img :src="categoryImage(c.slug)" :alt="c.name" loading="lazy">
          <span class="cat__name">{{ c.name }}</span>
        </NuxtLink>
      </div>
    </section>

    <!-- 4. Salons à la une -->
    <section class="section">
      <div class="section__head section__head--row" data-reveal>
        <div>
          <span class="eyebrow">{{ featuredTitle.eyebrow }}</span>
          <h2>{{ featuredTitle.lead }} <em>{{ featuredTitle.em }}</em></h2>
        </div>
        <div class="featured__actions">
          <ClientOnly>
            <button type="button" class="zone" @click="picker?.open()">
              <AppIcon name="pin" /><span>{{ areaLabel(area) }}</span><AppIcon name="chevron" />
            </button>
          </ClientOnly>
          <NuxtLink to="/salons" class="link-arrow">Tous les salons →</NuxtLink>
        </div>
      </div>
      <p v-if="!featured.length" class="muted">Pas encore de salon dans cette zone. Choisissez une autre ville ou « Tout le Togo ».</p>
      <div v-else class="salons">
        <SalonCard v-for="(s, i) in featured" :key="s.slug" :salon="s" :size="i === 0 && featured.length >= 3 ? 'large' : 'normal'" :class="{ 'salons__first': i === 0 && featured.length >= 3 }" />
      </div>
    </section>

    <AreaPicker ref="picker" />

    <!-- 5. Comment ça marche : téléphone fixe, étapes qui défilent -->
    <section class="section how">
      <div class="how__steps">
        <div class="section__head">
          <span class="eyebrow">Comment ça marche</span>
          <h2>Trois gestes, <em>zéro appel</em>.</h2>
        </div>
        <article v-for="(s, i) in steps" :key="i" class="step" :class="{ 'is-active': activeStep === i }" :data-step="i">
          <span class="step__num num">0{{ i + 1 }}</span>
          <h3>{{ s.title }}</h3>
          <p>{{ s.text }}</p>
        </article>
      </div>
      <div class="how__phone" aria-hidden="true">
        <div class="phone">
          <img v-for="(s, i) in steps" :key="i" :src="s.img" alt="" :class="{ 'is-active': activeStep === i }" loading="lazy">
        </div>
      </div>
    </section>

    <!-- 6. Ce qui rassure : faits réels -->
    <section class="section facts" data-reveal>
      <div class="fact"><strong class="fact__big num">15 min</strong><p>Votre créneau est gardé le temps de payer. Personne ne peut le prendre.</p></div>
      <div class="fact"><strong class="fact__big num">24 h</strong><p>Annulation gratuite jusqu'à 24 heures avant le rendez-vous.</p></div>
      <div class="fact"><strong class="fact__big">T-Money · Flooz</strong><p>Le paiement se valide sur votre téléphone, comme d'habitude.</p></div>
    </section>

    <!-- 7. Pros -->
    <section class="pros" data-reveal>
      <div class="pros__inner">
        <div class="pros__text">
          <span class="eyebrow">Vous avez un salon&nbsp;?</span>
          <h2>Remplissez votre agenda, <em>sans répondre au téléphone</em>.</h2>
          <p>Vos prestations et vos prix en ligne, des clientes qui réservent et paient d'avance, un agenda et vos revenus dans une seule app.</p>
          <NuxtLink to="/pros" class="btn btn--light">Inscrire mon salon</NuxtLink>
        </div>
        <img src="/images/admin-cover.jpg" alt="Intérieur d'un institut de beauté" loading="lazy" class="pros__img">
      </div>
    </section>
  </div>
</template>

<style scoped>
em { font-style: italic; color: var(--color-primary); }

/* ---------- Hero ---------- */
.hero { min-height: 100svh; max-width: var(--container); margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) var(--space-12);
  display: grid; grid-template-columns: 1.05fr 1fr; gap: var(--space-12); align-items: center; }
.hero__text { display: grid; gap: var(--space-6); align-content: center; }
.hero h1 { font-size: clamp(2.6rem, 5.4vw, 4.8rem); line-height: 1; }
.hero__lead { font-size: var(--step-1); color: var(--color-ink-muted); margin: 0; max-width: 34ch; }
.hero__proof { margin: 0; font-size: var(--step--1); }

.search { display: grid; grid-template-columns: minmax(150px, 1fr) minmax(150px, 1fr) auto; align-items: stretch; background: var(--color-surface); border-radius: var(--radius-pill);
  padding: var(--space-2); box-shadow: var(--shadow-soft); max-width: 640px; }
.search__field { display: grid; padding: var(--space-1) var(--space-6); border-right: 1px solid var(--color-line); }
.search__field:nth-child(2) { border-right: 0; }
.search__label { font-size: var(--step--2); font-weight: 600; text-transform: uppercase; letter-spacing: .12em; color: var(--color-ink-muted); }
.search select, .search input { border: 0; background: transparent; padding: var(--space-1) 0; outline: none; min-width: 0; }
.search__btn { min-height: 52px; }

.wall { height: min(82vh, 760px); display: grid; grid-template-columns: repeat(3, 1fr); gap: var(--space-3); overflow: hidden; border-radius: var(--radius-lg);
  mask-image: linear-gradient(to bottom, transparent, var(--color-ink) 12%, var(--color-ink) 88%, transparent); }
.wall__track { display: grid; gap: var(--space-3); animation: drift var(--speed) linear infinite; animation-direction: var(--dir); }
.wall__col:nth-child(2) { margin-top: calc(var(--space-12) * -1); }
.wall img { width: 100%; object-fit: cover; border-radius: var(--radius-md); }
@keyframes drift { to { transform: translateY(-50%); } }

/* ---------- Lever du peigne-soleil ---------- */
.lever { height: 100svh; background: var(--color-primary); color: var(--color-on-primary); overflow: hidden; }
.lever__stage { height: 100%; max-width: var(--container); margin: 0 auto; padding: var(--space-16) var(--gutter); display: grid; grid-template-columns: 1.1fr 1fr; gap: var(--space-12); align-items: center; }
.comb { position: relative; height: min(62vh, 560px); display: grid; grid-template-rows: 1fr auto auto; gap: var(--space-4); }
.comb-teeth { display: grid; grid-template-columns: repeat(7, 1fr); gap: clamp(6px, 1.2vw, 16px); align-items: end; }
.tooth { display: block; border-radius: var(--radius-pill) var(--radius-pill) 0 0; background-size: cover; background-position: center;
  box-shadow: inset 0 0 0 2px color-mix(in oklab, var(--color-bg) 30%, transparent); }
.comb-head { display: block; height: clamp(28px, 4vw, 48px); border-radius: var(--radius-pill); background: var(--color-bg); margin: calc(var(--space-6) * -1) calc(var(--space-4) * -1) 0; position: relative; }
.comb-horizon { display: block; height: clamp(10px, 1.4vw, 18px); border-radius: var(--radius-pill); background: var(--color-decor-soft); margin: var(--space-2) var(--space-4) 0; }
.lever__text { display: grid; gap: var(--space-6); }
.lever__text h2 { font-size: clamp(2.2rem, 4.4vw, 4rem); line-height: 1.02; }
.lever__text em { color: var(--color-decor-soft); }
.lever__text p { font-size: var(--step-1); opacity: .85; margin: 0; }

/* ---------- Sections ---------- */
.section { max-width: var(--container); margin: 0 auto; padding: var(--space-24) var(--gutter) 0; }
.section__head { display: grid; gap: var(--space-3); margin-bottom: var(--space-12); }
.section__head h2 { font-size: clamp(2rem, 4vw, 3.4rem); line-height: 1.05; max-width: 18ch; }
.section__head--row { display: flex; justify-content: space-between; align-items: end; gap: var(--space-6); flex-wrap: wrap; }
.featured__actions { display: flex; align-items: center; gap: var(--space-4); flex-wrap: wrap; }
.zone { display: inline-flex; align-items: center; gap: var(--space-2); padding: var(--space-2) var(--space-4); border: 1px solid var(--color-line);
  border-radius: var(--radius-pill); background: var(--color-surface); color: var(--color-ink); font: inherit; cursor: pointer; }
.zone :deep(.icon:first-child) { color: var(--color-decor); }
.zone:hover { border-color: var(--color-ink); }
.link-arrow { font-weight: 500; text-decoration: none; color: var(--color-primary); }

.cats { display: grid; grid-auto-flow: column; grid-auto-columns: minmax(200px, 1fr); gap: var(--space-4); overflow-x: auto; scroll-snap-type: x mandatory;
  padding-bottom: var(--space-4); margin: 0 calc(var(--gutter) * -1); padding-inline: var(--gutter); scrollbar-width: none; }
.cat { position: relative; display: block; aspect-ratio: 3 / 4.4; border-radius: var(--radius-lg); overflow: hidden; scroll-snap-align: start; text-decoration: none; }
.cat img { width: 100%; height: 100%; object-fit: cover; transition: transform calc(var(--motion-base) * 2) var(--ease-out); }
.cat:hover img { transform: scale(1.05); }
.cat::after { content: ""; position: absolute; inset: 0; background: linear-gradient(to top, color-mix(in oklab, var(--color-ink) 70%, transparent), transparent 55%); }
.cat__name { position: absolute; left: var(--space-4); right: var(--space-4); bottom: var(--space-4); z-index: 1; color: var(--color-on-ink);
  font-family: var(--font-display); font-size: var(--step-2); line-height: 1.05; }

.salons { display: grid; grid-template-columns: repeat(3, 1fr); gap: var(--space-4); }
.salons__first { grid-row: span 2; aspect-ratio: auto; }

.how { display: grid; grid-template-columns: 1fr minmax(260px, 360px); gap: var(--space-16); align-items: start; }
.step { padding: var(--space-12) 0; border-top: 1px solid var(--color-line); opacity: .35; transition: opacity var(--motion-base) var(--ease-out); min-height: 40vh; }
.step.is-active { opacity: 1; }
.step__num { color: var(--color-decor); font-weight: 600; }
.step h3 { font-size: var(--step-3); margin: var(--space-3) 0; }
.step p { font-size: var(--step-1); color: var(--color-ink-muted); margin: 0; max-width: 40ch; }
.how__phone { position: sticky; top: calc(50vh - 300px); }
.phone { position: relative; aspect-ratio: 9 / 19.5; border-radius: calc(var(--radius-lg) * 1.6); background: var(--color-ink); padding: 10px; box-shadow: var(--shadow-soft); }
.phone img { position: absolute; inset: 10px; width: calc(100% - 20px); height: calc(100% - 20px); object-fit: cover; object-position: top; border-radius: calc(var(--radius-lg) * 1.2);
  opacity: 0; transform: scale(.98); transition: opacity var(--motion-base) var(--ease-out), transform var(--motion-base) var(--ease-out); }
.phone img.is-active { opacity: 1; transform: none; }

.facts { display: grid; grid-template-columns: 1fr 1fr 1.3fr; gap: var(--space-8); }
.fact { border-top: 2px solid var(--color-ink); padding-top: var(--space-6); }
.fact__big { display: block; font-family: var(--font-display); font-size: clamp(2.2rem, 4vw, 3.6rem); line-height: 1; }
.fact p { color: var(--color-ink-muted); margin: var(--space-4) 0 0; }

.pros { margin: var(--space-24) 0 calc(var(--space-24) * -1); background: var(--color-primary); color: var(--color-on-primary); }
.pros__inner { max-width: var(--container); margin: 0 auto; padding: var(--space-16) var(--gutter); display: grid; grid-template-columns: 1.1fr 1fr; gap: var(--space-12); align-items: center; }
.pros__text { display: grid; gap: var(--space-6); justify-items: start; }
.pros__text .eyebrow { color: var(--color-decor-soft); }
.pros__text h2 { font-size: clamp(2rem, 4vw, 3.4rem); line-height: 1.05; }
.pros__text em { color: var(--color-decor-soft); }
.pros__text p { margin: 0; opacity: .85; font-size: var(--step-1); }
.btn--light { background: var(--color-bg); color: var(--color-ink); }
.pros__img { width: 100%; aspect-ratio: 4 / 5; object-fit: cover; border-radius: var(--radius-lg); }

/* ---------- Mobile ---------- */
@media (max-width: 900px) {
  .hero { grid-template-columns: 1fr; min-height: auto; padding-top: calc(var(--space-24) + var(--space-2)); gap: var(--space-8); }
  .wall { height: 280px; }
  .search { grid-template-columns: 1fr; border-radius: var(--radius-lg); }
  .search__field { border-right: 0; border-bottom: 1px solid var(--color-line); padding: var(--space-3) var(--space-4); }
  .search__btn { margin-top: var(--space-2); }
  .lever__stage { grid-template-columns: 1fr; align-content: center; gap: var(--space-8); }
  .comb { height: 40vh; }
  .salons { grid-template-columns: 1fr 1fr; }
  .salons__first { grid-column: 1 / -1; grid-row: auto; aspect-ratio: 4 / 4.6; }
  .how { grid-template-columns: 1fr; }
  .how__phone { display: none; }
  .step { opacity: 1; min-height: auto; padding: var(--space-8) 0; }
  .facts, .pros__inner { grid-template-columns: 1fr; }
}
@media (max-width: 560px) { .salons { grid-template-columns: 1fr; } }
@media (prefers-reduced-motion: reduce) { .wall__track { animation: none; } }
</style>
