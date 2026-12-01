# Pub motion design du site GlowUp (9:16, 59 s)

Direction artistique : « Studio & Profondeur » (`Downloads/DA_MOTION_DESIGN.md`), mêlée aux vidéos d'inspiration du dossier `Downloads/GlowUp`.

## Déroulé
| Temps | Monde | Scène | Voix |
|---|---|---|---|
| 0–2,5 | Sombre | point lumineux → horloge « Samedi, 9 h. » | v1 |
| 2,5–6 | Douce | téléphone « Mon salon », appels sans réponse | v2 |
| 6–10 | Sombre | question + minuteur 2:00 + photos en orbite | v3 |
| 10–12 | Café | logo peigne-soleil + traînées lumineuses | v4 |
| 12–17 | Sol | accueil mobile + tuiles de catégories | v5 |
| 17–22 | Sol | liste des salons + badges vérifié / prix / avis | v6 |
| 22–25,5 | Douce | carte de réservation : prestation puis créneau | v7 |
| 25,5–29 | Sombre | paiement T-Money / Flooz → confirmé | v8 |
| 29–33 | Douce | messagerie avec le salon | v9 |
| 33–38 | Sol | boutique du salon + panier | v10 |
| 38–41,5 | Douce | site sur ordinateur (enregistrement) + téléphone | v11 |
| 41,5–47 | Douce | page « pour les salons » (enregistrement) | v12 |
| 47–48,5 | Sol | vue d'ensemble puis plongée | — |
| 48,5–59 | Douce | carte de fin « Votre prochain glow-up commence ici. » + « Créer mon compte » | v13 |

## Refaire la vidéo
1. Captures mobiles (API sur :8010, site sur :3010) : script `glow_shots.mjs` (puppeteer-core + Edge, 390 × 844 à ×3) → `assets/screens/`. Positions des éléments : `rects.json`.
2. `python prep_assets.py` : plateaux, pièces découpées, polices, photos.
3. Extraits des enregistrements (barre de Chrome coupée, 152 px) :
   `ffmpeg -ss 1 -t 5 -i "<enregistrement accueil>" -vf "crop=1920:868:0:152,fps=30,scale=1440:-1" -q:v 3 assets/clips/hero/f%03d.jpg`
   `ffmpeg -ss 19 -t 6 -i "<enregistrement pros>" -vf "crop=1920:868:0:152,fps=30,scale=1440:-1" -q:v 3 assets/clips/pros/f%03d.jpg`
4. `python make_voice.py` (edge-tts, Denise, +6 %) → `audio/v*.mp3`.
5. `python render.py stills 1 5 10 …` pour contrôler ; `python render.py parallel 6` pour le film (60 i/s).
6. `python mix.py` → `out/GlowUp_pub_site_9x16.mp4` (−14 LUFS).

Musique et bruitages : Mixkit (licence libre, usage commercial), repris du film La Protectrice.
