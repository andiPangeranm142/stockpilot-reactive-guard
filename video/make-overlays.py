"""Kinetic typography overlays (transparent PNGs) for the demo video.
Run: python3 video/make-overlays.py
"""
from PIL import Image, ImageDraw, ImageFont

BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def overlay_png(path, lines, size, pad=28, box_alpha=170):
    font = ImageFont.truetype(BOLD, size)
    tmp = ImageDraw.Draw(Image.new("RGBA", (10, 10)))
    widths = [tmp.textlength(t, font=font) for t in lines]
    w = int(max(widths)) + pad * 2
    h = (size + 14) * len(lines) + pad * 2
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=18, fill=(5, 8, 16, box_alpha))
    y = pad
    for t in lines:
        d.text((pad, y), t, font=font, fill=(255, 255, 255, 255))
        y += size + 14
    img.save(path)
    print("saved", path, img.size)


overlay_png("video/ov-rule.png",
            ["A NAV older than seven days", "does not qualify."], 54)
overlay_png("video/ov-refresh.png",
            ["Same NAV. Original timestamp governs."], 54)
overlay_png("video/ov-day1.png", ["Day 1"], 44)
overlay_png("video/ov-day7.png", ["Day 7"], 44)
overlay_png("video/ov-day8.png", ["Day 8 — stale"], 44)
