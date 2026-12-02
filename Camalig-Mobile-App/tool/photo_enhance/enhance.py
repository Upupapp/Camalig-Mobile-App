"""Enhances an owner-supplied photo for the app: a light JPEG-artefact clean-up,
a Lanczos upscale to the target size, an unsharp mask, a 0.5 % auto-contrast and a
touch of saturation. Used for the Mayon-over-Camalig photo (2026-12-02).

    python tool/photo_enhance/enhance.py <source> <out.jpg> <width> <height> [crop_top_frac]

The crop keeps the full width and the target's aspect ratio, starting
crop_top_frac of the way down the spare height (default 0.5, centred).
"""
import sys
from PIL import Image, ImageFilter, ImageOps, ImageEnhance

src, out, W, H = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
top = float(sys.argv[5]) if len(sys.argv) > 5 else 0.5
im = Image.open(src).convert('RGB')
# Crop to the target aspect.
ar = W / H
if im.width / im.height > ar:
    cw = round(im.height * ar); x = (im.width - cw) // 2; im = im.crop((x, 0, x + cw, im.height))
else:
    ch = round(im.width / ar); y = round((im.height - ch) * top); im = im.crop((0, y, im.width, y + ch))
# Soften blocky JPEG artefacts before enlarging them.
im = Image.blend(im, im.filter(ImageFilter.GaussianBlur(0.7)), 0.45)
im = im.resize((W, H), Image.LANCZOS)
im = im.filter(ImageFilter.UnsharpMask(radius=2.4, percent=95, threshold=3))
im = im.filter(ImageFilter.UnsharpMask(radius=0.8, percent=45, threshold=2))
im = ImageOps.autocontrast(im, cutoff=0.5)
im = ImageEnhance.Color(im).enhance(1.08)
im.save(out, 'JPEG', quality=86, optimize=True, progressive=True)
print(out, im.size)
