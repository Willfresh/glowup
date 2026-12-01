/** Profil haut de gamme (CONCEPTION §20) : fonctions pures, testées avec node --test. */

export interface ProfileUser {
  photo?: string | null
  email?: string | null
  beauty_profile?: Record<string, string> | null
  payment_phone?: string | null
  notification_prefs?: Record<string, boolean> | null
}

/** Catégories de notifications réglables (clé API, libellé, exemple). */
export const notificationCategories: [string, string, string][] = [
  ['bookings', 'Rendez-vous', 'Confirmation, rappel de la veille, annulation'],
  ['messages', 'Messages', "Nouveau message d'un salon"],
  ['orders', 'Commandes', 'Commande confirmée, prête, livrée'],
  ['reviews', 'Avis', "Demande d'avis après un rendez-vous, réponse du salon"],
]

/** Champs du profil beauté (clé API, libellé, exemple, suggestions). */
export const beautyFields: [string, string, string, string[]][] = [
  ['hair_type', 'Type de cheveux', 'Crépus, frisés, défrisés, locks…', ['Crépus', 'Frisés', 'Bouclés', 'Défrisés', 'Locks', 'Lisses']],
  ['hair_length', 'Longueur', 'Courts, mi-longs, longs', ['Très courts', 'Courts', 'Mi-longs', 'Longs']],
  ['sensitivities', 'Sensibilités, allergies', 'Cuir chevelu sensible, allergie au henné…', []],
  ['preferences', 'Préférences', 'Tresses pas trop serrées, produits naturels…', []],
]

export interface ProfileStep { label: string; tab: string }

/** Complétion du profil : uniquement des éléments réels et utiles, la prochaine étape en premier. */
export function profileCompletion(user: ProfileUser): { done: number; total: number; next: ProfileStep | null } {
  const steps: [boolean, ProfileStep][] = [
    [!!user.photo, { label: 'Ajoutez une photo : les salons vous reconnaissent.', tab: 'profil' }],
    [Object.keys(user.beauty_profile ?? {}).length > 0, { label: 'Décrivez vos cheveux et vos préférences.', tab: 'beaute' }],
    [!!user.payment_phone, { label: 'Enregistrez votre numéro mobile money.', tab: 'paiement' }],
    [!!user.email, { label: 'Ajoutez un e-mail pour recevoir vos confirmations.', tab: 'profil' }],
  ]
  const missing = steps.filter(([ok]) => !ok)
  return { done: steps.length - missing.length, total: steps.length, next: missing[0]?.[1] ?? null }
}

/** « Toutes activées », « Messages : coupées », « 2 catégories coupées ». */
export function notificationSummary(user: ProfileUser): string {
  const off = notificationCategories.filter(([key]) => user.notification_prefs?.[key] === false).map(([, label]) => label)
  if (!off.length) return 'Toutes activées'
  if (off.length === 1) return `${off[0]} : coupées`
  return `${off.length} catégories coupées`
}

/** Solidité d'un mot de passe, de 0 (vide) à 4. */
export function passwordStrength(p: string): number {
  if (!p) return 0
  let score = 0
  if (p.length >= 8) score++
  if (p.length >= 12) score++
  if (/[A-Za-z]/.test(p) && /[0-9]/.test(p)) score++
  if (/[^A-Za-z0-9]/.test(p)) score++
  return Math.min(4, Math.max(1, score))
}

/** Questions fréquentes : uniquement les règles réelles de GlowUp (CONCEPTION). */
export const faq: [string, string][] = [
  ['Comment réserver ?', 'Choisissez un salon, une prestation puis un créneau libre. Le créneau vous est gardé 15 minutes le temps de payer en T-Money ou Flooz.'],
  ['Puis-je annuler un rendez-vous ?', "Oui, gratuitement jusqu'à 24 h avant. Si vous aviez payé, GlowUp vous rembourse. Moins de 24 h avant, appelez directement le salon."],
  ['Et si le salon annule ?', 'Vous êtes prévenue tout de suite et, si vous aviez payé, GlowUp vous rembourse.'],
  ['Les salons sont-ils vérifiés ?', "Oui : l'équipe GlowUp valide chaque salon (photos, prestations, prix, horaires) avant qu'il soit visible."],
  ['Comment fonctionne la boutique ?', "Vous commandez les articles d'un salon, puis vous les retirez sur place ou vous vous faites livrer. Vous payez au retrait, ou en ligne une fois la commande confirmée par le salon."],
  ['Qui voit mon profil beauté ?', "Personne, sauf si vous activez le partage : alors seuls les salons où vous avez rendez-vous le voient, dans leur agenda. Il n'apparaît jamais dans une notification."],
  ['Un message me dérange, que faire ?', "Cliquez sur « Signaler » sous le message : l'équipe GlowUp l'examine. L'autre personne n'est pas prévenue."],
].map(([q, a]) => [q.replace(' ?', ' ?'), a])
