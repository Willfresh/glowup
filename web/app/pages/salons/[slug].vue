<script setup lang="ts">
/**
 * Fiche salon : rendue côté serveur pour Google (données structurées BeautySalon),
 * réservation sur la page (prestation → jour → créneau) puis paiement.
 */
const config = useRuntimeConfig()
const route = useRoute()
const router = useRouter()
const { user } = useSession()
const { error: toastError } = useToast()

const slug = String(route.params.slug)
const { data, error } = await useFetch<{ data: any }>(`/salons/${slug}`, { baseURL: config.public.apiBase, key: `salon-${slug}` })
if (error.value || !data.value) throw createError({ statusCode: 404, statusMessage: 'Salon introuvable', fatal: true })
const salon = computed(() => data.value!.data)
const place = computed(() => [salon.value.district, salon.value.city].filter(Boolean).join(', '))
const gallery = computed(() => [salon.value.cover, ...salon.value.photos].filter(Boolean).slice(0, 5))

// ---------- SEO ----------
const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
useSeoMeta({
  title: () => `${salon.value.name} · ${salonTypes[salon.value.type] ?? 'Salon'} à ${place.value} · GlowUp`,
  description: () => `${salon.value.description ?? ''} Réservez en ligne${salon.value.price_from ? `, dès ${formatMoney(salon.value.price_from)}` : ''}. Paiement T-Money ou Flooz.`.trim(),
  ogTitle: () => salon.value.name,
  ogImage: () => salon.value.cover,
  ogType: 'website',
})
useHead(() => ({
  script: [{
    type: 'application/ld+json',
    innerHTML: JSON.stringify({
      '@context': 'https://schema.org',
      '@type': 'BeautySalon',
      name: salon.value.name,
      description: salon.value.description,
      image: gallery.value,
      telephone: salon.value.phone,
      address: { '@type': 'PostalAddress', streetAddress: salon.value.address, addressLocality: salon.value.city, addressCountry: 'TG' },
      // Centre de la ville ≠ position du salon : on ne l'annonce pas (CONCEPTION §13, L8).
      geo: salon.value.location_exact ? { '@type': 'GeoCoordinates', latitude: salon.value.latitude, longitude: salon.value.longitude } : undefined,
      priceRange: salon.value.price_from ? `${formatMoney(salon.value.price_from)} et plus` : undefined,
      aggregateRating: salon.value.rating_count ? { '@type': 'AggregateRating', ratingValue: salon.value.rating_avg, reviewCount: salon.value.rating_count } : undefined,
      openingHoursSpecification: salon.value.opening_hours.map((h: any) => ({
        '@type': 'OpeningHoursSpecification', dayOfWeek: days[h.weekday - 1], opens: h.opens_at, closes: h.closes_at,
      })),
    }),
  }],
}))

// ---------- Réservation ----------
const serviceId = ref<number | null>(Number(route.query.prestation) || null)
const service = computed(() => salon.value.services.find((s: any) => s.id === serviceId.value))
const openDays = computed(() => new Set(salon.value.opening_hours.map((h: any) => h.weekday)))

/** 14 prochains jours (dates de Lomé, UTC+0). */
const dayList = computed(() => Array.from({ length: 14 }, (_, i) => {
  const d = new Date()
  d.setUTCHours(12, 0, 0, 0)
  d.setUTCDate(d.getUTCDate() + i)
  const iso = d.toISOString().slice(0, 10)
  const weekday = ((d.getUTCDay() + 6) % 7) + 1
  return {
    iso,
    open: openDays.value.has(weekday),
    label: i === 0 ? 'Auj.' : new Intl.DateTimeFormat('fr-FR', { weekday: 'short', timeZone: 'UTC' }).format(d).replace('.', ''),
    day: d.getUTCDate(),
  }
}))
const date = ref<string>(String(route.query.jour ?? '') || dayList.value.find((d) => d.open)?.iso || dayList.value[0].iso)
const slots = ref<{ time: string; starts_at: string }[] | null>(null)
const slot = ref<string>(String(route.query.heure ?? ''))
const loadingSlots = ref(false)
const booking = ref(false)

