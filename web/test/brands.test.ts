import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, readdirSync, statSync } from 'node:fs'
import { join } from 'node:path'

function files(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    return statSync(path).isDirectory() ? files(path) : /\.(vue|ts)$/.test(name) ? [path] : []
  })
}

test('mobile money : T-Money s\'appelle Mixx et Togocom s\'appelle Yas (changement de marque de 2024)', () => {
  const old = files('app').filter((f) => /T-Money|T Money|Togocom/.test(readFileSync(f, 'utf8')))
  assert.deepEqual(old, [])
})
