// Génère src/design/theme.generated.css à partir de brand.config.ts.
// Usage : npm run theme
import { writeFileSync } from "node:fs";
import { brand } from "../brand.config.ts";
import { makeBrandPalette, paletteToCssVars } from "../app/design/palette.ts";
import { presets } from "../app/design/presets.ts";

const preset = presets[brand.preset];
const overrides = { lightBackground: brand.lightBackground, lightInk: brand.lightInk, decor: brand.decorColor };
const light = makeBrandPalette(brand.primaryColor, "light", overrides);
const dark = makeBrandPalette(brand.primaryColor, "dark", overrides);
const defaultDark = preset.mode === "dark";

const typeVars = Array.from({ length: 8 }, (_, i) => {
  const step = i - 2; // -2 .. 5, base = 0
  const size = Math.pow(preset.typeScale, step);
  return `  --step-${step}: ${size.toFixed(3)}rem;`;
}).join("\n");

const css = `/* GÉNÉRÉ par tool/generate-theme.ts : ne pas modifier à la main. */
:root {
${paletteToCssVars(defaultDark ? dark : light)}
  color-scheme: ${defaultDark ? "dark" : "light"};

  --font-display: "${preset.fonts.display}", ui-serif, Georgia, serif;
  --font-body: "${preset.fonts.body}", system-ui, sans-serif;
  --font-mono: "${preset.fonts.mono}", ui-monospace, monospace;

  --radius-sm: ${preset.radius.sm}px;
  --radius-md: ${preset.radius.md}px;
  --radius-lg: ${preset.radius.lg}px;
  --radius-pill: ${preset.radius.pill}px;

  --display-weight: ${preset.display.weight};
  --display-tracking: ${preset.display.tracking};
  --display-leading: ${preset.display.leading};

  --density: ${preset.density};
  --motion-base: ${preset.motion.base}ms;
  --motion-intensity: ${preset.motion.intensity};
${typeVars}
}

@media (prefers-color-scheme: ${defaultDark ? "light" : "dark"}) {
  :root[data-theme="auto"] {
${paletteToCssVars(defaultDark ? light : dark)
  .split("\n")
  .map((l) => "  " + l)
  .join("\n")}
    color-scheme: ${defaultDark ? "light" : "dark"};
  }
}

:root[data-theme="light"] {
${paletteToCssVars(light)}
  color-scheme: light;
}

:root[data-theme="dark"] {
${paletteToCssVars(dark)}
  color-scheme: dark;
}
`;

writeFileSync(new URL("../app/design/theme.generated.css", import.meta.url), css);
console.log(`✓ theme.generated.css (${brand.preset}, ${brand.primaryColor})`);
