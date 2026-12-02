"""Draws the opening film's land art: Mayon Volcano's silhouette.

Camalig has no verified municipal boundary to hand (OpenStreetMap has none for
it as of 2026-12-02), so in place of Pilar's map outline the film washes in
Mayon, the volcano on Camalig's seal. Writes assets/images/opening/map.webp
(the land, pale mint, alpha 0.85-0.92) and map_edge.webp (its light outline),
both 399 x 520 like the art they replace.

    python tool/opening_art/mayon.py
"""
import math
from PIL import Image, ImageDraw, ImageFilter

W, H, K = 399, 520, 4
w, h = W * K, H * K
peak_x, peak_y, base_y = 0.5 * w, 0.27 * h, 0.97 * h
half = 0.66 * w  # the flanks run off both sides, as Mayon's do


def flank(u):
    """Height above the base at |u| in [0, 1] of the half-width: Mayon's concave cone."""
    return (1 - u) ** 1.55 if u > 0.03 else (1 - 0.03) ** 1.55 + (0.03 - u) * 0.6


def profile(n=400):
    pts = []
    for i in range(n + 1):
        x = -half + 2 * half * i / n
        u = min(abs(x) / half, 1)
        y = base_y - (base_y - peak_y) * flank(u)
        # A small summit crater notch.
        if abs(x) < 0.018 * w:
            y += 0.006 * h * (1 - abs(x) / (0.018 * w))
        pts.append((peak_x + x, y))
    return pts


top = profile()
land = Image.new('RGBA', (w, h), (0, 0, 0, 0))
mask = Image.new('L', (w, h), 0)
ImageDraw.Draw(mask).polygon(top + [(peak_x + half, h), (peak_x - half, h)], fill=255)

# Vertical gradient: the summit light, the foot a little deeper.
grad = Image.new('RGBA', (w, h))
gd = ImageDraw.Draw(grad)
for y in range(h):
    t = max(0.0, min(1.0, (y - peak_y) / (base_y - peak_y)))
    r = round(244 - 18 * t); g = round(250 - 12 * t); b = round(245 - 16 * t)
    a = round(235 - 20 * t)
    gd.line([(0, y), (w, y)], fill=(r, g, b, a))
land.paste(grad, (0, 0), mask)

# Gullies: faint ridgelines fanning down from the summit.
gul = Image.new('RGBA', (w, h), (0, 0, 0, 0))
gdr = ImageDraw.Draw(gul)
for k in range(-7, 8):
    if k == 0:
        continue
    pts = []
    for i in range(60):
        s = i / 59
        u = (abs(k) / 8.5) * s ** 0.9
        x = math.copysign(u * half, k)
        y = base_y - (base_y - peak_y) * flank(min(abs(x) / half, 1)) + 0.01 * h * s
        pts.append((peak_x + x, y + 0.004 * h))
    gdr.line(pts, fill=(140, 175, 150, 95), width=2 * K)
gul = gul.filter(ImageFilter.GaussianBlur(K))
gul.putalpha(Image.composite(gul.getchannel('A'), Image.new('L', (w, h), 0), mask))
land.alpha_composite(gul)
land.resize((W, H), Image.LANCZOS).save('assets/images/opening/map.webp', 'WEBP', quality=90, method=6)

edge = Image.new('RGBA', (w, h), (0, 0, 0, 0))
ImageDraw.Draw(edge).line(top, fill=(235, 235, 235, 255), width=3 * K, joint='curve')
edge.resize((W, H), Image.LANCZOS).save('assets/images/opening/map_edge.webp', 'WEBP', quality=90, method=6)
print('wrote map.webp and map_edge.webp')
