<script setup lang="ts">
definePageMeta({ layout: false })
useHead({ title: 'Connexion · Admin GlowUp' })

const token = useAdminToken()
const login = ref('')
const password = ref('')
const error = ref('')
const busy = ref(false)

if (token.value) await navigateTo('/admin')

async function submit() {
  error.value = ''
  busy.value = true
  try {
    const res = await api<{ data: { token: string; user: { role: string; name: string } } }>('/auth/login', {
      method: 'POST',
      body: { login: login.value.trim(), password: password.value, device_name: 'admin-web' },
    })
    if (res.data.user.role !== 'admin') {
      // Compte valide mais pas administrateur : on ferme la session ouverte.
      token.value = res.data.token
      await api('/auth/logout', { method: 'POST' }).catch(() => {})
      token.value = null
      error.value = 'Ce compte n\'a pas accès à l\'administration.'
      return
    }
    token.value = res.data.token
    useState('admin-me').value = res.data.user
    await navigateTo('/admin')
  } catch (e: any) {
    error.value = e.message
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <div class="page">
    <section class="visual" aria-hidden="true">
      <img src="/images/admin-cover.jpg" alt="">
      <div class="visual__veil" />
      <div class="visual__text">
        <span class="visual__brand"><AppLogo :size="44" animate /><span>GlowUp</span></span>
        <p class="visual__quote">Des salons fiables, des clientes rassurées.</p>
      </div>
    </section>

    <section class="form-side">
      <form class="form reveal" @submit.prevent="submit">
        <span class="eyebrow">Administration</span>
        <h1>Connexion</h1>
        <p class="muted">Réservé à l'équipe GlowUp.</p>
        <div class="field">
          <label for="login">E-mail ou téléphone</label>
          <input id="login" v-model="login" class="input" autocomplete="username" required>
        </div>
        <div class="field">
          <label for="password">Mot de passe</label>
          <input id="password" v-model="password" class="input" type="password" autocomplete="current-password" required>
        </div>
        <p v-if="error" class="error" role="alert">{{ error }}</p>
        <button class="btn" :disabled="busy">{{ busy ? 'Connexion…' : 'Se connecter' }}</button>
      </form>
    </section>
  </div>
</template>

<style scoped>
.page { display: grid; grid-template-columns: 1.1fr 1fr; min-height: 100vh; }
.visual { position: relative; overflow: hidden; }
.visual img { width: 100%; height: 100%; object-fit: cover; }
.visual__veil { position: absolute; inset: 0; background: linear-gradient(to top, color-mix(in oklab, var(--color-primary) 85%, transparent), transparent 60%); }
.visual__text { position: absolute; left: var(--space-12); right: var(--space-12); bottom: var(--space-12); color: var(--color-on-primary); }
.visual__brand { display: flex; align-items: center; gap: var(--space-3); font-family: var(--font-display); font-size: var(--step-2); }
.visual__quote { font-family: var(--font-display); font-size: var(--step-4); line-height: 1.1; margin: var(--space-3) 0 0; max-width: 16ch; }
.form-side { display: grid; place-items: center; padding: var(--space-8) var(--gutter); }
.form { width: min(400px, 100%); display: grid; gap: var(--space-4); }
.form h1 { font-size: var(--step-4); }
.form p { margin: 0; }
.form .btn { margin-top: var(--space-2); }
@media (max-width: 860px) {
  .page { grid-template-columns: 1fr; grid-template-rows: auto 1fr; }
  .visual { height: clamp(180px, 28vh, 240px); }
  .visual__veil { background: linear-gradient(to top, color-mix(in oklab, var(--color-primary) 92%, transparent) 15%, transparent 90%); }
  .visual__text { left: var(--space-4); right: var(--space-4); bottom: var(--space-4); }
  .visual__brand { font-size: var(--step-1); }
  .visual__brand :deep(svg) { width: 32px; height: 32px; }
  .visual__quote { font-size: var(--step-1); max-width: 24ch; margin-top: var(--space-2); }
  .form-side { place-items: start center; padding: var(--space-8) var(--space-4) var(--space-12); }
}
</style>
