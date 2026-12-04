#!/usr/bin/env python3
"""Logo StockPilot Reactive Guard: the dashboard 'G' mark, scaled up.
Dark navy tile (matches the dashboard bg) + amber gradient rounded-square
tile (135deg, #f5b544 -> #d97706 -> #92400e, same as docs/index.html .logo)
with a bold dark 'G' (#1a1005). No text besides the mark, clean at avatar size."""
from PIL import Image, ImageDraw, ImageFont

S = 512
BG_TOP = (17, 24, 39)     # #111827
BG_BOT = (11, 15, 26)     # #0b0f1a
AMBER = (245, 181, 68)    # #f5b544
AMBER_DEEP = (217, 119, 6)  # #d97706
AMBER_DARK = (146, 64, 14)  # #92400e
G_COLOR = (26, 16, 5)     # #1a1005

# 1. Navy background, vertical gradient, rounded corners
img = Image.new("RGB", (S, S))
px = img.load()
for y in range(S):
    t = y / (S - 1)
    c = tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3))
    for x in range(S):
        px[x, y] = c
mask = Image.new("L", (S, S), 0)
md = ImageDraw.Draw(mask)
md.rounded_rectangle([0, 0, S - 1, S - 1], radius=112, fill=255)
out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
out.paste(img, (0, 0))
out.putalpha(mask)

# 2. Amber tile, 135deg diagonal gradient (#f5b544 -> #d97706 -> #92400e)
T = 300
TILE_R = 78
tile = Image.new("RGB", (T, T))
tpx = tile.load()
for y in range(T):
    for x in range(T):
        # 135deg: t runs from top-left (0) to bottom-right (1)
        t = (x + y) / (2 * (T - 1))
        if t < 0.6:
            u = t / 0.6
            c = tuple(int(AMBER[i] + (AMBER_DEEP[i] - AMBER[i]) * u) for i in range(3))
        else:
            u = (t - 0.6) / 0.4
            c = tuple(int(AMBER_DEEP[i] + (AMBER_DARK[i] - AMBER_DEEP[i]) * u) for i in range(3))
        tpx[x, y] = c
tmask = Image.new("L", (T, T), 0)
td = ImageDraw.Draw(tmask)
td.rounded_rectangle([0, 0, T - 1, T - 1], radius=TILE_R, fill=255)
tile_rgba = Image.new("RGBA", (T, T), (0, 0, 0, 0))
tile_rgba.paste(tile, (0, 0))
tile_rgba.putalpha(tmask)

# 3. Bold dark 'G' centered on the tile
gd = ImageDraw.Draw(tile_rgba)
try:
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 196)
except OSError:
    font = ImageFont.load_default()
bbox = gd.textbbox((0, 0), "G", font=font)
gw, gh = bbox[2] - bbox[0], bbox[3] - bbox[1]
gx = (T - gw) // 2 - bbox[0]
gy = (T - gh) // 2 - bbox[1] - 6  # optical centering for the G
gd.text((gx, gy), "G", font=font, fill=G_COLOR + (255,))

ox = (S - T) // 2
oy = (S - T) // 2
out.alpha_composite(tile_rgba, (ox, oy))

out.save("/home/hatch/workspace/stockpilot-reactive-guard/logo/stockpilot-reactive-guard-logo-512.png")
print("saved")
