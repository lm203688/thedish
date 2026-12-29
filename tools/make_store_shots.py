#!/usr/bin/env python3
"""Compose dark lab-green and ceramic App Store frames for Compile Errors: The Dish.

Outputs into store/:
    iphone-01..08.png   1320x2868  (iPhone 6.9")
    ipad-01..06.png     2064x2752  (iPad 13")
Raw captures: shots_tall/ (360x780) and shots_wide/ (480x640).
"""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_DIR = os.path.join(ROOT, "assets", "fonts")
F_BLACK = os.path.join(FONT_DIR, "Lato-Black.ttf")
F_MONO = os.path.join(FONT_DIR, "ShareTechMono-Regular.ttf")

BG_TOP = (12, 19, 18)
BG_MID = (27, 44, 40)
BG_BOT = (10, 16, 15)
TEXT = (244, 237, 218)
GOLD = (242, 198, 109)
GOLD_DK = (170, 120, 52)
COPPER = (224, 164, 88)
PAPER = (239, 231, 209)
MINT = (154, 216, 200)
MUTED = (167, 185, 173)

SHOTS_IPHONE = [
    ("01_title.png", "COMPILE ERRORS  /  VOLUME II", "THE DISH.\nNINETY PLATES.\nONE CLEAN KITCHEN.", GOLD),
    ("02_plate_01_fresh.png", "90 PLATES  /  6 CHAPTERS", "ONE DROP.\nONE CLEAN\nFOOTPRINT.", COPPER),
    ("04_plate_04_solved.png", "NO GUESSING  /  NO TIMER", "CLEAN PLATE.\nEVERY BLOOM\nCLEARED.", MINT),
    ("05_plate_16_ch2.png", "CHAPTER II  /  THE CROSS STREAK", "FIVE CELLS\nON THE\nDIAGONALS.", MINT),
    ("06_plate_46_ch4.png", "CHAPTER IV  /  THE COMB RAKE", "THREE IN A ROW.\nONE STROKE.", GOLD),
    ("08_ledger_ch2.png", "SIX CHAPTERS  /  90 PLATES", "OPEN ANY\nPLATE IN\nANY ORDER.", GOLD),
    ("09_codex_p1.png", "EIGHT HOUSE CULTURES", "COLLECT THE\nLARDER.", COPPER),
    ("13_daily_dish.png", "A FRESH DAILY DISH", "ONE NEW\nPLATE\nEVERY DAY.", GOLD),
]
SHOTS_IPAD = [
    ("01_title.png", "COMPILE ERRORS  /  VOLUME II", "THE DISH.\nNINETY PLATES.\nONE CLEAN KITCHEN.", GOLD),
    ("12_manual.png", "FIVE RULES ON ONE PLATE", "LEARN THE\nRULES IN\nA MINUTE.", GOLD),
    ("05_plate_16_ch2.png", "CHAPTER II  /  THE CROSS STREAK", "THE CROSS\nSTREAK.", MINT),
    ("09_codex_p1.png", "EIGHT HOUSE CULTURES", "COLLECT THE\nLARDER.", COPPER),
    ("13_daily_dish.png", "DAILY DISH", "ONE NEW\nPLATE\nEVERY DAY.", COPPER),
    ("14_settings.png", "QUIET BY DESIGN", "OFFLINE.\nNO ADS.\nNO ACCOUNTS.", GOLD),
]
FOOTER = "OFFLINE  /  NO ADS  /  NO ACCOUNTS  /  NO IAP"


def font(path, size):
    return ImageFont.truetype(path, size)


def fit_font(path, start, max_width, lines, floor=48):
    size = start
    while size > floor:
        f = font(path, size)
        if max(f.getlength(ln) for ln in lines) <= max_width:
            return f
        size -= 2
    return font(path, floor)


