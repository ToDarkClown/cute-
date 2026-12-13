"""Create the two original G001-only scene textures (Pillow, no external art)."""
from PIL import Image, ImageDraw, ImageFilter
from random import Random
S = 2

def xy(coords):
    return [int(round(x*S)) for x in coords]

def curve(points, n=28):
    out=[points[0]]
    for i in range(0,len(points)-1,3):
        a,b,c,d=points[i:i+4]
        for j in range(1,n+1):
            t=j/n; u=1-t
            out.append(tuple(a[k]*u**3+3*b[k]*u*u*t+3*c[k]*u*t*t+d[k]*t**3 for k in (0,1)))
    return out

def poly(d,p,color):
    d.polygon([tuple(xy(a)) for a in p],fill=color)

def ellipse(d,x,y,rx,ry,c):
    d.ellipse(xy([x-rx,y-ry,x+rx,y+ry]), fill=c)

def line(d,p,c,w=1):
    d.line([tuple(xy(a)) for a in p], fill=c, width=max(1,round(w*S)),joint="curve")

def opening_road_soil(im):
    """Quiet, mottled earth under G001's raised shoulder, not roadside objects."""
    rng=Random(61301)
    # Bake distance from the existing rounded lane in half-pixels. Only the
    # terrain changes; Godot still draws the full ribbon and all road details.
    distance=Image.new('L',im.size,255); d=ImageDraw.Draw(distance)
    bends=[(426.8,256),(452,256),(452,281.2),(452,286.8),(452,312),(477.2,312)]
    route=[(-55,256)]
    for a,b,c in (bends[:3],bends[3:]):
        for i in range(11):
            t=i/10; u=1-t
            route.append(tuple(a[j]*u*u+2*b[j]*u*t+c[j]*t*t for j in (0,1)))
    route.append((862,312))
    path=[tuple(xy(pt)) for pt in route]
    for r in range(53*S,19*S,-1):
        d.line(path,fill=r,width=r*2,joint='curve')
    # Width follows small, elongated erosion pockets with a finer broken edge.
    def noise(w,h):
        return Image.frombytes('L',(w,h),rng.randbytes(w*h)).resize(im.size,Image.Resampling.BICUBIC)
    broad,flakes,fine=noise(23,28),noise(114,123),noise(382,441)
    reach,loam,crumb,grit=distance.load(),broad.load(),flakes.load(),fine.load()
    layer=Image.new('RGBA',im.size); pixels=layer.load()
    pads=((172,200),(284,312),(396,200),(396,312),(508,256),(564,368),(676,256),(788,368))
    def soft(a):
        a=min(1.,max(0.,a))
        return a*a*(3-2*a)
    for ix in range(805*S):
        x=ix/S
        nearby=[p for p in pads if abs(x-p[0])<44]
        for iy in range(201*S,366*S):
            dist=reach[ix,iy]/S
            if not 20<dist<53: continue
            y=iy/S
            weight=soft((805-x)/52)*soft((dist-20)/5)*soft((53-dist)/8)
            for px,py in nearby:
                weight*=soft((((x-px)**2+(y-py)**2)**.5-28)/12)
            a,b,c=[(tex[ix,iy]-128)/128 for tex in (loam,crumb,grit)]
            width=36+9*a+6*b+3*c
            edge=soft((width+9-dist)/17)*.65+soft((width+1-dist)/4)*.35
            fade=soft((dist-28)/17)
            # Separate worn pockets, with small exposed areas at the entrance
            # and the outside of each turn. The straight runs stay mostly green.
            entry=soft(1-abs(x-31)/72)
            turn=max(soft(1-abs(x-449)/51)*soft((262-y)/35),
                     soft(1-abs(x-476)/71)*soft((y-302)/35))
            wear=max(soft((a+.10+.18*b)/.75),entry,turn)
            opacity=weight*edge*wear*(.43+.09*a+.06*b+.05*c)
            if opacity<.004: continue
            grain=int(9*b+14*c+rng.uniform(-17,17))
            pixels[ix,iy]=(int(206-35*fade)+grain,184+grain,138+grain,round(255*opacity))
    im.alpha_composite(layer)

