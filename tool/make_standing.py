"""Original full-body Ribbo stickers. Run from the project root."""
import io, math, cairosvg
from PIL import Image
INK='#14301F'; G='#6BCB4B'; D='#4A9E35'; BELLY='#E8F6A8'
def P(d,f='none',w=6,s=INK): return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def C(x,y,rx,ry,f,w=6): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{f}" stroke="{INK}" stroke-width="{w}"/>'
def limb(d,f=G,w=18): return P(d,w=w+10)+P(d,w=w,s=f)
def T(x,y,t,n,f): 
    a=f'<text x="{x}" y="{y}" font-family="DejaVu Sans" font-weight="bold" font-size="{n}" text-anchor="middle"'
    return f'{a} fill="{INK}" stroke="{INK}" stroke-width="9">{t}</text>{a} fill="{f}">{t}</text>'
# name: (shirt, pants, left hand, right hand, mood)
L={'boss':('#2B2F45','#1F2233',(62,200),(250,110),'smug'),'cowboy':('#B5523B','#3F6DB3',(70,205),(245,150),'grin'),
 'gamer':('#8B6CFF','#333A55',(115,205),(185,205),'rage'),'king':('#C8233C','#C8233C',(55,190),(248,120),'smug'),
 'chef':('#F4F4F4','#444B66',(65,200),(245,130),'grin'),'boxer':(None,'#E33B3B',(100,150),(215,150),'rage'),
 'beach':(None,'#FF9F1C',(55,200),(235,125),'grin'),'flex':(None,'#2D7DD2',(45,105),(255,105),'smug'),
 'rage':('#F4F4F4','#333A55',(48,110),(252,110),'rage'),'nope':('#2EC4B6','#333A55',(195,185),(105,190),'flat'),
 'run':('#FF5DA2','#333A55',(70,140),(240,200),'shock'),'party':('#FFD84D','#8B6CFF',(48,95),(252,95),'grin')}
