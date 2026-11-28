<script setup lang="ts">
useSeoMeta({ title: 'Se connecter · GlowUp', robots: 'noindex' })
const route = useRoute()
const { login: signIn, user } = useSession()

/** Retour après connexion : seulement vers une page du site (pas d'URL externe). */
const retour = computed(() => {
  const r = String(route.query.retour ?? '')
  return r.startsWith('/') && !r.startsWith('//') ? r : '/mon-compte'
})
if (import.meta.client && user.value) await navigateTo(retour.value)

const login = ref('')
const password = ref('')
const error = ref('')
const busy = ref(false)

async function submit() {
  error.value = ''
  busy.value = true
  try {
    await signIn(login.value, password.value)
    await navigateTo(retour.value)
  } catch (e: any) {
    error.value = e.message
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <AuthShell image="/images/inspiration/10.webp" quote="Bon retour parmi nous.">
    <span class="eyebrow">Mon compte</span>
    <h1>Se connecter</h1>
    <p class="muted">Le même compte que dans l'app GlowUp.</p>
    <form class="form" @submit.prevent="submit">
      <div class="field">
        <label for="login">Téléphone ou e-mail</label>
        <input id="login" v-model="login" class="input" autocomplete="username" required>
      </div>
      <div class="field">
        <label for="password">Mot de passe</label>
        <input id="password" v-model="password" class="input" type="password" autocomplete="current-password" required>
      </div>
      <p v-if="error" class="error" role="alert">{{ error }}</p>
      <button class="btn" :disabled="busy">{{ busy ? 'Connexion…' : 'Se connecter' }}</button>
    </form>
    <p class="muted">Pas encore de compte ? <NuxtLink :to="{ path: '/inscription', query: route.query }" class="link">Créer un compte</NuxtLink></p>
  </AuthShell>
</template>

<style scoped>
.form { display: grid; gap: var(--space-4); margin-top: var(--space-2); }
.link { color: var(--color-primary); font-weight: 500; }
</style>