def opening_verges(im):
    """Low flowering meadow at the bottom right of G001."""
    rng=Random(1001)  # Independent of the pond, furrows and reeds.
    wash=Image.new('RGBA',im.size); d=ImageDraw.Draw(wash)
    # The meadow runs off-screen. Two soft, uneven contours keep the grass low.
    meadow=curve([(620,550),(654,525),(694,524),(707,501),
                  (729,464),(775,499),(810,473),(852,440),(890,473),(962,420)])
    poly(d,meadow+[(970,555)],(102,143,69,68))
    lip=curve([(684,553),(724,523),(755,514),(780,522),
               (818,535),(840,484),(893,490),(913,492),(947,455),(970,460)])
    poly(d,lip+[(970,555)],(87,127,68,75))
    im.alpha_composite(wash.filter(ImageFilter.GaussianBlur(4*S)))

    detail=Image.new('RGBA',im.size); d=ImageDraw.Draw(detail)
    def tuft(x,y,h):
        ellipse(d,x+.7,y+.7,h*.8,h*.23,(66,99,46,84))
        for i,c in enumerate(((82,119,52,202),(122,154,65,222),(98,138,57,214),
                              (150,173,78,230),(105,138,55,222))):
            a=x+(i-2)*h*.15; b=y+rng.uniform(-1,.5)
            tip=(a+(i-2)*h*.26+rng.uniform(-1,1),b-h*rng.uniform(.54,1.1))
            poly(d,[(a-h*.16,b),tip,(a+h*.16,b)],c)
            line(d,[(a,b-1),tip],(204,205,118,139),.55)
    # Preserve the approved clover positions, independent of the old verge art.
    for _ in range(795): rng.random()
    # Small clover islands and cream daisies; let the larger flowering stems
    # already in the scene dominate. Avoid a repeated band across the bottom.
    for x,y,r,n in [(693,514,12,4),(744,493,28,14),(772,506,13,4),
                    (815,477,11,3),(854,484,20,9),(881,518,17,6),(899,506,9,2)]:
        for _ in range(n):
            a=x+r*rng.uniform(-1,1); b=y+r*rng.uniform(-.35,.35)
            s=rng.uniform(.62,1.3)
            ellipse(d,a+1,b+1,s*5,s*2,(58,93,47,78))
            for dx,dy,c in [(-2,-1,(96,140,63,218)),(1.7,-1.5,(122,161,67,229)),
                            (0,-3.4,(169,187,88,228))]:
                ellipse(d,a+dx*s,b+dy*s,2.3*s,1.6*s,c)
        tuft(x-r*.68,y+3,8)
        tuft(x+r*.5,y-2,6)
    for x,y,s in [(687,512,.67),(737,484,1.1),(745,489,.69),(758,488,.94),
                  (840,479,.8),(862,476,1.05),(873,513,.83),(883,515,.65)]:
        line(d,[(x+1,y+6*s),(x,y)],(79,119,48,210),1)
        ellipse(d,x+.5,y+1,3.6*s,2.6*s,(119,116,69,135))
        for dx,dy in [(0,-1.85),(-2,-.45),(2,-.45),(-1.22,1.45),(1.22,1.45)]:
            ellipse(d,x+dx*s,y+dy*s,1.55*s,1.45*s,(255,247,206,248))
        ellipse(d,x,y,1.35*s,1.25*s,(232,163,64,255))
    im.alpha_composite(detail)