def vertical_gradient(w, h, top, mid, bottom):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        if t < 0.5:
            k = t / 0.5
            c = tuple(int(top[i] + (mid[i] - top[i]) * k) for i in range(3))
        else:
            k = (t - 0.5) / 0.5
            c = tuple(int(mid[i] + (bottom[i] - mid[i]) * k) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    return img


def add_glow(img, cx, cy, rx, ry, color, strength):
    w, h = img.size
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=color + (int(255 * strength),))
    ov = ov.filter(ImageFilter.GaussianBlur(max(rx, ry) * 0.45))
    return Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB")


def add_bench_grid(img, step, color):
    w, h = img.size
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for y in range(step, h, step):
        d.line([(0, y), (w, y)], fill=color, width=2)
    for x in range(step, w, step):
        d.line([(x, 0), (x, h)], fill=color, width=2)
    return Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB")


def add_dish_arc(img, cx, cy, radius, color, width, start=0, end=360):
    w, h = img.size
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    d.arc([cx - radius, cy - radius, cx + radius, cy + radius], start=start, end=end, fill=color, width=width)
    return Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB")


def draw_spaced(draw, text, x, y, fnt, fill, spacing):
    for ch in text:
        draw.text((x, y), ch, font=fnt, fill=fill)
        x += draw.textlength(ch, font=fnt) + spacing
    return x


def draw_block_centered(draw, text, cx, y, fnt, fill, line_gap):
    for line in text.split("\n"):
        tw = draw.textlength(line, font=fnt)
        draw.text((cx - tw / 2.0, y), line, font=fnt, fill=fill)
        y += fnt.size + line_gap
    return y


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return m


def compose(raw_path, kicker, head, accent, out_size, layout):
    W, H = out_size
    base = vertical_gradient(W, H, BG_TOP, BG_MID, BG_BOT)
    base = add_bench_grid(base, layout["rule_step"], (154, 216, 200, 10))
    base = add_glow(base, W * 0.12, H * 0.07, W * 0.40, W * 0.40, (90, 160, 145), 0.16)
    base = add_glow(base, W * 0.93, H * 0.78, W * 0.38, W * 0.36, (224, 164, 88), 0.12)
    # Oversized petri dish rings behind the device.
    bcx, bcy = int(W * 0.82), int(layout["shot_min_y"] + layout["shot_w"] * 0.42)
    base = add_dish_arc(base, bcx, bcy, int(W * 0.36), (242, 198, 109, 30), 4)
    base = add_dish_arc(base, bcx, bcy, int(W * 0.30), (154, 216, 200, 22), 3)
    draw = ImageDraw.Draw(base)

    x0 = layout["margin"]
    span = W - 2 * x0

    # Top rule + kicker.
    fk = fit_font(F_MONO, layout["kicker"], span - 80, [kicker], floor=24)
    kw = sum(draw.textlength(ch, font=fk) + layout["kicker_sp"] for ch in kicker)
    kx = (W - kw) / 2.0
    draw.rectangle([x0, layout["kicker_y"] - 2, x0 + 120, layout["kicker_y"] + fk.size + 8], fill=accent)
    draw_spaced(draw, kicker, kx, layout["kicker_y"], fk, accent, layout["kicker_sp"])

    # Headline block, centered.
    fh = fit_font(F_BLACK, layout["head"], span, head.split("\n"))
    end_y = draw_block_centered(draw, head, W / 2.0, layout["head_y"], fh, TEXT, layout["line_gap"])

    # Short accent rule and centre dot.
    ry = end_y + 14
    draw.rectangle([W / 2.0 - layout["rule"] / 2.0, ry, W / 2.0 + layout["rule"] / 2.0, ry + layout["rule_h"]], fill=accent)
    draw.ellipse([W / 2.0 - 16, ry + layout["rule_h"] / 2.0 - 16, W / 2.0 + 16, ry + layout["rule_h"] / 2.0 + 16], fill=(18, 30, 28), outline=GOLD, width=3)

    shot = Image.open(raw_path).convert("RGB")
    sw = layout["shot_w"]
    sh = int(round(sw * shot.size[1] / shot.size[0]))
    shot = shot.resize((sw, sh), Image.LANCZOS)
    sx = (W - sw) // 2
    sy = max(int(ry + layout["rule_h"] + layout["shot_gap"]), layout["shot_min_y"])

    # Dark ceramic mount behind the screen.
    back = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(back)
    fr = layout["frame"]
    bd.rounded_rectangle([sx - fr, sy - fr, sx + sw + fr, sy + sh + fr], radius=layout["radius"] + 18,
                         fill=(24, 40, 37, 240), outline=GOLD_DK + (255,), width=6)
    bd.rounded_rectangle([sx - fr + 12, sy - fr + 12, sx + sw + fr - 12, sy + sh + fr - 12], radius=layout["radius"] + 8,
                         outline=(242, 198, 109, 70), width=3)
    base = Image.alpha_composite(base.convert("RGBA"), back).convert("RGB")

    # Drop shadow.
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([sx - fr + 10, sy - fr + 34, sx + sw + fr + 10, sy + sh + fr + 34], radius=layout["radius"] + 18, fill=(0, 0, 0, 230))
    shadow = shadow.filter(ImageFilter.GaussianBlur(40))
    base = Image.alpha_composite(base.convert("RGBA"), shadow).convert("RGB")

    mask = rounded_mask((sw, sh), layout["radius"])
    base.paste(shot, (sx, sy), mask)
    draw = ImageDraw.Draw(base)
    draw.rounded_rectangle([sx - 3, sy - 3, sx + sw + 2, sy + sh + 2], radius=layout["radius"] + 3,
                           outline=PAPER + (110,), width=layout["border"])
    draw.rounded_rectangle([sx - 8, sy - 8, sx + sw + 7, sy + sh + 7], radius=layout["radius"] + 8,
                           outline=accent + (210,), width=layout["border"])

    # Footer.
    fy = H - layout["footer_y"]
    draw.line([(x0, fy - 30), (W - x0, fy - 30)], fill=GOLD_DK + (190,), width=3)
    ff = fit_font(F_MONO, layout["footer"], span - 80, [FOOTER], floor=20)
    fw = sum(draw.textlength(ch, font=ff) + layout["footer_sp"] for ch in FOOTER)
    draw_spaced(draw, FOOTER, (W - fw) / 2.0, fy, ff, MUTED, layout["footer_sp"])
    return base


