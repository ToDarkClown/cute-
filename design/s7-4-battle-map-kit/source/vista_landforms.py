"""Six original G001-style vista landforms. No source bitmaps, text, paths or gameplay.
Run: python vista_landforms.py OUTPUT_ROOT  (Pillow, numpy). Writes only regional PNGs.
"""
from hashlib import sha256
from io import BytesIO
from math import cos, sin, pi
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W,H,S = 480,250,3
SIZE=(W*S,H*S)


def pixel(p):
    # Keep the completed silhouette inside the atlas cell, including mirrored
    # instances. These are freestanding islands, not repeating terrain tiles.
    return tuple(round(((22+i*(W-44)/W) if k%2==0 else (3+i*(H-6)/H))*S)
                 for k,i in enumerate(p))


def curve(*points):
    """Hand-authored cubic chain."""
    assert (len(points)-1)%3 == 0
    pts=[points[0]]
    for i in range(0,len(points)-1,3):
        a,b,c,d=points[i:i+4]
        for k in range(1,21):
            t=k/20; u=1-t
            pts.append(tuple(a[j]*u**3+3*b[j]*t*u*u+3*c[j]*t*t*u+d[j]*t**3 for j in (0,1)))
    return pts


class Plate:
    def __init__(self,seed):
        self.seed=seed
        self.rng=Random(seed)
        self.im=Image.new('RGBA',SIZE)
        self.d=ImageDraw.Draw(self.im)

    def dot(self,x,y,rx,ry,color):
        self.d.ellipse(pixel((x-rx,y-ry,x+rx,y+ry)),fill=color)

    def line(self,points,color,w=1):
        self.d.line([pixel(p) for p in points],fill=color,width=max(1,round(w*S)),joint='curve')

    def fill(self,points,color):
        self.d.polygon([pixel(p) for p in points],fill=color)

    def shade(self,outline,color,blur):
        # Blur the coverage only, not RGB, to avoid a black fringe on pale ground.
        mask=Image.new('L',SIZE)
        ImageDraw.Draw(mask).polygon([pixel(p) for p in outline],fill=color[3])
        layer=Image.new('RGBA',SIZE,color[:3])
        # Feather only the blurred contact shadow into the transparent gutter.
        # Never reduce opacity on soil, seeds or the grass lip.
        shadow=np.asarray(mask.filter(ImageFilter.GaussianBlur(blur*S)))
        w,h=SIZE
        x=np.minimum(np.arange(w),np.arange(w)[::-1])
        y=np.minimum(np.arange(h),np.arange(h)[::-1])
        t=np.clip((np.minimum(x[None,:],y[:,None])-5*S)/(8*S),0,1)
        layer.putalpha(Image.fromarray(np.uint8(shadow*t*t*(3-2*t))))
        self.im.alpha_composite(layer)

    def seedling(self,x,y,s,palette):
        dark,mid,light=palette
        self.dot(x+s,y+s,6*s,2.5*s,dark)
        for sign in (-1,1):
            a=x+sign*s*3; b=y-s*self.rng.uniform(2.5,4)
            self.fill([(x,y+1),(x+sign*2*s,b-1.5*s),(a+sign*3*s,b),(a+sign*1.5*s,y-.6*s)],mid)
            self.dot(a,b,2.5*s,1.6*s,light if sign<0 else mid)
            self.line([(a+sign*s,b-1),(x,y-.7)],light,.7*s)

    def finish(self):
        art=self.im.resize((W,H),Image.Resampling.LANCZOS)
        arr=np.asarray(art).astype('float32')
        noise=np.random.default_rng(self.seed)
        def grain(w,h):
            z=noise.normal(0.,1.,(h,w)).astype('float32')
            return np.asarray(Image.fromarray(z).resize((W,H),Image.Resampling.BICUBIC))
        field=grain(16,11)
        # Dappled light and fine tooth survive reduction to a half-size board patch.
        arr[:,:,:3]+=(3.6*field+2.8*grain(92,57)+4*grain(W,H))[:,:,None]
        arr[arr[:,:,3]<1]=0
        return Image.fromarray(np.uint8(np.clip(arr+.5,0,255)))


