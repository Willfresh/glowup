<script setup lang="ts">
/** Conversation avec un salon (CONCEPTION §16, §20). */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Conversation · GlowUp', robots: 'noindex' })
const route = useRoute()
</script>

<template>
  <ChatThread :id="Number(route.params.id)" />
</template>

