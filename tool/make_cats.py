import math
from PIL import Image, ImageDraw
INK,PINK,FUR,BLUE,YEL='#0D1026','#FF5DA2','#FFB86B','#4FA8FF','#FFD84D'
def cat(mood,i):
    w=math.sin(i/12*2*math.pi); im=Image.new('RGBA',(960,960)); d=ImageDraw.Draw(im)
    y=80+w*24
    def P(*p): return [(a*4,b*4+y) for a,b in zip(p[::2],p[1::2])]
    def E(x,cy,rx,ry,**k): d.ellipse(P(x-rx,cy-ry,x+rx,cy+ry),**k)
    def L(*p,c=INK,n=20): d.line(P(*p),fill=c,width=n,joint='curve')
    for s in (-1,1):
        d.polygon(P(120+s*85,110,120+s*70,20+w*4*s,120+s*20,60),fill=FUR)
        d.polygon(P(120+s*72,85,120+s*65,40+w*4*s,120+s*38,62),fill=PINK)
    E(120,125,92,80,fill=FUR)
    for s in (-1,1):
        x=120+s*36
        if mood=='sleep': L(x-16,115,x,121,x+16,115)
        elif mood=='happy': L(x-16,120,x,104,x+16,120)
        elif mood=='love':
            r=1+.15*w; E(x-8*r,108,10*r,10*r,fill=PINK); E(x+8*r,108,10*r,10*r,fill=PINK)
            d.polygon(P(x-18*r,111,x+18*r,111,x,132),fill=PINK)
        elif mood=='cool': d.rounded_rectangle(P(x-28,98,x+28,128),40,fill=INK); L(x-16,104,x-6,118,c='white',n=10)
        else:
            E(x,114,17,20 if mood=='shock' else 16,fill=INK); E(x+5,108,6,6,fill='white')
        if mood=='cry': E(x,142+(i%6)*7,6,10,fill=BLUE)
        for k in (-1,1): L(120+s*55,145+k*5,120+s*108,145+k*16,n=8)
    if mood=='cool': L(112,108,128,108)
    d.polygon(P(112,138,128,138,120,148),fill=PINK)
    if mood=='shock': E(120,170,13,17+w*3,fill=INK)
    elif mood=='cry': L(105,172,120,162,135,172)
    else: L(102,157,111,167,120,156,129,167,138,157)
    if mood=='sleep':
        for k in range(2):
            x,z=185+k*24,55-k*25-i; L(x,z,x+16,z,x,z+16,x+16,z+16,c=YEL,n=14)
    return im.resize((240,240),Image.LANCZOS)
for m in ['happy','love','sleep','cry','cool','shock']:
    f=[cat(m,i) for i in range(12)]
    f[0].save(f'packs/cat_{m}.png')
    f[0].save(f'packs/cat_{m}.webp',save_all=True,append_images=f[1:],duration=90,loop=0,quality=85)
