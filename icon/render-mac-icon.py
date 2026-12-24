from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
S=1024; R=229
out=os.path.dirname(os.path.abspath(__file__))
os.makedirs(out, exist_ok=True)
def lerp(a,b,t): return tuple(round(a[i]+(b[i]-a[i])*t) for i in range(3))

# --- squircle gradient (richer) ---
top,bot=(32,43,53),(8,11,14)   # #202b35 -> #080b0e
grad=Image.new("RGB",(S,S))
gd=ImageDraw.Draw(grad)
for y in range(S): gd.line([(0,y),(S,y)],fill=lerp(top,bot,y/(S-1)))
# soft top radial highlight
hl=Image.new("L",(S,S),0); hd=ImageDraw.Draw(hl)
hd.ellipse([-120,-360,S+120,420],fill=60)
hl=hl.filter(ImageFilter.GaussianBlur(90))
grad=Image.composite(Image.new("RGB",(S,S),(60,76,92)),grad,hl)

mask=Image.new("L",(S,S),0)
ImageDraw.Draw(mask).rounded_rectangle([0,0,S-1,S-1],radius=R,fill=255)
img=Image.new("RGBA",(S,S),(0,0,0,0))
img.paste(grad,(0,0),mask)

cx,cy,rr,w=512,452,252,24
# --- soft blue glow behind ring ---
glow=Image.new("RGBA",(S,S),(0,0,0,0))
ImageDraw.Draw(glow).ellipse([cx-rr,cy-rr,cx+rr,cy+rr],outline=(40,120,224,230),width=34)
glow=glow.filter(ImageFilter.GaussianBlur(24))
img=Image.alpha_composite(img,glow)
# ring crisp
ring=Image.new("RGBA",(S,S),(0,0,0,0))
ImageDraw.Draw(ring).ellipse([cx-rr,cy-rr,cx+rr,cy+rr],outline=(28,105,212,255),width=w)
img=Image.alpha_composite(img,ring)

d=ImageDraw.Draw(img)
# --- NBT, SF Heavy, display optical ---
def nbt_font(sz):
    f=ImageFont.truetype("/System/Library/Fonts/SFNS.ttf",sz)
    try: f.set_variation_by_axes([100,96,400,800])   # Width,Optical,GRAD,Weight=Heavy
    except Exception:
        try: f.set_variation_by_name("Heavy")
        except Exception: f=ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf",sz)
    return f
font=nbt_font(202)
d.text((512,444),"NBT",font=font,fill=(244,247,250,255),anchor="mm")
# underline
d.rounded_rectangle([382,628,642,646],radius=10,fill=(28,105,212,255))

# --- top gloss sheen clipped to squircle ---
gloss=Image.new("L",(S,S),0)
ImageDraw.Draw(gloss).ellipse([-60,-520,S+60,300],fill=46)
gloss=gloss.filter(ImageFilter.GaussianBlur(40))
gloss=Image.composite(gloss,Image.new("L",(S,S),0),mask)
img=Image.alpha_composite(img,Image.merge("RGBA",(Image.new("L",(S,S),255),)*3+(gloss,)))
# inner edge stroke
edge=Image.new("RGBA",(S,S),(0,0,0,0))
ImageDraw.Draw(edge).rounded_rectangle([1,1,S-2,S-2],radius=R-1,outline=(255,255,255,30),width=2)
edge=Image.composite(edge,Image.new("RGBA",(S,S),(0,0,0,0)),mask)
img=Image.alpha_composite(img,edge)

# --- inset to Apple's macOS icon grid: 824/1024 artwork, transparent margin ---
P=824
inner=img.resize((P,P),Image.LANCZOS)
canvas=Image.new("RGBA",(S,S),(0,0,0,0))
off=(S-P)//2
canvas.paste(inner,(off,off),inner)
img=canvas

m=f"{out}/nbt-carplay-mac-1024.png"; img.save(m); print("saved",m,img.size)
