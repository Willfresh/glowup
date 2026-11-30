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