async function loadSlots() {
  if (!serviceId.value) return
  loadingSlots.value = true
  slots.value = null
  try {
    const res = await $fetch<{ data: { slots: any[] } }>(`/salons/${slug}/slots`, {
      baseURL: config.public.apiBase, query: { service_id: serviceId.value, date: date.value },
    })
    slots.value = res.data.slots
    if (!slots.value.some((s) => s.starts_at === slot.value)) slot.value = ''
  } catch {
    slots.value = []
  } finally {
    loadingSlots.value = false
  }
}
watch([serviceId, date], loadSlots)
onMounted(() => { if (serviceId.value) loadSlots() })

/** Prochaines disponibilités (prestation la plus courte), chargées dans le navigateur. */
const next = ref<{ service: { id: number; name: string }; date: string | null; slots: { time: string; starts_at: string }[] } | null>(null)
onMounted(async () => {
  try {
    next.value = (await $fetch<{ data: any }>(`/salons/${slug}/next-slots`, { baseURL: config.public.apiBase })).data
  } catch { /* facultatif : la fiche reste utilisable */ }
})
const nextDay = computed(() => {
  const d = next.value?.date
  if (!d) return ''
  const idx = dayList.value.findIndex((x) => x.iso === d)
  if (idx === 0) return "aujourd'hui"
  if (idx === 1) return 'demain'
  return new Intl.DateTimeFormat('fr-FR', { weekday: 'long', day: 'numeric', month: 'short', timeZone: 'UTC' }).format(new Date(`${d}T12:00:00Z`))
})
function pickNext(s: { starts_at: string }) {
  if (!next.value?.date) return
  serviceId.value = next.value.service.id
  date.value = next.value.date
  slot.value = s.starts_at
}

const panel = ref<HTMLElement>()
function choose(id: number) {
  serviceId.value = id
  panel.value?.scrollIntoView({ behavior: 'smooth', block: 'start' })
}

/** Note pour le salon (C7), facultative. */
const note = ref('')
const noteOpen = ref(false)

async function reserve() {
  if (!service.value || !slot.value) return
  if (!user.value) {
    // On revient ici après connexion, avec la même sélection.
    const back = router.resolve({ path: route.path, query: { prestation: serviceId.value, jour: date.value, heure: slot.value } }).fullPath
    return navigateTo({ path: '/connexion', query: { retour: back } })
  }
  booking.value = true
  try {
    const res = await api<{ data: { reference: string } }>('/bookings', {
      method: 'POST', body: { salon: slug, service_id: serviceId.value, starts_at: slot.value, note: note.value.trim() || undefined },
    })
    await navigateTo(`/rdv/${res.data.reference}/paiement`)
  } catch (e: any) {
    toastError(e.message)
    if (e.status === 409) loadSlots()
  } finally {
    booking.value = false
  }
}
// ---------- Favori (connue seulement dans le navigateur : la page est rendue sans session) ----------
const favorite = ref(false)
onMounted(async () => {
  if (!user.value) return
  try {
    favorite.value = (await api<{ data: any }>(`/salons/${slug}`)).data.is_favorite
  } catch { /* facultatif */ }
})
async function toggleFavorite() {
  if (!user.value) return navigateTo({ path: '/connexion', query: { retour: route.fullPath } })
  const next = !favorite.value
  favorite.value = next
  try {
    await api(`/salons/${slug}/favorite`, { method: next ? 'PUT' : 'DELETE' })
  } catch (e: any) {
    favorite.value = !next
    toastError(e.message)
  }
}

// ---------- Boutique (CONCEPTION §18) ----------
const products = ref<any[] | null>(null)
const cart = useCart(slug)
onMounted(async () => {
  if (!salon.value.products_count) return
  try {
    products.value = (await $fetch<{ data: any[] }>(`/salons/${slug}/products`, { baseURL: config.public.apiBase })).data
  } catch { products.value = [] }
})

const durationLabel = (m: number) => (m < 60 ? `${m} min` : `${Math.floor(m / 60)} h${m % 60 ? ` ${String(m % 60).padStart(2, '0')}` : ''}`)
</script>

