from PIL import Image, ImageDraw, ImageChops
import math, os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'icons4.py')).read().split("def make")[0])
OUT = os.path.join(ROOT, "Media/Icon")
N = 512
def disc(r, fill):
    im = Image.new("RGBA", (N, N), (0,0,0,0)); d = ImageDraw.Draw(im)
    d.ellipse([N/2-r, N/2-r, N/2+r, N/2+r], fill=fill); return im
def mask(r):
    m = Image.new("L", (N, N), 0); ImageDraw.Draw(m).ellipse([N/2-r, N/2-r, N/2+r, N/2+r], fill=255); return m
def make(name, st):
    out = Image.new("RGBA", (N, N), (0,0,0,0))
    out.alpha_composite(disc(250, (8,5,3,255)))                       # dark outline
    # rim: vertical gradient rim (top) -> rim2 (bottom)
    rim = Image.new("RGBA", (N, N))
    for y in range(N):
        t = y / N
        c = tuple(int(st["rim"][i]*(1-t) + st["rim2"][i]*t) for i in range(3)) + (255,)
        ImageDraw.Draw(rim).line([(0,y),(N,y)], fill=c)
    out.paste(rim, (0,0), mask(236))
    # inner shadow ring
    out.alpha_composite(disc(204, (10,6,4,255)))
    # inner face: skin background, darkened, or plain base
    if st.get("bg"):
        bg = Image.open(SK % st["bg"]).convert("RGBA").resize((N, N))
        dark = Image.new("RGBA", (N, N), (0,0,0,150)); bg.alpha_composite(dark)
    else:
        bg = Image.new("RGBA", (N, N), st["base"] + (255,))
    # soft top light
    face = bg.copy()
    hl = Image.new("RGBA", (N, N), (0,0,0,0))
    ImageDraw.Draw(hl).ellipse([N/2-170, N/2-200, N/2+170, N/2+40], fill=(255,255,255,22))
    face.alpha_composite(hl)
    out.paste(face, (0,0), mask(196))
    # glyph: back window (top left), front window (bottom right) on top
    col = st["pin"] + (255,)
    g = ImageDraw.Draw(out)
    w = 26
    def win(x0, y0, x1, y1, fill):
        g.rounded_rectangle([x0, y0, x1, y1], radius=22, fill=col)
        g.rounded_rectangle([x0+w, y0+w, x1-w, y1-w], radius=10, fill=fill)
    win(130, 150, 320, 300, None or (0,0,0,0))
    # punch hole of back window to show face
    hole = Image.new("L", (N, N), 0); ImageDraw.Draw(hole).rounded_rectangle([130+w,150+w,320-w,300-w], radius=10, fill=255)
    out.paste(face, (0,0), ImageChops.multiply(hole, mask(196)))
    # front window: dark backing then frame
    g.rounded_rectangle([200-w, 220-w, 390+w, 380+w], radius=30, fill=(10,6,4,255))
    win(200, 220, 390, 380, (0,0,0,0))
    hole2 = Image.new("L", (N, N), 0); ImageDraw.Draw(hole2).rounded_rectangle([200+w,220+w,390-w,380-w], radius=10, fill=255)
    out.paste(face, (0,0), hole2)
    im = out.resize((64, 64), Image.LANCZOS)
    im.save(f"{OUT}/focus_{name}.tga"); im.save(f"focus_{name}.png")
    return im
ims = [make(n, s) for n, s in STYLES.items()]
sheet = Image.new("RGBA", (64*4*3, 64*3), (60,40,30,255))
for i, im in enumerate(ims): sheet.alpha_composite(im.resize((128,128), Image.LANCZOS), (i*192+32, 32))
sheet.save("focus_sheet.png")
