<script setup lang="ts">
/** Espace salon : conversations avec les clientes (CONCEPTION §16, §20). */
definePageMeta({ middleware: 'salon' })
useSeoMeta({ title: 'Messages · Espace salon · GlowUp', robots: 'noindex' })
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Messages" />
    <ConversationList pro />
  </div>
</template>

<style scoped>
.page { max-width: 820px; margin: 0 auto; padding: calc(var(--space-16) + var(--space-8)) var(--gutter) var(--space-16); display: grid; gap: var(--space-4); }
</style>
