"""Prépare les captures de l'appli (Pixel 8 Pro, 1344 × 2992) pour le film :
- barre d'état Android (grise, translucide) remplacée par la couleur du haut de l'écran
  (le film dessine sa propre barre d'état « 9:41 ») ;
- barre de navigation noire du bas remplacée par la couleur de l'écran ;
- export JPEG 1008 px de large dans assets/screens/ + meta.json (couleurs, clair/sombre).
"""
import json, pathlib
from PIL import Image
import numpy as np

HERE = pathlib.Path(__file__).parent
SRC = HERE / 'shots'
OUT = HERE / 'assets' / 'screens'
OUT.mkdir(parents=True, exist_ok=True)
STATUS = 152          # hauteur de la barre d'état (px appareil)
W = 1008              # largeur exportée

SCREENS = ['home', 'home_dark', 'explore', 'explore_dark', 'map3', 'salon', 'salon2', 'salon3', 'salon_dark',
           'salon_light2', 'svc_sheet', 'book1', 'book3', 'book4', 'pay1', 'confirm', 'chat', 'articles', 'article',
           'article2', 'checkout2', 'pro_agenda', 'pro_stats', 'pro_salon', 'register', 'rdv']

meta = {}
for name in SCREENS:
    im = np.asarray(Image.open(SRC / f'{name}.png').convert('RGB')).astype(np.int16)
    h, w, _ = im.shape
    # bas : bande noire de la barre de navigation
    nav = h
    while nav > h - 200 and np.median(im[nav - 1]) < 14:
        nav -= 1
    below = im[nav - 6:nav - 2].mean(axis=0)            # ligne de couleur juste au-dessus
    im[nav:] = below.astype(np.int16)
    # haut : la ligne juste sous la barre d'état est-elle unie ?
    row = im[STATUS + 6]
    uniform = row.std(axis=0).max() < 6
    if uniform:
        im[:STATUS + 4] = row.mean(axis=0).astype(np.int16)
        top = row.mean(axis=0)
    else:  # photo sous la barre : reflet des lignes juste dessous (le film ajoute un dégradé sombre)
        im[:STATUS + 4] = im[STATUS + 4:2 * STATUS + 8][::-1]
        top = im[STATUS + 6:STATUS + 60].reshape(-1, 3).mean(axis=0)
    lum = (0.2126 * top[0] + 0.7152 * top[1] + 0.0722 * top[2]) / 255
    bg = im[nav - 4].mean(axis=0)
    out = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).resize((W, round(h * W / w)), Image.LANCZOS)
    out.save(OUT / f'{name}.jpg', quality=92)
    meta[name] = {'top': '#%02x%02x%02x' % tuple(int(c) for c in top), 'bg': '#%02x%02x%02x' % tuple(int(c) for c in bg),
                  'lightText': bool(lum < 0.5 or not uniform), 'photoTop': not uniform}
    print(name, meta[name], 'nav', nav)

(OUT / 'meta.js').write_text('window.SCREEN_META = ' + json.dumps(meta, indent=1) + ';\n', encoding='utf-8')
print('ok', len(meta))