def bank(p,outline,top,soil,ground,depth=2):
    """An opaque lip with broken colour and a feathered *outside* contact wash.

    All values are authored in the fixed sprite cell. The shape itself stays
    solid even at the ends: no left/right opacity ramp or extra runtime layers.
    """
    rng=np.random.default_rng(p.seed+sum(top))
    def clouds(w,h):
        patch=Image.fromarray(rng.normal(size=(h,w)).astype('float32'))
        return np.asarray(patch.resize((W,H),Image.Resampling.BICUBIC))
    def smooth(x):
        t=np.clip(x,0,1)
        return t*t*(3-2*t)
    def mix(a,b,t):
        t=t[:,:,None]
        return a*(1-t)+b*t
    mask=Image.new('L',SIZE)
    ImageDraw.Draw(mask).polygon([pixel(pt) for pt in outline],fill=255)
    mask=mask.resize((W,H),Image.Resampling.LANCZOS)
    # Shallow relief on the downhill edge only; no continuous dark tray.
    grain=clouds(130,90)
    shade=clouds(28,21)
    y,x=np.mgrid[:H,:W]
    dx=np.rint(.72*grain+.84*shade).astype(int)
    dy=np.rint(.45*grain+.58*shade).astype(int)
    u=np.clip(x+dx,0,W-1)
    v=np.clip(y+dy,0,H-1)
    face=np.asarray(mask)[v,u]/255.
    ledge=np.asarray(mask)[np.clip(v-depth,0,H-1),u]/255.
    coverage=np.maximum(face,ledge)
    def spread(radius):
        return np.asarray(mask.filter(ImageFilter.GaussianBlur(radius)))[v,u]/255.
    # Render the margin in local ground hues. Fine silt and earthy patches
    # make soft, irregular shoulders, not a second rim or a line of props.
    bank_light=spread(8)
    rim=smooth((1-bank_light)*1.64+.115*shade+.072*grain)
    face_rgb=mix(np.array(top),np.array(ground),rim*(.55 if depth>=3 else .75))
    rim_tone=mix(np.array(soil),np.array(ground),smooth(.46+.23*shade+.15*grain)*(.49 if depth>=3 else .89))
    bed_rgb=mix(rim_tone,face_rgb,face)
    bed_rgb+=np.clip(shade*3.4+grain*3.1,-12,12)[:,:,None]
    # Occlusion is darkest right at the base; the footprint never leaves
    # the source rectangle, and the coloured fringe is not part of the hit area.
    dark=spread(2.1)[np.maximum(y-depth,0),x]
    halo=mix(np.array(ground),np.array(soil),smooth(dark*1.6)*.75)
    contact=np.clip(.48*dark+.65*bank_light+(.07*grain+.08*shade)*smooth(3*bank_light),0,.46)
    gutter=np.minimum(np.minimum(x,W-1-x),np.minimum(y,H-1-y))
    contact*=smooth((gutter-4)/11)
    alpha=coverage+(1-coverage)*contact
    rgb=mix(halo,bed_rgb,coverage)
    layer=np.concatenate((rgb,255*alpha[:,:,None]),axis=2)
    p.im.alpha_composite(Image.fromarray(np.uint8(np.clip(layer+.5,0,255))).resize(
        SIZE,Image.Resampling.BICUBIC))


def spring(p):
    # A sloping, irregular kitchen garden, not rectangular production plots.
    r=p.rng
    sod=curve((5,151),(48,86),(86,109),(126,69),(185,8),(302,18),(352,50),
              (405,76),(474,57),(475,104),(476,167),(397,183),(311,195),
              (206,205),(101,245),(8,190),(0,179),(1,167),(5,151))
    bank(p,sod,(170,188,126),(172,183,126),(185,199,151),1)
    bed=curve((21,150),(54,107),(105,131),(161,69),(213,18),(299,32),(339,55),
              (396,79),(447,71),(452,103),(457,147),(368,155),(308,178),
              (245,193),(112,233),(32,180),(19,172),(15,158),(21,150))
    bank(p,bed,(172,139,94),(137,109,69),(190,174,116),4)
    plants=('#705939','#567a3a','#a9c263')
    for row,(start,end) in enumerate([(193,346),(163,384),(134,417),(85,414),
                                       (53,375),(60,342),(81,294),(111,238)]):
        def y(x):
            return 56+row*17+.00086*(x-284)**2+5*sin(x*.032+row*.25)
        ridge=[(x,y(x)) for x in range(start,end,3)]
        p.line([(x,v+4) for x,v in ridge],'#845c3c',6)
        p.line(ridge,'#bb9059',7)
        p.line([(x,v-2) for x,v in ridge],'#d7aa74',1.6)
        for x in range(start+7,end-3,15):
            if r.random()<.12: continue
            a=x+r.uniform(-2,2); b=y(a)+r.uniform(-1,1)
            if row>4 and r.random()<.24: p.dot(a,b,3.2,3.2,'#e7be9e')
            p.seedling(a,b-1,r.uniform(.7,1.19),plants)
    for x,y in [(31,182),(63,194),(90,201),(115,204),(368,177),(394,163),(280,195),(94,101),(439,121),(428,133)]:
        for _ in range(4):
            p.seedling(x+r.uniform(-8,8),y+r.uniform(-4,4),r.uniform(.7,1.15),
                       ('#738a4c','#7d9f50','#c9d168'))


