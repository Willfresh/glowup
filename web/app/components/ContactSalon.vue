<script setup lang="ts">
/** « Écrire au salon » (messagerie GlowUp) + « WhatsApp » si le salon a un numéro (CONCEPTION §16). */
const props = defineProps<{ slug: string; name: string; phone?: string | null; booking?: string | null }>()
const { user } = useSession()
const route = useRoute()
const { error: toastError } = useToast()
const opening = ref(false)

const wa = computed(() => whatsappUrl(props.phone, props.booking
  ? `Bonjour ${props.name}, à propos de mon rendez-vous ${props.booking} (GlowUp) : `
  : `Bonjour ${props.name}, je vous contacte depuis GlowUp : `))

async function write() {
  if (!user.value) return navigateTo({ path: '/connexion', query: { retour: route.fullPath } })
  opening.value = true
  try {
    const c = (await api<{ data: { id: number } }>(`/salons/${props.slug}/conversation`, { method: 'POST' })).data
    await navigateTo({ path: `/messages/${c.id}`, query: props.booking ? { rdv: props.booking } : {} })
  } catch (e: any) {
    toastError(e.message)
  } finally {
    opening.value = false
  }
}
</script>

<template>
  <div class="contact">
    <button type="button" class="btn btn--secondary" :disabled="opening" @click="write">{{ opening ? 'Ouverture…' : 'Écrire au salon' }}</button>
    <a v-if="wa" :href="wa" target="_blank" rel="noopener" class="btn btn--secondary"><WhatsAppIcon />WhatsApp</a>
  </div>
</template>

<style scoped>
.contact { display: flex; gap: var(--space-2); flex-wrap: wrap; }
@media (max-width: 600px) { .contact > * { flex: 1 1 0; } }
</style>
