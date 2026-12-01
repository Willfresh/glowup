<script setup lang="ts">
definePageMeta({ layout: 'admin', middleware: 'admin' })

const route = useRoute()
const { show, error: toastError } = useToast()
const salon = ref<any>(null)
const loadError = ref('')
const busy = ref(false)
const rejectDialog = ref()
const suspendDialog = ref()

useHead(() => ({ title: `${salon.value?.name ?? 'Salon'} · Admin GlowUp` }))

async function load() {
  try {
    salon.value = (await api<{ data: any }>(`/admin/salons/${route.params.id}`)).data
  } catch (e: any) {
    loadError.value = e.message
  }
}
onMounted(load)

/** Points vérifiés avant validation : les deux premiers sont bloquants côté API. */
const checks = computed(() => {
  const s = salon.value
  if (!s) return []
  const active = s.services.filter((x: any) => x.is_active).length
  return [
    { ok: active > 0, label: `${active} prestation${active > 1 ? 's' : ''} active${active > 1 ? 's' : ''}`, blocking: true },
    { ok: s.opening_hours.length > 0, label: s.opening_hours.length ? `${s.opening_hours.length} jours d'ouverture` : 'Aucun horaire', blocking: true },
    { ok: !!s.cover, label: s.cover ? 'Photo de couverture' : 'Pas de photo de couverture' },
    { ok: s.photos.length > 0, label: `${s.photos.length} photo${s.photos.length > 1 ? 's' : ''} dans la galerie` },
    { ok: !!s.phone, label: s.phone ? 'Téléphone renseigné' : 'Pas de téléphone' },
    { ok: !!s.address, label: s.address ? 'Adresse renseignée' : 'Pas d\'adresse' },
  ]
})
const canApprove = computed(() => checks.value.filter((c) => c.blocking).every((c) => c.ok))

async function act(action: string, body?: Record<string, string>, dialog?: any) {
  busy.value = true
  if (dialog) dialog.value.busy = true
  try {
    const res = await api<{ data: any; meta?: { upcoming_bookings: number } }>(`/admin/salons/${salon.value.id}/${action}`, { method: 'POST', body })
    salon.value = res.data
    notifyAdminChanged()
    dialog?.value.close()
    const upcoming = res.meta?.upcoming_bookings
    show({
      approve: 'Salon validé : il est maintenant visible des clients.',
      reject: 'Salon refusé. Le motif est visible dans son espace pro.',
      suspend: upcoming ? `Salon suspendu. ${upcoming} rendez-vous à venir à traiter.` : 'Salon suspendu.',
      reactivate: 'Salon remis en ligne.',
    }[action] ?? 'Fait.')
  } catch (e: any) {
    toastError(e.message)
  } finally {
    busy.value = false
    if (dialog) dialog.value.busy = false
  }
}
</script>

<template>
  <div class="page">
    <NuxtLink to="/admin/salons" class="back"><AppIcon name="back" /> Salons</NuxtLink>

    <p v-if="loadError" class="card error" role="alert">{{ loadError }}</p>
    <div v-else-if="!salon" class="skeleton hero-skeleton" />

    <template v-else>
      <section class="hero reveal">
        <img v-if="salon.cover" :src="salon.cover" alt="" class="hero__img">
        <div v-else class="hero__img hero__img--empty">{{ salon.name.charAt(0) }}</div>
        <div class="hero__body">
          <StatusPill :tone="salonStatus[salon.status]?.tone ?? 'neutral'" :label="salonStatus[salon.status]?.label ?? salon.status" />
          <h1>{{ salon.name }}</h1>
          <p class="muted">{{ salonTypes[salon.type] }} · {{ salon.district ? `${salon.district}, ` : '' }}{{ salon.city }} · {{ salon.seats }} poste{{ salon.seats > 1 ? 's' : '' }}</p>
          <p v-if="salon.rejection_reason" class="reason">
            <strong>{{ salon.status === 'suspended' ? 'Motif de suspension' : 'Motif du refus' }} :</strong> {{ salon.rejection_reason }}
          </p>

          <div class="actions">
            <template v-if="salon.status === 'pending' || salon.status === 'rejected'">
              <button class="btn" :disabled="busy || !canApprove" @click="act('approve')"><AppIcon name="check" /> Valider le salon</button>
              <button v-if="salon.status === 'pending'" class="btn btn--danger" :disabled="busy" @click="rejectDialog.open()"><AppIcon name="close" /> Refuser</button>
            </template>
            <button v-if="salon.status === 'approved'" class="btn btn--danger" :disabled="busy" @click="suspendDialog.open()"><AppIcon name="pause" /> Suspendre</button>
            <button v-if="salon.status === 'suspended'" class="btn" :disabled="busy" @click="act('reactivate')"><AppIcon name="check" /> Remettre en ligne</button>
          </div>
          <p v-if="!canApprove && salon.status === 'pending'" class="muted small">
            Validation impossible tant que le salon n'a pas de prestation active et d'horaires.
          </p>
        </div>
      </section>

      <div class="grid">
        <div class="col">
          <section class="card">
            <h2>Avant de valider</h2>
            <ul class="checks">
              <li v-for="c in checks" :key="c.label" :class="c.ok ? 'ok' : c.blocking ? 'ko' : 'warn'">
                <AppIcon :name="c.ok ? 'check' : 'close'" /> {{ c.label }}
              </li>
            </ul>
          </section>

          <section class="card">
            <h2>Propriétaire</h2>
            <p><strong>{{ salon.owner.name }}</strong></p>
            <p v-if="salon.owner.phone" class="contact"><AppIcon name="phone" /><a :href="`tel:${salon.owner.phone}`">{{ salon.owner.phone }}</a></p>
            <p v-if="salon.owner.email" class="contact"><AppIcon name="mail" /><a :href="`mailto:${salon.owner.email}`">{{ salon.owner.email }}</a></p>
            <p class="muted small">Inscrit le {{ formatDate(salon.created_at) }}</p>
          </section>

          <section class="card">
            <h2>Horaires</h2>
            <p v-if="!salon.opening_hours.length" class="muted">Non renseignés.</p>
            <dl class="hours">
              <template v-for="h in salon.opening_hours" :key="h.weekday">
                <dt>{{ weekdays[h.weekday - 1] }}</dt><dd class="num">{{ h.opens_at }} – {{ h.closes_at }}</dd>
              </template>
            </dl>
          </section>
        </div>

        <div class="col">
          <section v-if="salon.description || salon.address || salon.phone" class="card">
            <h2>Fiche</h2>
            <p v-if="salon.description">{{ salon.description }}</p>
            <p v-if="salon.address" class="muted">{{ salon.address }}</p>
            <p v-if="salon.phone" class="contact"><AppIcon name="phone" />{{ salon.phone }}</p>
          </section>

          <section class="card">
            <h2>Prestations</h2>
            <p v-if="!salon.services.length" class="muted">Aucune prestation.</p>
            <table v-else class="table">
              <tbody>
                <tr v-for="s in salon.services" :key="s.id">
                  <td>{{ s.name }} <span v-if="!s.is_active" class="pill pill--neutral">masquée</span></td>
                  <td class="muted num nowrap">{{ s.duration_min }} min</td>
                  <td class="num price">{{ formatMoney(s.price) }}</td>
                </tr>
              </tbody>
            </table>
          </section>

          <section class="card">
            <h2>Photos</h2>
            <p v-if="!salon.photos.length" class="muted">Aucune photo dans la galerie.</p>
            <div class="gallery">
              <a v-for="(p, i) in salon.photos" :key="p.id" :href="p.url" target="_blank" rel="noopener" class="reveal" :style="{ '--i': i }">
                <img :src="p.url" alt="" loading="lazy">
              </a>
            </div>
          </section>
        </div>
      </div>
    </template>

    <ReasonDialog ref="rejectDialog" title="Refuser ce salon ?" text="Le salon verra ce motif dans son espace pro et pourra corriger sa fiche."
                  label="Motif du refus" placeholder="Ex. : ajoutez des photos réelles de votre salon et vos horaires."
                  confirm="Refuser le salon" danger @confirm="(r) => act('reject', { reason: r }, rejectDialog)" />
    <ReasonDialog ref="suspendDialog" title="Suspendre ce salon ?" text="Il disparaît immédiatement de l'application. Les rendez-vous déjà payés restent à traiter."
                  label="Motif de la suspension" placeholder="Ex. : plusieurs plaintes de clientes pour absences."
                  confirm="Suspendre" danger @confirm="(r) => act('suspend', { reason: r }, suspendDialog)" />
  </div>