def summer(p):
    r=p.rng
    # Two overlapping dry, grassy banks. No water, pools or horizontal ripples.
    hill=curve((15,110),(40,83),(117,34),(193,49),(293,68),(314,19),(421,55),
               (478,75),(514,157),(435,176),(340,204),(245,117),(146,182),
               (98,217),(55,204),(21,180),(-4,162),(-6,132),(15,110))
    bank(p,hill,(140,178,118),(122,158,106),(171,197,151),2)
    front=curve((19,153),(103,177),(145,96),(237,129),(353,167),(454,74),(478,137),
                (478,197),(413,195),(332,202),(236,220),(237,178),(143,207),
                (85,228),(34,218),(12,198),(-7,181),(-3,151),(19,153))
    bank(p,front,(166,190,120),(145,169,111),(178,197,137),2)
    for x,y,spread in [(96,112,62),(159,98,56),(239,113,45),(361,89,72),
                       (392,161,61),(307,177,36),(148,190,65),(91,203,46)]:
        for j in range(84):
            k=r.uniform(-1,1); a=x+k*spread; b=y+5*sin(k*6)+r.uniform(-6,7)
            size=(1-.7*abs(k))*r.uniform(4,16)
            p.fill([(a-2,b),(a-3,b-size*.62),(a-6,b-size),(a,b-size*.46),
                    (a+4,b-size*.8),(a+2,b)],r.choice(['#70984e','#85ae54','#aec66b','#659457']))
    # Low, broad meadow blades, rounded over at their tips. The flowers
    # nest in the leaves instead of standing on separate tall stems.
    for x,y,s in [(92,108,.63),(137,95,1),(216,111,.65),(347,86,.96),
                  (394,89,.59),(391,158,1.03),(286,181,.66),(146,191,.85),(93,203,.48)]:
        p.dot(x+3,y+1,24*s,4*s,'#6b954e')
        for k in range(4):
            a=x+(k-1.5)*13*s; b=y+r.uniform(-3,4)*s
            for sign in (-1,1,-1,1):
                h=r.uniform(7,21)*s; dx=sign*r.uniform(9,23)*s
                leaf=curve((a,b),(a+dx*.06,b-h*.94),(a+dx*.62,b-h*1.34),(a+dx,b-h),
                           (a+dx*.89,b-h*.35),(a+dx*.45,b+h*.04),(a,b))
                p.fill(leaf,r.choice(['#4e8352','#6c9d4c','#709e56','#89ad52']))
                p.line([(a,b-1),(a+dx*.41,b-h*.56),(a+dx*.82,b-h*.9)],'#b5cb69',1.04*s)
    for x,y,n in [(141,85,5),(91,102,2),(178,189,4),(212,162,3),(312,183,3),
                  (102,158,2),(364,83,4),(391,149,5),(280,96,3)]:
        for _ in range(n):
            a=x+r.uniform(-14,14); b=y+r.uniform(-5,7)
            p.seedling(a,b,1,('#668b52','#759e47','#c6d769'))
            c=r.choice(['#fff8ce','#fffce3','#ffd465'])
            size=r.uniform(.65,1.13)
            for j in range(5):
                t=j*2*pi/5
                p.dot(a+cos(t)*3*size,b-6+sin(t)*2.5*size,2.4*size,2.1*size,c)
            p.dot(a,b-6,1.9*size,1.7*size,'#db9d38')


