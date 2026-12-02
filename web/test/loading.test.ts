import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, readdirSync, statSync } from 'node:fs'
import { join } from 'node:path'

/** Tous les composants et pages Vue de l'appli. */
function vueFiles(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    if (statSync(path).isDirectory()) return vueFiles(path)
    return path.endsWith('.vue') ? [path] : []
  })
}

test('une barre de progression aux couleurs de GlowUp s\'affiche pendant les changements de page', () => {
  const app = readFileSync('app/app.vue', 'utf8')
  assert.match(app, /<NuxtLoadingIndicator[^>]*color="var\(--color-primary\)"/)
})

test('aucun écran n\'affiche un simple texte « Chargement… » : un skeleton montre la forme du contenu', () => {
  const offenders = vueFiles('app').filter((file) =>
    // Texte affiché tel quel entre deux balises (les attributs aria-label restent permis).
    />\s*Chargement[^<]*…\s*</.test(readFileSync(file, 'utf8')),
  )
  assert.deepEqual(offenders, [])
})
