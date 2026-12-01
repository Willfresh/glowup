# GlowUp — Dossier de conception

> Version 0.1 — 27/11/2026. Document vivant : à mettre à jour à chaque décision.
> Source : `Cahier_des_charges_GlowUp.pdf` + décisions prises avec Wilfried.

Ordre de travail suivi pour chaque module :
**besoins → architecture → risques → tests → fonctionnalité → sécurité → déploiement.**

---

## 1. Besoins

### Acteurs
| Acteur | Ce qu'il veut faire |
|---|---|
| **Client** (18–45 ans, H/F) | Trouver un salon près de lui, voir photos/prix/avis, réserver un créneau, payer, retrouver ses RDV, noter |
| **Salon** (coiffure, institut, barbier, indépendant) | Être visible, gérer ses prestations et horaires, accepter/suivre les RDV, voir ses revenus |
| **Admin** | Valider les salons, modérer les avis, régler les litiges, voir les chiffres globaux |

### Parcours client (MVP)
1. S'inscrire / se connecter (téléphone ou e-mail), profil.
2. Chercher : par ville, par proximité (GPS), par catégorie (coiffure femme, barbier, ongles, soins visage…).
3. Fiche salon : photos, prestations (prix, durée), horaires, adresse sur carte, note moyenne, avis.
4. Réserver : choisir prestation → jour → créneau libre → récapitulatif.
5. Payer : mobile money (T-Money, Flooz via PayGate) ou carte (Flutterwave). Option « payer sur place » à confirmer (Q3).
6. Recevoir confirmation (push + e-mail), rappel la veille et 2 h avant.
7. Historique, annulation selon la politique du salon, avis après la prestation.

### Parcours salon (MVP)
1. Créer un compte pro → dossier envoyé à validation admin.
2. Renseigner salon : photos, description, adresse/carte, horaires, jours de fermeture, nombre de postes.
3. Gérer les prestations (nom, catégorie, prix, durée, photo).
4. Agenda : RDV du jour/semaine, confirmer, marquer « terminé » ou « absent ».
5. Revenus et statistiques (RDV, CA, prestations les plus demandées, note).

### Parcours admin (MVP — web uniquement)
Validation des salons, gestion des utilisateurs (suspendre), modération des avis signalés, litiges, tableaux de bord.

### Hors MVP (évolutions)
Chat client ↔ salon, abonnements premium salons, marketplace cosmétiques, fidélité, statistiques avancées.

### Questions ouvertes (à trancher avec Wilfried)
- **Q1 Modèle économique** : commission par réservation (%), abonnement salon, ou les deux ? Impacte le flux de paiement.
- **Q2 Reversement aux salons** : la plateforme encaisse puis reverse (qui, quand, comment) ou paiement direct au salon ?
- **Q3 Paiement sur place** autorisé ? (fréquent au Togo, réduit la friction, mais augmente les absences)
  → *Défaut appliqué (28/11) : paiement en ligne obligatoire (T-Money / Flooz ; carte plus tard).*
- **Q4 Politique d'annulation** : délai gratuit (ex. 24 h) ? remboursement ? acompte ?
  → *Défaut appliqué (28/11) : annulation gratuite jusqu'à 24 h avant (`glowup.free_cancellation_hours`), paiement marqué « à rembourser » ; remboursement manuel au MVP (dépend de Q2).*
- **Q5 Employés** : un salon gère-t-il plusieurs coiffeurs nommés (choix du coiffeur par le client) ? MVP proposé : non, seulement un nombre de postes.

---

## 2. Architecture

```
glowup/
├── backend/   Laravel (API REST + Sanctum, files d'attente, planificateur)
├── mobile/    Flutter (Riverpod, Dio, go_router, FCM, Google Maps) — kit flutter-design-kit
├── web/       Nuxt 4 (SSR : pages salons indexables ; espace salon + admin en pages privées) — kit web-design-kit
└── docs/      Conception, décisions, captures
```

- **Une seule API** (`/api/v1`) consommée par le mobile et le web. Auth par jeton Sanctum (mobile) et cookie Sanctum (web).
- **Laravel** : dernière version stable (le CDC cite Laravel 11, dont le support de sécurité est terminé — on prend la version actuelle, même API).
- **Base** : MySQL en production, SQLite en développement local (migrations compatibles avec les deux).
- **Images** : stockage Laravel (disque `public`, puis S3/Cloudinary si besoin), redimensionnées à l'envoi.
- **Paiements** : un contrat `PaymentGateway` avec deux implémentations (`PayGateGateway`, `FlutterwaveGateway`) + un faux (`FakeGateway`) pour le dev et les tests.
- **Notifications** : Laravel Notifications → canaux FCM + mail. Rappels via le planificateur (`schedule:run` chaque minute).
- **Heure** : tout stocké en UTC, affiché en `Africa/Lome` (UTC+0, pas d'heure d'été — mais on garde la règle pour l'Afrique de l'Ouest).
- **Argent** : montants en **entiers XOF** (pas de centimes, jamais de float).

### Modèle de données (enrichi par rapport au CDC)
| Table | Champs clés | Pourquoi l'ajout |
|---|---|---|
| `users` | name, email, phone, password, role (client/salon/admin), photo, status | `status` pour suspendre |
| `salons` | user_id, name, slug, type, description, city, district, address, lat, lng, cover, **seats**, **status** (pending/approved/suspended/rejected), rating_avg, rating_count | `slug` pour les URL web, `seats` pour la capacité, `status` pour la validation |
| `salon_photos` | salon_id, path, position | galerie |
| `opening_hours` | salon_id, weekday, opens_at, closes_at | calcul des créneaux |
| `closures` | salon_id, date, reason | congés, fériés |
| `categories` | name, slug, icon | recherche par catégorie |
| `services` | salon_id, category_id, name, description, price, duration_min, image, is_active | |
| `bookings` | reference, user_id, salon_id, service_id, **starts_at, ends_at**, **price** (copie), status, payment_status, cancelled_at, cancel_reason | `price` figé au moment de la réservation ; `ends_at` pour détecter les chevauchements |
| `payments` | booking_id, provider, provider_ref, amount, status, payload, paid_at | traçabilité + idempotence des webhooks |
| `reviews` | booking_id (unique), user_id, salon_id, rating, comment, status (visible/hidden), reported_at | 1 avis = 1 RDV réellement honoré |
| `disputes` | booking_id, opened_by, reason, status, resolution | litiges |
| `device_tokens` | user_id, token, platform | push FCM |

