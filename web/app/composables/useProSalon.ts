/**
 * Salon du compte connecté (espace salon du site), partagé entre les pages.
 * `undefined` = pas encore chargé ; `null` = ce compte n'a pas encore créé son salon.
 */
export function useProSalon() {
  const salon = useState<any | null | undefined>('pro-salon', () => undefined)

  async function load(force = false) {
    if (salon.value !== undefined && !force) return salon.value
    try {
      salon.value = (await api<{ data: any }>('/pro/salon')).data
    } catch (e: any) {
      if (e.status === 404) salon.value = null
      else throw e
    }
    return salon.value
  }

  return { salon, load, set: (s: any) => { salon.value = s } }
}

export const salonStatusLabels: Record<string, { label: string; tone: string; text: string }> = {
  pending: { label: 'En cours de validation', tone: 'warning', text: "L'équipe GlowUp vérifie votre salon. Il sera visible des clientes dès qu'il sera validé." },
  approved: { label: 'En ligne', tone: 'success', text: 'Votre salon est visible et réservable.' },
  rejected: { label: 'Refusé', tone: 'danger', text: 'Corrigez votre fiche selon le motif indiqué : elle repassera en validation.' },
  suspended: { label: 'Suspendu', tone: 'danger', text: "Votre salon n'est plus visible. Contactez l'équipe GlowUp." },
}
