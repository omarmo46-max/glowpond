import math
from PIL import Image, ImageDraw
INK,PINK='#0D1026','#FF5DA2'
def draw(kind,mood,i):
    w=math.sin(i/12*2*math.pi); im=Image.new('RGBA',(960,960)); d=ImageDraw.Draw(im); y=w*30
    def P(*p): return [(a*4,b*4+y) for a,b in zip(p[::2],p[1::2])]
    def E(x,c,rx,ry,f): d.ellipse(P(x-rx,c-ry,x+rx,c+ry),fill=f)
    def G(f,*p): d.polygon(P(*p),fill=f)
    def R(f,a,b,c,e,r=20): d.rounded_rectangle(P(a,b,c,e),r*4,fill=f)
    def L(*p,c=INK,n=18): d.line(P(*p),fill=c,width=n,joint='curve')
    if kind=='ghost':
        E(120,100,75,75,'#EEF0FF'); R('#EEF0FF',45,100,195,185,0)
        for k in range(3): E(70+k*50,185+w*6*(-1)**k,25,22,'#EEF0FF')
    elif kind=='pizza':
        G('#FFD84D',30,60,210,60,120,215); R('#C9772B',25,38,215,70)
        for x,c in ((62,75),(178,75),(120,170)): E(x,c,14,14,'#E0392F')
    elif kind=='taco':
        d.pieslice(P(20,60,220,260),180,360,fill='#F2B33D')
        for k in range(8): E(45+k*21,95-35*math.sin((k+.5)/8*math.pi)+20,17,15,['#4CC35B','#E0392F'][k%2])
        d.pieslice(P(30,90,210,250),180,360,fill='#FFD36B')
    elif kind=='donut':
        E(120,120,95,90,'#C9772B'); E(120,112,90,80,PINK)
        for k in range(12):
            a=k*.52; x,c=120+68*math.cos(a),112+58*math.sin(a); L(x,c,x+8,c+4,c=['white','#2EF2C9','#FFD84D'][k%3],n=20)
    elif kind=='pad': R('#8B6CFF',25,65,215,185,55)
    else:
        R('#2EF2C9',45,45,195,195,35)
        for x,c in ((70,70),(170,70),(70,170),(170,170)): E(x,c,11,11,'white')
    top={'donut':62,'pad':98,'pizza':105,'taco':112}.get(kind,105)
    for s in (-1,1):
        x=120+s*30
        if mood=='joy': L(x-13,top+6,x,top-8,x+13,top+6)
        elif mood=='sleep': L(x-13,top,x+13,top)
        else: E(x,top,11,15 if mood=='wow' else 11,INK); E(x+4,top-4,4,4,'white')
    m=top+28
    if mood=='wow': E(120,m+4,10,13+w*3,INK)
    else: d.chord(P(104,m-18,136,m+14+w*3),0,180,fill=INK)
    if kind=='pad':
        L(48,140,76,140,c='white'); L(62,126,62,154,c='white'); E(180,130,9,9,PINK); E(194,148,9,9,'#FFD84D')
    return im.resize((240,240),Image.LANCZOS)
for name,kind in [(f'ghost_{m}',('ghost',m)) for m in ('joy','wow','sleep')]+[(f'food_{k}',(k,'joy')) for k in ('pizza','taco','donut')]+[('game_pad',('pad','joy')),('game_wow',('pad','wow')),('game_dice',('dice','joy'))]:
    f=[draw(*kind,i) for i in range(12)]
    f[0].save(f'packs/{name}.png')
    f[0].save(f'packs/{name}.webp',save_all=True,append_images=f[1:],duration=90,loop=0,quality=85)