def draw(n,p):
    shirt,pants,lh,rh,mood=L[n]; w=math.sin(p*2*math.pi); b=abs(w)*8
    lx,ly=lh; rx,ry=rh; ly+=10*w; ry-=10*w
    if n=='boxer': lx+=-40*max(w,0); rx+=40*max(-w,0)
    step=26*w if n=='run' else 0
    o=C(150,282,80,10,'#00000055',0)
    o+=limb(f'M122 222 Q100 248 {108+step} 272')+limb(f'M178 222 Q200 248 {192-step} 272')
    o+=P(f'M{108+step} 266 q-42 0 -46 18 h58Z',G)+P(f'M{192-step} 266 q42 0 46 18 h-58Z',G)
    g=P('M110 140 Q78 232 116 240 H184 Q222 232 190 140Z',shirt or G)
    if not shirt: g+=C(150,198,34,36,BELLY,0)+P('M147 212 q4 5 8 0',w=4)
    g+=P('M96 214 Q150 228 204 214 L208 246 L164 250 L150 232 L136 250 L92 246Z',pants)
    if n in('boss','king'): g+=P('M128 144 L150 186 L172 144Z','#fff')+P('M145 150 h10 l5 30 -10 12 -10 -12Z','#FFD84D',4)
    if n=='cowboy': g+=P('M118 146 L150 180 L182 146Z','#E33B3B')+P('M92 220 H208',s='#6B3F1D',w=12)
    head=C(108,72,30,30,G)+C(192,72,30,30,G)+C(150,112,76,52,G)
    for x,s in((108,1),(192,-1)):
        head+=C(x,70,19,19,'#fff',4)+C(x+5*s,73+ (3*w if mood=='shock' else 0),8,8 if mood!='shock' else 4,INK,0)+f'<circle cx="{x+8*s}" cy="69" r="3" fill="#fff"/>'
        if mood=='smug': head+=P(f'M{x-20} 66 Q{x} 46 {x+20} 66Z',D,4)
        if mood=='rage': head+=P(f'M{x-24*s} 40 L{x+20*s} {58+3*w}',w=10)
        if mood=='flat': head+=P(f'M{x-20} 68 H{x+20} Q{x} 44 {x-20} 68Z',D,4)
    head+={'smug':P('M108 128 Q160 156 198 118'),'grin':P(f'M102 122 Q150 {176+b} 198 122Z','#7A2740')+P('M128 126 h44 v9 h-44Z','#fff',3),
      'rage':P(f'M108 146 Q150 {104-b} 192 146 Q150 134 108 146Z','#7A2740'),'flat':P('M112 138 Q150 128 188 138'),
      'shock':C(150,136,17,15+b/2,'#7A2740')}[mood]
    a=limb(f'M118 156 Q{(118+lx)/2-18} {(156+ly)/2+18} {lx} {ly}',shirt or G)+limb(f'M182 156 Q{(182+rx)/2+18} {(156+ry)/2+18} {rx} {ry}',shirt or G)
    hand=lambda x,y: C(x,y,24,22,'#E33B3B') if n=='boxer' else C(x,y,15,15,G)
    a+=hand(lx,ly)+hand(rx,ry)
    e=''
    if n=='boss':
        e+=P('M118 122 h26 M156 122 h0',w=0)+P('M80 56 h60 l-6 26 h-44Z M160 56 h60 l-10 26 h-44Z M140 62 h20','#111',5)
        for i in range(7): y=(i*47+p*300)%300; e+=f'<g transform="rotate({25*w} {20+i*43} {y})">'+P(f'M{6+i*43} {y} h30 v16 h-30Z','#9BE89B',3)+'</g>'
    if n=='cowboy': e+=P('M62 56 Q150 80 238 56 Q224 40 196 48 Q190 4 150 14 Q110 4 104 48 Q76 40 62 56Z','#9A6232')
    if n=='gamer': e+=P('M74 100 Q70 12 150 16 Q230 12 226 100',w=14,s='#222')+C(74,104,14,24,'#2EF2C9')+C(226,104,14,24,'#2EF2C9')+P('M96 190 h108 q22 44 -14 36 l-16 -14 h-48 l-16 14 q-36 8 -14 -36Z','#3A3F5C')+C(176,205,6,6,'#FF5DA2',2)
    if n=='king': e+=P('M112 50 L106 8 L132 28 L150 2 L168 28 L194 8 L188 50Z','#FFD84D')+C(150,32,6,6,'#FF5DA2',2)
    if n=='chef': e+=P('M112 52 Q70 46 92 18 Q104 0 128 14 Q150 -6 174 14 Q200 0 210 20 Q228 48 188 52Z','#fff')+C(rx,ry-48-30*b/8,30,8,'#FFCC66')+P(f'M{rx-30} {ry-8} h62','#333',10)
    if n=='beach': e+=P(f'M{rx-16} {ry-44} h34 l-6 44 h-22Z','#FF5DA2')+P(f'M{rx} {ry-44} l14 -24','#fff',5)+P('M82 56 h56 v18 q-28 18 -56 0Z M162 56 h56 v18 q-28 18 -56 0Z M138 62 h24','#1B1F3B',4)
    if n=='flex': e+=C(70,142,20,24,G)+C(230,142,20,24,G)+T(150,30,'STRONG',30,'#FFD84D')
    if n=='rage': e+=T(40,50+6*w,'#!',34,'#FF4040')+T(262,50-6*w,'@%',34,'#FF4040')
    if n=='nope': e+=T(150,30,'NOPE',38,'#FF5DA2')
    if n=='run':
        for y in(130,175,220): e+=P(f'M{8+10*b/8} {y} h34',s='#fff',w=6)
        e+=P(f'M232 {60+b*3} q14 20 0 26 q-14 -6 0 -26Z','#7FD4FF',4)
    if n=='party':
        e+=P('M126 54 L150 0 L174 54Z','#FF5DA2')
        for i in range(12): e+=C(12+i*25,(i*71+p*300)%290,5,5,['#FF5DA2','#2EF2C9','#FFD84D'][i%3],0)
    lean=6*w if n in('run','party','nope') else 0
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="300" height="300" viewBox="0 0 300 300">{o}<g transform="translate(0 {-b if n!="nope" else 0}) rotate({lean} 150 270)">{g}{head}{a}{e}</g></svg>'
sheet=Image.new('RGB',(1200,900),'#0D1026')
for i,n in enumerate(L):
    f=[Image.open(io.BytesIO(cairosvg.svg2png(bytestring=draw(n,k/12).encode()))).convert('RGBA') for k in range(12)]
    f[0].save(f'assets/stickers/{n}.webp',save_all=True,append_images=f[1:],duration=80,loop=0,quality=85)
    f[2].save(f'assets/stickers/{n}.png',optimize=True)
    sheet.paste(f[2],(i%4*300,i//4*300),f[2])
sheet.save('/mnt/user-data/outputs/ribbo-standing.png')
