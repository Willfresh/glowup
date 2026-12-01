<script setup lang="ts">
/** Changer son mot de passe (§20, H8) : l'actuel est exigé, les autres appareils sont déconnectés. */
const toast = useToast()
const current = ref('')
const next = ref('')
const confirm = ref('')
const show = ref(false)
const busy = ref(false)
const errors = ref<Record<string, string>>({})

const strength = computed(() => passwordStrength(next.value))
const labels = ['', 'Faible', 'Moyen', 'Solide', 'Très solide']
const localError = computed(() => {
  if (next.value && next.value.length < 8) return '8 caractères au moins.'
  if (confirm.value && confirm.value !== next.value) return 'Les deux mots de passe ne sont pas identiques.'
  return ''
})
const ready = computed(() => current.value && next.value.length >= 8 && confirm.value === next.value)

async function save() {
  busy.value = true
  errors.value = {}
  try {
    await api('/me/password', { method: 'POST', body: { current_password: current.value, password: next.value, password_confirmation: confirm.value } })
    current.value = next.value = confirm.value = ''
    toast.show('Mot de passe changé. Vos autres appareils ont été déconnectés.')
  } catch (e: any) {
    errors.value = e.fields ?? {}
    if (!Object.keys(errors.value).length) toast.error(e.message)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <section class="sec">
    <header class="sec__head">
      <h2>Sécurité</h2>
      <p class="muted">Par sécurité, changer le mot de passe déconnecte vos autres téléphones et ordinateurs. Celui-ci reste connecté.</p>
    </header>
    <form class="card form" @submit.prevent="save">
      <label class="field"><span>Mot de passe actuel</span>
        <input v-model="current" class="input" :type="show ? 'text' : 'password'" autocomplete="current-password">
        <span v-if="errors.current_password" class="error">{{ errors.current_password }}</span>
      </label>
      <label class="field"><span>Nouveau mot de passe</span>
        <input v-model="next" class="input" :type="show ? 'text' : 'password'" autocomplete="new-password" placeholder="8 caractères au moins">
        <span class="meter" aria-hidden="true">
          <span v-for="i in 4" :key="i" class="meter__bar" :class="i <= strength ? `is-${strength}` : ''" />
          <small>{{ labels[strength] }}</small>
        </span>
        <span v-if="errors.password" class="error">{{ errors.password }}</span>
      </label>
      <label class="field"><span>Confirmer</span>
        <input v-model="confirm" class="input" :type="show ? 'text' : 'password'" autocomplete="new-password">
        <span v-if="localError" class="error">{{ localError }}</span>
      </label>
      <label class="showpw"><input v-model="show" type="checkbox"> Afficher les mots de passe</label>
      <div class="form__actions"><button class="btn" :disabled="busy || !ready">{{ busy ? 'Enregistrement…' : 'Changer le mot de passe' }}</button></div>
    </form>
    <p class="muted small"><NuxtLink to="/supprimer-mon-compte" class="danger">Supprimer mon compte</NuxtLink></p>
  </section>
</template>

<style scoped>
.sec { display: grid; gap: var(--space-4); }
.sec__head h2 { margin: 0; font-size: var(--step-2); }
.sec__head p { margin: var(--space-1) 0 0; }
.form { display: grid; gap: var(--space-4); max-width: 520px; }
.field span:first-child { font-weight: 500; font-size: var(--step--1); }
.meter { display: flex; align-items: center; gap: 4px; }
.meter__bar { flex: 1; height: 4px; border-radius: var(--radius-pill); background: var(--color-line); transition: background var(--motion-base) var(--ease-out); }
.meter__bar.is-1 { background: var(--color-danger); }
.meter__bar.is-2 { background: var(--color-warning); }
.meter__bar.is-3, .meter__bar.is-4 { background: var(--color-success); }
.meter small { width: 80px; text-align: right; color: var(--color-ink-muted); font-size: var(--step--2); }
.showpw { display: flex; gap: var(--space-2); align-items: center; font-size: var(--step--1); }
.form__actions { display: flex; justify-content: flex-end; }
.small { font-size: var(--step--1); margin: 0; }
.danger { color: var(--color-ink-muted); }
@media (max-width: 600px) { .form__actions .btn { width: 100%; } }
</style>
