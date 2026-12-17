"""Build Loop brand assets.

1. Download Nunito and Inter font files into assets/fonts.
2. Draw the open-loop speech bubble and write app icons and a favicon.

Run from the loop_flutter folder: py -3 tools/gen_assets.py
"""
from __future__ import annotations

import math
import re
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "assets" / "fonts"
BRAND = ROOT / "assets" / "brand"
WEB = ROOT / "web"

CORAL = (255, 107, 94, 255)
OFF_WHITE = (250, 248, 245, 255)
NAVY = (20, 23, 43, 255)

CSS_URL = (
    "https://fonts.googleapis.com/css2"
    "?family=Nunito:wght@400;600;700;800;900"
    "&family=Inter:wght@400;500;600;700&display=swap"
)


def download_fonts() -> None:
    FONTS.mkdir(parents=True, exist_ok=True)
    request = urllib.request.Request(
        CSS_URL,
        headers={"User-Agent": "Mozilla/4.0 (compatible; MSIE 6.0; Windows NT 5.1)"},
    )
    css = urllib.request.urlopen(request, timeout=30).read().decode("utf-8")
    blocks = re.findall(
        r"font-family: '([^']+)';.*?font-weight: (\d+);.*?src: url\(([^)]+)\)",
        css,
        re.S,
    )
    seen = set()
    for family, weight, url in blocks:
        key = (family, weight)
        if key in seen:
            continue
        seen.add(key)
        target = FONTS / f"{family}-{weight}.ttf"
        data = urllib.request.urlopen(url, timeout=30).read()
        if data[:4] not in (b"\x00\x01\x00\x00", b"true", b"OTTO"):
            print(f"skip {family} {weight}: not a ttf ({data[:4]!r})")
            continue
        target.write_bytes(data)
        print(f"font {target.name} {len(data) // 1024} KB")


def draw_mark(canvas: int, color, bg=None, scale=1.0) -> Image.Image:
    """Draw the open loop plus tail. Supersample 4x for smooth edges."""
    ss = 4
    size = canvas * ss
    image = Image.new("RGBA", (size, size), bg or (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    unit = 100.0
    k = size / unit
    cx, cy = 50.0, 47.0
    radius = 27.5
    stroke = 11.5
    start, end = 118.0, 152.0

    def pt(angle, r):
        return (cx + r * math.cos(math.radians(angle)), cy + r * math.sin(math.radians(angle)))

    def stamp(px, py, r):
        draw.ellipse(
            [k * (px - r), k * (py - r), k * (px + r), k * (py + r)],
            fill=color,
        )

    sweep = 360 - (end - start)
    steps = int(sweep * 2)
    for i in range(steps + 1):
        angle = end + sweep * i / steps
        x, y = pt(angle, radius)
        stamp(x, y, stroke / 2)

    p1 = pt(start, radius)
    p2 = pt(end, radius)
    tip = (20.0, 90.0)

    def quad(a, c, b, t):
        return (
            (1 - t) ** 2 * a[0] + 2 * (1 - t) * t * c[0] + t ** 2 * b[0],
            (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * c[1] + t ** 2 * b[1],
        )

    for i in range(41):
        t = i / 40
        x, y = quad(p1, (tip[0] + 9, tip[1] - 2), tip, t)
        stamp(x, y, (stroke / 2) * (1 - 0.55 * t))
    for i in range(41):
        t = i / 40
        x, y = quad(p2, (tip[0] + 12, tip[1] - 6), tip, t)
        stamp(x, y, (stroke / 2) * (1 - 0.55 * t))

    if scale != 1.0:
        side = int(size * scale)
        mark = image.crop(
            (
                int(size * (1 - scale) / 2),
                int(size * (1 - scale) / 2),
                int(size * (1 + scale) / 2),
                int(size * (1 + scale) / 2),
            )
        )
        base = Image.new("RGBA", (size, size), bg or (0, 0, 0, 0))
        base.alpha_composite(mark, (size // 4 - side // 4, size // 4 - side // 4))
        image = base

    return image.resize((canvas, canvas), Image.LANCZOS)


def write_pngs() -> None:
    FONTS.mkdir(parents=True, exist_ok=True)
    BRAND.mkdir(parents=True, exist_ok=True)
    (WEB / "icons").mkdir(parents=True, exist_ok=True)

    draw_mark(1024, CORAL, OFF_WHITE, 0.62).save(BRAND / "icon-1024.png")
    draw_mark(512, CORAL, OFF_WHITE, 0.62).save(BRAND / "icon-512.png")
    draw_mark(192, CORAL, OFF_WHITE, 0.62).save(BRAND / "icon-192.png")
    draw_mark(512, OFF_WHITE, CORAL, 0.5).save(BRAND / "icon-maskable-512.png")

    draw_mark(512, CORAL, OFF_WHITE, 0.62).save(WEB / "icons" / "Icon-512.png")
    draw_mark(192, CORAL, OFF_WHITE, 0.62).save(WEB / "icons" / "Icon-192.png")
    draw_mark(512, OFF_WHITE, CORAL, 0.5).save(WEB / "icons" / "Icon-maskable-512.png")
    draw_mark(192, OFF_WHITE, CORAL, 0.5).save(WEB / "icons" / "Icon-maskable-192.png")
    draw_mark(64, CORAL).save(WEB / "favicon.png")
    draw_mark(48, CORAL).save(BRAND / "mark-48.png")
    print("icons written")


if __name__ == "__main__":
    download_fonts()
    write_pngs()
