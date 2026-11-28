# Immersion : 3D, scroll, scènes

> Rappel : dans les sites de référence (scènes de produit, décors 3D avec caméra qui bouge), la 3D est souvent **préparée dans un outil 3D** (Blender, Spline) puis intégrée. Le code relie et anime des assets ; il ne crée pas le décor à partir de rien.

## 1. Choisir le niveau d'immersion

| Niveau | Contenu | Coût | Quand |
|---|---|---|---|
| `none` | pas de 3D, mouvement minimal | faible | outils, sites denses |
| `subtle` | parallax léger, révélations, survols | faible | éditorial, soft |
| `hero-3d` | un objet 3D ou une scène en hero | moyen | produit, marque forte |
| `full-3d` | tout le site est une scène pilotée au défilement | élevé | luxe, lancements, portfolios |

Commencer au niveau le plus bas qui sert l'idée. Monter seulement si le gain est visible.

## 2. Quatre approches, de la plus légère à la plus lourde

1. **Séquence d'images ou vidéo pilotée au défilement** (scrubbing) : on rend la scène en vidéo ou en images (Blender, générateur de vidéo, banque d'assets), puis on lit l'avancement selon le scroll (`<canvas>` + GSAP ScrollTrigger). Rendu cinéma, très bon sur mobile, **la plus fiable**.
2. **Spline** : scène conçue visuellement, intégrée via `@splinetool/react-spline`. Rapide à produire ; surveiller le poids et les performances.
3. **React Three Fiber (Three.js)** : modèle `.glb` + lumière + interactions. Contrôle total (voir `src/components/Scene3D.tsx`).
4. **Three.js / WebGL sur mesure** (shaders, particules) : réserver aux effets que rien d'autre ne fait.

## 3. Pipeline d'assets

1. **Source** : modèle fourni par l'utilisateur, Blender, Spline, ou banque d'assets avec licence claire (vérifier l'usage commercial). Les modèles ou images générés par IA : signaler l'origine et vérifier les droits.
2. **Export** `.glb` ; réduire : géométrie simplifiée, textures ≤ 2048 px, atlas de matériaux.
3. **Compression** : Draco ou Meshopt pour la géométrie, KTX2 / WebP pour les textures (`gltf-transform`).
4. **Éclairage** : une carte d'environnement HDR + 1 ou 2 lumières. Éviter les ombres temps réel coûteuses ; préférer des ombres « cuites » dans la texture.
5. **Poster** : exporter une image fidèle de la scène, utilisée comme repli et avant le chargement.

## 4. Budget de performance (objectifs de départ)

| Élément | Objectif |
|---|---|
| Modèle `.glb` | < 3 Mo (idéal < 1,5 Mo) |
| Textures | ≤ 2048 px, compressées |
| Appels de dessin | < 100 |
| Fréquence | 60 fps sur laptop moyen, 30 fps acceptable sur mobile |
| LCP | < 2,5 s (le poster compte, pas la 3D) |
| CLS | < 0,1 (réserver l'espace avec `aspect-ratio`) |
| JS 3D | chargé en différé, hors du bundle initial |

## 5. Règles de conception

- **Repli statique obligatoire** : si WebGL est absent, si `prefers-reduced-motion`, si économie de données, ou si l'appareil est faible, afficher le poster (voir `isLowPowerDevice()`).
- **Mobile d'abord pour la 3D** : version simplifiée (moins de polygones, pas de post-traitement), ou séquence d'images.
- **Le contenu reste lisible sans la 3D** : texte, boutons et liens en HTML, jamais dans le canvas.
- Le défilement reste naturel : ne pas le détourner au point de bloquer l'accès au contenu. Smooth scroll (Lenis) seulement si bien réglé, désactivé en mouvement réduit.
- Caméra : mouvements lents, amplitude mesurée, pas de secousses. Un seul geste dominant par section.
- Chargement : écran d'attente discret ou rien (le poster suffit). Jamais de barre de progression à 8 secondes.
- Accessibilité : `alt` sur le poster, scène marquée `aria-hidden` si purement décorative, contrôles clavier si interactive.

## 6. Scroll et animation (GSAP)

- `gsap` + `ScrollTrigger` pour piloter timelines, épinglages (`pin`) et scrubbing.
- Utiliser `reveal()` de `src/design/motion.ts` pour les entrées (cascade limitée à 8 éléments).
- Une timeline par section, durées et courbes issues de `motion.ts`.
- Toujours tester avec `prefers-reduced-motion` activé.
- Nettoyer les triggers au démontage (`ScrollTrigger.kill()`, `gsap.context().revert()`).

## 7. Ce qu'on peut inspirer d'un site de référence, et ce qu'on ne copie pas

| On reprend | On ne reprend pas |
|---|---|
| Structure : hero → scène → détails → appel à l'action | Textes, noms, logos |
| Type de mouvement : caméra lente, objet qui tourne, défilement qui révèle | Images, modèles 3D, illustrations |
| Rythme et échelle typographique | Identité de marque (couleurs exactes, polices sous licence) |
