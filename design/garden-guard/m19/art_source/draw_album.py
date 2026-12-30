"""Original layered vector prints for the Field Notes album. No external artwork or font.
This script draws the paper and frame, never the owned actor portrait. SVG coordinates 360 x 500.
Run from any directory. Changes only the seven original images under assets/garden_guard/m19_album.
"""
from pathlib import Path
import math
import random
import hashlib
import json
ROOT=Path(__file__).resolve().parents[4]
DEST=ROOT/'game/assets/garden_guard/m19_album'
def path(d,fill='none',stroke='none',sw=1,extra=''):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'
def rect(x,y,w,h,r,fill,stroke='none',sw=1):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'
def circ(x,y,r,fill):
    return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r:.2f}" fill="{fill}"/>'
def ell(x,y,rx,ry,fill):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}"/>'
def g(trans,inside,extra=''):
    return f'<g transform="{trans}" {extra}>{inside}</g>'
def star(x,y,r,col):
    return g(f'translate({x} {y}) scale({r/10:.3f})',path('M0 -12 Q1 -2 8 0 Q1 2 0 12 Q-1 2 -8 0 Q-1 -2 0 -12Z',col))
def leaf(x,y,size,angle,body,vein):
    art=path('M0 0 C-11 -3 -16 -20 -8 -33 C4 -30 10 -15 0 0Z',body,vein,.9)
    art+=path('M0 0 Q-5 -14 -8 -29 M-3 -10l-5 -3 M-5 -17l4 -6','none',vein,.85)
    return g(f'translate({x} {y}) rotate({angle}) scale({size})',art)
def flower(x,y,r,body,mid):
    art=''.join(g(f'rotate({k*72} 0 0)',path('M-1 1 C-10 -2 -11 -10 -5 -15 Q3 -20 5 -12 Q6 -4 -1 1Z',body)) for k in range(5))
    return g(f'translate({x} {y}) scale({r})',art+circ(0,0,4.2,mid)+circ(-1,-1,1.2,'#fff9ce'))
def sprig(x,y,s,flip,ink,l1,l2):
    art=path('M0 0 Q18 -24 8 -69','none',ink,2)
    for xx,yy,a,sz in [(4,-9,-36,.65),(9,-22,43,.57),(11,-31,-40,.60),(11,-44,30,.49),(9,-53,-25,.51)]:
        art+=leaf(xx,yy,sz,a,l1 if yy%2 else l2,ink)
    return g(f'translate({x} {y}) scale({s*flip} {s})',art)
def seal(x,y,r,col,light):
    pts=[(math.cos(i*math.pi/18)*(r if i%2==0 else r*.90),math.sin(i*math.pi/18)*(r if i%2==0 else r*.90)) for i in range(36)]
    d='M'+' L'.join(f'{a:.2f} {b:.2f}' for a,b in pts)+'Z'
    return g(f'translate({x} {y})',path(d,col)+circ(0,0,r*.73,light)+path(f'M{-r*.4:.2f} 1q{r*.6:.2f} -1 {r*.59:.2f} {-r*.5:.2f}q{r*.4:.2f} {r*.66:.2f} {-r*.53:.2f} {r*.74:.2f}Z',col))
def grad(name,a,b,c):
    return f'<linearGradient id="{name}" x1="0%" y1="0%" x2="100%" y2="100%"><stop stop-color="{a}"/><stop offset="55%" stop-color="{b}"/><stop offset="100%" stop-color="{c}"/></linearGradient>'
def grains(rand,base,count,box=(18,19,324,460)):
    out=''
    x,y,w,h=box
    for i in range(count):
        xx,yy=rand.uniform(x,x+w),rand.uniform(y,y+h)
        out+=path(f'M{xx:.1f} {yy:.1f}q2 -.6 4 -.05','none',base,.6,'opacity=".26"')
    return out
