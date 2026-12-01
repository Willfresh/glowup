"""Rendu du film GlowUp.

  python render.py stills 1.5 6 11 ...   → stills/still_<t>.png + planche contact
  python render.py video [fps]          → out/frames.mp4 (images seules, sans son)
"""
import os, subprocess, sys, pathlib
from playwright.sync_api import sync_playwright

HERE = pathlib.Path(__file__).parent.resolve()
FILM = os.environ.get('FILM', 'film_app.html')
URL = (HERE / FILM).as_uri()
W, H = 1080, 1920
PFX = os.environ.get('PFX', '')
DURATION = float(os.environ.get('DUR', '66'))


def open_page(p):
    browser = p.chromium.launch(args=['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist',
                                      '--allow-file-access-from-files'])
    page = browser.new_page(viewport={'width': W, 'height': H}, device_scale_factor=1)
    page.goto(URL, timeout=120000)
    page.evaluate('window.ready')
    page.wait_for_timeout(300)
    return browser, page


def stills(times):
    out = HERE / ('stills' + PFX.rstrip('_'))
    out.mkdir(exist_ok=True)
    paths = []
    with sync_playwright() as p:
        browser, page = open_page(p)
        for t in times:
            page.evaluate(f'window.seek({t})')
            path = out / f'still_{t:05.2f}.png'
            page.screenshot(path=str(path))
            paths.append(path)
        browser.close()
    from PIL import Image
    thumbs = [Image.open(x).convert('RGB').resize((270, 480)) for x in paths]
    cols = min(6, len(thumbs))
    rows = (len(thumbs) + cols - 1) // cols
    sheet = Image.new('RGB', (cols * 280, rows * 500), 'white')
    for i, im in enumerate(thumbs):
        sheet.paste(im, ((i % cols) * 280 + 5, (i // cols) * 500 + 10))
    sheet.save(out / 'sheet.png')
    print('ok', len(paths))


def video(fps=60):
    out = HERE / 'out'
    out.mkdir(exist_ok=True)
    n = int(DURATION * fps)
    ff = subprocess.Popen([
        'ffmpeg', '-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', str(fps), '-i', '-',
        '-c:v', 'libx264', '-preset', 'medium', '-crf', '16', '-pix_fmt', 'yuv420p',
        '-movflags', '+faststart', str(out / 'frames.mp4')], stdin=subprocess.PIPE)
    with sync_playwright() as p:
        browser, page = open_page(p)
        for i in range(n):
            t = i / fps
            page.evaluate(f'window.seek({t})')
            ff.stdin.write(page.screenshot(type='jpeg', quality=95))
            if i % (fps * 5) == 0:
                print(f'{t:5.1f}s / {DURATION}s', flush=True)
        browser.close()
    ff.stdin.close()
    ff.wait()
    print('frames ok')


def segment(k, n_seg, fps):
    """Rend la tranche k/n_seg du film dans out/seg_k.mp4."""
    out = HERE / 'out'
    out.mkdir(exist_ok=True)
    total = int(DURATION * fps)
    a, b = total * k // n_seg, total * (k + 1) // n_seg
    ff = subprocess.Popen([
        'ffmpeg', '-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', str(fps), '-i', '-',
        '-c:v', 'libx264', '-preset', 'medium', '-crf', '16', '-pix_fmt', 'yuv420p',
        str(out / f'{PFX}seg_{k}.mp4')], stdin=subprocess.PIPE)
    with sync_playwright() as p:
        browser, page = open_page(p)
        for i in range(a, b):
            for attempt in range(4):
                try:
                    page.evaluate(f'window.seek({i / fps})')
                    shot = page.screenshot(type='jpeg', quality=95)
                    break
                except Exception as e:  # capture ponctuellement impossible : on recharge
                    print(f'seg {k} frame {i}: retry {attempt + 1} ({e})', flush=True)
                    page.reload()
                    page.evaluate('window.ready')
                    page.wait_for_timeout(300)
            else:
                raise RuntimeError(f'frame {i} impossible à capturer')
            ff.stdin.write(shot)
        browser.close()
    ff.stdin.close()
    ff.wait()
    print(f'seg {k} ok ({a}-{b})', flush=True)


def parallel(n_seg=6, fps=60):
    procs = [subprocess.Popen([sys.executable, __file__, 'seg', str(k), str(n_seg), str(fps)])
             for k in range(n_seg)]
    for pr in procs:
        pr.wait()
    out = HERE / 'out'
    (out / 'segs.txt').write_text(''.join(f"file '{PFX}seg_{k}.mp4'\n" for k in range(n_seg)))
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', str(out / 'segs.txt'),
                    '-c', 'copy', '-movflags', '+faststart', str(out / f'{PFX}frames.mp4')], check=True)
    print('frames ok')


if __name__ == '__main__':
    if sys.argv[1] == 'stills':
        stills([float(x) for x in sys.argv[2:]])
    elif sys.argv[1] == 'seg':
        segment(int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]))
    elif sys.argv[1] == 'parallel':
        parallel(int(sys.argv[2]) if len(sys.argv) > 2 else 6)
    else:
        video(int(sys.argv[2]) if len(sys.argv) > 2 else 60)