**Statuts d'une réservation** : `pending_payment` → `confirmed` → `completed` | `cancelled` | `no_show` | `expired` (non payée après 15 min).

---

## 3. Risques

| # | Risque | Conséquence | Parade |
|---|---|---|---|
| R1 | **Double réservation** d'un même créneau (deux clients en même temps) | Client mécontent, salon débordé | Transaction + verrou (`lockForUpdate`) sur le salon ; on compte les RDV qui chevauchent et on refuse si `>= seats` |
| R2 | **Créneau bloqué par un impayé** | Créneaux perdus | Réservation `pending_payment` expire après 15 min (tâche planifiée) |
| R3 | **Webhook de paiement falsifié ou reçu deux fois** | Réservation confirmée sans paiement, ou double crédit | Vérifier signature / re-vérifier le statut auprès du prestataire ; `provider_ref` unique ; traitement idempotent |
| R4 | **Faux salons / arnaques** | Perte de confiance | Validation admin obligatoire avant visibilité ; signalements |
| R5 | **Faux avis** | Notes truquées | Avis possible seulement après RDV `completed`, un seul par RDV ; modération |
| R6 | **Absences (no-show)** | Perte de CA salon | Rappels push ; statut `no_show` ; acompte possible plus tard (Q4) |
| R7 | **Réseau mobile lent / coupé** | App inutilisable | Images compressées + cache, états vides/erreur soignés, requêtes reprises |
| R8 | **Fuseaux/heures** | RDV décalés | UTC en base, conversion unique côté API |
| R9 | **Une cliente à deux endroits à la fois** | RDV qui se chevauchent dans deux salons | Réservation refusée (409) si un RDV de la cliente chevauche déjà ce créneau |
| R9 | **Données perso** (téléphone, position) | Fuite | Téléphone du client visible par le salon seulement pour ses RDV ; position non stockée côté client |
| R10 | **Dépendance paiement** (PayGate indisponible) | Plus de réservations | Deux prestataires derrière la même interface ; message clair si indisponible |

---

## 4. Stratégie de tests

**Règle** : pour les modules critiques (créneaux, réservation, paiement, avis), les tests sont écrits **avant** le code.

### Backend (PHPUnit, base SQLite en mémoire)
- **Créneaux** : horaires d'ouverture respectés ; jours de fermeture exclus ; créneaux passés exclus ; durée de la prestation respectée (pas de créneau qui déborde la fermeture) ; capacité `seats` respectée.
- **Réservation** : succès ; refus si créneau plein ; refus si salon non validé ; prix figé ; expiration après 15 min ; annulation dans/hors délai.
- **Paiement** : webhook valide confirme ; webhook rejoué n'a aucun effet ; signature invalide rejetée ; montant différent rejeté.
- **Avis** : impossible sans RDV terminé ; un seul par RDV ; recalcul de la note moyenne.
- **Droits** : un salon ne voit/modifie que ses données ; un client que ses RDV ; routes admin interdites aux autres.
- **Recherche** : par ville, par catégorie, par distance (tri).

### Mobile (flutter test)
- Palette (contrastes clair/sombre), `MoneyFormatter`, parsing des modèles API, logique d'état Riverpod de la réservation.
- `tool/check_design_rules.sh` doit passer.

### Web (Vitest + vérification visuelle)
- Pages salon rendues côté serveur avec balises SEO/partage.

### Vérification visuelle
Chaque écran capturé en clair et en sombre (émulateur + navigateur) avant d'être déclaré fini.

---

## 5. Fonctionnalités — ordre de livraison

1. **Socle** : auth (inscription, connexion, mot de passe oublié), rôles, profil.
2. **Salons** : création pro, validation admin, prestations, horaires, photos.
3. **Recherche** : ville, catégorie, proximité.
4. **Réservation** : créneaux + réservation + expiration.
5. **Paiement** : FakeGateway → PayGate → Flutterwave.
6. **Notifications** : push + e-mails + rappels.
7. **Avis** + modération.
8. **Tableaux de bord** salon et admin, litiges.

---

## 6. Sécurité

- Sanctum, mots de passe hachés, limitation de débit sur connexion / OTP / réservation.
- Politiques Laravel (`Policy`) sur chaque ressource ; tests de droits systématiques.
- Validation stricte des entrées (`FormRequest`), uploads limités (type, taille), noms de fichiers générés.
- Webhooks : signature + re-vérification serveur à serveur, journalisation.
- Aucun secret dans le dépôt (`.env` ignoré), clés de prod uniquement sur le serveur.
- HTTPS obligatoire, en-têtes de sécurité, CORS limité aux domaines GlowUp.
- Revue de sécurité avant chaque mise en production.

---

## 7. Déploiement