PALS=[
('#77583b','#d19a69','#efcf9b','#f9efce','#e4c89d','#92734c','#516545','#e4b365'),
('#48694e','#a5b37b','#dfedca','#fcf3d9','#b6d0a2','#5a754e','#446951','#d28384'),
('#39697b','#b1e4d7','#c6eaf2','#f8f6e0','#acd6db','#579196','#3f7890','#78adc3'),
('#70445a','#d7a3a5','#efcebd','#fff0d0','#dbb4bc','#866780','#705977','#b56a8d'),
('#836439','#eccb75','#fee8b4','#fff4cf','#c6d4ac','#a68c5f','#8d7450','#e9a465')]
def face(rank):
    p=PALS[rank-1]; dark,metal,light,paper,far,detail,ink,accent=p
    defs=grad('rim',dark,metal,dark)+grad('sky',paper,light,far)+grad('panel',light,paper,light)+grad('foil','#fef4ba','#b38746','#f1c878')
    rand=random.Random(8015+rank)
    art=rect(3,4,354,492,22,'url(#rim)',dark,4)+rect(10,11,340,478,16,'url(#sky)',light,2)
    art+=rect(17,18,326,462,11,'none',dark,1.5)
    # Long woven sides, irregular letterpress filaments and deckle; actor overprints the artwork later.
    art+=grains(rand,detail,170)
    art+=path('M28 55H332 M35 60H325 M26 446H334','none',detail,1)
    # The FIVE plates below are deliberately different engravings, not tints of one border.
    if rank==1:
        # A carpenter's seed drawer: woodgrain, brass fasteners and a pasted linen ticket.
        for side in [0,1]:
            part=''
            for k in range(5):
                x=17+2*k
                part+=path(f'M{x} 32 C{x+4} 80 {x-4} 153 {x+1} 201 S{x+3} 315 {x} 365','none','#ae8056',1)
            for yy in [25,345,471]:part+=circ(20,yy,3.6,'#825d41')+path(f'M18 {yy+1}l4 -2','none','#edd3a2',1)
            art+=g('translate(360 0) scale(-1 1)' if side else '',part) if side else part
        art+=path('M32 97 Q32 75 54 75H306Q329 75 329 98V315 Q316 315 315 328H46 Q45 316 32 316Z','url(#sky)',detail,2)
        art+=path('M39 104Q39 82 62 82H299Q321 82 321 102','none','#f9f3d6',3)
        art+=circ(265,133,21,'#ffdca2')+path('M37 273 Q84 240 119 256T197 255T258 247T322 239V310H38Z','#d7d6ad')
        art+=path('M38 286Q91 277 144 287T241 277T322 283V313H39Z','#b6c29b')
        for i in range(9):art+=path(f'M{45+i*32} 309q16 -21 53 -26','none','#9ca585',1.3)
        art+=sprig(50,330,.83,-1,'#8b7b55','#c1b478','#a8ab77')+sprig(307,331,.72,1,'#8b7b55','#c1b478','#a8ab77')
    elif rank==2:
        # Green linen herbarium; asymmetric winding stem and paired pressed flowers.
        art+=rect(24,65,312,276,58,'url(#sky)','#7f9e79',3)
        art+=path('M30 311C59 290 22 243 39 205S18 129 43 100C61 69 95 69 107 67 M328 298Q303 272 322 226T321 135Q324 108 307 90','none','#607d52',3)
        for xx,yy,sz,a in [(40,273,.75,-16),(38,245,.67,-47),(33,205,.64,-34),(34,158,.66,57),(42,123,.62,-30),(58,90,.58,70),(77,78,.55,99),(318,275,.7,46),(316,240,.67,-23),(322,215,.68,50),(319,146,.63,35),(314,109,.58,-39),(300,85,.55,-47)]:
            art+=leaf(xx,yy,sz,a,'#acc093','#6e8a67')
        for xx,yy,sz in [(37,218,.61),(55,91,.72),(91,72,.41),(320,274,.7),(311,111,.57),(300,91,.32)]:art+=flower(xx,yy,sz,'#eac1a5','#d19c5f')
        art+=path('M46 288Q80 264 131 284T230 287T313 274L309 318H53Z','#d6dfb9')
        for i in range(8):art+=leaf(73+i*29,318,.3,(-1)**i*32,'#a0bb92','#87a584')
    elif rank==3:
        # Water garden under a faceted glasshouse; cut lapidary corners and reflected ripples.
        outline='M33 119L84 73H275L327 119V278L280 325H80L33 280Z'
        art+=path(outline,'url(#sky)','#54919e',3)+path('M42 124L88 83H272L318 124V275L273 315H86L42 276Z','none','#effdfa',2)
        for side in [0,1]:
            part=path('M32 119L83 73L64 117Z','#73aaba')+path('M32 119L64 117L41 156Z','#a5d5d4')+path('M35 280L79 324L66 290Z','#7faaba')+path('M34 278L66 290L45 247Z','#abd3d7')+path('M78 78L62 118L40 145','none','#e3f5e5',2)
            art+=g('translate(360 0) scale(-1 1)',part) if side else part
        art+=path('M54 282Q114 264 172 282T303 272L280 309H79Z','#afd7cf')
        for y in [278,285,294,301]:
            art+=path(f'M80 {y}q24 -5 46 0m16 0q35 5 67 -2m9 -1q21 -4 41 0','none','#e7f5dd',2)
        for x,y in [(67,140),(288,126),(76,247),(295,260)]:art+=star(x,y,6,'#fffcec')
    elif rank==4:
        # Rose-theatre cameo; draped iris petals, hanging pearl chains, scalloped gallery.
        art+=path('M31 100Q51 71 90 76Q122 53 156 74Q180 51 204 74Q246 54 270 76Q307 71 330 100L315 282Q301 324 271 326H90Q56 322 44 286Z','url(#sky)','#9a7181',3)
        for side in [0,1]:
            part=path('M27 77Q63 58 102 72Q88 111 65 124Q75 152 52 167Q41 211 31 217Q42 141 27 77Z','#a887a1','#785b7b',1.4)+path('M32 82Q49 103 63 121 M37 83Q60 110 73 110 M47 81Q70 101 83 94','none','#e4bdc0',2)
            part+=path('M30 92Q52 171 101 88','none','#b69a70',1.7)
            for k in range(11):
                t=k/10; xx=30*(1-t)**2+104*(1-t)*t+101*t*t; yy=92*(1-t)**2+342*t*(1-t)+88*t*t
                part+=circ(xx,yy,2.1,'#f5deb4')
            part+=sprig(57,318,.72,-1,'#755b75','#b09bad','#cc9cad')+flower(50,307,.72,'#c38795','#e9c189')+flower(64,317,.43,'#e9b6ac','#c49c6d')
            art+=g('translate(360 0) scale(-1 1)',part) if side else part
        for x,y,r in [(91,108,4),(270,149,5),(107,242,3),(270,265,4),(160,95,3)]:art+=star(x,y,r,'#fff4d3')
    else:
        # Gilded botanical observatory; sunburst in an enamel dome, stepped arch and engraved wings.
        art+=path('M25 312V149Q25 68 180 56Q335 68 335 149V312L291 334H69Z','url(#sky)','#957239',3.8)
        art+=path('M32 297V148Q32 77 180 64Q328 77 328 148V297 M40 158Q40 91 180 74Q320 91 320 158','none','#f4d78c',3.4)
        for i in range(19):
            a=math.radians(198+8*i); xx=180+math.cos(a)*141; yy=249+math.sin(a)*165
            art+=path(f'M180 253L{xx:.1f} {yy:.1f}','none','#f4d69c',1.5)
        art+=ell(180,212,84,87,'#f9e9b6')+path('M96 221a84 84 0 1 1 166 0','none','#fbeec2',3.5)
        for side in [0,1]:
            part=path('M27 278Q48 294 63 292L61 311Q89 300 102 307Q119 314 123 329L78 329Q43 319 27 303Z','url(#foil)','#a78343',1.4)
            part+=sprig(40,291,.75,1,'#ae8a50','#f3de9c','#d5bf80')+path('M30 87Q65 60 113 60Q89 80 66 80Q49 101 32 99Z','url(#foil)','#97783f',1.2)
            part+=path('M36 91Q59 86 72 73M46 89Q65 81 80 73','none','#f8e4a9',1.2)
            for x,y,r in [(59,127,7),(94,96,5),(79,250,4),(42,186,4)]:part+=star(x,y,r,'#fff8d3')
            art+=g('translate(360 0) scale(-1 1)',part) if side else part
        art+=seal(180,69,13,'#bb9a50','#f4dc95')
    # Hand-bound title plate leaves ample space for the actual localized actor name.
    art+=path('M32 359Q59 355 75 348H284Q305 356 328 359L320 408Q281 412 264 420H95Q72 410 40 409Z','url(#panel)',detail,2)
    art+=path('M48 364Q65 363 80 355H280Q296 361 313 364 M52 404Q78 404 95 412H264Q285 404 309 403','none',metal,1.5)
    art+=path('M39 450Q66 442 87 449M274 449Q297 443 320 450','none',detail,1.7)
    art+=star(31,449,4,metal)+star(329,449,4,metal)
    return svg(defs,art)
