import { test } from 'node:test'
import assert from 'node:assert/strict'
import { areaLabel, areaQuery, cityArea, fold, nearArea, parseArea, sortCities, type City } from '../app/utils/area.ts'

const city = (name: string, slug: string, n: number, lat = 6.9, lng = 0.63): City =>
  ({ name, slug, region: 'Plateaux', latitude: lat, longitude: lng, salons_count: n })

test('L1 : la position est arrondie à ~1 km', () => {
  assert.deepEqual(nearArea(6.137512, 1.212345), { mode: 'near', lat: 6.14, lng: 1.21 })
  assert.deepEqual(areaQuery(nearArea(6.137512, 1.212345)), { lat: 6.14, lng: 1.21 })
})

test('ville avec salons : filtre ; sans salon : les plus proches de son centre (L3)', () => {
  assert.deepEqual(areaQuery(cityArea(city('Kpalimé', 'kpalime', 2))), { city: 'kpalime' })
  assert.deepEqual(areaQuery(cityArea(city('Notsé', 'notse', 0, 6.95, 1.1667))), { lat: 6.95, lng: 1.17 })
  assert.deepEqual(areaQuery(null), {})
})

test('libellés', () => {
  assert.equal(areaLabel(null), 'Tout le Togo')
  assert.equal(areaLabel(nearArea(6.1, 1.2)), 'Autour de moi')
  assert.equal(areaLabel(cityArea(city('Kpalimé', 'kpalime', 1))), 'Kpalimé')
})

test('zone sauvegardée relue à l’identique, données abîmées ignorées', () => {
  for (const a of [nearArea(6.14, 1.21), cityArea(city('Kpalimé', 'kpalime', 1)), cityArea(city('Notsé', 'notse', 0))]) {
    assert.deepEqual(parseArea(JSON.stringify(a)), a)
  }
  assert.equal(parseArea(null), null)
  assert.equal(parseArea('{pas du json'), null)
  assert.equal(parseArea('{"mode":"near"}'), null)
  assert.equal(parseArea('{"mode":"city","slug":1}'), null)
})

test('recherche de ville sans accents ni majuscules', () => {
  assert.equal(fold('Kpalimé'), 'kpalime')
  assert.ok(fold('Guérin-Kouka').includes(fold('GUERIN')))
})

test('villes avec salons d’abord, les plus fournies en tête', () => {
  const sorted = sortCities([city('Aného', 'aneho', 0), city('Kara', 'kara', 1), city('Lomé', 'lome', 6), city('Adéta', 'adeta', 0)])
  assert.deepEqual(sorted.map((c) => c.slug), ['lome', 'kara', 'adeta', 'aneho'])
})
