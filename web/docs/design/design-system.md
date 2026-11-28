# Design system web

## 1. Palette dérivée de la couleur principale

Ne jamais coder de palette fixe. Tout sort de `makePalette(primaryColor, mode)` (`src/design/palette.ts`, espace **OKLCH**), généré en CSS par `node tool/generate-theme.ts`.

| Token CSS | Rôle |
|---|---|
| `--color-primary` | couleur de l'utilisateur, assombrie ou éclaircie jusqu'à contraste ≥ 4.5:1 sur `--color-bg` |
| `--color-on-primary` | texte sur `primary` (blanc ou neutre foncé selon le contraste) |
| `--color-primary-soft` | version très pâle (fonds de badges, halos) |
| `--color-ink` / `--color-on-ink` | texte principal / texte sur fond `ink` |
| `--color-ink-muted` | sous-texte (contraste ≥ 4.5:1) |
| `--color-bg` / `--color-surface` | fond de page / cartes |
| `--color-line` | séparateurs, bordures |
| `--color-success` `--color-warning` `--color-danger` | sémantiques, indépendantes de la couleur principale |

Règles :
- Les neutres sont **teintés par la teinte de la couleur principale** (bordeaux → crème rosé, bleu → blanc bleuté). Jamais de gris pur.
- Couleur très claire (jaune, rose pâle) : `primary` est assombri automatiquement pour rester lisible ; la couleur d'origine peut servir en grande surface décorative via `primary-soft` ou en illustration.
- Couleur très sombre ou noire : `primary` reste proche de `ink`. Proposer une couleur d'accent secondaire à l'utilisateur si le site paraît terne.
- Un seul accent. L'accent sert à de **petits éléments** : mot clé d'un titre, lien, bouton principal, point, soulignement. Pas de grands aplats d'accent, sauf une section héro assumée.
- Modes clair et sombre générés ; le preset choisit le mode par défaut. `data-theme="light|dark|auto"` sur `<html>`.
- Les constantes (L, C) sont des points de départ : elles passent `test/palette.test.ts` (12 couleurs × 2 modes, contrastes WCAG). À ajuster au rendu.

## 2. Presets de style (`src/design/presets.ts`)

Un preset fixe tout sauf la couleur : rayons, polices, poids et interlignage des titres, ratio de l'échelle typographique, densité, intensité du mouvement, mode clair/sombre, niveau d'immersion.

| Preset | Caractère | Immersion par défaut |
|---|---|---|
| `editorial-minimal` | épuré, photos, serif en titre | subtle |
| `bold-energetic` | gros titres serrés, contrastes forts, mouvement vif | hero-3d |
| `soft-playful` | pastel, très arrondi, rebonds | subtle |
| `dense-data` | grilles, tableaux, peu d'animation | none |
| `luxe-dark` | fond sombre, serif fin, scène 3D, mouvement lent | full-3d |

- Les polices proposées sont des **points de départ** (Google Fonts). Pour une marque réelle, utiliser sa typographie, sinon choisir une paire avec un vrai contraste.
- Ajouter un preset = ajouter une entrée dans `presets.ts`, rien d'autre.

## 3. Typographie

- Échelle modulaire générée : `--step--2` à `--step-5` (ratio du preset). Titres en `clamp()` fluide.
- Titres : `font-family: var(--font-display)`, poids, tracking et interlignage du preset, `text-wrap: balance`.
- Corps : `var(--font-body)`, 16–18 px, interlignage 1.5, largeur max 65 caractères.
- Eyebrow : classe `.eyebrow` (capitales espacées, `--color-ink-muted`).
- Chiffres, prix, tableaux : classe `.num` (chiffres tabulaires).
- Charger les polices avec `font-display: swap`, 2 familles maximum, sous-ensembles latin (+ étendu si besoin).

## 4. Espacement, grille, formes

- Espacement sur grille de 4 px (`--space-1` à `--space-24`), multiplié par `--density`.
- Conteneur `--container` (1200 px), gouttière fluide `--gutter`.
- Rayons par rôle : `--radius-sm`, `--radius-md`, `--radius-lg`, `--radius-pill`.
- Une seule ombre (`--shadow-soft`). Pas d'ombre dure.
- Mise en page : CSS Grid pour la composition, alignements visibles, asymétrie assumée. Éviter la grille « 3 cartes identiques » par réflexe.

## 5. Composants de base à construire d'abord

Bouton (principal, secondaire, lien), carte (média, texte), en-tête et navigation (avec menu mobile), section (titre + contenu), formulaire (champ, erreur, succès), pied de page, bloc média (image, vidéo, scène 3D), badge, toast. Tous lisent uniquement les tokens.

## 6. Prix et localisation (si le site vend)

- `formatMoney(amount)` (`src/design/money.ts`) selon `currencyCode` et `locale` : FCFA (`18 500 FCFA`, sans décimales), USD, EUR, NGN, etc.
- Libellés dans des fichiers de traduction (français et anglais au minimum).
- Adapter les moyens de paiement au marché (Mobile Money en zone FCFA, par exemple) ; demander à l'utilisateur si le marché n'est pas clair.

## 7. Bon / mauvais

```css
/* ✗ Mauvais */
.cta { background: #6b1f3a; border-radius: 12px; font-family: Arial; transition: all .3s; }

/* ✓ Bon */
.cta {
  background: var(--color-primary);
  color: var(--color-on-primary);
  border-radius: var(--radius-pill);
  font-family: var(--font-body);
  transition: transform var(--motion-base) var(--ease-out);
}
```

```tsx
// ✗ Mauvais
<span>{"FCFA " + price}</span>

// ✓ Bon
<span className="num">{formatMoney(price)}</span>
```
