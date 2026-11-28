# Checklist de finition et vérification

## 1. Vérification visuelle (obligatoire)

Ne jamais déclarer un écran terminé sans l'avoir **vu**.

1. Lancer l'app sur un simulateur ou un émulateur (`flutter run`).
2. Capturer l'écran (simulateur : `xcrun simctl io booted screenshot f.png` ; Android : `adb exec-out screencap -p > f.png`) ou via un test d'intégration.
3. Comparer à la référence fournie : espacements, rayons, hiérarchie typographique, contrastes.
4. Corriger, puis refaire une capture.
5. Pour les composants stables (bouton, carte, tab bar, toast), ajouter un **test golden** en clair et en sombre, avec 2 couleurs principales différentes.
6. Lancer avant chaque livraison :
   - `flutter analyze`
   - `flutter test`
   - `bash tool/check_design_rules.sh`

Si aucun moyen de capture n'est disponible dans l'environnement, le dire à l'utilisateur au lieu de prétendre avoir vérifié.

## 2. Adaptabilité

- [ ] Changer `PRIMARY_COLOR` (tester une couleur sombre, une claire, une très saturée) re-teinte toute l'app avec des contrastes valides.
- [ ] Changer `CURRENCY_CODE` / `LOCALE` met à jour tous les prix (symbole, position, décimales, séparateurs) et les libellés.
- [ ] `tool/check_design_rules.sh` ne remonte aucune couleur, taille de police, durée, rayon ni symbole monétaire en dur.
- [ ] Mode clair et mode sombre tous deux vérifiés.

## 3. Visuel

- [ ] Espacements sur la grille de 4 ; marges d'écran identiques partout.
- [ ] Un seul rayon par rôle ; cartes cohérentes.
- [ ] Hiérarchie claire par écran : eyebrow → titre → contenu.
- [ ] Prix alignés, chiffres tabulaires, devise bien formatée.
- [ ] Images en `BoxFit.cover`, ratio stable, fondu à l'apparition, pas de saut de mise en page.
- [ ] Safe areas respectées ; la tab bar flottante ne cache pas le dernier élément des listes.
- [ ] Aucun texte tronqué ou débordant (noms longs, police agrandie à 130 %, montants à 7+ chiffres).

## 4. Mouvement

- [ ] Toutes les entrées d'écran en cascade, aucune bascule sèche.
- [ ] Hero fluide à l'aller et au retour.
- [ ] Indicateur de tab bar animé, haptique sur changement d'onglet.
- [ ] Toast animé entrée / sortie, ne bloque pas les taps dessous.
- [ ] 60 fps en `--profile` sur appareil réel.
- [ ] Animations réduites si l'accessibilité le demande.

## 5. États et erreurs

- [ ] Chargement (skeleton), vide (illustration + texte + action), erreur réseau (message clair + « Réessayer »), hors-ligne.
- [ ] Boutons : pressed et disabled ; champs : focus, erreur, saisie.
- [ ] Clavier : l'écran se décale sans casser la mise en page, `TextInputAction` correct.
- [ ] Authentification : session expirée gérée, déconnexion propre.

## 6. Qualité

- [ ] `flutter analyze` sans avertissement, `dart format` appliqué.
- [ ] Cibles tactiles ≥ 44 px, `Semantics` sur les boutons icônes.
- [ ] Test sur petit écran (360 px) et grand écran, iOS et Android.
- [ ] Tests unitaires sur la logique (panier, totaux, remises, formatage des prix).
