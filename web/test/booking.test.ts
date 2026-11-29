import { test } from 'node:test'
import assert from 'node:assert/strict'
import { cancellationNote } from '../app/utils/booking.ts'

const now = new Date('2026-11-29T14:00:00Z')

test("annulation gratuite promise seulement à plus de 24 h", () => {
  assert.match(cancellationNote('2026-12-01T09:00:00Z', now), /^Annulation gratuite/)
  assert.match(cancellationNote('2026-11-30T09:00:00Z', now), /moins de 24 h/)
})
