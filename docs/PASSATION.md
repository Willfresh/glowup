# GlowUp : passation du projet

> État au 01/12/2026. À lire en premier pour reprendre le projet, avec `docs/CONCEPTION.md` (besoins, choix et risques de chaque module, §1 à §20).

## 1. Le projet
- **GlowUp** : réservation de salons de beauté au Togo (coiffure, tresses, barbier, ongles, soins), paiement T-Money / Flooz, boutique des salons, messagerie cliente ↔ salon.
- **Dépôt git** : `C:\Users\Fresh\ZCodeProject\glowup`
  - `backend/` : API Laravel 13 (PHP 8.3), SQLite en local.
  - `mobile/` : application Flutter (cliente, et espace salon pour les gérantes).
  - `web/` : site Nuxt 4 (public, cliente, espace salon `/mon-salon`, administration `/admin`).
  - `docs/` : `CONCEPTION.md`, `PHOTOS.md`, `brand/` (logo), `design/BRIEF.md` dans `web/docs`.
- **Méthode suivie** : besoins → architecture → risques → tests écrits avant le code.

## 2. Règles à respecter
- Tout en français.
- Pas de faux avis, pas de chiffres inventés, pas de logos « ils nous font confiance ».
- **Charte graphique** :
  - couleurs : café, beige et noir ;
  - rose poudré décoratif seulement, jamais sur un bouton.
- **Logo** :
  - le peigne seul, sans barre d'horizon depuis le 01/12/2026 ;
  - source unique : `tool/glowup_logo.py`.
- **Site (web)** :
  - le site doit offrir toutes les fonctions de l'appli, car il peut sortir avant elle ;
  - aucune valeur de design en dur (vérifié par `npm run check`).

## 3. Lancer en local
- API :
  - `cd backend && php artisan serve --host=0.0.0.0 --port=8010` ;
  - tests : `php artisan test --compact` (218 passent) ;
  - mise en forme du code : `vendor/bin/pint --dirty`.
- Site :
  - `cd web && npm run dev` (port 3010) ;
  - tests : `npm test` ;
  - règles de design : `npm run check`.
- Appli :
  - `cd mobile && flutter run` (l'émulateur joint l'API via 10.0.2.2:8010) ;
  - tests : `flutter test` (124 passent) ;
  - analyse : `flutter analyze` (propre).
- Comptes de démonstration (mot de passe `glowup2026`) : `client@glowup.test`, `salon@glowup.test`, `admin@glowup.test`.

## 4. Ce qui est fait
### API (Laravel)
- **Salons et recherche** :
  - recherche par ville, par « autour de moi » et par filtres ;
  - fiche du salon et créneaux libres.
- **Réservation et paiement** :
  - créneau gardé 15 minutes le temps de payer ;
  - paiement T-Money / Flooz via un gestionnaire de paiement, avec webhook ;
  - annulation gratuite jusqu'à 24 h avant ;
  - remboursements.
- **Notifications** : dans l'appli, par e-mail, en SMS et en push. Côté serveur, le push passe par FCM, mais le pilote reste `log` tant que le projet Firebase n'existe pas.
- **Avis** : avis, réponse du salon, modération.
- **Villes** : référentiel des villes.
- **Boutique des salons** : commandes, retrait ou livraison, paiement au retrait ou en ligne.
- **Messagerie** : voir le détail plus bas.
- **Compte** : signalement, suppression du compte, pages légales.
- **Espace salon** :
  - agenda et prestations ;
  - horaires et fermetures ;
  - fiche et photos ;
  - statistiques ;
  - articles et commandes.
- **Administration** :
  - validation des salons ;
  - comptes, avis et messages signalés ;
  - remboursements ;
  - journal des actions.
- **Nouveau le 01/12 (§20)** :
  - **Messagerie** :
    - photos ;
    - statut lu ;
    - cartes prestation et article ;
    - créneau proposé par le salon ;
    - message d'absence ;
    - archive et sourdine ;
    - réponses rapides (`/pro/quick-replies`) ;
    - délai de réponse habituel (`response_minutes` sur la fiche du salon).
  - **Profil** :
    - photo (`/me/photo`) ;
    - mot de passe (`/me/password`) ;
    - préférences de notifications (`notification_prefs`) ;
    - adresses (`/me/addresses`) ;
    - profil beauté avec consentement (`beauty_profile`, `share_beauty_profile`) ;
    - mobile money par défaut (`payment_provider`, `payment_phone`) ;
    - contacts du support (`/app-config`, variables `SUPPORT_WHATSAPP` et `SUPPORT_EMAIL`).

### Site web (Nuxt)
- Accueil avec motion design :
  - Lenis (défilement doux) et GSAP ;
  - lever du peigne, mur de photos, bandeau défilant.
- Pages publiques :
  - salons, fiche salon, pages catégorie × ville ;
  - boutiques et articles ;
  - page pros, connexion et inscription.
- Espace cliente :
  - réservation et paiement ;
  - mes rendez-vous, avis ;
  - favoris, messages, notifications ;
  - commandes ;
  - profil, suppression du compte.