<template>
  <div class="page">
    <!-- Galerie : grande photo + mosaïque -->
    <section class="gallery" :class="`gallery--${Math.min(gallery.length, 5)}`">
      <img v-for="(src, i) in gallery" :key="src" :src="src" :alt="i === 0 ? `Salon ${salon.name}` : ''" :loading="i ? 'lazy' : 'eager'">
      <span v-if="!gallery.length" class="gallery__empty">{{ salon.name.charAt(0) }}</span>
    </section>

    <div class="layout">
      <article class="info">
        <span class="eyebrow">{{ salonTypes[salon.type] }} · {{ place }}</span>
        <div class="title-row">
          <h1>{{ salon.name }}</h1>
          <ClientOnly>
            <button type="button" class="fav" :class="{ 'is-on': favorite }" :aria-pressed="favorite"
                    :aria-label="favorite ? 'Retirer des favoris' : 'Ajouter aux favoris'" @click="toggleFavorite">
              <span aria-hidden="true">{{ favorite ? '♥' : '♡' }}</span>
            </button>
          </ClientOnly>
        </div>
        <p class="rating">
          <template v-if="salon.rating_count"><span class="star" aria-hidden="true">★</span> {{ String(salon.rating_avg).replace('.', ',') }} · {{ salon.rating_count }} avis</template>
          <template v-else>Nouveau sur GlowUp</template>
        </p>
        <p v-if="salon.description" class="desc">{{ salon.description }}</p>
        <ContactSalon :slug="salon.slug" :name="salon.name" :phone="salon.phone" class="contact-row" />
        <p v-if="responseTimeLabel(salon.response_minutes)" class="reply-time"><AppIcon name="clock" />{{ responseTimeLabel(salon.response_minutes) }}</p>

        <h2>Prestations</h2>
        <ul class="services">
          <li v-for="s in salon.services" :key="s.id">
            <button class="service" :class="{ 'is-selected': serviceId === s.id }" :aria-pressed="serviceId === s.id" @click="choose(s.id)">
              <span>
                <span class="service__name">{{ s.name }}</span>
                <span class="muted small">{{ durationLabel(s.duration_min) }}<template v-if="s.category"> · {{ s.category.name }}</template></span>
              </span>
              <span class="service__price num">{{ formatMoney(s.price) }}</span>
            </button>
          </li>
        </ul>

        <!-- Boutique du salon (CONCEPTION §18) : seulement s'il vend des articles. -->
        <template v-if="salon.products_count">
          <div class="shop-head">
            <h2>Boutique</h2>
            <NuxtLink :to="`/boutique/${salon.slug}`" class="link">{{ salon.products_count > 1 ? `Les ${salon.products_count} articles →` : 'Voir →' }}</NuxtLink>
          </div>
          <p class="muted shop-sub">Mèches, produits et soins vendus par le salon : retrait sur place ou livraison.</p>
          <div class="shop">
            <template v-if="products">
              <ProductCard v-for="p in products.slice(0, 4)" :key="p.id" :product="p" :in-cart="cart.quantityOf(p.id)" />
            </template>
            <span v-for="i in products ? 0 : 4" v-else :key="i" class="skeleton shop__skel" />
          </div>
        </template>

        <!-- Avis : réels, liés à des RDV honorés ; auteur en prénom + initiale -->
        <h2 id="avis">Avis <span v-if="salon.rating_count" class="reviews__sum muted">· {{ String(salon.rating_avg).replace('.', ',') }} sur 5 · {{ salon.rating_count }} avis</span></h2>
        <p v-if="!salon.reviews.length" class="muted">Pas encore d'avis. Ils apparaissent après un rendez-vous honoré, réservé sur GlowUp.</p>
        <ul v-else class="reviews">
          <li v-for="r in salon.reviews" :key="r.id" class="review">
            <div class="review__head">
              <span class="review__avatar" aria-hidden="true">{{ r.author.charAt(0) }}</span>
              <strong>{{ r.author }}</strong>
              <span class="review__stars" :aria-label="`${r.rating} sur 5`">
                <span v-for="i in 5" :key="i" :class="{ 'is-on': i <= r.rating }" aria-hidden="true">★</span>
              </span>
            </div>
            <p v-if="r.comment" class="review__text">{{ r.comment }}</p>
            <div v-if="r.reply" class="review__reply">
              <span class="eyebrow">Réponse du salon</span>
              <p>{{ r.reply }}</p>
            </div>
          </li>
        </ul>

        <div class="practical">
          <div>
            <h2>Horaires</h2>
            <dl class="hours">
              <template v-for="(name, i) in weekdays" :key="name">
                <dt>{{ name }}</dt>
                <dd class="num">
                  <template v-if="salon.opening_hours.find((h: any) => h.weekday === i + 1)">
                    {{ salon.opening_hours.find((h: any) => h.weekday === i + 1).opens_at }} – {{ salon.opening_hours.find((h: any) => h.weekday === i + 1).closes_at }}
                  </template>
                  <span v-else class="muted">Fermé</span>
                </dd>
              </template>
            </dl>
          </div>
          <div>
            <h2>Adresse</h2>
            <p>{{ salon.address ?? place }}</p>
            <!-- Plan seulement si la position est exacte : le centre de la ville n'est pas une adresse (L8). -->
            <template v-if="salon.location_exact">
              <ClientOnly><SalonMap :salons="[salon]" mini class="plan" /></ClientOnly>
              <a class="link" target="_blank" rel="noopener" :href="directionsUrl(salon.latitude, salon.longitude)">Itinéraire →</a>
            </template>
          </div>
        </div>
      </article>

      <!-- Panneau de réservation -->
      <aside id="reserver" ref="panel" class="book" aria-labelledby="book-title">
        <h2 id="book-title">Réserver</h2>
        <!-- Sans prestation choisie, le panneau la propose lui-même (pas de bouton grisé). -->
        <div v-if="!service" class="pick">
          <div v-if="next?.slots.length" class="next">
            <p class="small"><strong>Prochaines disponibilités, {{ nextDay }}</strong><br><span class="muted">pour « {{ next.service.name }} »</span></p>
            <div class="next__slots">
              <button v-for="s in next.slots" :key="s.starts_at" type="button" class="slot num" @click="pickNext(s)">{{ s.time }}</button>
            </div>
          </div>
          <p class="muted small">Quelle prestation ?</p>
          <button v-for="s in salon.services" :key="s.id" type="button" class="pick__item" @click="choose(s.id)">
            <span>{{ s.name }} <span class="muted small nowrap">· {{ durationLabel(s.duration_min) }}</span></span>
            <span class="num">{{ formatMoney(s.price) }}</span>
          </button>
        </div>
        <template v-else>
          <p class="book__service"><strong>{{ service.name }}</strong> · {{ durationLabel(service.duration_min) }} · <span class="num">{{ formatMoney(service.price) }}</span></p>
          <div class="days" role="listbox" aria-label="Jour">
            <button v-for="d in dayList" :key="d.iso" role="option" class="day" :class="{ 'is-selected': date === d.iso, 'is-closed': !d.open }"
                    :aria-selected="date === d.iso" :disabled="!d.open" @click="date = d.iso">
              <span class="day__label">{{ d.label }}</span><span class="day__num num">{{ d.day }}</span>
            </button>
          </div>
          <div class="slots" aria-live="polite">
            <template v-if="loadingSlots"><span v-for="i in 8" :key="i" class="skeleton slot-skel" /></template>
            <p v-else-if="slots && !slots.length" class="muted">Plus de créneau ce jour-là. Essayez un autre jour.</p>
            <button v-for="s in slots ?? []" v-else :key="s.starts_at" class="slot num" :class="{ 'is-selected': slot === s.starts_at }" @click="slot = s.starts_at">{{ s.time }}</button>
          </div>
        </template>
        <template v-if="service">
          <button v-if="!noteOpen" type="button" class="link book__note-link" @click="noteOpen = true">+ Ajouter une note pour le salon</button>
          <label v-else class="book__note">
            <span class="small">Note pour le salon (facultatif)</span>
            <textarea v-model="note" class="input" rows="2" maxlength="280" placeholder="Ex. : tresses jusqu'à la taille, j'apporte les mèches" />
          </label>
        </template>
        <button v-if="service" class="btn book__cta" :disabled="!slot || booking" @click="reserve">
          {{ booking ? 'Réservation…' : slot ? `Réserver à ${slots?.find((s) => s.starts_at === slot)?.time ?? ''}` : 'Choisissez un horaire' }}
        </button>
        <button v-if="service" type="button" class="link book__change" @click="serviceId = null">Changer de prestation</button>
        <p class="muted small">Paiement T-Money ou Flooz à l'étape suivante. {{ slot ? cancellationNote(slot) : "Annulation gratuite jusqu'à 24 h avant." }}</p>
      </aside>
    </div>

    <!-- Barre mobile -->
    <div class="mobile-bar">
      <span><span class="muted small">dès</span> <strong class="num">{{ salon.price_from ? formatMoney(salon.price_from) : '' }}</strong></span>
      <button class="btn" @click="panel?.scrollIntoView({ behavior: 'smooth' })">Réserver</button>
    </div>
  </div>
