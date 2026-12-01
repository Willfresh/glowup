<script setup lang="ts">
/** Espace salon : conversations avec les clientes (CONCEPTION §16, §20). */
definePageMeta({ layout: 'salon', middleware: 'salon' })
useSeoMeta({ title: 'Messages · Espace salon · GlowUp', robots: 'noindex' })
</script>

<template>
  <div class="page">
    <SalonSpaceNav title="Messages" />
    <ConversationList pro />
  </div>
</template>

<style scoped>
.page { min-width: 0; display: grid; gap: var(--space-4); }
</style>