def autumn(p):
    r=p.rng
    field=curve((23,105),(74,73),(158,91),(231,72),(338,67),(431,44),(465,84),
                (498,122),(445,160),(407,177),(341,212),(288,192),(190,202),
                (100,215),(52,199),(19,175),(-9,155),(-9,126),(23,105))
    bank(p,field,(198,158,78),(151,118,63),(202,187,131),3)
    # Unequal sweeps of young and mature grain; a broad, articulated silhouette.
    for i in range(11):
        y=87+10*i
        start=31+round(15*sin(i*.76))+max(0,6-i)*6
        end=439-round(17*sin(i*.81))-max(0,i-6)*18
        def wave(x):
            return y+sin(.018*x+i*.31)*11+5*sin(.039*x-i*.18)
        p.line([(x,wave(x)) for x in range(start,end,3)],'#ab7a38',9)
        for x in range(start,end,6):
            a=x+r.uniform(-1.6,1.6); b=wave(a)+r.uniform(-3,4)
            h=r.uniform(19,31)+max(0,2-i)*4.1*sin(a*.031)
            tilt=3+5*sin(.03*a+i*.25)+r.uniform(-2,2)
            tx=a+tilt; ty=b-h
            sun=sin(.04*a+i*.45)+r.uniform(-.8,.8)
            color=r.choice(['#edc664','#eab751','#f3d67b'] if sun>0 else ['#d59d35','#deae4c','#c78c37'])
            p.line([(a,b),(a+tilt*.3,b-h*.55),(tx,ty)],'#c59136',2.3)
            p.line([(a-.6,b-3),(a+tilt*.3-1,b-h*.55),(tx-.6,ty)],'#f4cc62',.9)
            p.fill([(a,b-2),(a-6,b-14),(a-3,b-12),(a+.4,b-5)],'#e9af41')
            p.line([(tx,ty+4),(tx+1,ty-5)],'#b8842d',4)
            for j in range(3):
                px=tx+j*.45; py=ty+3-j*3.2
                p.line([(px,py),(px-2.2,py-3)],color,2.6)
                p.line([(px+.2,py),(px+2.8,py-2.2)],color,2.2)
            p.line([(tx+.6,ty-3),(tx+2.8,ty-9)],'#ffdd84',1.35)
    for x,y in [(78,206),(103,210),(156,212),(277,204),(351,192),(400,186)]:
        for _ in range(7):
            a=x+r.uniform(-14,14); b=y+r.uniform(-4,4)
            p.line([(a,b),(a+r.uniform(2,8),b-r.uniform(1,6))],r.choice(['#c49546','#ffda83','#d7ac60']),1.8)


