import { brand } from "../../brand.config";

/** Symboles préférés à ceux d'Intl (ex. « FCFA » au lieu de « F CFA » ou « XOF »). */
const SYMBOLS: Record<string, string> = { XOF: "FCFA", XAF: "FCFA" };

/**
 * Formate un montant exprimé en unité principale (18500 pour 18 500 FCFA).
 * Ne jamais concaténer un symbole à la main : tout prix passe par cette fonction.
 */
export function formatMoney(
  amount: number,
  currency: string = brand.currencyCode,
  locale: string = brand.locale,
): string {
  const fmt = new Intl.NumberFormat(locale, {
    style: "currency",
    currency,
    // Montants entiers sans décimales (₦1,850,000 plutôt que ₦1,850,000.00)
    ...(Number.isInteger(amount) ? { minimumFractionDigits: 0, maximumFractionDigits: 0 } : {}),
  });
  const symbol = SYMBOLS[currency.toUpperCase()];
  if (!symbol) return fmt.format(amount);
  return fmt
    .formatToParts(amount)
    .map((p) => (p.type === "currency" ? symbol : p.value))
    .join("")
    .replace(/\s+/g, " ");
}
