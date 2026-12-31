"""Original Ribbo stickers and sounds. Run from the project root."""
import io, math, random, struct, wave, cairosvg
from PIL import Image

O='stroke="#173B2A" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'
def path(d,fill='none',extra=''): return f'<path d="{d}" fill="{fill}" {O} {extra}/>'
def circ(x,y,r,fill): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" {O}/>'
def dot(x,y,r,fill,op=1): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" opacity="{op}"/>'
def heart(x,y,s): return path(f'M{x} {y+s} C{x-2*s} {y-s/3} {x-s/2} {y-s*1.4} {x} {y-s/3} C{x+s/2} {y-s*1.4} {x+2*s} {y-s/3} {x} {y+s}Z','#FF5DA2')
def label(x,y,t,size,fill):
    b=f'<text x="{x}" y="{y}" font-family="DejaVu Sans" font-weight="bold" font-size="{size}" text-anchor="middle"'
    return f'{b} fill="#173B2A" stroke="#173B2A" stroke-width="9">{t}</text>{b} fill="{fill}">{t}</text>'

def ribbo(n,p):
    w=math.sin(p*2*math.pi); a=abs(w)
    dy={'laugh':-8*a,'hype':-16*a,'sleep':3*w,'shock':-5*a}.get(n,-3*a)
    rot={'dance':10*w,'facepalm':3*w,'cry':2*w}.get(n,0)
    body=path('M62 160 Q45 222 90 222 L150 222 Q195 222 178 160Z','url(#skin)')
    body+='<ellipse cx="120" cy="192" rx="34" ry="28" fill="#E9FFB8"/>'
    body+=path('M70 214 q-28 0 -30 14 q22 8 46 0','url(#skin)')+path('M170 214 q28 0 30 14 q-22 8 -46 0','url(#skin)')
    head=circ(76,66,34,'url(#skin)')+circ(164,66,34,'url(#skin)')
    head+='<ellipse cx="120" cy="116" rx="86" ry="66" fill="url(#skin)" %s/>'%O
    head+=dot(62,132,13,'#FF8FB8',.7)+dot(178,132,13,'#FF8FB8',.7)
    eyes=''
    for x in (78,162):
        if n in ('laugh','dance','gg'): eyes+=path(f'M{x-19} 72 q19 -26 38 0')
        elif n=='sleep': eyes+=path(f'M{x-19} 68 q19 16 38 0')
        elif n=='cry': eyes+=path(f'M{x-19} 62 q19 14 38 0')+path(f'M{x-8} 76 q{-6+3*w} 40 0 70 q14 -6 14 -70','#7FD4FF')
        else:
            r=11 if n=='shock' else 18
            eyes+=circ(x,66,25,'#fff')+dot(x,68,r,'#1B1F3B')+dot(x+7,60,6,'#fff')+dot(x-6,75,3,'#fff')
            if n=='love': eyes+=heart(x,68,13+3*a)
    mouth={'laugh':f'M76 130 Q120 {190+8*a} 164 130Z','hype':f'M82 132 Q120 {186+8*a} 158 132Z',
           'shock':f'M120 130 c-30 0 -30 {44+6*a} 0 {44+6*a} c30 0 30 -{44+6*a} 0 -{44+6*a}Z',
           'cry':'M90 158 Q120 126 150 158Z','sleep':f'M110 144 q10 {14+6*w} 20 0Z',
           'facepalm':'M94 150 L146 146','cool':'M88 140 Q128 168 158 132'}.get(n,'M82 134 Q120 168 158 134')
    fill='#8C2F4B' if mouth.endswith('Z') else 'none'
    x=path(mouth,fill)
    if n=='cool':
        x+=path('M46 52 H112 Q108 98 80 96 Q50 94 46 52Z','#1B1F3B')+path('M128 52 H194 Q190 94 160 96 Q132 98 128 52Z','#1B1F3B')+path('M112 58 H128')+path(f'M{58+30*p} 60 l-8 22','none','style="stroke:#fff"')
    if n=='tea': x+=path('M92 170 h56 l-6 36 q-22 12 -44 0Z','#FFD84D')+path('M148 178 q24 2 -4 22')+path(f'M112 160 q{-10*w} -14 0 -26 M130 160 q{10*w} -14 0 -26','none','opacity=".6"')
    if n=='sleep': x+=label(196,48-18*p,'z',24,'#fff')+label(216,28-14*p,'Z',32,'#fff')
    if n=='facepalm': x+=path(f'M205 190 Q215 120 180 {88+3*w} Q120 50 100 76 Q94 96 130 96 L155 112 Q165 160 180 200Z','#5FD068')
    if n=='hype':
        x+=label(120,34,'HYPE!',34,'#FFD84D')
        rnd=random.Random(3)
        for i in range(14): x+=dot(rnd.randint(8,232),(rnd.randint(0,240)+p*240)%240,5,['#FF5DA2','#2EF2C9','#FFD84D','#8B6CFF'][i%4])
    if n=='love': x+=heart(36,60-30*p,12)+heart(206,80-30*p,9)
    if n=='gg': x+=label(120,205,'GG',52,'#2EF2C9')+path(f'M100 8 h40 v{14} q-20 26 -40 0Z M120 36 v10','#FFD84D')
    if n=='dance': x+=label(30,60+10*w,'♪',38,'#8B6CFF')+label(212,50-10*w,'♫',38,'#FF5DA2')
    defs='<defs><radialGradient id="skin" cx="35%" cy="28%" r="80%"><stop offset="0" stop-color="#B8F77A"/><stop offset=".6" stop-color="#5FD068"/><stop offset="1" stop-color="#2E9E5B"/></radialGradient></defs>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="240" height="240">{defs}<g transform="translate(0 {dy}) rotate({rot} 120 180)">{body}{head}{eyes}{x}</g></svg>'

names='laugh cry tea shock hype sleep cool dance facepalm love gg'.split()
sheet=Image.new('RGB',(960,720),'#0D1026')
for i,n in enumerate(names):
    f=[Image.open(io.BytesIO(cairosvg.svg2png(bytestring=ribbo(n,k/12).encode()))).convert('RGBA') for k in range(12)]
    f[0].save(f'assets/stickers/{n}.webp',save_all=True,append_images=f[1:],duration=80,loop=0,quality=85)
    f[2].save(f'assets/stickers/{n}.png',optimize=True)
    sheet.paste(f[2],(i%4*240,i//4*240),f[2])
sheet.save('/tmp/sheet.png')

def sound(name,dur,f0,f1):
    rate=22050; ph=0; out=b''
    for i in range(int(rate*dur)):
        t=i/(rate*dur); ph+=2*math.pi*(f0+(f1-f0)*t)/rate
        env=min(1,t*40)*math.exp(-5*t)*(1-t)
        out+=struct.pack('<h',int(14000*env*math.sin(ph)))
    with wave.open(f'assets/sounds/{name}.wav','wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(out)
sound('drop',.18,1300,500); sound('bloop',.22,260,720); sound('award',.45,700,1500)