- Espace salon `/mon-salon` : toutes les fonctions de l'appli.
- Administration `/admin`.
- Affichage mobile vérifié sur 40 pages en 390 et 360 px (aucun débordement).

### Appli mobile (Flutter)
- **Parcours de la cliente** :
  - exploration, carte, fiche salon ;
  - réservation, paiement ;
  - mes rendez-vous avec « Reprendre ce rendez-vous » ;
  - favoris, notifications ;
  - boutique, panier, commandes ;
  - profil, thème clair/sombre, économiseur de données.
- **Espace salon** :
  - agenda, messages, prestations, statistiques ;
  - mon salon, boutique.
- **Nouveau le 01/12** :
  - **Messagerie** (`features/messages`) :
    - photos, avec plein écran et zoom ;
    - cartes prestation / article ;
    - créneau proposé par le salon, réservable en un geste ;
    - ✓✓ lu ;
    - séparateurs par jour ;
    - copier, signaler ;
    - archive, sourdine, recherche ;
    - réponses rapides et message d'absence (écran `/pro/quick-replies`) ;
    - « Répond en général en… » sur la fiche du salon ;
    - profil beauté dans l'agenda du salon.
  - **Profil, préparé mais pas encore branché à l'écran** :
    - modèle `AppUser` complété ;
    - `AuthController.patchMe`, `uploadPhoto`, `removePhoto`, `changePassword` ;
    - `features/profile/profile_plus.dart` : adresses, aide (FAQ réelle), verrouillage `AppLockController` (paquet `local_auth`).
  - **Android** : `MainActivity` passe en `FlutterFragmentActivity`.
  - **iOS** : phrases d'autorisation ajoutées pour l'appareil photo, la galerie et Face ID. Elles manquaient : choisir une photo faisait planter l'app sur iPhone.

## 5. Reste à faire (par priorité)
### A et B. Profil et messagerie haut de gamme : faits (01/12/2026)
- **Appli** :
  - écran Profil en sections : compte, ma beauté, paiement et livraison, préférences, sécurité, aide ;
  - carte « Complétez votre profil », calculée sur des éléments réels ;
  - photo modifiable depuis l'avatar ;
  - écrans `/profile/notifications`, `/profile/password`, `/profile/payment`, `/profile/beauty`, `/profile/addresses`, `/profile/help` ;
  - verrou empreinte / visage : `AppLockGate` dans `main.dart`, redemandé après 60 s en arrière-plan ;
  - mobile money prérempli aux deux paiements ;
  - adresses enregistrées proposées dans le panier.
