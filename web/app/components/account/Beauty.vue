<script setup lang="ts">
/** Profil beauté (§20, H7) : partagé avec les salons de ses rendez-vous seulement si la cliente l'accepte. */
const { user } = useSession()
const toast = useToast()
const fields = reactive<Record<string, string>>({})
const share = ref(false)
const busy = ref(false)

watchEffect(() => {
  for (const [key] of beautyFields) fields[key] = user.value?.beauty_profile?.[key] ?? ''
  share.value = !!user.value?.share_beauty_profile
})

async function save() {
  busy.value = true
  try {
    user.value = (await api<{ data: any }>('/me', {
      method: 'PATCH',
      body: { beauty_profile: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, v.trim()])), share_beauty_profile: share.value },
    })).data
    toast.show('Profil beauté enregistré.')
  } catch (e: any) {
    toast.error(e.message)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <section class="sec">
    <header class="sec__head">
      <h2>Profil beauté</h2>
      <p class="muted">Le salon prépare mieux votre rendez-vous : moins de questions, le bon temps prévu, les bons produits.</p>
    </header>
    <form class="card form" @submit.prevent="save">
      <div v-for="[key, label, hint, options] in beautyFields" :key="key" class="field">
        <label :for="`beauty-${key}`">{{ label }}</label>
        <div v-if="options.length" class="choices">
          <button v-for="o in options" :key="o" type="button" class="choice" :aria-pressed="fields[key]?.toLowerCase() === o.toLowerCase()" @click="fields[key] = o">{{ o }}</button>
        </div>
        <textarea v-if="!options.length" :id="`beauty-${key}`" v-model="fields[key]" class="input" rows="2" maxlength="280" :placeholder="hint" />
        <input v-else :id="`beauty-${key}`" v-model="fields[key]" class="input" maxlength="280" :placeholder="hint">
      </div>
      <div class="set-row share">
        <span class="set-row__icon"><AppIcon name="shield" /></span>
        <span class="set-row__text">
          <strong>Partager avec mes salons</strong>
          <small>Seuls les salons où vous avez rendez-vous le voient, dans leur agenda. Jamais dans une notification.</small>
        </span>
        <label class="switch"><input v-model="share" type="checkbox" aria-label="Partager mon profil beauté avec mes salons"><span class="switch__track" /></label>
      </div>
      <div class="form__actions"><button class="btn" :disabled="busy">{{ busy ? 'Enregistrement…' : 'Enregistrer' }}</button></div>
    </form>
  </section>
</template>

<style scoped>
.sec { display: grid; gap: var(--space-4); }
.sec__head h2 { margin: 0; font-size: var(--step-2); }
.sec__head p { margin: var(--space-1) 0 0; }
.form { display: grid; gap: var(--space-6); }
.field label { font-weight: 500; font-size: var(--step--1); }
.share { padding: var(--space-4); border: 1px solid var(--color-line); border-radius: var(--radius-md); }
.form__actions { display: flex; justify-content: flex-end; }
@media (max-width: 600px) { .form__actions .btn { width: 100%; } }
</style>
