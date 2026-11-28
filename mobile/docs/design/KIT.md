# CLAUDE.md — Base de conception d'interfaces mobiles Flutter

Socle réutilisable pour concevoir des interfaces mobiles premium (e-commerce, services, fintech, lifestyle) en Flutter.
**Aucune couleur de marque, aucune devise, aucun marché n'est écrit en dur** : tout dérive des paramètres ci-dessous.

Détails (à lire avant d'écrire de l'UI) :
- @docs/design-system.md : palette dérivée, typographie, formes, composants
- @docs/motion.md : animations, séquences de référence
- @docs/money-and-locale.md : devises, langues, marchés, paiements
- @docs/checklist.md : finition et vérification visuelle

Code de référence prêt à copier : `lib/core/**`, `test/palette_test.dart`, `tool/check_design_rules.sh`.

## 1. Paramètres du projet

Si une valeur manque, **poser une seule question groupée** à l'utilisateur, puis renseigner ce tableau.

| Paramètre | Valeur |
|---|---|
| `APP_NAME` | _à renseigner_ |
| `DOMAIN` (mode, électronique, nourriture, finance…) | _à renseigner_ |
| `PRIMARY_COLOR` (hex, **couleur de l'utilisateur**) | _à renseigner_ |
| `STYLE_TONE` (chaleureux, minimal, luxe, énergique) | _à renseigner_ |
| `HEADING_FONT` (sans-serif ou serif) | sans-serif |
| `CURRENCY_CODE` (XOF, XAF, USD, EUR, NGN, GHS, MAD…) | _à renseigner_ |
| `LOCALE` (fr_SN, fr_FR, en_US, en_NG…) | _à renseigner_ |
| `THEME_MODES` | clair + sombre |

Ces valeurs vivent **uniquement** dans `lib/core/config/app_config.dart`.

## 2. Règles absolues (non négociables)

1. Aucune couleur en dur : pas de `Color(0x…)`, ni `Colors.*` (sauf `Colors.transparent`) dans `lib/features/**`. Utiliser `context.colors`.
2. Aucun `TextStyle(fontSize: …)` dans un écran : utiliser `Theme.of(context).textTheme`.
3. Aucun symbole monétaire concaténé à la main : tout prix passe par `MoneyFormatter`.
4. Aucun espacement, rayon ou durée en dur : utiliser `AppSpacing`, `AppRadius`, `AppDurations`, `AppCurves`.
5. Une seule couleur d'accent : la couleur principale de l'utilisateur. Pas de dégradé décoratif, pas d'emoji.
6. Changer `PRIMARY_COLOR`, `CURRENCY_CODE` ou `LOCALE` dans `AppConfig` doit suffire à re-thématiser et re-localiser toute l'app.
7. Ne jamais copier la marque, le logo ou les photos d'un tiers. Images de démonstration libres de droits ou placeholders.
8. Ne jamais déclarer « terminé » sans avoir **vu** le rendu (voir `docs/checklist.md`, section Vérification visuelle).

Contrôle automatique : `bash tool/check_design_rules.sh` doit passer sans erreur avant chaque livraison.

## 3. Principes de design

1. **Sobriété** : fond clair neutre teinté, texte quasi noir, un seul accent.
2. **La photo est le héros** : grandes images, coins très arrondis, peu de chrome.
3. **Neutre profond pour l'action** : bouton principal, tab bar et éléments actifs en `ink`.
4. **Hiérarchie typographique nette** : eyebrow en capitales espacées + titre + sous-texte discret.
5. **Mouvement utile** : chaque animation explique un changement d'état ; au plus un effet spectaculaire par écran.
6. **Cohérence** : un rayon par rôle, une échelle d'espacement, une seule ombre.
7. **Adaptabilité** : la couleur de l'utilisateur re-teinte tout, sans toucher aux écrans.

## 4. Méthode de travail

1. Collecter les paramètres (section 1). Ne rien supposer.
2. Copier le code de référence dans `lib/core/`, ajouter les packages (voir `docs/design-system.md`, section Packages).
3. Construire dans l'ordre : `AppConfig` → thème et palette → motion → `MoneyFormatter` → widgets de base (`PillButton`, `FloatingNavBar`, `AppToast`, cartes) → écrans : Splash → Login → Accueil → Catégories → Détail → Panier → Paiement → Confirmation → Profil.
4. **Valider la palette tôt** : afficher un écran de debug des tokens et l'accueil, montrer le résultat à l'utilisateur avant de continuer.
5. Après chaque écran : lancer, capturer, comparer aux références, corriger. Lancer `flutter analyze`, `flutter test`, `tool/check_design_rules.sh`.
6. Si l'utilisateur fournit des captures de référence : reprendre **structure et animations**, mais **recolorer avec sa palette**.
7. Si un choix n'est pas couvert ici, appliquer les principes de la section 3 et le noter dans le fichier concerné.
8. Commits petits : un composant ou un écran par commit.
