import { formatMoney } from '~/design/money'

export { formatMoney }

const TZ = 'Africa/Lome'

/** « lun. 7 déc. 2026 » */
export const formatDate = (iso?: string | null) =>
  iso ? new Intl.DateTimeFormat('fr-FR', { timeZone: TZ, weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' }).format(new Date(iso)) : '—'

/** « 7 déc., 10:30 » */
export const formatDateTime = (iso?: string | null) =>
  iso ? new Intl.DateTimeFormat('fr-FR', { timeZone: TZ, day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }).format(new Date(iso)) : '—'

export const salonStatus: Record<string, { label: string; tone: string }> = {
  pending: { label: 'À valider', tone: 'warning' },
  approved: { label: 'En ligne', tone: 'success' },
  rejected: { label: 'Refusé', tone: 'danger' },
  suspended: { label: 'Suspendu', tone: 'danger' },
  deleted: { label: 'Supprimé', tone: 'neutral' },
}

export const salonTypes: Record<string, string> = {
  coiffure: 'Coiffure', institut: 'Institut', barbier: 'Barbier', independant: 'Indépendant',
}

export const roleLabels: Record<string, string> = { client: 'Client', salon: 'Professionnel', admin: 'Admin' }

export const subjectLabels: Record<string, string> = { salon: 'Salon', user: 'Compte', booking: 'Réservation', review: 'Avis', message: 'Message', payment: 'Paiement', order: 'Commande' }

export const weekdays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche']

export const actionLabels: Record<string, string> = {
  'salon.approve': 'Salon validé',
  'salon.reject': 'Salon refusé',
  'salon.suspend': 'Salon suspendu',
  'salon.reactivate': 'Salon réactivé',
  'user.suspend': 'Compte suspendu',
  'user.reactivate': 'Compte réactivé',
  'booking.refunded': 'Remboursement effectué',
  'review.hide': 'Avis masqué',
  'review.restore': 'Avis remis en ligne',
  'review.dismiss': "Signalement d'avis classé",
  'message.hide': 'Message retiré',
  'message.dismiss': 'Signalement de message classé',
  'payment.refunded': 'Paiement en double remboursé',
  'order.refunded': 'Commande remboursée',
}
