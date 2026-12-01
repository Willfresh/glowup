<script setup lang="ts">
/**
 * Suppression du compte (CONCEPTION §17) : page publique (lien exigé par Google Play),
 * et formulaire pour la personne connectée.
 */
useSeoMeta({ title: 'Supprimer mon compte · GlowUp', description: 'Comment supprimer votre compte GlowUp et ce qui est effacé.' })

const { user, logout, refresh, loaded } = useSession()
const { show } = useToast()
onMounted(() => { if (!loaded.value) refresh() })

const password = ref('')
const confirmed = ref(false)
const error = ref('')
const busy = ref(false)

async function remove() {
  error.value = ''
  busy.value = true
  try {
    await api('/me', { method: 'DELETE', body: { password: password.value } })
    await logout().catch(() => {})
    show('Votre compte a été supprimé.')
    await navigateTo('/')
  } catch (e: any) {
    error.value = e.fields?.password ?? e.message
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <LegalPage title="Supprimer mon compte" updated="30 novembre 2026">
    <h2>Depuis l'application</h2>
    <p>Profil → « Supprimer mon compte » (en bas de l'écran), puis confirmez avec votre mot de passe.</p>
    <h2>Depuis le site</h2>
    <p>Connectez-vous, puis utilisez le formulaire ci-dessous.</p>

    <h2>Ce qui est effacé</h2>
    <ul>
      <li>Votre nom, votre téléphone, votre e-mail, votre mot de passe et votre photo.</li>
      <li>Vos favoris, vos conversations avec les salons, vos notifications et vos appareils enregistrés.</li>
    </ul>
    <h2>Ce qui est gardé, sans votre nom</h2>
    <ul>
      <li>L'historique de vos rendez-vous passés : le salon en a besoin pour ses comptes. Il n'y voit plus ni votre nom ni votre numéro.</li>
      <li>Vos avis, signés « Ancienne cliente ».</li>
    </ul>
    <h2>Quand ce n'est pas encore possible</h2>
    <ul>
      <li>Si vous avez un rendez-vous à venir : annulez-le d'abord (le salon vous attend).</li>
      <li>Si un remboursement est en cours : attendez qu'il soit effectué.</li>
      <li>Pour un compte salon : tant que des clientes ont un rendez-vous à venir dans votre salon.</li>
    </ul>
    <p>La suppression est définitive. Vous pourrez recréer un compte plus tard avec le même numéro.</p>

    <!-- La session n'est connue que dans le navigateur : formulaire rendu côté client (pas d'écart à l'hydratation). -->
    <ClientOnly>
    <section class="del card">
      <template v-if="!user">
        <p><strong>Connectez-vous pour supprimer votre compte.</strong></p>
        <NuxtLink :to="{ path: '/connexion', query: { retour: '/supprimer-mon-compte' } }" class="btn">Se connecter</NuxtLink>
      </template>
      <form v-else class="del__form" @submit.prevent="remove">
        <p>Compte : <strong>{{ user.name }}</strong> · {{ user.phone ?? user.email }}</p>
        <label class="field"><span>Mot de passe</span>
          <input v-model="password" class="input" type="password" autocomplete="current-password" required></label>
        <label class="check"><input v-model="confirmed" type="checkbox"> Je comprends que la suppression est définitive.</label>
        <p v-if="error" class="error" role="alert">{{ error }}</p>
        <button class="btn btn--danger" type="submit" :disabled="busy || !confirmed || !password">{{ busy ? 'Suppression…' : 'Supprimer définitivement mon compte' }}</button>
      </form>
    </section>
    <template #fallback><div class="del card skeleton del__skel" aria-hidden="true" /></template>
    </ClientOnly>
  </LegalPage>
</template>

<style scoped>
.del { margin-top: var(--space-8); display: grid; gap: var(--space-3); }
.del__form { display: grid; gap: var(--space-3); }
.del p { margin: 0; }
.field { display: grid; gap: var(--space-1); }
.field span { font-size: var(--step--1); font-weight: 500; }
.check { display: flex; gap: var(--space-2); align-items: center; font-size: var(--step--1); }
.del__skel { min-height: 240px; }
.check { min-height: 44px; }
.check input { width: 20px; height: 20px; flex: none; }
</style>
