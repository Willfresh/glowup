# Pub motion design de l'appli GlowUp (9:16, 66 s)

Deuxième film, après celui du site (`../README.md`). Ambiance « noir café » : un vrai téléphone en 3D
d'où sortent les éléments de l'interface réelle, coupes calées sur la musique.

- Musique : « Overdue » (kontraa, Pixabay, licence Pixabay Content License), ~110 BPM. Le film suit sa grille :
  `B(n) = 0,07 + n × 0,5444 s` (le « drop » du logo tombe sur B(16) = 8,78 s).
- Voix off : edge-tts `fr-FR-VivienneMultilingualNeural`, +4 % (`voiceover.json`).
- Bruitages : Mixkit (dossier `../audio/raw`).
- Inspirations reprises : point lumineux → iris → logo (4roues), photo plein cadre qui rentre dans l'écran (TikTok),
  widgets en bento autour du téléphone et « trois gestes » (Trois Coups), éclairs de lumière (FS).

## Déroulé
| Temps | Scène | Voix |
|---|---|---|
| 0–4,4 | point lumineux → iris sur la photo « Tresses » → planche d'humeur sur les temps | « Ce look… pour samedi. Sans appeler dix salons. » |
| 4,4–6,7 | raccord : la photo devient la tuile « Tresses » de l'accueil, zoom arrière sur le téléphone | « Il vous faut trois gestes. » |
| 6,7–11 | traînées de lumière, les dents du logo se lèvent sur les croches, « GlowUp » au drop | — |
| 11–17,5 | 01 Trouvez : accueil, carte aux photos (épingles qui sortent), liste, toucher Maison Akossiwa | v4 |
| 17,5–21,9 | 02 Choisissez : fiche, prestation box braids, samedi 5, 10:00 | v5 |
| 21,9–26,2 | 03 Payez : T-Money / Flooz, carte mobile money en verre, paiement confirmé | v6 |
| 26,2–30,6 | « C'est réservé. » + widgets (date, rappel la veille, rappel 2 h, annulation 24 h, note 4,7) | v7 |
| 30,6–34,9 | messagerie avec le salon + « Ou sur WhatsApp » | v8 |
| 34,9–39,3 | boutique : article, +1 +1 +1, commande en livraison | v9 |
| 39,3–43,6 | clair → sombre (le fond bascule avec l'écran) | v10 |
| 43,6–48 | espace salon : la réservation d'Ama apparaît dans l'agenda, revenus | v11 |
| 48–54,5 | mur de 12 écrans « Une seule appli. Tout est là. », puis tout s'aspire en un point | — |
| 54,5–61 | logo, « Votre prochain glow-up tient dans votre poche. », écran d'inscription touché | v12 |
| 61–66 | fin : GlowUp, « Votre beauté, réservée. », « Créer mon compte · gratuit » | v13 |

## Refaire la vidéo
1. API sur :8010 (`PHP_CLI_SERVER_WORKERS=8 php artisan serve --host=0.0.0.0 --port=8010`), appli en profil sur le Pixel 8 Pro.
   `source cap.sh ; demo_bar` (barre d'état propre), puis `shot <nom>` écran par écran (noms listés dans `prep_app.py`),
   `uimode night yes/no` pour les écrans sombres. Les PNG bruts (`shots/`, 48 Mo) ne sont pas versionnés.
2. `python prep_app.py` → `assets/screens/*.jpg` + `meta.js` (barres d'état/navigation effacées).
3. `python make_voice.py` avec `VO_VOICE=fr-FR-VivienneMultilingualNeural VO_RATE=+4%`.
4. `python render.py stills 1 5 10 …` pour contrôler ; `python render.py parallel 4` pour le film (60 i/s).
5. `python mix_app.py` → `out/GlowUp_pub_appli_9x16.mp4` (−14 LUFS).

Les pièces qui sortent de l'écran sont des rectangles de la capture (`PARTS` dans `film_app.html`, en px appareil 1344 × 2992).
