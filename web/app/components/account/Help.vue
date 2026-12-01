<script setup lang="ts">
/** Aide et contact (§20) : questions fréquentes (règles réelles), contacts de l'équipe s'ils sont configurés. */
const config = useRuntimeConfig()
const { data } = await useFetch<{ data: { support_whatsapp: string | null; support_email: string | null } }>('/app-config', { baseURL: config.public.apiBase, key: 'app-config' })
const contact = computed(() => data.value?.data)
</script>

<template>
  <section class="sec">
    <header class="sec__head">
      <h2>Aide et contact</h2>
      <p class="muted">Les réponses aux questions les plus fréquentes.</p>
    </header>
    <div class="faq">
      <details v-for="([q, a], i) in faq" :key="i" class="faq__item">
        <summary>{{ q }}<AppIcon name="chevron" /></summary>
        <p class="muted">{{ a }}</p>
      </details>
    </div>
    <div v-if="contact?.support_whatsapp || contact?.support_email" class="set-list">
      <a v-if="contact?.support_whatsapp" class="set-row link" :href="`https://wa.me/${contact.support_whatsapp}?text=${encodeURIComponent('Bonjour GlowUp, ')}`" target="_blank" rel="noopener">
        <span class="set-row__icon"><AppIcon name="mail" /></span>
        <span class="set-row__text"><strong>WhatsApp de l'équipe</strong><small>+{{ contact.support_whatsapp }}</small></span>
        <AppIcon name="arrow" />
      </a>
      <a v-if="contact?.support_email" class="set-row link" :href="`mailto:${contact.support_email}?subject=GlowUp`">
        <span class="set-row__icon"><AppIcon name="mail" /></span>
        <span class="set-row__text"><strong>E-mail</strong><small>{{ contact.support_email }}</small></span>
        <AppIcon name="arrow" />
      </a>
    </div>
    <p class="note muted"><AppIcon name="help" /> Une question sur un rendez-vous ou une commande ? Le plus rapide est d'écrire au salon depuis le rendez-vous.</p>
  </section>
</template>

<style scoped>
.sec { display: grid; gap: var(--space-4); }
.sec__head h2 { margin: 0; font-size: var(--step-2); }
.sec__head p { margin: var(--space-1) 0 0; }
.faq { display: grid; background: var(--color-surface); border-radius: var(--radius-lg); overflow: hidden; }
.faq__item { border-bottom: 1px solid var(--color-line); }
.faq__item:last-child { border-bottom: 0; }
.faq__item summary { list-style: none; display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); padding: var(--space-4) var(--space-6); cursor: pointer; font-weight: 500; min-height: 56px; }
.faq__item summary::-webkit-details-marker { display: none; }
.faq__item summary :deep(.icon) { transition: transform var(--motion-base) var(--ease-out); color: var(--color-ink-muted); }
.faq__item[open] summary :deep(.icon) { transform: rotate(180deg); }
.faq__item p { margin: 0; padding: 0 var(--space-6) var(--space-4); }
.link { text-decoration: none; color: var(--color-ink); }
.link:hover { background: var(--color-bg); }
.note { display: flex; align-items: flex-start; gap: var(--space-2); margin: 0; font-size: var(--step--1); }
@media (max-width: 600px) { .faq__item summary, .faq__item p { padding-inline: var(--space-4); } }
</style>
