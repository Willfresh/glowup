# Checklist de finition

## 1. Vérification visuelle (obligatoire)

Ne jamais déclarer une page terminée sans l'avoir **vue**.

1. Lancer le site en local.
2. Capturer, avec Playwright par exemple (`npx playwright screenshot`), à **1440 px** et **390 px** de large, en clair et en sombre.
3. Comparer aux références : grille, hiérarchie typographique, rythme, couleurs, détails.
4. Corriger, puis refaire une capture.
5. Vérifier aussi : défilement complet (sections, animations déclenchées), survols, menu mobile, formulaires.
6. Avant livraison :
   - `npm test` (palette et logique),
   - `bash tool/check-design-rules.sh`,
   - Lighthouse (performance, accessibilité, bonnes pratiques, SEO).

Si aucun moyen de capture n'est disponible, le dire à l'utilisateur au lieu de prétendre avoir vérifié.

## 2. Anti-« look IA » (voir `docs/anti-ai-look.md`)

- [ ] Un brief de direction artistique existe et a été validé.
- [ ] Le test « changement de logo » est passé : le site ne pourrait pas être celui d'un concurrent.
- [ ] Aucun dégradé violet par défaut, aucune grille de trois cartes identiques par réflexe, aucun emoji d'interface.
- [ ] Typographie choisie, contraste net titre / corps.
- [ ] Textes réels, dans le ton de la marque ; aucun faux avis ni faux chiffre présenté comme réel.
- [ ] Un seul moment spectaculaire ; le reste est calme.

## 3. Adaptabilité

- [ ] Changer `primaryColor` (tester une couleur sombre, une claire, une très saturée), régénérer le thème : contrastes toujours valides.
- [ ] Changer le `preset` : tout le site change de caractère sans toucher aux composants.
- [ ] Changer `currencyCode` / `locale` : tous les prix suivent.
- [ ] `tool/check-design-rules.sh` ne remonte rien.

## 4. Performance

- [ ] LCP < 2,5 s, CLS < 0,1, INP < 200 ms (mesurés sur connexion mobile simulée).
- [ ] Images : formats modernes (AVIF / WebP), `width` et `height` renseignés, `loading="lazy"` hors écran, `srcset`.
- [ ] Polices : 2 familles maximum, `font-display: swap`, sous-ensembles.
- [ ] 3D chargée en différé, repli image présent, poids du modèle dans le budget.
- [ ] Pas de JavaScript d'animation bloquant le rendu initial.
- [ ] 60 fps constants en défilement sur un laptop moyen ; test sur un mobile réel d'entrée de gamme.

## 5. Accessibilité

- [ ] Contraste ≥ 4.5:1 (texte) et ≥ 3:1 (éléments d'interface).
- [ ] Navigation clavier complète, focus visible (`:focus-visible`), ordre logique.
- [ ] `prefers-reduced-motion` respecté (animations coupées, 3D remplacée par le poster).
- [ ] Textes alternatifs, libellés de formulaire, hiérarchie de titres (un seul `h1`).
- [ ] Contenu lisible et utilisable sans la 3D ni JavaScript d'animation.
- [ ] Texte agrandi à 200 % sans perte de contenu.

## 6. Responsive

- [ ] Largeurs testées : 360, 390, 768, 1024, 1440, 1920 px.
- [ ] Pas de défilement horizontal parasite.
- [ ] Cibles tactiles ≥ 44 px.
- [ ] Mobile : scène 3D simplifiée ou remplacée par une séquence / un poster.

## 7. États et robustesse

- [ ] Chargement, vide, erreur, hors-ligne pour tout contenu dynamique.
- [ ] Formulaires : validation claire, messages utiles, état de succès.
- [ ] Page 404 soignée, favicon, titres et descriptions SEO, images de partage (Open Graph).
- [ ] Liens et boutons avec verbes précis ; aucun lien mort.

## 8. Qualité du code

- [ ] Linter et formateur sans avertissement, types stricts.
- [ ] Composants réutilisables dès qu'un motif apparaît deux fois.
- [ ] Nettoyage des animations et des triggers au démontage.
- [ ] Aucune clé d'API ni secret dans le code client.
