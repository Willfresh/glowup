<script setup lang="ts">
/** Modifier son profil (CONCEPTION §16, P1/P2) : mot de passe demandé pour changer téléphone ou e-mail. */
const { user } = useSession()
const { show, error: toastError } = useToast()

const open = ref(false)
const name = ref('')
const phone = ref('')
const email = ref('')
const password = ref('')
const errors = ref<Record<string, string>>({})
const busy = ref(false)

function start() {
  name.value = user.value?.name ?? ''
  phone.value = user.value?.phone ?? ''
  email.value = user.value?.email ?? ''
  password.value = ''
  errors.value = {}
  open.value = true
}

const norm = (v?: string | null) => (v ?? '').replace(/[\s.\-()]/g, '')
const loginChanged = computed(() => norm(phone.value) !== norm(user.value?.phone) || email.value.trim() !== (user.value?.email ?? ''))

async function save() {
  busy.value = true
  errors.value = {}
  try {
    const res = await api<{ data: any }>('/me', {
      method: 'PATCH',
      body: {
        name: name.value.trim(),
        phone: phone.value.trim() || null,
        email: email.value.trim() || null,
        current_password: loginChanged.value ? password.value : undefined,
      },
    })
    user.value = res.data
    open.value = false
    show('Profil mis à jour.')
  } catch (e: any) {
    errors.value = e.fields ?? {}
    if (!Object.keys(errors.value).length) toastError(e.message)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <section class="card profile">
    <div class="profile__head">
      <div>
        <span class="eyebrow">Mon profil</span>
        <p class="profile__who"><strong>{{ user?.name }}</strong> · {{ user?.phone ?? user?.email }}</p>
      </div>
      <button v-if="!open" type="button" class="btn btn--secondary btn--small" @click="start">Modifier</button>
    </div>
    <form v-if="open" class="profile__form" @submit.prevent="save">
      <label class="field"><span>Nom</span><input v-model="name" class="input" autocomplete="name">
        <small v-if="errors.name" class="error">{{ errors.name }}</small></label>
      <label class="field"><span>Téléphone</span><input v-model="phone" class="input" type="tel" autocomplete="tel" placeholder="+228 90 00 00 00">
        <small v-if="errors.phone" class="error">{{ errors.phone }}</small></label>
      <label class="field"><span>E-mail (facultatif)</span><input v-model="email" class="input" type="email" autocomplete="email">
        <small v-if="errors.email" class="error">{{ errors.email }}</small></label>
      <label v-if="loginChanged" class="field"><span>Mot de passe actuel</span>
        <input v-model="password" class="input" type="password" autocomplete="current-password">
        <small class="muted">Demandé pour changer de téléphone ou d'e-mail.</small>
        <small v-if="errors.current_password" class="error">{{ errors.current_password }}</small></label>
      <div class="profile__actions">
        <button class="btn" type="submit" :disabled="busy">{{ busy ? 'Enregistrement…' : 'Enregistrer' }}</button>
        <button class="btn btn--secondary" type="button" @click="open = false">Annuler</button>
      </div>
    </form>
  </section>
</template>

<style scoped>
.profile { display: grid; grid-template-columns: minmax(0, 1fr); gap: var(--space-4); }
.profile__head { display: flex; justify-content: space-between; align-items: center; gap: var(--space-4); flex-wrap: wrap; }
.profile__who { overflow-wrap: anywhere; }
.profile__who { margin: var(--space-1) 0 0; }
.profile__form { display: grid; gap: var(--space-3); }
.field { display: grid; gap: var(--space-1); }
.field span { font-size: var(--step--1); font-weight: 500; }
.profile__actions { display: flex; gap: var(--space-2); }
</style>
