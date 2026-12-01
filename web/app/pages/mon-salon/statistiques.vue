<script setup lang="ts">
/** Espace salon : activité (aujourd'hui, semaine, mois) et prestations les plus demandées. */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Statistiques · GlowUp', robots: 'noindex' })

const stats = ref<any>(null)
const loadError = ref('')
onMounted(async () => {
  try {
    stats.value = (await api<{ data: any }>('/pro/stats')).data
  } catch (e: any) {
    loadError.value = e.status === 404 ? "Créez d'abord votre salon." : e.message
  }
})
const periods = [['today', "Aujourd'hui"], ['week', 'Cette semaine'], ['month', 'Ce mois-ci']] as const
const maxCount = computed(() => Math.max(1, ...(stats.value?.top_services ?? []).map((s: any) => s.count)))
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Statistiques" />
    <p v-if="loadError" class="card">{{ loadError }}</p>
    <div v-else-if="!stats" class="skeleton skel" />
    <template v-else>
      <div class="periods">
        <section v-for="[k, label] in periods" :key="k" class="card period">
          <span class="eyebrow">{{ label }}</span>
          <strong class="num big">{{ formatMoney(stats[k].revenue) }}</strong>
          <span class="muted">{{ stats[k].bookings }} rendez-vous</span>
          <span class="muted small">{{ stats[k].no_show }} absence{{ stats[k].no_show > 1 ? 's' : '' }} · {{ stats[k].cancelled }} annulation{{ stats[k].cancelled > 1 ? 's' : '' }}</span>
        </section>
      </div>
      <div class="grid">
        <section class="card">
          <h2>Prestations les plus demandées <span class="muted small">(ce mois-ci)</span></h2>
          <p v-if="!stats.top_services.length" class="muted">Pas encore de rendez-vous ce mois-ci.</p>
          <ul v-else class="bars">
            <li v-for="s in stats.top_services" :key="s.id">
              <span class="bars__head"><span>{{ s.name }}</span><span class="num muted small nowrap">{{ s.count }} · {{ formatMoney(s.revenue) }}</span></span>
              <span class="bars__track"><span class="bars__fill" :style="{ width: `${(s.count / maxCount) * 100}%` }" /></span>
            </li>
          </ul>
        </section>
        <section class="card rating">
          <h2>Note des clientes</h2>
          <strong class="num big">{{ stats.rating_count ? String(stats.rating_avg).replace('.', ',') : '–' }}</strong>
          <span class="muted">{{ stats.rating_count ? `sur 5 · ${stats.rating_count} avis` : 'Pas encore d\'avis' }}</span>
          <NuxtLink to="/mon-salon/avis" class="link">Voir et répondre aux avis →</NuxtLink>
        </section>
      </div>
      <p class="muted small">Chiffre d'affaires des rendez-vous confirmés et terminés (hors boutique).</p>
    </template>
  </div>
</template>

<style scoped>
.page { max-width: 960px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); }
.skel { height: 300px; border-radius: var(--radius-lg); }
.periods { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: var(--space-3); margin-bottom: var(--space-4); }
.period { display: grid; gap: var(--space-1); }
.big { font-size: var(--step-3); line-height: 1.1; }
.grid { display: grid; grid-template-columns: 2fr 1fr; gap: var(--space-4); margin-bottom: var(--space-3); }
h2 { font-size: var(--step-1); margin: 0 0 var(--space-4); }
.bars { list-style: none; margin: 0; padding: 0; display: grid; gap: var(--space-3); }
.bars__head { display: flex; justify-content: space-between; gap: var(--space-3); margin-bottom: var(--space-1); }
.bars__track { display: block; height: 10px; border-radius: var(--radius-pill); background: var(--color-bg); overflow: hidden; }
.bars__fill { display: block; height: 100%; border-radius: var(--radius-pill); background: var(--color-primary); transition: width calc(var(--motion-base) * 2) var(--ease-out); }
.rating { display: grid; gap: var(--space-1); align-content: start; }
.rating h2 { margin-bottom: var(--space-2); }
.link { color: var(--color-primary); font-weight: 500; text-decoration: none; display: inline-flex; align-items: center; min-height: 44px; }
.small { font-size: var(--step--1); }
@media (max-width: 760px) { .periods, .grid { grid-template-columns: 1fr; } }
</style>