</template>

<style scoped>
.page { max-width: var(--container); margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) 0; }
.small { font-size: var(--step--1); }
.gallery { display: grid; gap: var(--space-2); grid-template-columns: 2fr 1fr 1fr; grid-template-rows: repeat(2, 220px); border-radius: var(--radius-lg); overflow: hidden; }
.gallery img { width: 100%; height: 100%; object-fit: cover; }
.gallery img:first-child { grid-row: span 2; }
.gallery--1 { grid-template-columns: 1fr; }
.gallery--2 { grid-template-columns: 2fr 1fr; }
.gallery--2 img:nth-child(2) { grid-row: span 2; }
.gallery--4 img:nth-child(4) { grid-column: span 2; }
.gallery__empty { grid-column: 1 / -1; grid-row: span 2; display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-5); }

.layout { display: grid; grid-template-columns: 1fr 400px; gap: var(--space-12); margin-top: var(--space-8); align-items: start; }
.info h1 { font-size: clamp(2.4rem, 5vw, 4rem); line-height: 1; margin: var(--space-2) 0 var(--space-3); }
.info h2 { font-size: var(--step-2); margin: var(--space-12) 0 var(--space-4); }
.rating { margin: 0; }
.title-row { display: flex; align-items: flex-start; justify-content: space-between; gap: var(--space-4); }
.fav { flex: none; width: 52px; height: 52px; margin-top: var(--space-2); border-radius: var(--radius-pill); border: 1px solid var(--color-line); background: var(--color-surface);
  color: var(--color-ink-muted); font-size: var(--step-2); line-height: 1; cursor: pointer; transition: transform var(--motion-base) var(--ease-out), color var(--motion-base) var(--ease-out); }
