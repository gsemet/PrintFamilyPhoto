#!/usr/bin/env python3
"""Generates the app icon: a white instant-print photo frame holding a mountain-and-sun picture,
on a dark-blue to teal gradient. Needs Pillow (`uv run --with pillow scripts/make-app-icon.py`).
Output: Sources/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon.png (1024x1024, opaque, no text)."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SCALE = 2  # drawn at 2x then reduced, for smooth edges
OUT = Path(__file__).resolve().parent.parent / "Sources/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon.png"


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(size, top_left, bottom_right):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            px[x, y] = lerp(top_left, bottom_right, (x + y) / (2 * (size - 1)))
    return img


def main(out=OUT):
    s = SIZE * SCALE
    img = gradient(s, (16, 38, 92), (22, 160, 160))
    d = ImageDraw.Draw(img)
    k = s / 1024

    def box(x0, y0, x1, y1):
        return [x0 * k, y0 * k, x1 * k, y1 * k]

    # Soft shadow, then the white frame (instant print: thicker bottom border).
    shadow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(box(214, 190, 810, 874), radius=28 * k, fill=(0, 0, 0, 70))
    img = Image.alpha_composite(img.convert("RGBA"), shadow).convert("RGB")
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box(204, 170, 820, 854), radius=28 * k, fill=(255, 255, 255))

    # The picture: sky, sun, two mountains, grass.
    left, top, right, bottom = 252, 218, 772, 696
    pic = Image.new("RGB", (right - left, bottom - top))
    pd = ImageDraw.Draw(pic)
    w, h = pic.size
    for y in range(h):
        pd.line([(0, y), (w, y)], fill=lerp((120, 200, 235), (200, 235, 245), y / h))
    pd.ellipse([w * 0.62, h * 0.12, w * 0.62 + 110, h * 0.12 + 110], fill=(255, 196, 61))
    pd.polygon([(-20, h), (w * 0.34, h * 0.30), (w * 0.82, h)], fill=(27, 94, 120))
    pd.polygon([(w * 0.34, h), (w * 0.70, h * 0.50), (w + 20, h)], fill=(18, 130, 132))
    pd.rectangle([0, h * 0.86, w, h], fill=(34, 150, 110))
    pic = pic.resize(((right - left) * SCALE, (bottom - top) * SCALE), Image.LANCZOS)
    img.paste(pic, (left * SCALE, top * SCALE))

    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    img.save(out, "PNG")
    print(f"wrote {out}")


if __name__ == "__main__":
    main(*sys.argv[1:2])
