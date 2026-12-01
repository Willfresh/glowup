import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mergeMessages, whatsappUrl } from '../app/utils/messages.ts'

test('WhatsApp : numéro sans « + », texte encodé ; numéro absent ou trop court → rien', () => {
  assert.equal(whatsappUrl('+228 91 00 00 00', 'Bonjour, RDV GU1'), 'https://wa.me/22891000000?text=Bonjour%2C%20RDV%20GU1')
  assert.equal(whatsappUrl(null, 'x'), null)
  assert.equal(whatsappUrl('12', 'x'), null)
})

test('nouveaux messages ajoutés sans doublon', () => {
  const m = (id: number) => ({ id, body: `m${id}`, mine: false, created_at: '2026-12-07T09:00:00Z' })
  assert.deepEqual(mergeMessages([m(1), m(2)], [m(2), m(3)]).map((x) => x.id), [1, 2, 3])
})

// ---------- Messagerie haut de gamme (§20) ----------
import { applyRead, dayLabel, durationText, responseTimeLabel, searchConversations, startsNewDay } from '../app/utils/messages.ts'

test('statut lu : mes messages jusqu\'au « lu jusqu\'à » de l\'autre côté', () => {
  const m = (id: number, mine: boolean) => ({ id, body: 'x', mine, created_at: '2026-12-07T09:00:00Z' })
  assert.deepEqual(applyRead([m(1, true), m(2, false), m(3, true)], 2).map((x) => x.read), [true, undefined, false])
})

test('séparateurs de jour', () => {
  const now = new Date(2026, 11, 7, 15)
  assert.equal(dayLabel(new Date(2026, 11, 7, 9).toISOString(), now), "Aujourd'hui")
  assert.equal(dayLabel(new Date(2026, 11, 6, 23).toISOString(), now), 'Hier')
  assert.equal(dayLabel(new Date(2026, 11, 1, 10).toISOString(), now), 'mardi 1 décembre')
  const at = (d: Date) => ({ id: 1, body: 'x', mine: true, created_at: d.toISOString() })
  const list = [at(new Date(2026, 11, 6, 10)), at(new Date(2026, 11, 6, 11)), at(new Date(2026, 11, 7, 8))]
  assert.deepEqual(list.map((_, i) => startsNewDay(list, i)), [true, false, true])
})

test('recherche dans les conversations, sans accents ni casse', () => {
  const c = (name: string, body: string) => ({ salon: { name }, last_message: { body } })
  const items = [c('Élégance by Dédé', 'À samedi'), c('Kossi Barber', 'Les mèches sont comprises')]
  assert.equal(searchConversations(items, 'elegance').length, 1)
  assert.equal(searchConversations(items, 'MECHES')[0]!.salon.name, 'Kossi Barber')
  assert.equal(searchConversations(items, '  ').length, 2)
})

test('délai de réponse et durée', () => {
  assert.equal(responseTimeLabel(null), null)
  assert.equal(responseTimeLabel(40), "Répond en général en moins d'une heure")
  assert.equal(responseTimeLabel(600), 'Répond en général dans la journée')
  assert.equal(durationText(45), '45 min')
  assert.equal(durationText(90), '1 h 30')
  assert.equal(durationText(240), '4 h')
})