.fav:hover { transform: scale(1.06); }
.fav.is-on { color: var(--color-decor); border-color: var(--color-decor); }
.star { color: var(--color-decor); }
.desc { font-size: var(--step-1); color: var(--color-ink-muted); margin: var(--space-6) 0 0; }

.services { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-2); }
.service { width: 100%; display: flex; justify-content: space-between; align-items: center; gap: var(--space-4); text-align: left; cursor: pointer;
  padding: var(--space-4) var(--space-6); border-radius: var(--radius-md); border: 1px solid var(--color-line); background: var(--color-surface);
  transition: border-color var(--motion-base) var(--ease-out), background var(--motion-base) var(--ease-out); }
.service:hover { border-color: var(--color-ink); }
.service.is-selected { border-color: var(--color-ink); box-shadow: inset 0 0 0 1px var(--color-ink); }
.service > span:first-child { display: grid; gap: var(--space-1); }
.service__name { font-weight: 500; }
.service__price { font-weight: 600; color: var(--color-primary); white-space: nowrap; }

.shop-head { display: flex; align-items: baseline; justify-content: space-between; gap: var(--space-4); margin: var(--space-12) 0 0; }
.shop-head h2 { margin: 0; }
.shop-head .link { display: inline-flex; align-items: center; min-height: 44px; }
.shop-sub { margin: var(--space-1) 0 var(--space-4); }
.shop { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: var(--space-3); }
.shop__skel { aspect-ratio: 3 / 4; border-radius: var(--radius-md); }
@media (max-width: 640px) { .shop { grid-template-columns: repeat(2, minmax(0, 1fr)); } }
.reviews__sum { font-family: var(--font-body); font-size: var(--step-0); font-weight: 400; }
.reviews { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-4); }
.review { padding: var(--space-4) 0; border-bottom: 1px solid var(--color-line); }
.review:last-child { border-bottom: 0; }
.review__head { display: flex; align-items: center; gap: var(--space-3); }
.review__avatar { width: 36px; height: 36px; border-radius: var(--radius-pill); display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-weight: 600; }
.review__stars { margin-left: auto; letter-spacing: .1em; color: var(--color-line); }
.review__stars .is-on { color: var(--color-decor); }
.review__text { margin: var(--space-2) 0 0; }
.review__reply { margin-top: var(--space-3); padding: var(--space-3) var(--space-4); background: var(--color-surface); border-radius: var(--radius-md); }
.review__reply p { margin: var(--space-1) 0 0; font-size: var(--step--1); }
.practical { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-8); margin-top: var(--space-4); }
.hours { display: grid; grid-template-columns: auto 1fr; gap: var(--space-2) var(--space-6); margin: 0; }
.hours dd { margin: 0; text-align: right; }
.link { color: var(--color-primary); font-weight: 500; text-decoration: none; }
.plan { margin: var(--space-4) 0 var(--space-3); }
.contact-row { margin-top: var(--space-4); }
.book__note-link { border: 0; background: none; padding: 0; font: inherit; cursor: pointer; justify-self: start; margin-top: var(--space-3); }
.book__note { display: grid; gap: var(--space-1); margin-top: var(--space-3); }
.book__note textarea { resize: vertical; }
.next { display: grid; gap: var(--space-2); padding: var(--space-3) var(--space-4); background: var(--color-bg); border-radius: var(--radius-md); margin-bottom: var(--space-2); }
.next__slots { display: flex; flex-wrap: wrap; gap: var(--space-2); }
.next__slots .slot { padding: var(--space-2) var(--space-4); }
.pick { display: grid; gap: var(--space-2); margin-bottom: var(--space-4); }
.pick p { margin: 0; }
.pick__item { display: flex; justify-content: space-between; gap: var(--space-3); padding: var(--space-3) var(--space-4); border: 1px solid var(--color-line);
  border-radius: var(--radius-md); background: var(--color-bg); color: var(--color-ink); font: inherit; text-align: left; cursor: pointer; }
