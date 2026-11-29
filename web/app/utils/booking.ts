/** Règles de réservation partagées par les pages (module pur, testé avec node --test). */

/** Délai d'annulation gratuite (CONCEPTION Q4, `glowup.free_cancellation_hours`). */
export const FREE_CANCELLATION_HOURS = 24

/** Message d'annulation avant de payer : jamais de promesse intenable. */
export function cancellationNote(startsAt: string | Date, now: Date = new Date()): string {
  const hours = (new Date(startsAt).getTime() - now.getTime()) / 3_600_000
  return hours > FREE_CANCELLATION_HOURS
    ? "Annulation gratuite jusqu'à 24 h avant le rendez-vous."
    : "Rendez-vous dans moins de 24 h : il ne pourra plus être annulé en ligne. En cas d'empêchement, appelez le salon."
}
