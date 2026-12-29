"""Draw the 1024x1024 opaque app icon for Compile Errors: The Dish."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "icon.png"
FONTS = ROOT / "assets" / "fonts"

W = H = 1024
BG_TOP = (13, 21, 20)
BG_BOT = (27, 44, 40)
img = Image.new("RGB", (W, H), BG_TOP)
d = ImageDraw.Draw(img)
for y in range(H):
    t = y / (H - 1)
    d.line([(0, y), (W, y)], fill=(
        int(BG_TOP[0] + (BG_BOT[0] - BG_TOP[0]) * t),
        int(BG_TOP[1] + (BG_BOT[1] - BG_TOP[1]) * t),
        int(BG_TOP[2] + (BG_BOT[2] - BG_TOP[2]) * t),
    ))

# Soft mint lamp glow behind the plate.
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([W // 2 - 430, 40, W // 2 + 430, 900], fill=(154, 216, 200, 40))
glow = glow.filter(ImageFilter.GaussianBlur(90))
img = Image.alpha_composite(img.convert("RGBA"), glow).convert("RGB")
d = ImageDraw.Draw(img)

# Faint bench grid in the background.
for x in range(0, W, 64):
    d.line([(x, 0), (x, H)], fill=(54, 82, 75, 30), width=2)
for y in range(0, H, 64):
    d.line([(0, y), (W, y)], fill=(54, 82, 75, 30), width=2)

# Ceramic plate with drop shadow.
cx, cy, R = 512, 446, 366
sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
sd = ImageDraw.Draw(sh)
sd.ellipse([cx - R - 6, cy - R + 34, cx + R + 6, cy + R + 34], fill=(0, 0, 0, 170))
sh = sh.filter(ImageFilter.GaussianBlur(26))
img = Image.alpha_composite(img.convert("RGBA"), sh).convert("RGB")
d = ImageDraw.Draw(img)
d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(198, 188, 160))
d.ellipse([cx - R + 14, cy - R + 14, cx + R - 14, cy + R - 14], fill=(239, 231, 209))
d.ellipse([cx - R + 46, cy - R + 46, cx + R - 46, cy + R - 46], fill=(232, 224, 198), outline=(200, 189, 157), width=5)
# Copper rim highlights.
d.arc([cx - R + 14, cy - R + 14, cx + R - 14, cy + R - 14], 200, 340, fill=(245, 205, 134), width=10)
d.arc([cx - R + 14, cy - R + 14, cx + R - 14, cy + R - 14], 20, 160, fill=(138, 99, 52), width=8)

# 5x5 dish grid.
n = 5
cell = 88
gap = 4
total = n * cell
ox = cx - total // 2
oy = cy - total // 2

# 0 empty, 1 bacteria, 2 wall, 3 inhibited, 4 inhibited holding the drop marker.
PATTERN = [
    [0, 1, 0, 3, 0],
    [0, 3, 1, 3, 1],
    [3, 3, 4, 0, 0],
    [0, 3, 0, 2, 0],
    [1, 3, 0, 1, 2],
]

for r in range(n):
    for c in range(n):
        kind = PATTERN[r][c]
        x0 = ox + c * cell + gap
        y0 = oy + r * cell + gap
        x1 = x0 + cell - gap * 2
        y1 = y0 + cell - gap * 2
        if kind == 2:
            d.rectangle([x0, y0, x1, y1], fill=(58, 70, 82), outline=(31, 40, 48), width=4)
            d.line([(x0 + 18, y1 - 18), (x1 - 18, y0 + 18)], fill=(88, 105, 120), width=7)
            d.line([(x0 + 18, y0 + 38), (x0 + 38, y0 + 18)], fill=(88, 105, 120), width=5)
            d.line([(x1 - 38, y1 - 18), (x1 - 18, y1 - 38)], fill=(88, 105, 120), width=5)
        elif kind in (3, 4):
            d.rectangle([x0, y0, x1, y1], fill=(63, 143, 134), outline=(35, 86, 79), width=4)
            d.line([(x0 + 18, y1 - 18), (x1 - 18, y0 + 18)], fill=(35, 86, 79), width=8)
            d.line([(x0 + 30, y0 + 66), (x0 + 66, y0 + 30)], fill=(35, 86, 79), width=5)
            if kind == 4:
                mx, my = (x0 + x1) // 2, (y0 + y1) // 2
                d.ellipse([mx - 24, my - 24, mx + 24, my + 24], fill=(63, 143, 134), outline=(244, 236, 215), width=8)
                d.ellipse([mx - 8, my - 8, mx + 8, my + 8], fill=(244, 236, 215))
        else:
            d.rectangle([x0, y0, x1, y1], fill=(232, 224, 198), outline=(200, 189, 157), width=3)
            if kind == 1:
                mx, my = (x0 + x1) // 2, (y0 + y1) // 2
                rad = 29
                d.ellipse([mx - rad, my - rad, mx + rad, my + rad], fill=(214, 100, 76), outline=(125, 47, 36), width=7)
                d.ellipse([mx - rad + 11, my - rad + 10, mx - rad + 25, my - rad + 24], fill=(240, 164, 143))
                d.ellipse([mx + 5, my + 3, mx + 15, my + 13], fill=(174, 72, 54))

# Title plate.
font_title = ImageFont.truetype(str(FONTS / "Lato-Black.ttf"), 118)
font_kick = ImageFont.truetype(str(FONTS / "ShareTechMono-Regular.ttf"), 40)
d.text((W // 2, 892), "THE DISH", font=font_title, fill=(242, 198, 109), anchor="mm")
d.rectangle([W // 2 - 190, 956, W // 2 + 190, 964], fill=(224, 164, 88))
d.text((W // 2, 64), "COMPILE ERRORS  /  VOLUME II", font=font_kick, fill=(154, 216, 200), anchor="mm")

img.save(OUT, "PNG")
print("wrote", OUT, img.size, img.mode)