def back():
    defs=grad('cloth','#285c59','#518378','#325d56')+grad('leather','#825a41','#c39b6b','#805b42')
    art=rect(3,4,354,492,23,'url(#leather)','#68543b',3)+rect(13,15,334,470,16,'url(#cloth)','#e2ca95',2)
    art+=rect(22,24,316,452,11,'none','#adc49d')+path('M32 42H328V460H32Z','none','#d6d6a9',1,'stroke-dasharray="4 6"')
    rand=random.Random(130)
    art+=grains(rand,'#c4d8b0',340,(27,30,303,438))
    art+=path('M180 84Q213 122 254 124Q251 156 279 179Q265 215 282 250Q257 275 257 309Q208 314 180 353Q155 314 108 309Q104 275 79 250Q96 216 81 179Q110 153 107 124Q148 122 180 84Z','#376a61','#d7c68b',2.8)
    art+=ell(180,227,73,82,'#44756b')+path('M113 235Q107 173 177 152 M247 235Q248 182 202 161','none','#a2bb93',1.8)
    art+=path('M144 237Q157 233 188 226L215 258Q204 280 165 282Z','#e7c997','#4c5b4b',3)+path('M144 238L130 219L111 224L132 249L152 260Z','#d9bf91','#52634e',3)+path('M188 231Q197 196 216 211Q236 226 205 246','none','#e6ca91',7)
    art+=path('M159 222Q172 207 168 183','none','#e4ce95',3)+leaf(170,202,.70,-35,'#c1cc98','#698c70')+leaf(170,208,.66,54,'#d8d7a2','#698c70')
    art+=sprig(113,322,.9,-1,'#c7c28e','#87a786','#b8bd90')+sprig(247,322,.9,1,'#c7c28e','#87a786','#b8bd90')
    for i in range(4):
        x,y=[(48,60),(312,60),(48,440),(312,440)][i]
        art+=star(x,y,8,'#ddca91')
    return svg(defs,art)
def svg(defs,art):
    return '<svg xmlns="http://www.w3.org/2000/svg" width="540" height="750" viewBox="0 0 360 500"><defs>'+defs+'</defs>'+art+'</svg>\n'
if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    names=['field_note','herbarium','glasshouse','rose_theatre','sun_observatory','garden_back']
    rows=[]
    for name,img in zip(names,[face(k) for k in range(1,6)]+[back()]):
        out=DEST/(name+'.svg')
        out.write_bytes(img.encode('utf8'))
        rows.append({'file':'res://assets/garden_guard/m19_album/'+out.name,'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'canvas':[540,750],'author':'M19 original vector artwork','source':'design/garden-guard/m19/art_source/draw_album.py','license':'Project-original; no third-party art or fonts in SVG'})
    (Path(__file__).parent/'album_plates_manifest.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf8')

