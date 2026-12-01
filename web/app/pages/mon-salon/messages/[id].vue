<script setup lang="ts">
/** Espace salon : conversation avec une cliente (CONCEPTION §16, §20). */
definePageMeta({ layout: 'salon', middleware: 'salon' })
useSeoMeta({ title: 'Conversation · Espace salon · GlowUp', robots: 'noindex' })
const route = useRoute()
</script>

<template>
  <ChatThread :id="Number(route.params.id)" pro />
</template>

