from PIL import Image, ImageDraw, ImageFont
import os
S = 1024
R = 229
out = "os.path.dirname(os.path.abspath(__file__))"
os.makedirs(out, exist_ok=True)

def lerp(a, b, t): return tuple(round(a[i] + (b[i]-a[i])*t) for i in range(3))
top, bot = (29,39,48), (10,13,16)  # #1d2730 -> #0a0d10

# gradient fill
grad = Image.new("RGB", (S, S))
gd = ImageDraw.Draw(grad)
for y in range(S):
    gd.line([(0,y),(S,y)], fill=lerp(top, bot, y/(S-1)))

# squircle mask
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle([0,0,S-1,S-1], radius=R, fill=255)

img = Image.new("RGBA", (S, S), (0,0,0,0))
img.paste(grad, (0,0), mask)

# blue roundel ring (alpha 0.55) on its own layer, then composite
ring = Image.new("RGBA", (S, S), (0,0,0,0))
cx, cy, rr, w = 512, 452, 252, 22
ImageDraw.Draw(ring).ellipse([cx-rr, cy-rr, cx+rr, cy+rr], outline=(28,105,212,140), width=w)
img = Image.alpha_composite(img, ring)

d = ImageDraw.Draw(img)
# bold NBT
font = None
try:
    font = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", 236)
    try: font.set_variation_by_axes([860])   # weight axis -> heavy
    except Exception: pass
except Exception:
    font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", 236)
d.text((512, 452), "NBT", font=font, fill=(243,246,249,255), anchor="mm")

# blue underline
d.rounded_rectangle([356,636,668,654], radius=9, fill=(28,105,212,255))

master = f"{out}/icon_1024.png"
img.save(master)
print("master:", master, img.size)