def surface():
    im=Image.new('RGBA',(1920,1080)); rng=Random(613)
    def land(p,c,noise=0,grain=False):
        layer=Image.new('RGBA',im.size); d=ImageDraw.Draw(layer)
        poly(d,p,c)
        if grain:
            for _ in range(20000):
                x,y=rng.uniform(0,960),rng.uniform(0,540)
                ix,iy=xy([x,y]); ix,iy=min(ix,1919),min(iy,1079); px=layer.getpixel((ix,iy))
                if not px[3]: continue
                v=rng.randrange(-noise,noise+1)
                d.point((ix,iy),fill=tuple(min(255,max(0,k+v)) for k in px[:3])+(px[3],))
        im.alpha_composite(layer)
        return layer
    terrace=curve([(-28,173),(70,171),(127,156),(199,155),(279,153),(304,144),(350,115),(397,86),(428,51),(430,-20)])+[(435,-28),(-28,-28)]
    apron=curve([(-30,187),(75,182),(124,167),(217,164),(293,164),(332,151),(370,121),(415,87),(439,46),(442,-25)])+[(451,-30),(-30,-30)]
    land(apron,(137,159,99,194),14,True)
    rim=[(x,y+5) for x,y in terrace]
    land(rim,(117,99,63,210),13,True)
    crop=land(terrace,(155,127,85,255),18,True)
    wash=Image.new('RGBA',im.size); d=ImageDraw.Draw(wash)
    for row in range(13):
        y=-9+row*14
        points=[(x,y-12*(1-((x-112)/155)**2)*.63+max(0,x-165)*.108) for x in range(-30,471,5)]
        line(d,[(x,v+4) for x,v in points],(102,78,50,125),5)
        line(d,points,(218,178,122,120),3)
        for x,v in points[::3]:
            x+=rng.uniform(-3,3); v+=rng.uniform(-2.2,2.2)
            ellipse(d,x+1.2,v+2.2,3.3,1.6,(84,74,49,110))
            ellipse(d,x-2.0,v,2.6,1.3,(78,113,61,245))
            ellipse(d,x+1.6,v-1.35,2.7,1.5,(108,145,72,246))
            ellipse(d,x-.25,v-2.25,1.4,1.3,(163,184,104,244))
    from PIL import ImageChops
    wash.putalpha(ImageChops.multiply(wash.getchannel('A'),crop.getchannel('A'))); im.alpha_composite(wash)
    garden=curve([(388,155),(411,118),(459,109),(504,113),(556,100),(637,111),(654,142),(679,163),(639,180),(611,176),(524,182),(470,178),(423,176),(404,173),(396,165),(388,155)])
    land(garden,(179,162,111,182),12,True)
    wash=Image.new('RGBA',im.size); d=ImageDraw.Draw(wash)
    line(d,curve([(426,159),(461,170),(485,163),(506,151),(522,145),(539,145),(553,149)]),(199,177,132,154),7)
    for x in range(430,549,8):
        y=155+min(7,(515-x)*.09); ellipse(d,x,y,2.3,1,(143,124,90,85))
    im.alpha_composite(wash)
    hill=curve([(-12,354),(36,347),(124,338),(169,373),(206,401),(223,419),(248,454),(276,499),(275,527),(301,555)])+[(320,570),(-16,570)]
    land(hill,(133,161,109,212),20,True)
    lower=curve([(-18,397),(29,389),(101,396),(144,421),(191,442),(204,473),(224,513),(233,532),(233,549),(246,566)])+[(255,570),(-25,570)]
    land(lower,(102,140,98,227),20,True)
    edge=curve([(-20,432),(40,414),(76,416),(123,436),(168,453),(188,486),(205,519),(214,538),(211,555),(216,573)])+[(233,580),(-25,580)]
    land(edge,(186,184,132,244),15,True)
    water=curve([(-22,442),(41,426),(74,426),(117,446),(153,460),(178,489),(193,522),(202,540),(203,556),(211,575)])+[(220,580),(-27,580)]
    watermask=land(water,(107,160,148,247),15,True)
    wash=Image.new('RGBA',im.size); d=ImageDraw.Draw(wash)
    for _ in range(64):
        x,y=rng.uniform(-10,210),rng.uniform(433,550); sz=rng.uniform(3,10)
        line(d,[(x-sz,y),(x,y-1.6),(x+sz*.55,y)],(190,218,193,rng.randrange(32,102)),rng.uniform(.6,1.6))
    for x,y,rx in [(47,474,6),(56,482,4.3),(107,491,5),(150,512,6)]:
        ellipse(d,x+1,y+1,rx,rx*.63,(76,126,92,228));ellipse(d,x,y,rx,rx*.61,(133,174,103,247));line(d,[(x,y),(x+rx*.7,y-2)],(197,211,143,170))
    wash.putalpha(ImageChops.multiply(wash.getchannel('A'),watermask.getchannel('A'))); im.alpha_composite(wash)
    wash=Image.new('RGBA',im.size); d=ImageDraw.Draw(wash)
    for x,y in [(12,432),(29,427),(86,435),(132,451),(153,469),(191,504),(199,537),(10,395),(200,443),(254,502),(6,367),(177,395)]:
        for _ in range(rng.randint(2,5)):
            a=x+rng.uniform(-4,6); b=y+rng.uniform(-1,3); h=rng.uniform(3,9)
            line(d,[(a,b),(a-1,b-h*.6),(a+rng.uniform(-5,4),b-h)],rng.choice([(81,116,71,170),(126,150,79,214),(178,168,96,185)]),rng.uniform(.55,1.2))
    im.alpha_composite(wash)
    opening_verges(im)
    opening_road_soil(im)
    return im.resize((960,540),Image.Resampling.LANCZOS)

