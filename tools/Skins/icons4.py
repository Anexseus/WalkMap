from PIL import Image, ImageDraw, ImageFilter, ImageFont
import math
import os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
S = 1024
SK = os.path.join(ROOT, "Skins/%s/bg.tga")
STYLES = {
    "classic": dict(bg=None, base=(26, 20, 14), rim=(214, 176, 64), rim2=(110, 84, 30),
                    pin=(255, 209, 0), pinshade=(214, 160, 20), inner=(24, 14, 8), play=(255, 209, 0)),
    "stone":   dict(bg="stone", rim=(176, 146, 72), rim2=(70, 70, 78),
                    pin=(236, 196, 96), pinshade=(190, 150, 62), inner=(30, 30, 36), play=(236, 196, 96)),
    "wood":    dict(bg="wood", rim=(160, 124, 72), rim2=(74, 46, 22),
                    pin=(238, 220, 178), pinshade=(205, 180, 130), inner=(60, 36, 16), play=(238, 220, 178)),
    "leather": dict(bg="leather", rim=(184, 128, 74), rim2=(70, 28, 18),
                    pin=(214, 150, 88), pinshade=(170, 110, 60), inner=(46, 16, 12), play=(214, 150, 88)),
}
def make(name, st):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    if st["bg"]:
        tile = Image.open(SK % st["bg"]).convert("RGB").resize((512, 512), Image.LANCZOS)
        bg = Image.new("RGB", (S, S))
        for x in range(0, S, 512):
            for y in range(0, S, 512): bg.paste(tile, (x, y))
    else:
        bg = Image.new("RGB", (S, S), st["base"])
    # vignette: darker at the edges
    vig = Image.new("L", (S, S), 0); vd = ImageDraw.Draw(vig)
    for r in range(760, 0, -8):
        vd.ellipse([S/2 - r, S/2 - r - 40, S/2 + r, S/2 + r - 40], fill=int(150 * (r / 760) ** 2))
    bg = Image.composite(Image.new("RGB", (S, S), (0, 0, 0)), bg, vig)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([24, 24, S - 24, S - 24], radius=190, fill=255)
    img.paste(bg.convert("RGBA"), (0, 0), mask)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([24, 24, S - 24, S - 24], radius=190, outline=st["rim2"], width=30)
    d.rounded_rectangle([40, 40, S - 40, S - 40], radius=176, outline=st["rim"], width=14)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0)); l = ImageDraw.Draw(layer)
    cx, cy, r, tip = 512, 430, 280, (512, 920)
    ang = math.asin(r / (tip[1] - cy))
    p1 = (cx - r * math.cos(ang), cy + r * math.sin(ang)); p2 = (cx + r * math.cos(ang), cy + r * math.sin(ang))
    l.polygon([p1, p2, tip], fill=st["pinshade"]); l.ellipse([cx - r, cy - r, cx + r, cy + r], fill=st["pinshade"])
    l.polygon([(p1[0] + 16, p1[1]), (p2[0] - 16, p2[1]), (tip[0], tip[1] - 40)], fill=st["pin"])
    l.ellipse([cx - r + 16, cy - r + 16, cx + r - 16, cy + r - 16], fill=st["pin"])
    l.ellipse([cx - 175, cy - 175, cx + 175, cy + 175], fill=st["inner"])
    h = 200; w = h * 0.9
    l.polygon([(cx - w * 0.38, cy - h / 2), (cx - w * 0.38, cy + h / 2), (cx + w * 0.62, cy)], fill=st["play"])
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0)); sh.putalpha(layer.split()[3].point(lambda v: v * 170 // 255))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(22)), (0, 18)); img.alpha_composite(layer)
    img.save(f"pin_{name}.png")
    return img
imgs = {n: make(n, st) for n, st in STYLES.items()}
sheet = Image.new("RGB", (4 * 300, 380), (28, 24, 22)); dd = ImageDraw.Draw(sheet)
lab = ImageFont.truetype("/usr/share/fonts/opentype/inter/Inter-SemiBold.otf", 22)
names = {"classic": "Classic", "stone": "Stone and gold", "wood": "Wood and parchment", "leather": "Leather and bronze"}
for i, (n, ic) in enumerate(imgs.items()):
    big = ic.resize((200, 200), Image.LANCZOS); sheet.paste(big, (i * 300 + 20, 30), big)
    x = i * 300 + 20
    for sz in (64, 32, 20):
        m = ic.resize((sz, sz), Image.LANCZOS); sheet.paste(m, (x, 250 + (64 - sz) // 2), m); x += sz + 16
    dd.text((i * 300 + 20, 330), names[n], font=lab, fill=(240, 232, 214))
sheet.save("sheet4.png")
