// https://nuxt.com/docs/api/configuration/nuxt-config
export default defineNuxtConfig({
  compatibilityDate: '2025-07-15',
  devtools: { enabled: false },
  css: ['~/design/base.css'],
  app: {
    // Transition douce entre les pages (désactivée si « réduire les animations », voir base.css).
    pageTransition: { name: 'page', mode: 'out-in' },
    head: {
      htmlAttrs: { lang: 'fr', 'data-theme': 'light' },
      title: 'GlowUp',
      meta: [
        { name: 'viewport', content: 'width=device-width, initial-scale=1' },
        { name: 'theme-color', content: '#7B4B2A' },
      ],
      link: [
        { rel: 'icon', type: 'image/svg+xml', href: '/favicon.svg' },
        { rel: 'apple-touch-icon', href: '/apple-touch-icon.png' },
      ],
    },
  },
  runtimeConfig: {
    public: {
      // URL de l'API Laravel (surchargée par NUXT_PUBLIC_API_BASE en production).
      apiBase: 'http://localhost:8010/api/v1',
    },
  },
  // L'admin est une application privée : rendu côté navigateur, jamais indexée.
  routeRules: {
    '/admin/**': { ssr: false, headers: { 'X-Robots-Tag': 'noindex' } },
  },
})