- VPS Ubuntu 22.04/24.04 : Nginx, PHP-FPM, MySQL, Supervisor (files d'attente), cron (`schedule:run`), Node pour Nuxt (PM2).
- Domaines : `api.` (Laravel), domaine principal (Nuxt).
- Environnements : local → préproduction (`staging.`) → production.
- Sauvegarde quotidienne MySQL + fichiers.
- Mobile : Android d'abord (APK/AAB Play Store), iOS ensuite.

---

## 8. Design

- Kits `flutter-design-kit` (mobile) et `web-design-kit` (web, porté en Vue/Nuxt comme pour AHOE).
- **Couleur principale** : Café `#7B4B2A` (toute la palette en dérive). Fond beige `#F5EBDC`, encre noir doux `#2B2B2B`, blanc.
- **Écart assumé au kit** : une couleur **secondaire décorative** rose poudré (≈ `#D9A99B`), jamais pour une action (boutons, navigation, texte). Usages : favoris, étoiles, badges promo/nouveau, catégorie soins, touches d'illustration.
- Ton : chaleureux, haut de gamme, neutre homme/femme. Photos des salons en héros.
- Devise XOF, locale `fr_TG`, Poppins embarquée.

---

## 9. Module « Espace salon » (28/11)

### Besoins couverts
- Compte pro sans salon → **création du salon** (statut `pending`, invisible jusqu'à validation admin).
- **Fiche** : nom, type, description, téléphone, ville, quartier, adresse, position, nombre de postes, photo de couverture + galerie.
- **Prestations** : ajouter, modifier (prix, durée, catégorie), masquer/réactiver, supprimer.
- **Horaires** : une plage par jour de la semaine (pas de pause déjeuner au MVP), **fermetures** exceptionnelles.
- **Agenda** : RDV par période, avec nom et téléphone du client ; marquer **terminé**, **absent**, ou **annuler** (remboursement dû si payé).
- **Revenus** : RDV du jour, CA de la semaine et du mois, prestations les plus demandées, note.

### API (`/api/v1/pro/*`, rôle `salon` + compte actif)
| Méthode | Route | Rôle |
|---|---|---|
| GET/POST/PATCH | `pro/salon` | lire / créer / modifier mon salon |
| POST/DELETE | `pro/salon/cover`, `pro/salon/photos`, `pro/salon/photos/{id}` | images |
| GET/POST/PATCH/DELETE | `pro/services[/{id}]` | prestations |
| PUT | `pro/hours` | remplace la semaine entière |
| POST/DELETE | `pro/closures[/{id}]` | fermetures |
| GET | `pro/bookings?from&to` | agenda |
| POST | `pro/bookings/{ref}/complete\|no-show\|cancel` | suivi |
| GET | `pro/stats` | revenus |

### Risques propres au module
| # | Risque | Parade (testée) |
|---|---|---|
| S1 | Un salon lit/modifie les données d'un autre (IDOR) | Tout passe par `$user->salon` ; 404 sinon |
| S2 | Un salon s'auto-valide ou truque sa note | `status`, `rating_*` non assignables ; ignorés si envoyés |
| S3 | Fermeture posée sur un jour avec des RDV confirmés | Refus 409 tant que les RDV ne sont pas annulés |
| S4 | Changement de prix rétroactif | Prix figé dans `bookings.price` |
| S5 | Supprimer une prestation déjà réservée | Refus 409 → la masquer à la place |
| S6 | « Terminé » avant l'heure (ouvre l'avis, R5) | Refus si le RDV n'a pas commencé |
| S7 | Un client ou un compte suspendu appelle `/pro` | 403 |
| S8 | Upload malveillant ou énorme | Images uniquement (jpg/png/webp), 5 Mo max, nom généré ; compressées par l'app avant envoi |
| S9 | Téléphone client exposé | Visible uniquement dans l'agenda du salon concerné |

---

## 10. Module « Espace admin » (28/11) — web uniquement

### Besoins couverts
- **Tableau de bord** : comptes, salons par statut, RDV du jour et du mois, CA du mois, remboursements à faire.
- **Salons** : file de validation, fiche complète (propriétaire, prestations, horaires, photos), **valider**, **refuser** (motif envoyé au salon), **suspendre**, **réactiver**.
- **Comptes** : recherche, **suspendre** / **réactiver** un client ou un pro.
- **Remboursements** : liste des paiements « à rembourser », marquer **remboursé** (opération faite à la main au MVP, Q2).
- **Journal** : chaque action admin est enregistrée (qui, quoi, quand, motif).
- Avis et litiges : plus tard, avec le module avis.

### API (`/api/v1/admin/*`, rôle `admin` + compte actif)
`GET stats` · `GET salons?status&q` · `GET salons/{id}` · `POST salons/{id}/approve|reject|suspend|reactivate` · `GET users?role&status&q` · `POST users/{id}/suspend|reactivate` · `GET refunds` · `POST bookings/{ref}/refunded` · `GET logs`

### Risques propres au module
| # | Risque | Parade (testée) |
|---|---|---|
| A1 | Un non-admin appelle `/admin` | 403 (client, pro, admin suspendu) |
| A2 | Valider un salon vide (aucune prestation ou aucun horaire) | Refus 422 : il serait visible mais impossible à réserver |
| A3 | Refus ou suspension sans explication | Motif obligatoire, visible par le salon |
| A4 | Un admin se suspend lui-même ou suspend un autre admin | Refus 403 |
| A5 | Compte suspendu qui garde une session ouverte | Jetons révoqués à la suspension |
| A6 | Remboursement marqué deux fois / sur un RDV non concerné | Seulement depuis `refund_due`, sinon 409 |
| A7 | Action admin contestée | Journal `admin_logs` systématique |

---

## 11. Module « Notifications » (28/11)

### Qui reçoit quoi
| Événement | Client | Salon (propriétaire) |
|---|---|---|
| Paiement validé, RDV confirmé | « C'est réservé » | « Nouveau rendez-vous » |
| Rappel la veille (24 h avant) | ✓ | |
| Rappel 2 h avant | ✓ | |
| Annulation par le client | | ✓ |
| Annulation par le salon (motif) | ✓ (+ remboursement) | |
| Remboursement effectué (admin) | ✓ | |
| Salon validé / refusé (motif) | | ✓ |

### Canaux
- **Dans l'app** (table `notifications`) : toujours. Cloche avec compteur, liste, lien vers le RDV.
- **E-mail** : si la personne a une adresse (pilote `log` en dev).
- **Push** (FCM) : si l'appareil a enregistré son jeton (`device_tokens`). Pilote `log` tant que le projet Firebase n'est pas créé (`PUSH_DRIVER=fcm` + clé de service ensuite).
- SMS : non prévu au MVP (coût par message), à étudier : très efficace au Togo.

### Rappels
Commande `bookings:remind` toutes les 5 minutes. Rappel 24 h et 2 h, **seulement** pour un RDV confirmé, et seulement s'il a été pris avant l'échéance (pas de « rappel demain » pour un RDV réservé il y a 10 minutes).

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| N1 | Rappel envoyé deux fois (commande lancée en double) | Marquage atomique `reminded_*_at` avant l'envoi |
| N2 | Rappel d'un RDV annulé ou expiré | Rappels uniquement pour `confirmed` |
| N3 | Données personnelles sur l'écran verrouillé | Pas de téléphone dans les push ; le détail reste dans l'app |
| N4 | Une notification en échec bloque le paiement | Envoi en file d'attente, après validation de la transaction |
| N5 | Paiement rejoué = notification en double | Notification émise seulement au passage à `confirmed` |
| N6 | Un utilisateur lit les notifications d'un autre | Liste et lecture limitées au compte connecté |
| N7 | Jeton d'appareil réutilisé par un autre compte | Le jeton est réattribué au dernier compte connecté |

---

## 12. Module « Avis clients » (28/11)

### Règles
- **Seul un RDV honoré** (statut `completed`, marqué par le salon) peut être noté, **une seule fois**, dans les **30 jours**.
- Note de 1 à 5 étoiles, commentaire facultatif (1 000 caractères).
- Affichage public : prénom + initiale (« Ama M. »), jamais le nom complet ni le téléphone.
- **Le salon peut répondre** publiquement (une réponse, modifiable), mais **ne peut pas supprimer** un avis : il peut le **signaler**.
- **Modération admin** : file des avis signalés, masquer (motif) ou garder.
- **Note moyenne recalculée** à partir des avis visibles uniquement, jamais saisie à la main. Les notes inventées du jeu de démo sont remplacées par de vrais avis de démo.
- Notifications : demande d'avis au client quand le salon marque le RDV terminé, nouvel avis pour le salon, réponse du salon pour le client.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| V1 | Avis sans prestation réelle | Uniquement sur un RDV `completed` du client |
| V2 | Plusieurs avis pour un RDV | `booking_id` unique, 409 |
| V3 | Moyenne truquée | Recalcul automatique sur les avis visibles |
| V4 | Le salon efface les avis négatifs | Pas de suppression ; signalement → décision admin journalisée |
| V5 | Contenu injurieux | Signalement, masquage admin, longueur limitée, texte échappé à l'affichage |
| V6 | Vie privée de l'auteur | Prénom + initiale seulement |
| V7 | Avis très tardif ou de vengeance | Délai de 30 jours après le RDV |

---

## 13. Module « Villes et proximité » (29/11)

### Besoin
La cliente voit d'abord les salons **près d'elle**. Au premier lancement (avant même l'inscription), elle choisit :
- **Autour de moi** : position du téléphone ou du navigateur, salons triés par distance ;
- **Une ville** : choisie dans une liste, sans ville écrite en dur dans le code.
Le choix se change à tout moment depuis l'accueil et la recherche.

### Règles
- **Référentiel des villes en base** (table `cities` : nom, slug, région, coordonnées du centre), livré avec une quarantaine de villes du Togo et extensible sans toucher au code.
- La ville d'un salon doit exister dans ce référentiel (fini « Lome », « Lomé  », « LOME »).
- `GET /cities` renvoie les villes **qui ont des salons visibles** (avec leur nombre), triées par nombre de salons. `?all=1` renvoie tout le référentiel (choix de la ville d'un salon).
- Recherche « autour de moi » : rayon de 10 km, **élargi automatiquement** (25, 50, 100, 200, 400 km) si aucun salon n'est trouvé. La réponse indique le rayon utilisé et la ville la plus proche.
- **Vie privée** : la position est arrondie à 2 décimales (environ 1 km) avant envoi, n'est jamais enregistrée côté serveur et reste sur l'appareil. L'appli demande une précision « équilibrée » ; la permission exacte n'existe que pour l'espace salon (ci-dessous).
- **Position exacte du salon** (ajout du 29/11) : depuis « Mon salon › Informations », la pro, **sur place**, relève la position GPS du salon (précision ≤ 100 m exigée). Elle peut la vérifier sur la carte ou la retirer. Sans position relevée, le salon est placé au centre de sa ville (`location_exact = false`) : il reste trouvable par distance, mais le site n'affiche pas « Voir sur la carte » ni de coordonnées dans les données SEO. Changer de ville sans nouvelle position remet le centre de la nouvelle ville.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| L1 | Position exacte de la cliente exposée | Arrondi à 2 décimales côté app/site, aucune écriture côté serveur |
| L2 | Permission refusée, GPS coupé, délai dépassé | Jamais bloquant : on propose la liste des villes |
| L3 | Aucun salon à proximité (ville sans salon) | Rayon élargi par paliers + message « les plus proches sont à X km » |
| L4 | Villes en double ou mal orthographiées | Référentiel unique ; ville d'un salon validée contre la table (422 sinon) |
| L5 | Utilisatrice hors du Togo | Rayon maximal atteint → liste vide + choix d'une ville |
| L6 | Recherche lente avec beaucoup de salons | Pré-filtre par carré englobant sur un index (latitude, longitude) |
| L7 | Page « tresses-<ville> » pour une ville inconnue | Slug résolu en base, 404 sinon |
| L8 | Le centre de la ville présenté comme l'adresse du salon | Drapeau `location_exact` ; carte et GeoCoordinates seulement si exact |
| L9 | Position relevée ailleurs qu'au salon (chez soi, autre ville) | Coordonnées dans le Togo, les deux ensemble, à ≤ 50 km du centre de la ville choisie (422 sinon) ; jamais de repli sur une ancienne position |
| L10 | Position trop floue (permission « approximative », intérieur) | Redemande de la permission exacte, sinon lien vers les réglages ; précision > 100 m refusée |

## 14. Module « Cartes » (29/11)

### Besoin
- **Cliente** : voir les salons de sa zone sur une carte (onglet Explorer de l'appli, page /salons du site : bascule Liste / Carte), toucher une épingle pour voir le salon ; sur la fiche salon, un plan et un bouton « Itinéraire ».
- **Salon** : placer son salon en déplaçant la carte sous une épingle (utile si la gérante remplit sa fiche hors du salon), en plus du relevé GPS sur place (§13).

### Choix techniques
- Appli : `flutter_map` + `latlong2` ; site : Leaflet 1.9, chargé seulement dans le navigateur.
- Fond de carte : tuiles OpenStreetMap, URL et crédit configurables (`MAP_TILES_URL` / `MAP_TILES_ATTRIBUTION` côté appli, `app/utils/map.ts` côté site). Assombri en mode sombre dans l'appli.
- Aucune nouvelle route d'API : la carte affiche les résultats de la recherche (`GET /salons`), qui portent `latitude`, `longitude` et `location_exact`.
- « Itinéraire » ouvre Google Maps (application ou site) vers la position exacte.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| M1 | Salons au centre de leur ville empilés au mauvais endroit | Seuls les salons `location_exact` sont sur la carte ; message « N salons sans position précise ne sont pas sur la carte » ; plan de la fiche absent sinon |
| M2 | Tuiles OSM publiques : usage modéré seulement, crédit obligatoire | Crédit toujours affiché ; **passer à un fournisseur de tuiles (MapTiler, Stadia…) avant le lancement**, en changeant seulement la configuration |
| M3 | Réseau lent ou coupé | La liste reste l'affichage par défaut ; la carte ne bloque rien |
| M4 | Position placée à la main loin du salon | Même contrôle serveur que le relevé GPS (≤ 50 km de la ville, dans le Togo, L9) |
| M5 | Leaflet (navigateur seulement) au rendu serveur | Composant dans `<ClientOnly>`, Leaflet importé dans `onMounted` |
| M6 | La carte capture le défilement de la page | Molette désactivée sur le site ; plan de la fiche figé (aucun geste) |

### 14 bis. Carte des salons avec photos (01/12)
- **Vue large** : les salons voisins sont regroupés en bulles (« 3 »). Toucher une bulle zoome sur ses salons.
- **Vue du quartier** : chaque salon est une pastille avec sa photo, la vignette déjà téléchargée pour la liste.
- **Vue de la rue** : à partir du zoom 15, le nom s'affiche sous chaque pastille.
- **Fiches en bas** : elles défilent. La fiche affichée et la pastille agrandie, avec son nom, vont ensemble. Toucher une pastille fait venir sa fiche. Glisser une fiche recentre la carte sur le salon s'il est caché, au-dessus des fiches.
- **Économiseur de données** : épingles-icônes, sans aucune photo.

| # | Risque | Parade (testée) |
|---|---|---|
| M6 | Carte illisible : pastilles qui se chevauchent dans un quartier dense | Regroupement en bulles sous 56 px d'écart (100 px quand les noms s'affichent). Le calcul se fait en pixels absolus, donc rien ne change quand on fait glisser la carte. Même adresse : groupés à tout zoom, et la bulle ouvre le premier salon. |
| M7 | Noms qui se recouvrent | Noms seulement à l'échelle de la rue (zoom 15 et plus), sauf pour le salon choisi |
| M8 | Salon choisi caché sous les fiches | Recentrage dans la partie visible ; marges de cadrage qui tiennent compte des fiches |
| M9 | Données mobiles | Mêmes vignettes que la liste, décodées à la taille de la pastille ; aucune photo en économiseur de données |

## 15. Module « Expérience » (29/11) — issu d'un parcours complet

### Ce qui a changé
- **Fiche salon** : le bouton principal n'est jamais grisé (il propose la liste des prestations) ; « Prochaines disponibilités » (prestation choisie, sinon la plus courte) réservables en deux gestes ; jours fermés grisés ; un salon sans photo a un visuel sobre « Photos à venir » (pas d'image d'illustration trompeuse), une photo qui ne charge pas n'affiche pas ce texte.
- **Recherche** : « Dispo aujourd'hui / demain » (au moins un créneau libre), « Ouvert maintenant », « Budget » (une prestation de la catégorie choisie à ce prix ou moins). Site : filtres dans l'URL (`dispo`, `ouvert`, `budget`).
- **Reprendre un rendez-vous** passé : même salon, même prestation. La prestation survit à la connexion.
- **Espace salon** : RDV ajoutés par le salon (appel, client de passage), réglés au salon (`source = salon`, `payment_status = on_site`), sans compte client ; formulaire « Informations » en 4 sections ; horaires refusés s'ils laissent des RDV à venir hors ouverture ; jours fermés signalés dans l'agenda.
- **Démarrage** : profil mémorisé sur le téléphone, ouverture immédiate même hors ligne, vérification en arrière-plan.
- **Données mobiles** : vignettes JPEG 640 px pour les listes (`cover_thumb`, `photo_thumbs`, commande `media:thumbs`) ; économiseur de données (plans chargés à la demande).
- **SMS** : confirmation, rappel de la veille, annulation par le salon ; aussi pour les clients sans compte ajoutés par le salon. Pilote `log` tant qu'aucun fournisseur n'est choisi (`SMS_DRIVER`).
- **Messages** : un toast reste affiché le temps d'être lu ; l'annulation gratuite n'est jamais promise à moins de 24 h.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| F1 | « Dispo » faux ou coûteux | Calcul réel des créneaux, sur 100 salons au plus (pas de pagination pour ce filtre) |
| F2 | Budget trompeur (prestation bon marché d'une autre catégorie) | Catégorie et prix testés sur la même prestation |
| F3 | Créneau « dispo » qui n'est plus réservable (délai d'1 h) | Même règle que la réservation |
| S10 | RDV saisi par le salon qui contourne la capacité | Mêmes créneaux et même capacité (sans le délai de réservation en ligne) |
| S11 | Client sans compte jamais prévenu | SMS au numéro saisi (confirmation, rappel, annulation) |
| S12 | Chiffre d'affaires faussé | RDV « au salon » comptés dans les stats du salon, pas dans l'activité en ligne de l'admin |
| U1 | Démarrage bloqué par un réseau lent | Profil mémorisé, `/me` en arrière-plan |
| U2 | Session révoquée mais profil mémorisé | 401 en arrière-plan → déconnexion et oubli du profil |
| U3 | Photos lourdes sur réseau mobile | Vignettes 640 px + économiseur de données |
| U4 | Réponse perdue puis nouvel appui (réservation, paiement) | Réessai sûr : même réservation rendue ; même demande de paiement réutilisée 2 min |
| U5 | Payé deux fois malgré tout | Second paiement marqué `duplicate`, RDV intact, listé dans l'admin « Remboursements » |
| N6 | Coût des SMS | Seulement 3 messages ; pilote désactivable (`none`) |
| N7 | SMS coupé ou facturé double (accents → Unicode) | Texte sans accents, 160 caractères au plus |
| N8 | Trop de SMS de rappel | Un seul rappel par SMS (la veille) |


## 16. Module « Messagerie, note de réservation, profil » (29/11)

### Besoins
- **Messagerie** : la cliente écrit à un salon (question avant de réserver, précision sur un rendez-vous) ; le salon répond depuis son espace. Une conversation par couple cliente–salon, messages texte, non lus signalés (pastille), notification à chaque nouveau message. En plus : bouton « Écrire sur WhatsApp » (numéro du salon, référence du RDV préremplie).
- **Note de réservation** : à la réservation, la cliente peut laisser une note au salon (« tresses jusqu'à la taille, j'apporte les mèches ») ; elle s'affiche dans l'agenda du salon. Le salon peut aussi noter un RDV qu'il saisit.
- **Profil** : la cliente (et la gérante) modifie son nom, son téléphone et son e-mail.

### Choix techniques
- Tables `conversations` (cliente, salon, dernier message, lu jusqu'à… pour chaque côté ; unique par couple) et `messages` (auteur, côté `client`/`salon`, texte ≤ 1 000, RDV lié facultatif).
- Pas de temps réel (pas de serveur dédié au MVP) : l'écran de conversation interroge l'API toutes les 5 s quand il est ouvert ; la liste et la pastille se rafraîchissent à l'ouverture. Les notifications (base + push) préviennent hors de l'écran.
- Côté cliente : `/conversations…` ; côté salon : `/pro/conversations…` (même modèle, droits différents).
- Appli : onglet « Messages » à la place de « Favoris » (les favoris passent dans le Profil), onglet « Messages » dans l'espace salon ; pastilles de non-lus. Site : `/messages`, `/messages/[id]`, lien « Messages » dans l'en-tête.
- Une session refusée par le serveur (jeton révoqué) ramène l'appli à l'accueil ; sur le site, une réponse tardive d'une ancienne session n'efface plus la nouvelle.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| C1 | Lire ou écrire dans la conversation d'un autre | Seuls la cliente et la propriétaire du salon y accèdent (404 sinon) |
| C2 | Démarchage par un salon | Un salon ne fait que répondre : il ne peut écrire qu'à une cliente qui lui a écrit ou qui a réservé chez lui |
| C3 | Spam, messages géants | 1 000 caractères, 30 messages / minute, texte vide refusé |
| C4 | Salon non validé ou suspendu, compte suspendu | Pas de nouvelle conversation vers un salon non visible ; compte suspendu → 403 |
| C5 | Données personnelles exposées | Avant toute réservation, le salon voit « Ama M. », jamais le téléphone ; le push ne montre pas le texte du message (N3) |
| C6 | Contenu injecté (HTML) | Texte brut, échappé à l'affichage (Vue / Text) |
| C7 | Note de réservation abusive | 280 caractères, texte brut, visible du seul salon concerné |
| P1 | Prise de contrôle du compte (changer téléphone ou e-mail) | Mot de passe actuel exigé pour changer téléphone ou e-mail |
| P2 | Compte sans identifiant de connexion | Téléphone ou e-mail : au moins un ; uniques |

## 17. Module « Compte, signalement, pages légales » (30/11)

### Besoins
- **Supprimer mon compte** (exigence Google Play depuis 2024) : depuis l'appli et depuis le site (page publique `/supprimer-mon-compte` qui l'explique).
- **Signaler un message** abusif dans la messagerie ; l'admin traite les signalements.
- **Pages légales** : conditions d'utilisation, politique de confidentialité, mentions légales ; liens dans l'appli (inscription, profil) et le pied de page du site.

### Règles de suppression
- Mot de passe exigé, confirmation explicite.
- **Refusée** tant que : un RDV payé est à venir (l'annuler d'abord) ; un remboursement est en attente ; pour un compte salon, des clientes ont des RDV à venir chez lui.
- **Effacé** : nom, téléphone, e-mail, mot de passe, photo, favoris, messages, appareils (push), jetons de connexion.
- **Gardé, anonymisé** : RDV passés (le salon en a besoin pour ses comptes, sans nom ni numéro), avis (« Ancienne cliente »), journal admin.
- Compte salon : le salon est retiré du site (`status = deleted`), ses photos restent le temps légal puis sont supprimées par l'admin.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| D1 | Suppression par quelqu'un d'autre (téléphone prêté) | Mot de passe exigé |
| D2 | Un salon attend une cliente qui n'existe plus | Refus tant qu'un RDV payé est à venir |
| D3 | Remboursement perdu | Refus tant qu'un remboursement est attendu |
| D4 | Données personnelles qui subsistent | Effacement des champs personnels ; RDV et avis rendus anonymes |
| D5 | Réinscription impossible avec le même numéro | Téléphone et e-mail libérés (mis à `null`) |
| M1 | Harcèlement, arnaque par message | « Signaler » sur chaque message reçu ; file admin ; message masqué par la modération |
| M2 | Signalements en rafale | Un signalement par message et par personne ; pas sur ses propres messages ; débit limité |
| L1 | Textes juridiques inexacts | Rédigés d'après le fonctionnement réel de l'appli ; identité de l'éditeur à compléter ; **relecture par un juriste avant publication** |

## 18. Module « Boutique des salons » (30/11)

### Besoins
- Chaque salon peut vendre des **articles** (mèches, produits capillaires, soins, accessoires…) : photo, nom, description, prix, catégorie, « disponible / épuisé ».
- Sur la fiche salon (appli et site) : une partie **Boutique** avec ses articles ; sur chaque article : **commander** ou **écrire au salon** à son sujet.
- **Recherche d'articles** sur tous les salons : « mèches », « beurre de karité »… → liste d'articles ; en touchant un article on voit **à quel salon** il appartient.
- **Commande** : la cliente choisit
  - **Retrait au salon** (paiement au retrait), ou **Livraison** : elle envoie sa position (GPS) et une indication d'adresse au salon ;
  - **Paiement** : dans l'appli (T-Money / Flooz, comme les RDV) ou **en dehors** (au retrait / à la livraison).
- Le salon gère ses articles et ses commandes depuis son espace, dans l'appli et sur le site (/mon-salon/commandes, /mon-salon/articles) : confirmer, « prête » / « en livraison », remise, annulation.

### Choix
- Tables `products`, `orders` (référence `GC…`), `order_items` (nom et prix **figés** à la commande) ; `payments.order_id` (un paiement concerne un RDV **ou** une commande).
- Stock simple : « disponible / épuisé » (pas de quantités au MVP).
- **Le salon confirme d'abord** (il vérifie qu'il a l'article), **puis** la cliente paie en ligne si elle l'a choisi : pas de paiement pour un article absent, donc pas de remboursement à gérer dans le cas courant.
- Statuts : `pending` (à confirmer) → `confirmed` → `ready` (prête au retrait / partie en livraison) → `completed` ; `cancelled` à tout moment avant la remise.
- Pas de frais de livraison calculés par l'appli : le salon les annonce par message s'il en a (le total affiché est celui des articles).
- Recherche : articles actifs des salons validés ; filtres texte, catégorie, ville.

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| B1 | Prix modifié par la cliente | Total calculé côté serveur à partir des prix en base ; prix figés dans `order_items` |
| B2 | Commander un article d'un autre salon, masqué ou épuisé | Refus (422) ; une commande = un seul salon |
| B3 | Commandes en rafale / factices | 10 par article, 20 lignes, 3 commandes en attente par salon et par cliente, débit limité |
| B4 | Payer un article que le salon n'a plus | Paiement en ligne possible seulement après confirmation du salon |
| B5 | Payé puis annulé | Annulation par la cliente impossible une fois payée ; annulation par le salon → `refund_due` (file de remboursement admin) |
| B6 | Position de livraison exposée | Visible du seul salon de la commande, retirée de sa vue une fois la commande terminée ou annulée (la cliente garde la sienne) |
| B10 | Localisation refusée ou impossible (intérieur, téléphone d'entrée de gamme) | Livraison possible avec une adresse décrite (10 caractères au moins) à la place de la position GPS |
| B7 | Un salon voit / change les commandes d'un autre | Tout passe par le salon du compte connecté (S1) |
| B8 | Paiement en double, webhook rejoué | Même gestionnaire idempotent que les RDV (R3, U5) |
| B9 | Contenu injecté | Texte brut, échappé à l'affichage |

## 19. Site web au niveau de l'appli (30/11)

Le site peut sortir avant l'appli : il couvre les mêmes fonctions, sur la même API.
- **Cliente** : recherche, fiche salon, réservation et paiement, mes RDV (annulation, avis après le RDV), favoris, messages, notifications, boutique et commandes, profil, suppression du compte.
- **Salon** (`/mon-salon`, comptes salon seulement) : accueil (état, chiffres du jour, à traiter), agenda (jour par jour, terminé / absente / annulation avec motif, cliente sans réservation), commandes, messages, prestations, articles, horaires et fermetures, fiche et photos, position exacte, avis et réponses, statistiques.
- **Admin** : inchangé, plus les remboursements de commandes.
- Les notifications portent un lien d'appli (`/booking/…`) : `utils/links.ts` l'ouvre sur la page équivalente du site (testé).
- Hébergement retenu : Laravel garde l'API (hébergement PHP), le site Nuxt peut aller sur Vercel, base et photos sur Supabase — préparation du déploiement à faire.

## 20. Module « Messagerie et profil haut de gamme » (01/12)

### Besoins
**Messagerie**
- Photos dans la conversation (modèle de coiffure, état des cheveux), affichées en grand au toucher.
- Statut « lu » sur ses propres messages (✓ envoyé, ✓✓ lu).
- Réponses rapides pour le salon (liste modifiable, une liste par défaut).
- Cartes dans la conversation : une **prestation** ou un **article** du salon (photo, prix, bouton) ; le salon peut **proposer un créneau** (prestation + date/heure) que la cliente réserve en un geste (le parcours de réservation revérifie la disponibilité).
- « Répond en général en … » sur la fiche salon (calculé sur les vrais délais des 60 derniers jours, affiché seulement à partir de 3 réponses).
- Message d'absence automatique quand la cliente écrit alors que le salon est fermé (texte modifiable par le salon, au plus une fois toutes les 12 h par conversation).
- Séparateurs par jour, copier un message, recherche dans les conversations, archiver, mettre en sourdine.

**Profil**
- Photo de profil (ajout, changement, retrait).
- Réglages des notifications par catégorie : rendez-vous, messages, commandes, avis. La liste dans l'app garde tout ; seuls push, e-mail et SMS sont coupés.
- Changer son mot de passe (mot de passe actuel exigé ; les autres appareils sont déconnectés).
- Adresses de livraison enregistrées (maison, bureau…), proposées dans le panier.
- Profil beauté : type et longueur de cheveux, sensibilités/allergies, préférences. Partagé avec un salon seulement si la cliente l'accepte, et seulement pour ses rendez-vous.
- Historique beauté : rendez-vous passés avec « Refaire la même » (même salon, même prestation).
- Numéro de mobile money par défaut (T-Money ou Flooz), prérempli au paiement.
- Verrouillage par empreinte ou visage à l'ouverture de l'appli (réglage sur l'appareil).
- Aide et contact : questions fréquentes (règles réelles de GlowUp), contact de l'équipe si configuré.

### Choix techniques
- `messages` : `kind` (`text`, `photo`, `service`, `product`, `slot`, `auto`), `photo`, `service_id`, `product_id`, `slot_at` ; `body` facultatif pour une photo ou une carte.
- `conversations` : `client_archived_at` / `salon_archived_at`, `client_muted` / `salon_muted`, `auto_replied_at`. Un nouveau message reçu désarchive la conversation pour la personne qui le reçoit.
- Statut lu : calculé avec `client_read_id` / `salon_read_id` déjà en base ; la liste des messages renvoie `meta.other_read_id` pour rafraîchir les ✓✓ à chaque actualisation.
- `salons` : `quick_replies` (JSON, 10 au plus) et `away_message`. Délai de réponse : médiane des délais entre un message de la cliente et la réponse suivante du salon (hors absence automatique), mis en cache 6 h.
- `users` : `notification_prefs` (JSON), `beauty_profile` (JSON), `share_beauty_profile`, `payment_provider`, `payment_phone` ; table `user_addresses`.
- Photo de profil et photos de messages sur le disque public, noms aléatoires de 32 caractères, vignette générée.
- Appli : `image_picker` (déjà présent), `local_auth` pour le verrouillage. Les notifications push côté appli attendent le projet Firebase (voir PASSATION.md).

### Risques
| # | Risque | Parade (testée) |
|---|---|---|
| H1 | Photo lourde ou fichier piégé | Images jpg/png/webp seulement, 5 Mo max, réencodées en vignette |
| H2 | Photo d'une conversation vue par un tiers | Nom de fichier aléatoire non devinable ; jamais listée ; retirée avec le message par la modération |
| H3 | Carte qui pointe vers la prestation ou l'article d'un autre salon | Prestation / article / créneau vérifiés : du salon de la conversation, actifs |
| H4 | Créneau proposé déjà pris ou passé | Proposition : dans le futur et à moins de 60 jours ; la réservation revérifie la disponibilité |
| H5 | Absence automatique en boucle ou envahissante | Seulement quand la cliente écrit, salon fermé, une fois par 12 h par conversation ; pas de notification |
| H6 | Sourdine qui fait rater un message | Les non-lus et la pastille restent ; seuls push et e-mail sont coupés |
| H7 | Données de santé (allergies) exposées | Partage désactivé par défaut ; visible du seul salon d'un rendez-vous de la cliente ; jamais dans une notification |
| H8 | Changement de mot de passe par quelqu'un qui tient le téléphone déverrouillé | Mot de passe actuel exigé ; autres sessions déconnectées |
| H9 | Préférences qui coupent une info indispensable | Remboursements et messages de sécurité toujours envoyés ; la liste dans l'appli garde tout |
| H10 | Adresses : trop nombreuses ou d'un autre compte | 10 au plus ; seulement les siennes (404 sinon) |
| H11 | Verrouillage qui bloque l'accès | Repli sur le code de l'appareil ; désactivable ; jamais de mot de passe GlowUp stocké |

## 21. Audit de sécurité (01/12)
Test d'intrusion du site, de l'API et de l'appli, avec deux comptes « attaquants » (une cliente, un salon) contre les données d'une autre cliente et d'un autre salon.

**Ce qui a résisté** :
- **Accès croisés** : 38 essais sans fuite (rendez-vous, commandes, adresses, conversations, prestations, articles, photos, avis, agenda, paiement de démonstration, espaces salon et admin).
- **Prix** : toujours recalculés par le serveur.
- **Rôles** : aucun moyen de s'inscrire administrateur.
- **Injection de script** : aucune dans les fiches et articles (données structurées et méta échappées).
- **Fichiers envoyés** : images seulement (jpg, png, webp), 5 Mo au plus, nom aléatoire.
- **Paiements** : notifications de paiement signées ou revérifiées auprès du prestataire.
- **Appli** : jeton dans le stockage chiffré.

| # | Faille trouvée | Parade (testée) |
|---|---|---|
| X1 | Jetons de connexion valables sans limite, y compris admin | Admin 12 h, autres 180 jours (`SANCTUM_EXPIRATION`) ; purge quotidienne |
| X2 | Mot de passe devinable en changeant d'adresse IP ; existence d'un compte visible au temps de réponse | 5 essais par compte et par quart d'heure ; même calcul que le compte existe ou non |
| X3 | Paiement de démonstration (secret public) utilisable si laissé en production | Refusé en production : 503 au paiement, 404 au webhook |
| X4 | CORS ouvert à tous les sites | Limité au site (`CORS_ALLOWED_ORIGINS`) |
| X5 | API sans en-têtes de sécurité, version de PHP affichée | nosniff, cadres interdits, CSP, HSTS en HTTPS ; `X-Powered-By` retiré |
| X6 | Erreur 404 qui révèle les noms des classes internes | Message « Introuvable. » |
| X7 | Liens des photos construits sur l'hôte envoyé par le navigateur | Hors local, seul l'hôte d'`APP_URL` est accepté |
| X8 | Retour après connexion contournable (`/\autre-site`) | `safeReturn` : chemin du site uniquement |
| X9 | Site affichable dans le cadre d'un autre site (vol de clics) | En-têtes du site : cadres interdits, nosniff, Permissions-Policy |
| M1 | Appli publiée possible avec une API en HTTP | Démarrage refusé sans HTTPS en version publiée ; HTTP en clair interdit sur Android |
| M2 | Jeton joint à toute adresse demandée au client HTTP | Envoyé seulement à l'hôte de l'API |
| M3 | Sauvegarde Android des données de l'appli (cloud, transfert d'appareil) | Sauvegarde et transfert désactivés |
| M4 | Version publiée signée avec la clé de debug | Clé GlowUp lue dans `android/key.properties` (non versionné) |

**Risques connus, gardés** :
- **Jeton du site** : il reste dans un cookie lisible par la page. Sans faille d'injection trouvée, et avec les en-têtes ci-dessus, le risque est faible. La parade complète serait un cookie httpOnly posé par un serveur intermédiaire.
- **Photos de messages** : elles sont publiques pour qui connaît leur adresse exacte (H2).
- **Épinglage de certificat dans l'appli** : non mis en place, car il faudrait une mise à jour de l'appli à chaque changement de certificat.
