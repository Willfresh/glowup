import { test } from 'node:test'
import assert from 'node:assert/strict'
import { directionsUrl, hiddenText, splitForMap, TILES } from '../app/utils/map.ts'

const s = (id: number, exact: boolean) => ({ id, slug: `s${id}`, name: `Salon ${id}`, latitude: 6.13, longitude: 1.22, location_exact: exact })

test('M1 : seuls les salons à position exacte vont sur la carte', () => {
  const { onMap, hidden } = splitForMap([s(1, true), s(2, false), s(3, true)])
  assert.deepEqual(onMap.map((x) => x.id), [1, 3])
  assert.equal(hidden, 1)
  assert.equal(hiddenText(1), "1 salon sans position précise n'est pas sur la carte.")
  assert.equal(hiddenText(3), '3 salons sans position précise ne sont pas sur la carte.')
  assert.equal(hiddenText(0), null)
})

test('M2 : tuiles configurables, toujours créditées', () => {
  assert.match(TILES.url, /\{z\}\/\{x\}\/\{y\}/)
  assert.match(TILES.attribution, /OpenStreetMap/)
})

test('itinéraire', () => {
  assert.equal(directionsUrl(6.1721, 1.214), 'https://www.google.com/maps/dir/?api=1&destination=6.1721,1.214')
})