LAYOUT_IPHONE = dict(
    margin=72, rule_step=104, kicker=36, kicker_y=96, kicker_sp=6,
    head=116, head_y=170, line_gap=0, rule=220, rule_h=12,
    shot_w=850, shot_gap=52, shot_min_y=700, radius=58, border=7, frame=24,
    footer=28, footer_y=80, footer_sp=4,
)
LAYOUT_IPAD = dict(
    margin=104, rule_step=126, kicker=44, kicker_y=106, kicker_sp=8,
    head=142, head_y=178, line_gap=2, rule=280, rule_h=16,
    shot_w=1260, shot_gap=58, shot_min_y=764, radius=70, border=9, frame=30,
    footer=34, footer_y=80, footer_sp=6,
)


def main():
    tall = os.path.join(ROOT, "shots_tall")
    wide = os.path.join(ROOT, "shots_wide")
    out = os.path.join(ROOT, "store")
    os.makedirs(out, exist_ok=True)
    made = 0
    for i, (name, kicker, head, accent) in enumerate(SHOTS_IPHONE, 1):
        img = compose(os.path.join(tall, name), kicker, head, accent, (1320, 2868), LAYOUT_IPHONE)
        p = os.path.join(out, "iphone-%02d.png" % i)
        img.save(p)
        made += 1
        print("wrote", p, img.size)
    for i, (name, kicker, head, accent) in enumerate(SHOTS_IPAD, 1):
        img = compose(os.path.join(wide, name), kicker, head, accent, (2064, 2752), LAYOUT_IPAD)
        p = os.path.join(out, "ipad-%02d.png" % i)
        img.save(p)
        made += 1
        print("wrote", p, img.size)
    print("frames:", made)


if __name__ == "__main__":
    main()