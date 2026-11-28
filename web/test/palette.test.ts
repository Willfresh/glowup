import { test } from "node:test";
import assert from "node:assert/strict";
import { makePalette, contrastRatio, type Mode } from "../app/design/palette.ts";

const seeds: Record<string, string> = {
  bordeaux: "#6B1F3A",
  bleu: "#2563EB",
  vert: "#16A34A",
  jaune: "#FACC15",
  noir: "#0A0A0A",
  "vert néon": "#39FF14",
  "rose pâle": "#F9A8D4",
  orange: "#F97316",
  blanc: "#FFFFFF",
  gris: "#808080",
  violet: "#7C85F5",
  turquoise: "#0D9488",
};

for (const [name, hex] of Object.entries(seeds)) {
  for (const mode of ["light", "dark"] as Mode[]) {
    test(`${name} / ${mode} : contrastes valides`, () => {
      const c = makePalette(hex, mode);
      const atLeast = (label: string, a: string, b: string, min: number) =>
        assert.ok(contrastRatio(a, b) >= min, `${label} : ${contrastRatio(a, b).toFixed(2)} < ${min}`);

      atLeast("ink / bg", c.ink, c.bg, 4.5);
      atLeast("ink / surface", c.ink, c.surface, 4.5);
      atLeast("inkMuted / bg", c.inkMuted, c.bg, 4.5);
      atLeast("onInk / ink", c.onInk, c.ink, 4.5);
      atLeast("primary / bg", c.primary, c.bg, 4.5);
      atLeast("onPrimary / primary", c.onPrimary, c.primary, 4.5);
      atLeast("success / bg", c.success, c.bg, 4.5);
      atLeast("warning / bg", c.warning, c.bg, 4.5);
      atLeast("danger / bg", c.danger, c.bg, 4.5);
      atLeast("line / bg", c.line, c.bg, 1.05);
    });
  }
}

// Charte GlowUp : fond beige et encre imposés, rose décoratif à 3:1 minimum.
import { makeBrandPalette } from "../app/design/palette.ts";
import { brand } from "../brand.config.ts";

for (const mode of ["light", "dark"] as Mode[]) {
  test(`GlowUp / ${mode} : charte lisible`, () => {
    const p = makeBrandPalette(brand.primaryColor, mode, {
      lightBackground: brand.lightBackground,
      lightInk: brand.lightInk,
      decor: brand.decorColor,
    });
    if (mode === "light") assert.equal(p.bg, brand.lightBackground);
    for (const [label, fg, bg, min] of [
      ["ink / bg", p.ink, p.bg, 4.5],
      ["inkMuted / bg", p.inkMuted, p.bg, 4.5],
      ["primary / bg", p.primary, p.bg, 4.5],
      ["onPrimary / primary", p.onPrimary, p.primary, 4.5],
      ["danger / bg", p.danger, p.bg, 4.5],
      ["success / bg", p.success, p.bg, 4.5],
      ["decor / surface", p.decor, p.surface, 3],
    ] as const) {
      assert.ok(contrastRatio(fg, bg) >= min, `${label} : ${contrastRatio(fg, bg).toFixed(2)} < ${min}`);
    }
  });
}