def forest(p):
    r=p.rng
    grove=curve((12,102),(46,59),(137,11),(221,60),(294,95),(358,11),(449,77),
                (501,101),(443,169),(392,174),(339,170),(299,243),(229,204),
                (167,177),(129,244),(34,193),(3,174),(6,152),(12,102))
    bank(p,grove,(85,126,91),(82,112,85),(118,153,121),2)
    for _ in range(125):
        x=r.uniform(39,428); y=r.uniform(68,192)
        p.dot(x,y,r.uniform(4,24),r.uniform(2,9),r.choice(['#648b5e','#416950','#527b5c','#729561']))
    # Tapering, forked root systems; highlights follow the grain instead of
    # outlining the perimeter like a road. Roots emerge from a mossy hollow.
    def root(start,width,*controls):
        nodes=curve(start,*controls)
        path=[(a[0]+(b[0]-a[0])*i/6,a[1]+(b[1]-a[1])*i/6)
              for a,b in zip(nodes,nodes[1:]) for i in range(6)]
        for dx,dy,scale,color in [(2,7,1.13,'#375647'),(0,3,1,'#534938'),
                                 (0,0,.92,'#776144'),(-1,-3,.65,'#917956'),
                                 (-2,-4,.25,'#ac9167')]:
            for j,(x,y) in enumerate(path):
                s=width*(1-j/len(path))**.83
                centre=x+dx,y+dy*s/width
                if j: p.line([last,centre],color,max(1,1.38*scale*s))
                p.dot(*centre,s*scale,s*scale*.68,color)
                last=centre
    root((153,87),32,(105,90),(121,149),(42,142))
    root((183,91),26,(207,99),(277,140),(286,77),(298,38),(342,51),(385,49))
    root((260,111),20,(301,160),(330,127),(350,93),(374,58),(398,133),(448,107))
    root((172,88),32,(133,125),(218,154),(103,179))
    root((162,138),12,(140,153),(141,126),(91,148))
    root((166,94),27,(231,88),(182,189),(314,178),(379,162),(346,208),(432,190))
    root((280,178),11,(245,183),(265,215),(221,208))
    # Broken low stump with a chipped rim; irregular growth rings, not a pit.
    for y1,rx,ry,c in [(85,47,24,'#584b38'),(79,48,26,'#796142'),(66,45,23,'#5f513a'),
                       (63,42,22,'#9f8058'),(62,38,19,'#b99a70')]:
        p.dot(163,y1,rx,ry,c)
    for j in (1,2,3):
        p.line([(160+sin(v*.16)*(j*10+2*sin(v*.7)),62+cos(v*.16)*5*j)
                for v in range(39)],'#947348',1.4)
    for i in (130,145,170,182,198):
        p.line([(i,77),(i+1,87),(i+6,94)],'#55493a',1.5)
    p.fill([(189,46),(170,62),(197,49)],'#574636')
    for x,y in [(92,115),(116,80),(157,94),(195,79),(220,142),(262,154),(120,90),(261,160),(339,107),(373,177),(191,129),(242,89),(330,56),(388,183),
                (309,91),(359,159),(415,103),(138,189),(314,196),(227,93)]:
        for _ in range(11):
            a=x+r.uniform(-17,17); b=y+r.uniform(-9,9)
            p.seedling(a,b,r.uniform(.7,1.4),('#365a45','#547d46','#8da654'))
    for x,y,s in [(113,160,.9),(124,166,.54),(345,135,1.04),(359,137,.64),(375,144,.47)]:
        p.dot(x+2,y,7*s,3*s,'#3a5741')
        p.dot(x,y-6*s,3.7*s,7*s,'#ddd196')
        p.dot(x,y-12*s,9*s,6*s,'#be6b48')
        p.dot(x-1,y-14*s,7.2*s,4*s,'#e59959')
        p.dot(x-3*s,y-15*s,2*s,1.4*s,'#ffe9ae')


def snow(p):
    # Layers have asymmetrical windward lips and blue-violet lee shadows.
    r=p.rng
    drifts=[
      ((12,128),(81,102),(107,21),(201,44),(288,65),(321,11),(404,48),
       (481,83),(488,133),(414,156),(304,180),(221,113),(150,165),
       (86,208),(-36,146),(12,128)),
      ((31,170),(123,167),(119,86),(221,86),(307,82),(355,130),(434,105),
       (495,86),(436,157),(375,167),(258,187),(257,130),(194,163),
       (138,193),(102,222),(31,170)),
      ((169,191),(244,152),(250,129),(335,156),(371,168),(405,164),(433,149),
       (487,124),(450,195),(403,203),(391,207),(380,218),(331,203),(263,177),(239,232),(169,191))]
    for coords in drifts:
        edge=curve(*coords)
        p.shade([(x+1,y+6) for x,y in edge],(92,111,145,118),5)
        for dy,col in [(7,'#b5c4d9'),(5,'#c8d7e8'),(3,'#dbe6f2'),(0,'#edf2fb')]:
            p.fill([(x,y+dy) for x,y in edge],col)
        p.line(edge[:38],'#fffefc',5)
        p.line([(x,y+4) for x,y in edge[5:29]],'#f8fbff',3)
    for x,y,s in [(126,142,1),(106,149,.53),(383,96,.72),(401,88,.39)]:
        p.dot(x+3,y+3,17*s,6*s,'#bccce2')
        p.dot(x,y-3*s,14*s,10*s,'#8997a5')
        p.dot(x-2*s,y-4*s,12*s,8*s,'#b2bac2')
        p.dot(x,y-8*s,14*s,7*s,'#d1e3f2')
        p.dot(x-1,y-10*s,13*s,6*s,'#fbfdff')
    for x,y in [(86,123),(157,78),(298,106),(325,188),(221,141),(364,62)]:
        for _ in range(7):
            a=x+r.uniform(-13,13); b=y+r.uniform(-5,6)
            p.dot(a,b,2,.96,'#dbe5f2')
            p.dot(a+.6,b-.65,1.7,.73,'#ffffff')


