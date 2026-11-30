<script setup lang="ts">
useSeoMeta({ title: 'Créer un compte · GlowUp', robots: 'noindex' })
const route = useRoute()
const { register } = useSession()

const pro = computed(() => route.query.pro === '1')
const retour = computed(() => {
  const r = String(route.query.retour ?? '')
  return r.startsWith('/') && !r.startsWith('//') ? r : '/mon-compte'
})

const form = reactive({ name: '', phone: '', email: '', password: '' })
const errors = ref<Record<string, string>>({})
const error = ref('')
const busy = ref(false)

async function submit() {
  errors.value = {}
  error.value = ''
  busy.value = true
  try {
    await register({ ...form, pro: pro.value })
    await navigateTo(pro.value ? '/pros/bienvenue' : retour.value)
  } catch (e: any) {
    errors.value = e.fields ?? {}
    if (!Object.keys(errors.value).length) error.value = e.message
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <AuthShell :image="pro ? '/images/admin-cover.jpg' : '/images/inspiration/02.webp'"
             :quote="pro ? 'Votre salon mérite d\'être trouvé.' : 'Votre prochain rendez-vous beauté commence ici.'">
    <span class="eyebrow">{{ pro ? 'Espace pro' : 'Nouveau compte' }}</span>
    <h1>{{ pro ? 'Inscrire mon salon' : 'Créer un compte' }}</h1>
    <p class="muted">{{ pro ? 'Créez votre compte, puis renseignez votre salon dans l\'app GlowUp. Il sera visible après vérification.' : 'Pour réserver, payer et retrouver vos rendez-vous.' }}</p>
    <form class="form" @submit.prevent="submit">
      <div class="field">
        <label for="name">{{ pro ? 'Votre nom' : 'Nom' }}</label>
        <input id="name" v-model="form.name" class="input" autocomplete="name" required>
        <span v-if="errors.name" class="error">{{ errors.name }}</span>
      </div>
      <div class="field">
        <label for="phone">Téléphone</label>
        <input id="phone" v-model="form.phone" class="input" type="tel" autocomplete="tel" placeholder="+228 90 00 00 00" required>
        <span v-if="errors.phone" class="error">{{ errors.phone }}</span>
      </div>
      <div class="field">
        <label for="email">E-mail <span class="muted">(facultatif)</span></label>
        <input id="email" v-model="form.email" class="input" type="email" autocomplete="email">
        <span v-if="errors.email" class="error">{{ errors.email }}</span>
      </div>
      <div class="field">
        <label for="password">Mot de passe <span class="muted">(8 caractères minimum)</span></label>
        <input id="password" v-model="form.password" class="input" type="password" autocomplete="new-password" minlength="8" required>
        <span v-if="errors.password" class="error">{{ errors.password }}</span>
      </div>
      <p v-if="error" class="error" role="alert">{{ error }}</p>
      <p class="muted small consent">En créant un compte, vous acceptez les <NuxtLink to="/cgu" class="link">conditions d'utilisation</NuxtLink>
        et la <NuxtLink to="/confidentialite" class="link">politique de confidentialité</NuxtLink>.</p>
      <button class="btn" :disabled="busy">{{ busy ? 'Création…' : pro ? 'Créer mon espace pro' : 'Créer mon compte' }}</button>
    </form>
    <p class="muted">Déjà inscrit ? <NuxtLink :to="{ path: '/connexion', query: route.query }" class="link">Se connecter</NuxtLink></p>
  </AuthShell>
</template>

<style scoped>
.consent { margin: 0; font-size: var(--step--1); }
.form { display: grid; gap: var(--space-4); margin-top: var(--space-2); }
.link { color: var(--color-primary); font-weight: 500; }
</style>
