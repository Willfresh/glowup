"""Plateaux (sols de studio) et pièces découpées à partir des captures mobiles (×3)."""
import json, pathlib, shutil
from PIL import Image

HERE = pathlib.Path(__file__).parent
S = HERE / 'assets' / 'screens'
R = json.load(open(HERE / 'rects.json', encoding='utf-8'))
Image.MAX_IMAGE_PIXELS = None
D = 3  # densité des captures

def board(name, src, h_css):
    im = Image.open(S / f'{src}.png').convert('RGB')
    im.crop((0, 0, im.width, h_css * D)).save(HERE / 'assets' / 'boards' / f'{name}.jpg', quality=92)

parts = {}
def part(name, src, rect, pad=0):
    x, y, w, h = rect[:4]
    im = Image.open(S / f'{src}.png').convert('RGB')
    im.crop(((x - pad) * D, (y - pad) * D, (x + w + pad) * D, (y + h + pad) * D)).save(HERE / 'assets' / 'parts' / f'{name}.png')
    parts[name] = {'src': src, 'x': x - pad, 'y': y - pad, 'w': w + 2 * pad, 'h': h + 2 * pad}

board('home', 'home', 1250)
board('salons', 'salons', 2060)
board('articles', 'articles', 1630)
board('salon', 'salon', 1340)
part('h_title', 'home', R['home']['h1'][0])
part('h_form', 'home', R['home']['form'][0])
for i, r in enumerate(R['salons']['a[href^="/salons/"]'][:5]):
    part(f's_card{i}', 'salons', r)
part('s_search', 'salons', R['salons']['input'][0])
for i, r in enumerate(R['articles']['a[href^="/articles/"]'][:6]):
    part(f'a_card{i}', 'articles', r)
for i, r in enumerate(R['salon']['li'][:4]):
    part(f'p_row{i}', 'salon', r)
json.dump(parts, open(HERE / 'assets' / 'parts' / 'parts.json', 'w'), indent=1)
(HERE / 'assets' / 'parts' / 'parts.js').write_text('window.PARTS = ' + json.dumps(parts) + ';', encoding='utf-8')
# photos de catégories et d'inspiration
web = HERE.parent / 'web' / 'public' / 'images'
for f in (web / 'categories').glob('*.webp'):
    Image.open(f).convert('RGB').save(HERE / 'assets' / 'img' / f'cat_{f.stem}.jpg', quality=90)
for n in ['tresses-1', 'tresses-2', 'coiffure-1', 'barbier-1', 'ongles-1', 'soins-visage-1', 'salon-1', 'maquillage-1']:
    p = web / 'inspiration' / f'{n}.jpg'
    if p.exists():
        shutil.copy(p, HERE / 'assets' / 'img' / f'{n}.jpg')
for f in ['PlayfairDisplay-500.ttf', 'PlayfairDisplay-600.ttf', 'Poppins-Regular.ttf', 'Poppins-Medium.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']:
    (HERE / 'assets' / 'fonts').mkdir(exist_ok=True)
    shutil.copy(HERE.parent / 'web' / 'public' / 'fonts' / f, HERE / 'assets' / 'fonts' / f)
print(len(parts), 'pièces')
