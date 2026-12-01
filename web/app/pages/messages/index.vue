<script setup lang="ts">
/** Messages de la cliente : une conversation par salon (CONCEPTION §16, §20). */
definePageMeta({ middleware: 'client' })
useSeoMeta({ title: 'Messages · GlowUp', robots: 'noindex' })
</script>

<template>
  <div class="page">
    <header class="head">
      <span class="eyebrow">Vos salons</span>
      <h1>Messages</h1>
    </header>
    <ConversationList />
  </div>
</template>

<style scoped>
.page { max-width: 760px; margin: 0 auto; padding: calc(var(--space-24) + var(--space-4)) var(--gutter) 0; display: grid; gap: var(--space-6); }
.head h1 { font-size: clamp(2.2rem, 5vw, 3.4rem); margin: var(--space-2) 0 0; }
</style>
