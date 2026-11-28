# Motion

> Les valeurs ci-dessous viennent d'une lecture image par image d'une vidéo de référence : elles sont **approximatives**.
> Les traiter comme un point de départ, puis ajuster **au ressenti sur appareil réel**. Toutes vivent dans `lib/core/motion/motion.dart`.

## 1. Paramètres communs

| Usage | Token | Durée | Courbe |
|---|---|---|---|
| Micro-interactions (tap, cœur, toggle) | `AppDurations.micro` | 180 ms | `AppCurves.standard` (easeOut) |
| Entrées d'éléments | `AppDurations.enter` | 400 ms | `AppCurves.enter` (easeOutCubic) |
| Transitions d'écran | `AppDurations.page` | 380 ms | `AppCurves.page` (easeInOutCubic) |
| Indicateur de tab bar | `AppDurations.nav` | 300 ms | `AppCurves.bounce` (easeOutBack, rebond léger) |
| Toast entrée / sortie | `AppDurations.toastIn` / `toastOut` | 350 / 250 ms | `bounce` / `easeIn` |
| Décalage de cascade | `AppDurations.stagger` | 60 ms | n/a |

- **Cascade** : 50–70 ms entre éléments, **8 éléments animés au maximum** par écran, glissement vertical 16–24 px + fondu.
- Respecter `MediaQuery.disableAnimationsOf(context)` : si vrai, couper les animations non essentielles.
- Haptique léger (`AppHaptics.select()`) : changement d'onglet, ajout au panier, like.

## 2. Séquences de référence

1. **Splash** : fond sombre → le wordmark apparaît en fondu → il monte au centre pendant qu'une photo plein cadre entre depuis le bas → le wordmark se place en haut sur la photo → fondu vers l'écran suivant.
2. **Onboarding** : grille de photos en colonnes décalées qui apparaissent en fondu avec légère montée parallax. Indicateur de page en pilule (la pastille active s'allonge).
3. **Login → Accueil** : le formulaire s'efface, puis l'accueil se construit **en cascade** : en-tête, recherche, cercles de catégories un par un, bannière, section tendances.
4. **Changement d'onglet** : contenu sortant qui glisse légèrement vers la gauche en fondu, nouveau contenu qui arrive de la droite, cartes en cascade. Jamais de bascule sèche.
5. **Tab bar** : le cercle clair **glisse** vers la nouvelle icône pendant le changement de contenu ; l'icône active passe en `ink`, les autres restent claires.
6. **Hotspots** (lookbook, spotlight) : points pulsants sur l'image ; tap → carte produit qui monte du bas.
7. **Toast « ajouté au panier »** : tombe du haut (slide + fondu), reste environ 2 s, remonte en fondu. Se superpose à n'importe quel écran.
8. **Liste → fiche détail** : transition partagée **Hero** de l'image, boutons retour / partage / cœur en fondu, panneau d'infos qui monte du bas. Fluide à l'aller **et** au retour.
9. **Panier → Paiement** : glissement horizontal, puis sections (adresse, livraison, paiement) en cascade. Sélection : bordure `ink` animée.
10. **Validation de commande** : un point `ink` apparaît au centre, grossit en cercle avec un anneau `primarySoft` qui pulse, la coche se dessine, puis textes en cascade.

## 3. Recettes

- Cascade : `children.cascade()` (extension de `motion.dart`).
- Hero : `Hero(tag: 'item-$id', flightShuttleBuilder: …)` qui conserve le rayon arrondi pendant le vol.
- Pages : `go_router` + `CustomTransitionPage` ; shared axis du package `animations` pour onglets et paiement, fade-through pour le splash.
- Tab bar : `FloatingNavBar` (cercle en `AnimatedPositioned`).
- Toast : `AppToast.show(context, …)` (`OverlayEntry`, pas de `SnackBar`).
- Coche animée : `CustomPainter` + `AnimationController` (path progressif) ou Lottie, **colorée par les tokens**.

## 4. À éviter

- Plus d'un effet spectaculaire par écran.
- Animer plus de 8 éléments en cascade (l'écran paraît lent).
- Rebond marqué sur des éléments de contenu (réservé à la tab bar et au toast).
- Durées supérieures à 500 ms pour une interaction courante.
- Animations qui bloquent la saisie ou la navigation.
