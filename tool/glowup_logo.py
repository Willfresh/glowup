"""Logo GlowUp « peigne-soleil » : géométrie unique -> SVG et PNG.

Le logo n'est fait que de capsules (segments à bouts ronds) : on le rend
exactement en SVG et on le rastérise en PNG par champ de distance, sans
dépendance (pas de Pillow).  Usage : python -I tool/glowup_logo.py
"""
import math
import struct
import zlib
from pathlib import Path

CAFE, CREAM, ROSE, ROSE_DEEP = "#7B4B2A", "#F5EBDC", "#D9A99B", "#B88A7D"

# Repère 100 x 100. Dents du peigne = rayons du soleil (centre plus haut).
TEETH = [(26, 40), (34, 30), (42, 24), (50, 20), (58, 24), (66, 30), (74, 40)]
TOOTH_BOTTOM, TOOTH_W = 60, 5.0
HEAD = ((26, 62), (74, 62), 12.0)      # tête du peigne (de 20 à 80)
# Plus de barre d'horizon (30/11) : le peigne seul occupe y 17.5..68 ; on le recentre
# verticalement dans le carré (décalage appliqué au rendu, géométrie inchangée).
DY = 50 - (17.5 + 68) / 2


def capsules():
    """(x1, y1, x2, y2, épaisseur, rôle), recentrés de DY ; rôle = 'mark'."""
    out = [(x, y + DY, x, TOOTH_BOTTOM + DY, TOOTH_W, "mark") for x, y in TEETH]
    (hx1, hy1), (hx2, hy2), hw = HEAD
    out.append((hx1, hy1 + DY, hx2, hy2 + DY, hw, "mark"))
    return out


# ---------- SVG ----------

def svg(mark, bar, bg=None, radius=22, size=100, pad=0):
    lines = []
    if bg:
        lines.append(f'<rect width="100" height="100" rx="{radius}" fill="{bg}"/>')
    for x1, y1, x2, y2, w, role in capsules():
        color = mark if role == "mark" else bar
        lines.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" '
                     f'stroke-width="{w}" stroke-linecap="round"/>')
    vb = f"{-pad} {-pad} {100 + 2 * pad} {100 + 2 * pad}" if not bg else "0 0 100 100"
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="{size}" height="{size}" '
            f'role="img" aria-label="GlowUp">' + "".join(lines) + "</svg>\n")


# ---------- Android VectorDrawable (icône adaptative 108 dp) ----------

def vector(mark, bar, scale=0.78):
    # Zone sûre 66 dp : le logo (≈60 x 64 unités) tient dans 66 dp à cette échelle.
    tx, ty = 54 - 50 * scale, 54 - 50.5 * scale
    paths = []
    for x1, y1, x2, y2, w, role in capsules():
        color = mark if role == "mark" else bar
        paths.append(f'        <path android:pathData="M{x1},{y1} L{x2},{y2}" android:strokeColor="{color}" '
                     f'android:strokeWidth="{w}" android:strokeLineCap="round"/>')
    return ('<?xml version="1.0" encoding="utf-8"?>\n'
            '<!-- GÉNÉRÉ par tool/glowup_logo.py : logo GlowUp « peigne-soleil ». -->\n'
            '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:width="108dp" android:height="108dp"\n'
            '    android:viewportWidth="108" android:viewportHeight="108">\n'
            f'    <group android:scaleX="{scale}" android:scaleY="{scale}" '
            f'android:translateX="{tx:.2f}" android:translateY="{ty:.2f}">\n'
            + "\n".join(paths) + "\n    </group>\n</vector>\n")


# ---------- PNG par champ de distance ----------