def ancient(p):
    r=p.rng
    base=curve((7,101),(96,26),(138,75),(212,52),(299,21),(349,76),(410,68),
               (484,59),(488,139),(421,161),(335,185),(366,236),(261,205),
               (194,182),(107,236),(26,171),(1,151),(0,127),(7,101))
    bank(p,base,(106,137,91),(92,122,86),(126,156,129),2)
    # Three broken, offset ledges. The stones are not a crossing or a staircase.
    slabs=[(73,100,76,42,8),(147,96,91,58,19),(245,83,82,54,21),(333,102,80,44,13),
           (398,117,57,40,9),(105,141,71,43,13),(209,129,131,75,22),
           (314,148,81,53,17),(370,166,53,37,11),(159,174,57,32,10),
           (249,181,86,32,14)]
    for i,(x,y,w,h,v) in enumerate(slabs):
        top=[(x+u*w+r.uniform(-4,4),y+z*h+r.uniform(-2,2))
             for u,z in [(-.49,-.20),(-.31,-.5),(.23,-.49),(.48,-.24),
                         (.47,.21),(.30,.44),(-.29,.48),(-.50,.27)]]
        p.fill([(a+2,b+v+5) for a,b in top],'#445c4f')
        for d,c in [(v,'#53685e'),(v-3,'#697c72'),(4,'#819084'),
                    (0,r.choice(['#9fa891','#abb197','#96a78e']))]:
            p.fill([(a,b+d) for a,b in top],c)
        p.line(top[-1:]+top[:4],'#c4c7a8',2)
        p.line(top[4:8],'#84937e',1.4)
        a,b=top[1] if i%2 else top[3]
        k=1 if i%2 else -1
        if i%3!=1:
            p.line([(a,b),(a+k*7,b+7),(a+k*4,b+9),(a+k*13,b+14)],'#667967',1.6)
        if i==6:
            spiral=[(x+cos(t*.24)*t*.93,y+sin(t*.24)*t*.55) for t in range(3,38)]
            p.line([(a,b+1.8) for a,b in spiral],'#ced1ae',4)
            p.line(spiral,'#677c66',3.7)
        for _ in range(6):
            a=x+r.uniform(-.37,.37)*w; b=y+r.uniform(-.32,.33)*h
            p.dot(a,b,r.uniform(.6,2),r.uniform(.45,1.2),'#838f77')
    for x,y in [(88,78),(102,135),(125,96),(203,82),(259,110),(313,90),
                (151,162),(202,190),(333,179),(393,133),(77,182),(358,122),(321,201)]:
        for _ in range(14):
            a=x+r.uniform(-20,18); b=y+r.uniform(-6,8)
            p.dot(a,b,5.7,2.7,'#55724d')
            p.dot(a,b-2,5.5,2.9,r.choice(['#91a552','#8b9f52','#779344']))
        for _ in range(3):
            p.seedling(x+r.uniform(-18,18),y+r.uniform(-4,7),1.2,('#465e3e','#678e49','#acbf61'))
    for x,y in [(118,90),(169,165),(310,88),(336,173)]:
        for j in range(2):
            stem=curve((x,y),(x+19,y+3),(x+8,y+25),(x+12+10*j,y+22+12*j))
            p.line(stem,'#49673b',1.5)
            for k in range(4,19,4):
                a,b=stem[k]
                p.seedling(a,b,.72,('#4d693c','#7c9845','#b1bd5d'))


REGIONS=(spring,summer,autumn,forest,snow,ancient)


def render(index):
    p=Plate(71093+index)
    REGIONS[index](p)
    return p.finish()


def export(root):
    for i,region in enumerate(REGIONS):
        image=render(i)
        key=region.__name__
        dest=Path(root)/key/'vistas'/(key+'_landform.png')
        dest.parent.mkdir(parents=True,exist_ok=True)
        buf=BytesIO()
        image.save(buf,format='PNG',optimize=True)
        payload=buf.getvalue()
        dest.write_bytes(payload)
        print(key,len(payload),sha256(payload).hexdigest())


if __name__=='__main__':
    import sys
    export(sys.argv[1])
