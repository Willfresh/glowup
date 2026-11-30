import { test } from 'node:test'
import assert from 'node:assert/strict'
import { webLink } from '../app/utils/links.ts'

test('lien de notification de l\'appli → page du site (cliente)', () => {
  assert.equal(webLink('/booking/GUAB12CD', 'client'), '/rdv/GUAB12CD')
  assert.equal(webLink('/orders/GCAB12CD', 'client'), '/commandes/GCAB12CD')
  assert.equal(webLink('/messages/4', 'client'), '/messages/4')
  assert.equal(webLink('/salon/maison-akossiwa', 'client'), '/salons/maison-akossiwa')
  assert.equal(webLink(null, 'client'), null)
})

test('lien de notification → espace salon du site', () => {
  assert.equal(webLink('/booking/GUAB12CD', 'salon'), '/mon-salon/agenda')
  assert.equal(webLink('/pro/orders/GCAB12CD', 'salon'), '/mon-salon/commandes/GCAB12CD')
  assert.equal(webLink('/pro/messages/4', 'salon'), '/mon-salon/messages/4')
  assert.equal(webLink('/messages/4', 'salon'), '/mon-salon/messages/4')
  assert.equal(webLink('/pro/reviews', 'salon'), '/mon-salon/avis')
  assert.equal(webLink('/pro/salon', 'salon'), '/mon-salon')
  assert.equal(webLink('/pro/agenda', 'salon'), '/mon-salon/agenda')
})
