/**
 * Palette dérivée de la couleur principale (espace OKLCH).
 * Aucune dépendance. Syntaxe TypeScript « effaçable » (exécutable avec Node ≥ 22.18).
 *
 * Les constantes (L, C) sont des points de départ à ajuster au rendu :
 * elles passent test/palette.test.ts (12 couleurs × 2 modes).
 */

export type Mode = "light" | "dark";

export interface Palette {
  primary: string;
  onPrimary: string;
  primarySoft: string;
  ink: string;
  onInk: string;
  inkMuted: string;
  bg: string;
  surface: string;
  line: string;
  success: string;
  warning: string;
  danger: string;
}

type RGB = [number, number, number];

// ---------- Conversions ----------

const toLinear = (c: number): number =>
  c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
const fromLinear = (c: number): number =>
  c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;

export function hexToRgb(hex: string): RGB {
  const h = hex.replace("#", "");
  const full = h.length === 3 ? h.split("").map((x) => x + x).join("") : h;
  return [0, 2, 4].map((i) => parseInt(full.slice(i, i + 2), 16) / 255) as RGB;
}

export function rgbToHex([r, g, b]: RGB): string {
  const to = (v: number) =>
    Math.round(Math.min(1, Math.max(0, v)) * 255)
      .toString(16)
      .padStart(2, "0");
  return `#${to(r)}${to(g)}${to(b)}`;
}

export function hexToOklch(hex: string): { L: number; C: number; H: number } {
  const [r, g, b] = hexToRgb(hex).map(toLinear) as RGB;
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s;
  const a = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
  const bb = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
  const C = Math.hypot(a, bb);
  const H = C < 1e-4 ? 0 : ((Math.atan2(bb, a) * 180) / Math.PI + 360) % 360;
  return { L, C, H };
}

function oklchToLinear(L: number, C: number, H: number): RGB {
  const a = C * Math.cos((H * Math.PI) / 180);
  const b = C * Math.sin((H * Math.PI) / 180);
  const l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
  const m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
  const s = Math.pow(L - 0.0894841775 * a - 1.291485548 * b, 3);
  return [
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
  ];
}

const inGamut = (rgb: RGB): boolean => rgb.every((v) => v >= -0.0001 && v <= 1.0001);

/** OKLCH → hex, avec réduction de chroma pour rester dans le gamut sRGB. */
export function oklchToHex(L: number, C: number, H: number): string {
  let c = C;
  let lin = oklchToLinear(L, c, H);
  for (let i = 0; i < 40 && !inGamut(lin); i++) {
    c *= 0.93;
    lin = oklchToLinear(L, c, H);
  }
  return rgbToHex(lin.map(fromLinear) as RGB);
}

// ---------- Contraste WCAG ----------

export function luminance(hex: string): number {
  const [r, g, b] = hexToRgb(hex).map(toLinear) as RGB;
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function contrastRatio(a: string, b: string): number {
  const la = luminance(a);
  const lb = luminance(b);
  return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

/** Ajuste la luminosité (L) par pas de 0.01 jusqu'au contraste voulu. */
function ensureContrast(
  L: number,
  C: number,
  H: number,
  background: string,
  min: number,
  darken: boolean,
): string {
  let l = L;
  let hex = oklchToHex(l, C, H);
  for (let i = 0; i < 100 && contrastRatio(hex, background) < min; i++) {
    l = Math.min(1, Math.max(0, l + (darken ? -0.01 : 0.01)));
    hex = oklchToHex(l, C, H);
  }
  return hex;
}

// ---------- Palette ----------

export function makePalette(seedHex: string, mode: Mode = "light"): Palette {
  const dark = mode === "dark";
  const seed = hexToOklch(seedHex);
  const H = seed.H;

  const bg = dark ? oklchToHex(0.16, 0.012, H) : oklchToHex(0.975, 0.012, H);
  const surface = dark ? oklchToHex(0.2, 0.014, H) : "#ffffff";
  const ink = dark ? oklchToHex(0.96, 0.01, H) : oklchToHex(0.18, 0.02, H);
  const line = dark ? oklchToHex(0.27, 0.014, H) : oklchToHex(0.91, 0.012, H);
  const inkMuted = ensureContrast(dark ? 0.72 : 0.5, 0.02, H, bg, 4.5, !dark);

  const primary = ensureContrast(
    dark ? Math.max(seed.L, 0.72) : seed.L,
    seed.C,
    H,
    bg,
    4.5,
    !dark,
  );
  const primarySoft = dark
    ? oklchToHex(0.28, Math.min(seed.C * 0.4, 0.06), H)
    : oklchToHex(0.94, Math.min(seed.C * 0.4, 0.05), H);

  const white = "#ffffff";
  const darkText = oklchToHex(0.15, 0.015, H);
  const onPrimary = contrastRatio(white, primary) >= contrastRatio(darkText, primary) ? white : darkText;

  const semantic = (hue: number): string =>
    ensureContrast(dark ? 0.74 : 0.45, 0.13, hue, bg, 4.5, !dark);

  return {
    primary,
    onPrimary,
    primarySoft,
    ink,
    onInk: bg,
    inkMuted,
    bg,
    surface,
    line,
    success: semantic(150),
    warning: semantic(75),
    danger: semantic(25),
  };
}

/**
 * Surcharges de marque (même logique que l'app mobile `AppPalette.fromSeed`) :
 * fond et encre imposés en clair, couleur décorative (jamais pour une action)
 * ramenée à un contraste 3:1 sur la surface. Les textes atténués et la couleur
 * principale sont recalculés pour rester lisibles sur le nouveau fond.
 */
export interface BrandOverrides {
  lightBackground?: string;
  lightInk?: string;
  decor?: string;
}

export interface BrandPalette extends Palette {
  decor: string;
  decorSoft: string;
}

export function makeBrandPalette(seedHex: string, mode: Mode, o: BrandOverrides = {}): BrandPalette {
  const base = makePalette(seedHex, mode);
  const dark = mode === "dark";
  const H = hexToOklch(seedHex).H;
  let p: Palette = base;

  if (!dark && (o.lightBackground || o.lightInk)) {
    const bg = o.lightBackground ?? base.bg;
    const bgL = hexToOklch(bg);
    const seed = hexToOklch(seedHex);
    p = {
      ...base,
      bg,
      ink: o.lightInk ?? base.ink,
      onInk: bg,
      line: oklchToHex(Math.max(0, bgL.L - 0.07), bgL.C, bgL.H),
      inkMuted: ensureContrast(0.5, 0.02, H, bg, 4.5, true),
      primary: ensureContrast(seed.L, seed.C, H, bg, 4.5, true),
    };
    p.onPrimary = contrastRatio("#ffffff", p.primary) >= contrastRatio(p.ink, p.primary) ? "#ffffff" : p.ink;
  }

  const d = hexToOklch(o.decor ?? seedHex);
  const decor = ensureContrast(dark ? Math.max(d.L, 0.7) : d.L, d.C, d.H, p.surface, 3, !dark);
  const decorSoft = dark ? oklchToHex(0.3, Math.min(d.C * 0.5, 0.05), d.H) : oklchToHex(0.93, Math.min(d.C * 0.5, 0.04), d.H);
  return { ...p, decor, decorSoft };
}

const kebab = (s: string): string => s.replace(/[A-Z]/g, (m) => "-" + m.toLowerCase());

/** Sérialise une palette en variables CSS (`--color-primary`, …). */
export function paletteToCssVars(p: Palette): string {
  return Object.entries(p)
    .map(([k, v]) => `  --color-${kebab(k)}: ${v};`)
    .join("\n");
}
