"""Closing-card twin: opening title card (3s) for the demo video.
Same dark style as the closing card. Run: python3 video/make-title.py
"""
from PIL import Image, ImageDraw, ImageFont

W, H = 1920, 1080
BG = (11, 15, 26)
AMBER = (245, 166, 35)
WHITE = (245, 247, 250)
MUTED = (148, 163, 184)

FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_REG = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)


def text(font_path, size):
    return ImageFont.truetype(font_path, size)


def centered(y, s, font, fill):
    w = d.textlength(s, font=font)
    d.text(((W - w) / 2, y), s, font=font, fill=fill)
    return y + font.size + 18


y = 400
y = centered(y, "StockPilot Reactive Guard", text(FONT_BOLD, 84), WHITE)
y = centered(y + 10, "Reactive Meets AI", text(FONT_BOLD, 46), AMBER)
y = centered(y + 40, "A NAV staleness guard that runs while the agent sleeps",
             text(FONT_REG, 32), MUTED)

img.save("video/card-title.png")
print("saved video/card-title.png")