- **Site** :
  - messagerie commune `components/ChatThread.vue` et `ConversationList.vue` : photos, cartes, créneau proposé, ✓✓, jours, copier, signaler, sourdine, archives, recherche, réponses rapides ;
  - page `/mon-salon/reponses-rapides` (réponses rapides et message d'absence) ;
  - `/mon-compte` en espace à menu (`?onglet=`) : rendez-vous et historique beauté, commandes, favoris, informations, profil beauté, mobile money, adresses, notifications, sécurité, aide (`components/account/*`) ;
  - fiche salon : délai de réponse, et lien de créneau `?prestation=&jour=&heure=` ;
  - agenda du salon : profil beauté partagé ;
  - modération : photo signalée visible ;
  - paiements et panier préremplis.
- **Vérifié** :
  - 218 tests API, 137 tests appli, 51 tests site ;
  - tous les écrans de l'appli en 320 px avec texte à 160 % ;
  - site : 13 pages en 1440 et 390 px, sans erreur ni débordement ;
  - parcours réel dans le navigateur : le salon propose un créneau et envoie une photo, la cliente réserve le créneau présélectionné ; profil beauté et mobile money enregistrés.
- **Pas vérifié** :
  - sur un vrai téléphone : verrouillage, appareil photo, envoi de photo depuis l'appli ;
  - sur iPhone.

### A bis. Audit UX du site et espace salon refait (01/12/2026)
- **Audit** : 41 pages vérifiées en 1440 et 390 px (débordement, erreurs, hydratation, cibles tactiles, libellés).
- **Espace salon `/mon-salon`** : nouvelle mise en page `layouts/salon.vue`, sur le modèle de l'administration.
  - Sur ordinateur : barre latérale en trois groupes (Activité, Mon salon, Suivi), avec pastilles « commandes à confirmer » et « messages non lus », puis Notifications, fiche publique, Mon compte et déconnexion.
  - Sur téléphone : barre du haut (salon, rubrique, cloche), onglets en bas (Accueil, Agenda, Commandes, Messages, Plus) et feuille « Plus » avec les autres rubriques.
  - Plus d'en-tête ni de pied de page publics ; largeur identique sur toutes les pages.
  - `SalonSpaceNav` ne porte plus que le titre.
- **Corrections** :
  - interrupteur « Disponible » des articles (classes `stock`) ;
  - jours de fermeture, formulaire plus large ;
  - `/pros/bienvenue` : le salon se crée sur le site, avec les 3 étapes en liens ;
  - erreurs d'hydratation corrigées sur `/pros/bienvenue` et `/supprimer-mon-compte` ;
  - carte de profil resserrée sur téléphone dans Mon compte (rendez-vous, commandes, favoris) ;
  - cartes de salon moins hautes sur téléphone ;
  - connexion admin sur téléphone.
- Les valeurs liées au compte dans la mise en page salon ne s'affichent qu'après le montage, pour éviter les écarts d'hydratation.

### A ter. Audit de sécurité (01/12/2026)
- **Détail** : 13 failles trouvées et corrigées, et risques gardés, dans `CONCEPTION.md` §21. Aucune faille critique : aucun accès aux données d'un autre compte, aucune injection de script.
- **Tests** : `tests/Feature/SecurityTest.php` et `PaymentTest` (API), `test/links.test.ts` (site), `test/security_test.dart` (appli).
- **À régler à la mise en ligne** :
  - `APP_ENV=production` et `APP_DEBUG=false` ;
  - `APP_URL` : adresse publique de l'API ;
  - `CORS_ALLOWED_ORIGINS` : domaine(s) du site ;
  - `PAYMENT_DRIVER=paygate` (la démo est refusée en production) ;
  - compiler l'appli avec `--dart-define=API_URL=https://…` et `WEB_URL=https://…`, sinon elle ne démarre pas ;
  - créer la clé de signature Android et `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) ;
  - compiler l'appli publiée avec `--obfuscate --split-debug-info=build/symbols`.
- **Correctif annexe** : la permission Internet manquait à la version publiée Android (seules debug et profile l'avaient).

### A quater. Carte des salons avec photos dans l'appli (01/12/2026)
- **Onglet Explorer, vue Carte** : bulles de regroupement, pastilles photo, noms au zoom de la rue, fiches qui défilent en bas.
- **Détail** : `CONCEPTION.md` §14 bis.
- **Code** :
  - `lib/features/map/map_support.dart` : `clusterSalons`, `MapTiles.showsNames` / `pinSpacing` ;
  - `lib/features/map/salon_map.dart` : `SalonsMapView`, `SalonPhotoPin`, `SalonClusterBubble`.
- **Tests** : `test/map_cluster_test.dart`.
- **Vérifié sur l'émulateur** (Pixel 8 Pro) : bulles, zoom en touchant une bulle, photos, nom du salon choisi, fiches qui défilent et recentrage, mode économiseur.
- **Correctif annexe** : le splash ne lève plus d'erreur de taille négative à la première image.

### C. À faire avec vous (impossible sans vos informations)
- **Notifications push** :
  - créer un projet Firebase (gratuit) ;
  - ajouter `google-services.json` (Android) et `GoogleService-Info.plist` (iOS) ;
  - ajouter `firebase_core` et `firebase_messaging` à l'appli ;
  - enregistrer le téléphone avec `POST /me/devices` (déjà dans l'API) ;
  - côté serveur, mettre `PUSH_DRIVER=fcm` et la clé de service.
- **Contacts du support** : `SUPPORT_WHATSAPP` et `SUPPORT_EMAIL` dans `backend/.env` (numéro et e-mail réels de l'équipe).
- **Paiement réel** : identifiants marchands T-Money / Flooz, ou d'un agrégateur.
- **SMS réels** : fournisseur et identifiants (`SMS_DRIVER`).
- **Hébergement** : voir la section D.
- **Contenu réel** : vrais salons, photos et textes légaux relus.

### D. Hébergement (choix arrêté : on garde Laravel)
- **API Laravel** : sur un hébergement PHP.
- **Base de données** : Postgres sur Supabase.
- **Photos** : disque S3 sur Supabase Storage (aujourd'hui, disque `public` local).
- **Tâches de fond** : cron pour `schedule:run` et un worker pour la file d'attente (les notifications passent par la queue).
- **Site Nuxt** : sur Vercel, avec la variable `NUXT_PUBLIC_API_BASE`.
- **Appli** : URL de l'API de production, puis compilations signées pour Android et iOS.

### E. Plus tard (volontairement reporté)
- Messages vocaux : coût en données et en stockage.
- Autres langues (anglais, puis éwé) : l'appli et le site sont écrits en français en dur, il faudra passer par des fichiers de traduction.
- Temps réel dans la messagerie (WebSocket) : aujourd'hui, actualisation toutes les 5 s.
- Supprimer les photos de messages quand un compte est supprimé (aujourd'hui, seule la modération les retire).

## 6. Points d'attention
- Les photos envoyées dans la messagerie sont publiques si l'on connaît l'adresse exacte du fichier. Le nom de fichier est aléatoire (32 caractères), c'est le risque H2. En production, une URL signée serait plus sûre.
- Le message d'absence ne part que si le salon a des horaires renseignés et qu'il est fermé à cet instant (fuseau Lomé, UTC+0).
- Les tests mobiles qui formatent des dates en français doivent appeler `initializeDateFormatting('fr')`.
- Pour lancer les captures d'écran avec Puppeteer, les scripts sont dans un dossier temporaire et ne sont pas versionnés. On peut les recréer avec `puppeteer-core` et Edge.
