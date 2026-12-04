"""Closing card (Shot 7) for the StockPilot Reactive Guard demo video.
1920x1080 PNG, dark card matching the dashboard. No product claims beyond
the verified facts. Run: python3 video/make-card.py
"""
from PIL import Image, ImageDraw, ImageFont

W, H = 1920, 1080
BG = (11, 15, 26)
AMBER = (245, 166, 35)
WHITE = (245, 247, 250)
MUTED = (148, 163, 184)
LINE = (245, 166, 35)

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


y = 330
y = centered(y, "StockPilot Reactive Guard", text(FONT_BOLD, 84), WHITE)
y = centered(y + 10, "Reactive Meets AI", text(FONT_BOLD, 46), AMBER)
# divider
d.line([(W // 2 - 120, y + 30), (W // 2 + 120, y + 30)], fill=LINE, width=4)
y += 90
y = centered(y, "github.com/andiPangeranm142/stockpilot-reactive-guard",
             text(FONT_REG, 34), MUTED)
y = centered(y, "andipangeranm142.github.io/stockpilot-reactive-guard",
             text(FONT_REG, 34), MUTED)
y = centered(y + 30, "Built 4 Dec 2026  ·  Base Sepolia + Lasna testnet",
             text(FONT_REG, 28), MUTED)

img.save("video/card-shot7.png")
print("saved video/card-shot7.png")
