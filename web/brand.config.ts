import type { PresetName } from "./app/design/presets.ts";

/**
 * Paramètres de marque GlowUp (mêmes valeurs que mobile/lib/core/config/app_config.dart).
 * Après modification : `npm run theme` régénère app/design/theme.generated.css.
 */
export const brand = {
  name: "GlowUp",
  /** Café : toute la palette en dérive */
  primaryColor: "#7B4B2A",
  /** Fond beige et encre noir doux imposés en mode clair */
  lightBackground: "#F5EBDC",
  lightInk: "#2B2B2B",
  /** Rose poudré : décoratif seulement (jamais pour une action) */
  decorColor: "#D9A99B",
  preset: "glowup" as PresetName,
  immersion: "subtle" as "none" | "subtle" | "hero-3d" | "full-3d" | undefined,
  currencyCode: "XOF",
  locale: "fr-TG",
};
