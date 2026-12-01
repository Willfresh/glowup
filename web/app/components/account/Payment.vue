<script setup lang="ts">
/** Mobile money par défaut (§20) : prérempli au paiement d'un rendez-vous ou d'une commande. */
const { user } = useSession()
const toast = useToast()
const provider = ref<'tmoney' | 'flooz'>('tmoney')
const phone = ref('')
const error = ref('')
const busy = ref(false)

watchEffect(() => {
  provider.value = user.value?.payment_provider ?? 'tmoney'
  phone.value = user.value?.payment_phone ?? user.value?.phone ?? ''
})

async function save(clear = false) {
  busy.value = true
  error.value = ''
  try {
    user.value = (await api<{ data: any }>('/me', {
      method: 'PATCH',
      body: clear ? { payment_provider: null, payment_phone: null } : { payment_provider: provider.value, payment_phone: phone.value.trim() },
    })).data
    toast.show(clear ? 'Numéro retiré.' : 'Numéro enregistré : il sera prérempli au paiement.')
  } catch (e: any) {
    error.value = e.fields?.payment_phone ?? e.message
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <section class="sec">
    <header class="sec__head">
      <h2>Mobile money</h2>
      <p class="muted">Votre numéro est prérempli quand vous payez. Vous pouvez toujours le changer au moment de payer.</p>
    </header>
    <form class="card form" @submit.prevent="save()">
      <div class="ops" role="radiogroup" aria-label="Opérateur">
        <button v-for="[key, label, op] in [['tmoney', 'T-Money', 'Togocom'], ['flooz', 'Flooz', 'Moov Africa']]" :key="key" type="button" role="radio"
                class="op" :aria-checked="provider === key" @click="provider = key as any">
          <span class="op__top"><AppIcon name="wallet" /><span class="op__dot" aria-hidden="true"><AppIcon v-if="provider === key" name="check" /></span></span>
          <strong>{{ label }}</strong>
          <small class="muted">{{ op }}</small>
        </button>
      </div>
      <div class="field">
        <label for="pay-phone">Numéro du compte</label>
        <input id="pay-phone" v-model="phone" class="input" type="tel" placeholder="90 00 00 00" autocomplete="tel">
        <p v-if="error" class="error">{{ error }}</p>
        <p class="muted small">GlowUp ne débite jamais sans votre validation sur le téléphone.</p>
      </div>
      <div class="form__actions">
        <button v-if="user?.payment_phone" type="button" class="btn btn--secondary" :disabled="busy" @click="save(true)">Retirer ce numéro</button>
        <button class="btn" :disabled="busy || !phone.trim()">{{ busy ? 'Enregistrement…' : 'Enregistrer' }}</button>
      </div>
    </form>
  </section>
</template>

<style scoped>
.sec { display: grid; gap: var(--space-4); }
.sec__head h2 { margin: 0; font-size: var(--step-2); }
.sec__head p { margin: var(--space-1) 0 0; }
.form { display: grid; gap: var(--space-6); }
.field label { font-weight: 500; font-size: var(--step--1); }
.field p { margin: 0; }
.ops { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-3); }
.op { display: grid; gap: 2px; justify-items: start; text-align: left; padding: var(--space-4); border-radius: var(--radius-md); border: 1px solid var(--color-line);
  background: var(--color-surface); color: var(--color-ink); font: inherit; cursor: pointer; transition: border-color var(--motion-base) var(--ease-out); }
.op[aria-checked="true"] { border: 2px solid var(--color-ink); padding: calc(var(--space-4) - 1px); }
.op__top { display: flex; justify-content: space-between; width: 100%; margin-bottom: var(--space-2); }
.op__dot { width: 22px; height: 22px; border-radius: var(--radius-pill); border: 1px solid var(--color-line); display: grid; place-items: center; }
.op[aria-checked="true"] .op__dot { background: var(--color-ink); color: var(--color-on-ink); border-color: var(--color-ink); }
.op__dot :deep(.icon) { width: 14px; height: 14px; }
.form__actions { display: flex; justify-content: flex-end; gap: var(--space-3); flex-wrap: wrap; }
.small { font-size: var(--step--1); }
@media (max-width: 600px) { .form__actions .btn { width: 100%; } }
</style>
