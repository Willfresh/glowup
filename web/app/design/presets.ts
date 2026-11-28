/**
 * Presets de style : ils changent les tokens non-couleur (rayons, typographie, densité, mouvement).
 * La couleur vient toujours de `PRIMARY_COLOR` via palette.ts.
 * Valeurs de départ, à ajuster au rendu.
 */

export type PresetName =
  | "editorial-minimal"
  | "bold-energetic"
  | "soft-playful"
  | "dense-data"
  | "luxe-dark"
  | "glowup";

export interface Preset {
  label: string;
  /** Rayons en px */
  radius: { sm: number; md: number; lg: number; pill: number };
  /** Polices Google Fonts proposées (à remplacer par un choix de marque si besoin) */
  fonts: { display: string; body: string; mono: string };
  /** Poids et interlignage des titres */
  display: { weight: number; tracking: string; leading: number };
  /** Échelle de typographie : ratio entre niveaux */
  typeScale: number;
  /** Densité : multiplie les espacements (1 = standard) */
  density: number;
  /** Mouvement : durée de base en ms et amplitude des déplacements (0..1) */
  motion: { base: number; intensity: number };
  /** Mode de couleur par défaut */
  mode: "light" | "dark";
  /** Immersion 3D recommandée pour ce style */
  immersion: "none" | "subtle" | "hero-3d" | "full-3d";
}

export const presets: Record<PresetName, Preset> = {
  "editorial-minimal": {
    label: "Éditorial minimal : épuré, photos, typographie soignée",
    radius: { sm: 6, md: 12, lg: 24, pill: 999 },
    fonts: { display: "Fraunces", body: "Inter Tight", mono: "JetBrains Mono" },
    display: { weight: 500, tracking: "-0.02em", leading: 1.05 },
    typeScale: 1.25,
    density: 1,
    motion: { base: 500, intensity: 0.5 },
    mode: "light",
    immersion: "subtle",
  },
  "bold-energetic": {
    label: "Bold / énergique : gros titres, contrastes forts, mouvement vif",
    radius: { sm: 4, md: 8, lg: 16, pill: 999 },
    fonts: { display: "Space Grotesk", body: "DM Sans", mono: "Space Mono" },
    display: { weight: 700, tracking: "-0.035em", leading: 0.95 },
    typeScale: 1.333,
    density: 1,
    motion: { base: 400, intensity: 0.9 },
    mode: "light",
    immersion: "hero-3d",
  },
  "soft-playful": {
    label: "Doux / ludique : pastel, très arrondi, rebonds",
    radius: { sm: 12, md: 20, lg: 32, pill: 999 },
    fonts: { display: "Bricolage Grotesque", body: "Nunito Sans", mono: "DM Mono" },
    display: { weight: 600, tracking: "-0.01em", leading: 1.1 },
    typeScale: 1.2,
    density: 1.1,
    motion: { base: 450, intensity: 0.8 },
    mode: "light",
    immersion: "subtle",
  },
  "dense-data": {
    label: "Dense / produit : grilles, tableaux, peu d'animation",
    radius: { sm: 2, md: 4, lg: 8, pill: 999 },
    fonts: { display: "IBM Plex Sans", body: "IBM Plex Sans", mono: "IBM Plex Mono" },
    display: { weight: 600, tracking: "-0.01em", leading: 1.15 },
    typeScale: 1.125,
    density: 0.85,
    motion: { base: 200, intensity: 0.2 },
    mode: "light",
    immersion: "none",
  },
  "luxe-dark": {
    label: "Luxe sombre : fond sombre, serif, scène 3D, mouvement lent",
    radius: { sm: 2, md: 4, lg: 8, pill: 999 },
    fonts: { display: "Cormorant Garamond", body: "Manrope", mono: "DM Mono" },
    display: { weight: 400, tracking: "0.01em", leading: 1.05 },
    typeScale: 1.333,
    density: 1.15,
    motion: { base: 800, intensity: 0.6 },
    mode: "dark",
    immersion: "full-3d",
  },
  // Charte GlowUp (identique à l'app mobile) : serif Playfair, Poppins, rayons doux.
  glowup: {
    label: "GlowUp : café, beige, serif élégant, cartes arrondies",
    radius: { sm: 12, md: 20, lg: 28, pill: 999 },
    fonts: { display: "Playfair Display", body: "Poppins", mono: "ui-monospace" },
    display: { weight: 600, tracking: "-0.01em", leading: 1.1 },
    typeScale: 1.25,
    density: 1,
    motion: { base: 400, intensity: 0.5 },
    mode: "light",
    immersion: "subtle",
  },
};
