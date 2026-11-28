<script setup lang="ts">
defineProps<{ tone: string; label: string }>()
</script>

<template>
  <span class="pill" :class="`pill--${tone}`">{{ label }}</span>
</template>