.pick__item:hover { border-color: var(--color-ink); }
.book__change { border: 0; background: none; padding: 0; font: inherit; cursor: pointer; justify-self: start; margin-top: var(--space-2); }

.book { position: sticky; top: calc(var(--space-16) + var(--space-8)); display: grid; gap: var(--space-4); background: var(--color-surface);
  border-radius: var(--radius-lg); padding: var(--space-6); box-shadow: var(--shadow-soft); scroll-margin-top: calc(var(--space-16) + var(--space-8)); }
.book h2 { font-size: var(--step-2); }
.book p { margin: 0; }
.days { display: flex; gap: var(--space-2); overflow-x: auto; scrollbar-width: none; padding-bottom: var(--space-1); }
.day { flex: none; width: 52px; display: grid; justify-items: center; gap: var(--space-1); padding: var(--space-2) 0; cursor: pointer;
  border-radius: var(--radius-md); border: 1px solid var(--color-line); background: var(--color-bg); }
.day__label { font-size: var(--step--2); text-transform: uppercase; letter-spacing: .08em; }
.day__num { font-weight: 600; }
.day.is-selected { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.day.is-closed { opacity: .35; cursor: not-allowed; }
.slots { display: grid; grid-template-columns: repeat(4, 1fr); gap: var(--space-2); max-height: 248px; overflow-y: auto; }
.slots p { grid-column: 1 / -1; }
.slot { padding: var(--space-2) 0; border-radius: var(--radius-pill); border: 1px solid var(--color-line); background: var(--color-surface); cursor: pointer; }
.slot:hover { border-color: var(--color-ink); }
.slot.is-selected { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.slot-skel { height: 36px; border-radius: var(--radius-pill); }
.book__cta { width: 100%; min-height: 52px; }
.mobile-bar { display: none; }

@media (max-width: 960px) {
  .gallery { grid-template-columns: 1fr 1fr; grid-template-rows: 260px 140px; margin: 0 calc(var(--gutter) * -1); border-radius: var(--radius-sm) var(--radius-sm) var(--radius-lg) var(--radius-lg); }
  .gallery img:first-child { grid-column: 1 / -1; grid-row: auto; }
  .gallery img:nth-child(n+4) { display: none; }
  .layout { grid-template-columns: 1fr; }
  .book { position: static; }
  .practical { grid-template-columns: 1fr; }
  .page { padding-bottom: var(--space-16); }
  .mobile-bar { display: flex; position: fixed; left: 0; right: 0; bottom: 0; z-index: 30; align-items: center; justify-content: space-between;
    padding: var(--space-3) var(--gutter); background: var(--color-surface); box-shadow: 0 -1px 0 var(--color-line); }
}
.reply-time { display: flex; align-items: center; gap: var(--space-2); margin: var(--space-2) 0 0; font-size: var(--step--1); color: var(--color-ink-muted); }
.reply-time :deep(.icon) { width: 16px; height: 16px; }
</style>
