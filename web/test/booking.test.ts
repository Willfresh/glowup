import { test } from 'node:test'
import assert from 'node:assert/strict'
import { cancellationNote, proBookingStatus } from '../app/utils/booking.ts'

const now = new Date('2026-11-29T14:00:00Z')

test("annulation gratuite promise seulement à plus de 24 h", () => {
  assert.match(cancellationNote('2026-12-01T09:00:00Z', now), /^Annulation gratuite/)
  assert.match(cancellationNote('2026-11-30T09:00:00Z', now), /moins de 24 h/)
})

test("agenda du salon : chaque statut de rendez-vous a un libellé lisible, jamais le code brut", () => {
  for (const status of ['pending_payment', 'confirmed', 'completed', 'no_show', 'cancelled', 'expired']) {
    const { label } = proBookingStatus(status)
    assert.ok(label && !label.includes('_') && label !== status, `${status} → ${label}`)
  }
  assert.deepEqual(proBookingStatus('pending_payment'), { label: 'Paiement en attente', tone: 'warning' })
  assert.equal(proBookingStatus('inconnu').label, 'Autre')
})