def _rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _seg_dist(px, py, x1, y1, x2, y2):
    dx, dy = x2 - x1, y2 - y1
    t = 0.0 if dx == dy == 0 else max(0.0, min(1.0, ((px - x1) * dx + (py - y1) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (x1 + t * dx), py - (y1 + t * dy))


def _rrect_dist(px, py, r):
    # Carré arrondi 0..100 de rayon r : distance signée (négative dedans).
    qx, qy = abs(px - 50) - (50 - r), abs(py - 50) - (50 - r)
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r


def png(path, size, mark, bar, bg=None, radius=22, scale=1.0):
    """Rend le logo en PNG RGBA (anticrénelage sur 1 px)."""
    caps = [(*c[:5], _rgb(mark if c[5] == "mark" else bar)) for c in capsules()]
    bgc = _rgb(bg) if bg else None
    unit = 100 / size            # taille d'un pixel en unités du repère
    rows = []
    for j in range(size):
        row = bytearray([0])
        for i in range(size):
            ux, uy = (i + .5) * unit, (j + .5) * unit
            # Logo mis à l'échelle autour du centre (icônes avec marge).
            lx, ly = 50 + (ux - 50) / scale, 50.5 + (uy - 50) / scale
            r = g = b = 0
            a = 0.0
            if bgc:
                cover = max(0.0, min(1.0, .5 - _rrect_dist(ux, uy, radius) / unit))
                r, g, b = bgc
                a = cover
            for x1, y1, x2, y2, w, col in caps:
                d = _seg_dist(lx, ly, x1, y1, x2, y2) - w / 2
                cover = max(0.0, min(1.0, .5 - d * scale / unit))
                if cover > 0:
                    if bgc:
                        cover *= a
                    na = cover + a * (1 - cover)
                    if na > 0:
                        r = (col[0] * cover + r * a * (1 - cover)) / na
                        g = (col[1] * cover + g * a * (1 - cover)) / na
                        b = (col[2] * cover + b * a * (1 - cover)) / na
                    a = na
            row += bytes((round(r), round(g), round(b), round(a * 255)))
        rows.append(bytes(row))
    raw = zlib.compress(b"".join(rows), 9)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
                           + chunk(b"IDAT", raw) + chunk(b"IEND", b""))


if __name__ == "__main__":
    root = Path(__file__).resolve().parent.parent
    brand = root / "docs" / "brand"
    brand.mkdir(parents=True, exist_ok=True)
    (brand / "glowup-mark.svg").write_text(svg(CAFE, ROSE_DEEP, pad=-14), encoding="utf-8")
    (brand / "glowup-mark-light.svg").write_text(svg(CREAM, ROSE, pad=-14), encoding="utf-8")
    (brand / "glowup-icon.svg").write_text(svg(CREAM, ROSE, bg=CAFE), encoding="utf-8")
    png(brand / "glowup-icon-512.png", 512, CREAM, ROSE, bg=CAFE)  # fiche Play Store

    # Web : favicon et logo
    web = root / "web" / "public"
    (web / "favicon.svg").write_text(svg(CREAM, ROSE, bg=CAFE), encoding="utf-8")
    png(web / "apple-touch-icon.png", 180, CREAM, ROSE, bg=CAFE, radius=0)

    # Android : icône adaptative (vecteur) + PNG pour Android < 8 + logo du lancement
    res = root / "mobile" / "android" / "app" / "src" / "main" / "res"
    (res / "drawable" / "ic_launcher_foreground.xml").write_text(vector(CREAM, ROSE), encoding="utf-8")
    (res / "drawable" / "ic_launcher_monochrome.xml").write_text(vector("#FFFFFF", "#FFFFFF"), encoding="utf-8")
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        png(res / f"mipmap-{folder}" / "ic_launcher.png", px, CREAM, ROSE, bg=CAFE, scale=.9)
        png(res / f"mipmap-{folder}" / "launch_mark.png", round(px * 2), CREAM, ROSE, scale=.9)

    # iOS : icônes carrées pleines (iOS arrondit lui-même les coins). L'App Store refuse
    # le canal alpha : après ce script, convertir en RVB (ffmpeg -pix_fmt rgb24).
    ios = root / "mobile" / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    for f in sorted(ios.glob("Icon-App-*.png")):
        side, mult = f.stem.removeprefix("Icon-App-").split("@")
        png(f, round(float(side.split("x")[0]) * int(mult.rstrip("x"))), CREAM, ROSE, bg=CAFE, radius=0, scale=.9)

    # Admin web (appli installable) : icônes du manifeste
    png(web / "admin-icon-192.png", 192, CREAM, ROSE, bg=CAFE)
    png(web / "admin-icon-512.png", 512, CREAM, ROSE, bg=CAFE)
    png(web / "admin-icon-maskable.png", 512, CREAM, ROSE, bg=CAFE, radius=0, scale=.72)
    print("logo genere")
