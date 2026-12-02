<template>
  <NuxtRouteAnnouncer />
  <!-- Barre fine en haut de l'écran pendant qu'une page attend ses données. -->
  <NuxtLoadingIndicator color="var(--color-primary)" :height="3" />
  <NuxtLayout>
    <NuxtPage />
  </NuxtLayout>
</template>