def windmill():
    im=Image.new('RGBA',(288,352)); d=ImageDraw.Draw(im); rng=Random(41)
    sh=Image.new('RGBA',im.size); q=ImageDraw.Draw(sh); ellipse(q,75,153,31,9,(61,54,38,115)); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    poly(d,[(48,145),(55,70),(83,66),(95,140),(79,153),(55,153)],'#6e5143')
    poly(d,[(54,144),(60,73),(77,69),(81,143),(72,151),(56,149)],'#d2ae74')
    poly(d,[(77,71),(87,72),(94,139),(80,148)],'#a27855')
    for k in range(7):
        y=90+k*8; line(d,[(59-k*.65,y),(79+k*.42,y+1),(90+k*.52,y-5)],'#996d4f',1.05)
        line(d,[(61-k*.65,y-1),(76+k*.42,y)],'#efd39b',.65)
    for p in [[(54,144),(81,145),(77,150),(52,150)],[(58,139),(80,140),(81,143),(54,144)]]:
        poly(d,p,'#80705a')
    poly(d,[(63,147),(64,130),(67,125),(72,126),(75,132),(75,145)],'#6f5041')
    poly(d,[(65,145),(66,132),(69,129),(72,132),(72,145)],'#ab7861')
    ellipse(d,70,139,.8,.85,'#f3d797')
    poly(d,[(48,76),(49,67),(68,45),(88,49),(101,69),(96,76),(69,80)],'#664737')
    poly(d,[(49,70),(69,46),(84,52),(75,73),(54,77)],'#a76149')
    poly(d,[(69,46),(88,50),(101,69),(77,74),(83,55)],'#7d4d3b')
    for p in [[(52,69),(75,70),(97,66)],[(58,62),(78,63),(94,59)],[(63,56),(82,57),(90,54)]]:
        line(d,p,'#d58c61',1.15)
    arm=Image.new('RGBA',im.size); a=ImageDraw.Draw(arm)
    for k in range(4):
        import math
        ang=math.radians(25+90*k)
        def pos(u,v): return (73+u*math.cos(ang)-v*math.sin(ang),76+u*math.sin(ang)+v*math.cos(ang))
        line(a,[pos(0,3),pos(0,-64)],'#704d38',3.7)
        p=[pos(1,-14),pos(-12,-20),pos(-12,-64),pos(1,-67)]
        poly(a,p,'#885e44')
        poly(a,[pos(.1,-17),pos(-10.5,-21),pos(-10.5,-62),pos(0,-65)],'#e3cf9a')
        for z in [23,33,43,53,62]:
            line(a,[pos(-11,-z),pos(0,-z-1)],'#ac8f65',.9)
            line(a,[pos(-9.5,-z+1.6),pos(-1,-z+.6)],'#f6e5b9',.65)
    im.alpha_composite(arm); d=ImageDraw.Draw(im)
    ellipse(d,73,76,6,6,'#614733');ellipse(d,72,75,4.5,4.5,'#c18f59');ellipse(d,71,74,1.2,1.15,'#efd295')
    for _ in range(3500):
        x,y=rng.randrange(288),rng.randrange(352); p=im.getpixel((x,y))
        if p[3]>200:
            v=rng.randrange(-13,15); im.putpixel((x,y),tuple(max(0,min(255,k+v)) for k in p[:3])+(p[3],))
    return im

if __name__ == '__main__':
    import sys
    from pathlib import Path
    o=Path(sys.argv[1]);o.mkdir(parents=True,exist_ok=True)
    surface().save(o/'g001_intro_terrain.png',optimize=True)
    windmill().save(o/'g001_intro_windmill.png',optimize=True)

