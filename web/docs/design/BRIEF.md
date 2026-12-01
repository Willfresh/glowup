# Brief de direction artistique — site public GlowUp

> Version 1, 28/11/2026. À valider avant de coder (règle n°1 du kit web).

## Idée en une phrase
**Les salons de Lomé présentés comme un magazine de beauté : un mur de visages et de coiffures qui se lève comme le soleil du logo, puis une réservation en trois gestes.**

## Ton (3 adjectifs)
Chaleureux · fier · précis. On parle comme une amie qui connaît les bons salons du quartier, pas comme une start-up.

## Typographie
- **Titres : Playfair Display** (déjà dans l'app), très grands, interlignage serré, une partie du titre en café. Contraste fort avec le texte.
- **Texte : Poppins**, petit et aéré. Prix, heures et chiffres en Poppins à chasse fixe.

## Palette (identique à l'app)
- Fond beige, cartes blanches, texte noir doux.
- **Café** pour les accents : un mot clé par titre, liens, section « pros ».
- **Bouton principal noir en pilule**, un seul type d'appel à l'action : « Réserver ».
- **Rose poudré décoratif seulement** : soulignés, puces, petits peignes du bandeau défilant. Jamais sur un bouton. (Depuis le 01/12/2026, le logo n'a plus de barre d'horizon : le peigne seul.)

## Structure de l'accueil
1. **Hero (moment spectaculaire)** : grand titre à gauche (« Votre prochain glow-up, réservé en 2 minutes ») et barre de recherche (prestation + quartier). À droite, trois colonnes de photos qui défilent à des vitesses différentes. Au défilement, les colonnes montent comme les dents du peigne-soleil, et le logo se forme.
2. **Catégories** : bande horizontale de grandes photos verticales (tresses, barbier, ongles…), une par catégorie.
3. **Salons à la une** : vrais salons, vraies notes, prix « dès », tirés de l'API.
4. **Comment ça marche** : un téléphone fixe à droite qui montre les vrais écrans de l'app, et trois étapes à gauche qui défilent (choisir, payer, venir).
5. **Ce qui rassure (faits réels)** : chaque salon est vérifié par l'équipe, paiement T-Money ou Flooz, créneau gardé 15 min, annulation gratuite jusqu'à 24 h avant.
6. **Vous avez un salon ?** : section pleine largeur sur fond café, avec un appel « Créer mon espace pro ».
7. **Pied de page** : villes et catégories (liens utiles au référencement), contact.

## Autres pages
- `/salons` : recherche et filtres.
- `/salons/[slug]` : fiche salon rendue côté serveur pour Google, avec données structurées « BeautySalon » et image de partage = couverture.
- `/tresses-lome`, `/barbier-lome`… : pages catégorie × ville pour le référencement.
- **Réservation sur le web** : créneau → connexion ou inscription → paiement T-Money/Flooz → confirmation, avec la même API que l'app.
- `/pros` : page pour convaincre les salons de s'inscrire.

## Le moment spectaculaire (un seul)
**Le lever du peigne-soleil dans le hero**, piloté par le défilement. Le reste du site reste calme : apparitions discrètes, survols qui répondent.

## Ce qui fait convertir
- La recherche est disponible dès le hero.
- Le prix « dès » est visible partout.
- Un seul bouton « Réserver », toujours au même endroit.
- Sur mobile, une barre « Réserver » fixe en bas de la fiche salon.
- Des pages catégorie × ville pour être trouvé sur Google.

## On s'interdit
- Faux avis, faux chiffres, logos « ils nous font confiance ».
- Dégradés violets, emojis, grilles de trois cartes à icône.
- Parallax partout.
- 3D WebGL lourde : réseau mobile au Togo, chaque seconde de chargement fait perdre des clients.
- Textes creux (« sublimez votre beauté », « révolutionnez »).

## Technique et performance
- Nuxt en rendu serveur.
- Animations avec **GSAP + ScrollTrigger** (bibliothèque à ajouter via npm), désactivées si « réduire les animations ».
- Photos WebP, chargées en différé.
- Objectifs : affichage principal en moins de 2,5 s en 4G, pas de saut de mise en page.

## Motion design (01/12/2026)
- Transition douce entre les pages ; en-tête qui s'efface en descendant et revient en remontant.
- `v-reveal` (entrée à l'écran : montée, image qui se découvre « clip », titre en lignes masquées), `v-magnetic` (bouton qui suit la souris), `v-tilt` (carte inclinable) : `app/plugins/motion.ts`.
- Défilement doux (Lenis) sur ordinateur seulement, synchronisé avec GSAP ScrollTrigger ; fenêtres, cartes et listes internes gardent leur défilement.
- Accueil : titre ligne par ligne, mur de photos en profondeur (souris + défilement), lever du peigne avec soleil qui s'allume, bandeau défilant des envies et des villes, fil de lecture « Comment ça marche », chiffres qui comptent.
- Tout est coupé si l'utilisateur demande de réduire les animations ; aimant et inclinaison seulement à la souris.
