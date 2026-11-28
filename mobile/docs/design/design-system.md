# Design system

## 1. Palette dérivée de la couleur principale

Ne jamais coder de palette fixe. Tous les tokens sortent de `AppPalette.fromSeed(seed, brightness)` (`lib/core/theme/app_palette.dart`).

| Token | Dérivation (mode clair) | Usage |
|---|---|---|
| `primary` | couleur de l'utilisateur, assombrie jusqu'à contraste ≥ 4.5:1 sur `bg` | accent : liens, mot clé d'un titre, anneaux, états actifs légers |
| `onPrimary` | blanc ou neutre foncé, selon le meilleur contraste | texte sur `primary` |
| `primarySoft` | teinte de `primary`, saturation ×0.5 (max 0.6), luminosité 93 % | fonds de pastilles, halos |
| `ink` | teinte de `primary`, sat. 12 %, lum. 8 % | texte principal, bouton principal, tab bar |
| `onInk` | = `bg` | texte et icônes sur `ink` |
| `inkMuted` | teinte de `primary`, sat. 7 %, lum. 50 % (ajustée à ≥ 4.5:1) | sous-texte, placeholders |
| `bg` | teinte de `primary`, sat. 14 %, lum. 96 % | fond d'écran |
| `surface` | blanc | cartes, champs |
| `line` | teinte de `primary`, sat. 10 %, lum. 89 % | séparateurs, bordures |
| `success` `warning` `danger` | teintes fixes (150°, 35°, 5°), sat. 55 %, ajustées à ≥ 4.5:1 | remises, alertes, erreurs. **Indépendantes** de la couleur principale |

Mode sombre : même fonction avec `Brightness.dark` (`bg` lum. 7 %, `surface` 11 %, `ink` 95 %, `primary` éclairci à lum. ≥ 62 % puis ajusté au contraste).

Règles :
- Les neutres sont **teintés par la teinte de `primary`** : bordeaux donne un crème rosé, bleu un blanc bleuté, vert un blanc verdi. Jamais de gris pur.
- **Couleur très claire** (jaune, rose pâle) : `primary` est automatiquement assombri pour rester lisible. La couleur d'origine peut servir en `primarySoft` ou en grande surface décorative.
- **Couleur très sombre ou noire** : `primary` reste proche de `ink`. Pour un accent plus vivant, proposer à l'utilisateur une couleur secondaire (rotation de teinte +30° à +150°).
- **Couleur très saturée** (néon) : réserver aux petits accents ; ne pas l'utiliser en grand aplat.
- L'accent sert à de **petits éléments** : un mot dans un titre, un point, un anneau, un badge, une coche. Pas de gros aplats d'accent, sauf une bannière héro occasionnelle.
- Les constantes de dérivation sont des **points de départ à ajuster au rendu**. Elles passent le test `test/palette_test.dart` (12 couleurs × 2 modes).
- Le widget `ThemeData` est construit par `buildAppTheme()` ; ne jamais utiliser `ColorScheme.fromSeed` seul : il est surchargé par `AppColors`.
- Prévoir un écran de debug (hors production) qui affiche tous les tokens.

## 2. Typographie

- **Corps / UI : Poppins** (`google_fonts`), poids 400, 500, 600.
- **Titres** selon `HEADING_FONT` : sans-serif (Poppins 600, tracking −0.5) ou serif éditorial (Lora, Playfair Display, poids 500) pour un ton luxe ou mode.
- Échelle (px) et rôle dans `TextTheme` :

| Rôle | `TextTheme` | Taille |
|---|---|---|
| Display | `displayMedium` | 32 |
| Titre de page | `headlineMedium` | 24 |
| Titre de section | `titleMedium` | 18 |
| Corps | `bodyMedium` | 14 |
| Légende | `bodySmall` | 12 |
| Eyebrow (« BROWSE », « DISCOVER ») | `labelSmall` | 10, capitales, `letterSpacing: 2`, `inkMuted` |

- Prix : poids 600 + `FontFeature.tabularFigures()`.
- Wordmark `APP_NAME` : capitales, petit, `letterSpacing: 6`.

## 3. Formes, espacement, élévation

- Espacement sur grille de 4 : `4, 8, 12, 16, 20, 24, 32, 40` (`AppSpacing`). Marge d'écran : **20**. Écart entre cartes : **12**.
- Rayons (`AppRadius`) : image / carte produit **24** · carte de contenu **20** · champ et bouton **pill (999)** · pastille de filtre **999** · bottom sheet **28** en haut.
- Bouton principal : pill `ink`, hauteur **56**, texte `onInk` poids 500, flèche `→` optionnelle. Secondaire : pill `surface` avec bordure `line`.
- Champs : pill `surface`, icône à gauche, hauteur **52**, bordure `line` 1 px.
- Ombre unique très douce (`AppShadows.soft`) : `blur 24, offset (0, 8)`, `ink` à 7 %.
- Icônes : trait fin 1.5 px, 20–22 px (Lucide / Phosphor Light). **Une seule famille.**

