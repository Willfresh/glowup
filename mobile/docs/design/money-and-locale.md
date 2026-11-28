# Devise, langue et marché

Aucune devise ni aucun marché n'est privilégié. Tout passe par `AppConfig` (`currencyCode`, `locale`) et `MoneyFormatter`.

## 1. Prix

- **Un seul service** : `MoneyFormatter` (`lib/core/money/money_formatter.dart`).
- Ne jamais concaténer un symbole à la main (`"₦" + prix`).
- Stocker les montants en **entiers dans la plus petite unité** (centimes, ou unité entière pour les devises sans décimales), **jamais en `double`** pour les calculs de panier.
- Le formateur gère symbole, position, décimales, séparateurs, montants négatifs (remises), espace insécable entre montant et symbole.

| Devise | Affichage usuel | Décimales | Position du symbole |
|---|---|---|---|
| `XOF` / `XAF` (FCFA) | `18 500 FCFA` | 0 | après |
| `USD` | `$1,850.00` | 2 | avant |
| `EUR` (fr) | `1 850,00 €` | 2 | après |
| `NGN` | `₦1,850,000` | 0 | avant |
| `GHS`, `KES`, `MAD`, `GBP`… | symbole local | 2 (selon devise) | selon locale |

Ajouter une devise = ajouter une ligne dans la table `_currencies` du formateur.

## 2. Textes et langues

- Tous les libellés viennent des fichiers de localisation (`flutter_localizations` + `intl`, fichiers ARB), pas du code.
- Prévoir **français et anglais** dès le départ.
- Si le marché l'exige (arabe, hébreu) : tester le **RTL** (`Directionality`, `EdgeInsetsDirectional`, `AlignmentDirectional`) dès le premier écran.
- Dates et nombres : toujours via `intl` avec la `locale` du projet.

## 3. Adapter au marché

Les écrans de paiement et de livraison ne sont pas universels. Les choisir selon le marché :

| Marché | Moyens de paiement à proposer en plus de la carte |
|---|---|
| Afrique de l'Ouest francophone (FCFA) | Mobile Money (Orange Money, Wave, MTN MoMo, Moov Money), paiement à la livraison |
| Nigeria, Ghana, Kenya | virement bancaire, USSD, Mobile Money (M-Pesa, MoMo), paiement à la livraison |
| Europe | carte, Apple Pay / Google Pay, virement, PayPal |
| Amérique du Nord | carte, Apple Pay / Google Pay, PayPal |

- Si le marché n'est pas listé, **demander** à l'utilisateur plutôt que supposer.
- Livraison : tenir compte des adresses locales (quartier, point de repère, numéro de téléphone) plutôt que d'imposer un format d'adresse occidental.
- Connexions lentes : cache d'images, skeletons, mode économie de données, états hors-ligne explicites.

## 4. Données de démonstration

Noms, villes, adresses, produits et prix doivent être **cohérents avec `LOCALE` et `CURRENCY_CODE`** et d'un ordre de grandeur réaliste pour ce marché. Aucune référence géographique ou monétaire figée dans le code.
