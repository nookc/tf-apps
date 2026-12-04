#!/usr/bin/env python3
"""Tạo icon app 1024x1024 (PNG, không trong suốt — Apple bắt buộc) kiểu "tờ lịch / thẻ" đơn giản.

  python3 tools/make_icon.py apps/<slug>/<Ten>/Resources/Assets.xcassets/AppIcon.appiconset/icon.png \
      --bg "#E8634A" --bg2 "#C2410C" --text "30" --sub "NGÀY"

Cần Pillow: pip install pillow. AI có thể tự vẽ icon khác bằng Pillow, miễn là 1024x1024, RGB (không alpha),
không dùng logo/nhân vật/hình của người khác.
"""
import argparse
import os

from PIL import Image, ImageDraw, ImageFont

FONTS = [
    "/System/Library/Fonts/SFNSRounded.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf",
]


def font(size):
    for f in FONTS:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--bg", default="#E8634A")
    ap.add_argument("--bg2", default="#B9381F")
    ap.add_argument("--fg", default="#FFFFFF")
    ap.add_argument("--ink", default="#1F2937")
    ap.add_argument("--text", default="1")
    ap.add_argument("--sub", default="")
    a = ap.parse_args()
    S = 1024
    c1, c2 = hexrgb(a.bg), hexrgb(a.bg2)
    im = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(im)
    for y in range(S):
        t = y / S
        d.line([(0, y), (S, y)], fill=tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)))
    # tấm thẻ
    d.rounded_rectangle([200, 220, 824, 840], radius=70, fill=hexrgb(a.fg))
    d.rounded_rectangle([200, 220, 824, 360], radius=70, fill=hexrgb(a.ink))
    d.rectangle([200, 300, 824, 360], fill=hexrgb(a.ink))
    for x in (330, 694):
        d.rounded_rectangle([x - 22, 170, x + 22, 270], radius=20, fill=hexrgb(a.fg))
    f = font(300 if len(a.text) <= 2 else 220)
    w = d.textlength(a.text, font=f)
    d.text(((S - w) / 2, 400), a.text, font=f, fill=hexrgb(a.bg2))
    if a.sub:
        f2 = font(70)
        w2 = d.textlength(a.sub, font=f2)
        d.text(((S - w2) / 2, 720), a.sub, font=f2, fill=hexrgb(a.ink))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    im.save(a.out)
    print("Đã tạo", a.out)


if __name__ == "__main__":
    main()
