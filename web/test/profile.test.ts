import { test } from 'node:test'
import assert from 'node:assert/strict'
import { notificationSummary, passwordStrength, profileCompletion } from '../app/utils/profile.ts'

/** Profil haut de gamme (docs/CONCEPTION.md §20). */
test('complétion du profil : vraies étapes, la prochaine en premier', () => {
  const empty = profileCompletion({})
  assert.deepEqual([empty.done, empty.total, empty.next?.tab], [0, 4, 'profil'])
  assert.equal(profileCompletion({ photo: 'p' }).next?.tab, 'beaute')
  const full = profileCompletion({ photo: 'p', email: 'a@b.tg', beauty_profile: { hair_type: 'crépus' }, payment_phone: '+22890000001' })
  assert.deepEqual([full.done, full.next], [4, null])
})

test('résumé des notifications', () => {
  assert.equal(notificationSummary({}), 'Toutes activées')
  assert.equal(notificationSummary({ notification_prefs: { messages: false, bookings: true } }), 'Messages : coupées')
  assert.equal(notificationSummary({ notification_prefs: { messages: false, orders: false } }), '2 catégories coupées')
})

test('solidité du mot de passe', () => {
  assert.equal(passwordStrength(''), 0)
  assert.equal(passwordStrength('abc'), 1)
  assert.equal(passwordStrength('abcdefg1'), 2)
  assert.equal(passwordStrength('abcdefgh1234!'), 4)
})
