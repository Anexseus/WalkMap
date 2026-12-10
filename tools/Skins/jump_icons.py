# LT/RT hints under WalkMap's windows (the window LT or RT gives the
# controller to), one pair for each look: Media/Icon/jump_lt_<look>.tga and
# jump_rt_<look>.tga. The shape follows the game's trigger icons; rim, face
# and letters follow the look, like focus_icon.py's round focus icons.
# Needs Pillow, numpy and OpenCV (cv2). Run from anywhere:
#   python3 tools/Skins/jump_icons.py
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np, cv2, math, os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
exec(open(os.path.join(HERE, 'icons4.py')).read().split("def make")[0])   # STYLES, SK
OUT = os.path.join(ROOT, "Media/Icon")
N = 512
# DejaVu Serif Bold (free font licence); the letters are drawn into the icon.
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"

def bez(p0, p1, p2, p3, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        a, b, c, d = (1-t)**3, 3*(1-t)**2*t, 3*(1-t)*t**2, t**3
        pts.append((a*p0[0]+b*p1[0]+c*p2[0]+d*p3[0], a*p0[1]+b*p1[1]+c*p2[1]+d*p3[1]))
    return pts

def arc(cx, cy, r, a0, a1, n=16):
    return [(cx + r*math.cos(math.radians(a0 + (a1-a0)*i/n)),
             cy + r*math.sin(math.radians(a0 + (a1-a0)*i/n))) for i in range(n+1)]

def silhouette():
    # LT: straight right side, a hollow left side that flares out at the bottom.
    top, bottom, right, r = 44, 476, 452, 60
    pts = [(112, top)]
    pts += arc(right - r, top + r, r, 270, 360)
    pts += arc(right - r, bottom - r, r, 0, 90)
    pts += [(110, bottom)]
    pts += bez((110, bottom), (84, bottom), (60, bottom - 6), (58, bottom - 22), 12)
    pts += bez((58, bottom - 22), (120, 360), (128, 170), (96, 70), 40)
    pts += bez((96, 70), (88, 52), (92, top), (112, top), 10)
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return np.array(m)

def morph(mask, px, grow):
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2*px+1, 2*px+1))
    return Image.fromarray(cv2.dilate(mask, k) if grow else cv2.erode(mask, k))

def make(name, st, text):
    sil = silhouette()
    if text == "RT": sil = sil[:, ::-1].copy()
    out = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    # soft drop shadow, dark outline
    sh = morph(sil, 10, True).filter(ImageFilter.GaussianBlur(10))
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0)); shadow.putalpha(sh.point(lambda v: int(v * 0.55)))
    out.alpha_composite(shadow, (8, 12))
    out.paste(Image.new("RGBA", (N, N), (8, 5, 3, 255)), (0, 0), morph(sil, 12, True))
    # rim: the look's vertical gradient
    rim = Image.new("RGBA", (N, N)); d = ImageDraw.Draw(rim)
    for y in range(N):
        t = y / N
        d.line([(0, y), (N, y)], fill=tuple(int(st["rim"][i]*(1-t) + st["rim2"][i]*t) for i in range(3)) + (255,))
    out.paste(rim, (0, 0), Image.fromarray(sil))
    # inner dark line, then the face: the look's material, darkened
    out.paste(Image.new("RGBA", (N, N), (10, 6, 4, 255)), (0, 0), morph(sil, 24, False))
    if st.get("bg"):
        face = Image.open(SK % st["bg"]).convert("RGBA").resize((N, N))
        face.alpha_composite(Image.new("RGBA", (N, N), (0, 0, 0, 150)))
    else:
        face = Image.new("RGBA", (N, N), st["base"] + (255,))
    hl = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(hl).ellipse([N/2-190, 20, N/2+190, 300], fill=(255, 255, 255, 24))
    face.alpha_composite(hl)
    out.paste(face, (0, 0), morph(sil, 32, False))
    # the letters in the look's colour, a dark shadow; towards the straight side
    font = ImageFont.truetype(FONT, 172)
    g = ImageDraw.Draw(out)
    box = g.textbbox((0, 0), text, font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    cx, cy = N/2 + (14 if text == "LT" else -14), N/2 + 4
    x, y = cx - w/2 - box[0], cy - h/2 - box[1]
    g.text((x + 10, y + 12), text, font=font, fill=(0, 0, 0, 200))
    g.text((x, y), text, font=font, fill=st["pin"] + (255,))
    im = out.resize((64, 64), Image.LANCZOS)
    im.save(os.path.join(OUT, f"jump_{text.lower()}_{name}.tga"))
    return im

for name, st in STYLES.items():
    for text in ("LT", "RT"):
        make(name, st, text)