## 4. Composants signature

- **Tab bar flottante** (`FloatingNavBar`) : pilule `ink`, marges 16 latérales, 4–5 onglets ; l'onglet actif est un cercle `surface` qui **glisse** entre les icônes.
- **Header d'écran** : eyebrow + titre à gauche, bouton rond 42 px (`surface`, ombre douce) à droite.
- **Carte produit / contenu** : image arrondie, bouton cœur dans un rond `surface`, nom (500) puis prix. Pas de bordure.
- **Grille masonry** (Explore, Favoris) : colonnes décalées, hauteurs d'images variables.
- **Carte catégorie** : photo plein cadre, dégradé sombre en bas, nom + compteur, bouton flèche rond.
- **Pastilles de filtre** : active = `ink` / texte `onInk`, inactive = `surface` / bordure `line`, défilement horizontal.
- **Sélecteurs de variante** : pastilles de couleur rondes (anneau `ink` si choisie), boutons de taille arrondis (`ink` si choisi).
- **Fiche détail** : image plein écran, miniatures verticales, panneau `surface` arrondi (28) qui remonte, bouton « Ajouter · {prix} » en bas.
- **Toast** (`AppToast`) : capsule `ink` sous le notch, rond `primarySoft` avec coche, titre + sous-titre, action texte.
- **Confirmation** : cercle `ink` + coche `onInk`, anneau `primarySoft`, titre personnalisé, carte récap.
- **Skeletons** (`skeletonizer`) à la place des spinners.

## 5. Bon / mauvais

```dart
// ✗ Mauvais
Container(color: const Color(0xFF6B1F3A), padding: const EdgeInsets.all(15),
  child: Text('₦' + price.toString(), style: const TextStyle(fontSize: 17)));

// ✓ Bon
Container(color: context.colors.primary, padding: const EdgeInsets.all(AppSpacing.md),
  child: Text(money.format(priceMinor), style: Theme.of(context).textTheme.titleMedium));
```

```dart
// ✗ Mauvais : durée, courbe et rayon en dur
AnimatedContainer(duration: const Duration(milliseconds: 280), curve: Curves.ease,
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(17)));

// ✓ Bon
AnimatedContainer(duration: AppDurations.micro, curve: AppCurves.standard,
  decoration: BoxDecoration(borderRadius: AppRadius.card));
```

## 6. Packages

Installer avec `flutter pub add` (ne pas figer de versions de mémoire) :

`flutter_riverpod` · `go_router` · `flutter_animate` · `animations` · `google_fonts` · `flutter_staggered_grid_view` · `cached_network_image` · `skeletonizer` · `lottie` (ou `rive`) · `phosphor_flutter` (ou `lucide_icons_flutter`) · `intl` · `flutter_localizations` (SDK) · `flutter_native_splash` · optionnels : `dynamic_color`, `freezed` + `json_serializable`.

Dev : `flutter_test` (SDK), `golden_toolkit` ou `alchemist` pour les tests golden.

À éviter : `get`, plusieurs familles d'icônes, `carousel_slider` (préférer `PageView`), tout package qui duplique `flutter_animate`.

## 7. Architecture

```
lib/
  main.dart
  app/                 # MaterialApp.router, router
  core/
    config/            # AppConfig (nom, couleur, devise, locale)
    theme/             # app_colors, app_palette, app_theme, tokens (espacement, rayons, ombres)
    motion/            # durées, courbes, cascade, haptique
    money/             # MoneyFormatter
    widgets/           # PillButton, FloatingNavBar, AppToast, ProductCard, SectionHeader…
  features/
    splash/ onboarding/ auth/ home/ categories/ explore/ detail/ saved/ cart/ checkout/ order_success/ profile/
      data/ domain/ presentation/
test/
  palette_test.dart
tool/
  check_design_rules.sh
```

- Un widget réutilisable dès qu'un motif apparaît deux fois.
- Données mock réalistes, adaptées au marché ciblé.

## 8. Accessibilité, responsive, performance

- Cibles tactiles ≥ 44 px ; `Semantics` sur les boutons icônes ; contraste ≥ 4.5:1 (texte) et ≥ 3:1 (éléments d'interface).
- Texte agrandi jusqu'à 130 % sans troncature ni débordement.
- Largeurs de référence : 360 px (petit Android), 390 px (iPhone standard), tablette : contenu centré, largeur max 600 px, grille à plus de colonnes.
- Objectif de performance : 60 fps constants en `--profile` sur appareil réel, première image affichée en moins de 2 s. `const` partout où c'est possible, `RepaintBoundary` autour des grilles d'images, images redimensionnées (`cacheWidth`).
- Réseau lent : cache d'images, skeletons, états hors-ligne explicites.