</template>

<style scoped>
.page { display: grid; gap: var(--space-6); }
.back { display: inline-flex; align-items: center; gap: var(--space-2); color: var(--color-ink-muted); text-decoration: none; width: fit-content; min-height: 44px; }
.hero-skeleton { height: 280px; border-radius: var(--radius-lg); }
.hero { display: grid; grid-template-columns: minmax(240px, 380px) 1fr; gap: var(--space-8); align-items: center; }
.hero__img { width: 100%; aspect-ratio: 4 / 3; object-fit: cover; border-radius: var(--radius-lg); }
.hero__img--empty { display: grid; place-items: center; background: var(--color-primary-soft); color: var(--color-primary); font-family: var(--font-display); font-size: var(--step-5); }
.hero__body { display: grid; gap: var(--space-3); justify-items: start; }
.hero__body p { margin: 0; }
.reason { padding: var(--space-3) var(--space-4); border-radius: var(--radius-md); background: var(--color-decor-soft); }
.actions { display: flex; gap: var(--space-3); flex-wrap: wrap; margin-top: var(--space-2); }
.small { font-size: var(--step--1); }
.grid { display: grid; grid-template-columns: 1fr 1.4fr; gap: var(--space-4); align-items: start; }
.col { display: grid; gap: var(--space-4); }
.card h2 { font-size: var(--step-1); margin-bottom: var(--space-4); }
.card p { margin: 0 0 var(--space-2); }
.checks { list-style: none; padding: 0; margin: 0; display: grid; gap: var(--space-2); }
.checks li { display: flex; align-items: center; gap: var(--space-2); }
.checks .ok { color: var(--color-success); }
.checks .ko { color: var(--color-danger); }
.checks .warn { color: var(--color-warning); }
.contact { display: flex; align-items: center; gap: var(--space-2); }
.hours { display: grid; grid-template-columns: auto 1fr; gap: var(--space-2) var(--space-6); margin: 0; }
.hours dd { margin: 0; text-align: right; }
.price { text-align: right; font-weight: 500; white-space: nowrap; }
.gallery { display: grid; grid-template-columns: repeat(3, 1fr); gap: var(--space-2); }
.gallery img { width: 100%; aspect-ratio: 1; object-fit: cover; border-radius: var(--radius-md); }
@media (max-width: 960px) { .hero, .grid { grid-template-columns: minmax(0, 1fr); } }
.grid > * { min-width: 0; }
@media (max-width: 720px) { .table td { padding: var(--space-3) var(--space-2); } .table td:first-child { padding-left: 0; } .table td:last-child { padding-right: 0; } }
@media (max-width: 720px) { .hero { gap: var(--space-4); } .actions { width: 100%; } .actions .btn { flex: 1 1 100%; } .gallery { grid-template-columns: repeat(3, 1fr); } }
</style>
