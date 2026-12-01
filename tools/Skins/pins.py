from PIL import Image, ImageDraw, ImageFilter
import math, os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'icons4.py')).read().split("def make")[0])
OUT = os.path.join(ROOT, "Media/Icon"); os.makedirs(OUT, exist_ok=True)
def pinonly(st):
    S2 = 512
    layer = Image.new("RGBA", (S2, S2), (0,0,0,0)); l = ImageDraw.Draw(layer)
    cx, cy, r, tip = 256, 200, 168, (256, 494)
    ang = math.asin(r / (tip[1] - cy))
    p1 = (cx - r*math.cos(ang), cy + r*math.sin(ang)); p2 = (cx + r*math.cos(ang), cy + r*math.sin(ang))
    # dark outline for contrast on any frame
    o = 16
    l.polygon([(p1[0]-o, p1[1]), (p2[0]+o, p2[1]), (tip[0], tip[1]+o//2)], fill=(10,6,4,255))
    l.ellipse([cx-r-o, cy-r-o, cx+r+o, cy+r+o], fill=(10,6,4,255))
    l.polygon([p1, p2, tip], fill=st["pinshade"]); l.ellipse([cx-r, cy-r, cx+r, cy+r], fill=st["pinshade"])
    l.polygon([(p1[0]+12, p1[1]), (p2[0]-12, p2[1]), (tip[0], tip[1]-30)], fill=st["pin"])
    l.ellipse([cx-r+12, cy-r+12, cx+r-12, cy+r-12], fill=st["pin"])
    l.ellipse([cx-105, cy-105, cx+105, cy+105], fill=st["inner"])
    h = 120; w = h*0.9
    l.polygon([(cx-w*0.38, cy-h/2), (cx-w*0.38, cy+h/2), (cx+w*0.62, cy)], fill=st["play"])
    return layer.resize((64, 64), Image.LANCZOS)
for name, st in STYLES.items():
    im = pinonly(st)
    im.save(f"{OUT}/pin_{name}.tga")
    im.save(f"pinonly_{name}.png")
print(os.listdir(OUT))
