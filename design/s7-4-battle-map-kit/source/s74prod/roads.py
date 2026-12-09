#!/usr/bin/env python3
"""S7-4 production swatches. Pure procedural source, 512², RGBA-free, periodic XY."""
from pathlib import Path
import math
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

N = 512
Y, X = np.indices((N, N), dtype=np.float32)
HERE = Path(__file__).resolve().parent
DEST = HERE / "pack" / "assets"
# Base values sampled from lit slabs of the finalized battle boards; metal/light colors are excluded.
PALETTE = {
    # center, edge, warm/cool washed pigment, pale chip, dark chip, paver tone, dispersion
    "spring": ((213,194,164),(184,164,122),(12,8,-1),(241,221,186),(163,139,100),(223,201,170),1.00),
    "summer": ((205,196,165),(178,170,133),(-2,5,8),(234,227,195),(151,142,112),(220,210,183),.95),
    "autumn": ((200,177,145),(178,150,112),(11,3,-5),(234,207,169),(145,115,84),(213,180,147),1.20),
    "forest": ((200,179,146),(170,148,117),(9,3,-5),(230,205,164),(143,122,95),(200,180,157),1.05),
    "snow": ((209,200,208),(185,177,195),(2,-2,8),(232,225,232),(166,155,174),(193,182,196),.70),
    "ancient": ((167,171,162),(144,145,132),(-4,5,-3),(196,200,185),(111,121,111),(153,161,155),.91),
}

def smooth(x, a, b):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)

def cyclic(arr):
    return ((arr+N/2) % N)-N/2

def noise(r, sigma):
    a = gaussian_filter(r.standard_normal((N,N), dtype=np.float32), sigma, mode="wrap")
    return a / max(1e-9,np.std(a))

def paint(img, bounds, rgb, alpha):
    ys, xs = bounds
    dst = img[ys[:,None],xs[None,:],:]
    alpha = alpha[...,None]
    img[ys[:,None],xs[None,:],:] = dst*(1-alpha) + np.broadcast_to(rgb,dst.shape)*alpha

def feature(img, x, y, rx, ry, rgb, mix, angle, phase=0, chip=True):
    """A soft hand-cut aggregate; wrapped indexing clips features across no borders."""
    span = int(math.ceil(max(rx,ry)*2.4+4))
    arrx=np.arange(math.floor(x)-span,math.floor(x)+span+1)
    arry=np.arange(math.floor(y)-span,math.floor(y)+span+1)
    dx=(arrx[None,:]-x)
    dy=(arry[:,None]-y)
    c,s=math.cos(angle),math.sin(angle)
    u=(dx*c+dy*s)/rx
    v=(-dx*s+dy*c)/ry
    t=np.arctan2(v,u)
    rr=(np.abs(u)**2.25+np.abs(v)**2.25)**(1/2.25)
    rr+=.11*np.sin(t*3+phase)+.062*np.cos(t*5-2*phase)+.025*np.cos(t*8+phase*.6)
    ff=smooth(1.24-rr,.06,.85)*mix
    bounds=(arry%N,arrx%N)
    if chip:
        ring=smooth(1.53-rr,.06,.35)*(1-smooth(1.08-rr,.01,.29))
        # A broad clay-colored contact from upper left. No cast shadows baked.
        shade=np.clip( .19 + .51*(dx/max(1,rx)+dy/max(1,ry)), 0, .84 )
        paint(img,bounds,np.asarray(rgb)-np.asarray([36,34,28]),ring*shade*mix*.44)
        light=4+np.clip((-u*.5-v*.63)*11,-8,8)
        paint(img,bounds,np.asarray(rgb)+light[...,None],ff)
    else:
        paint(img,bounds,np.asarray(rgb),ff)

def paver(img, x, y, w, h, rgb, r, ancient, strength=1.0):
    """Rounded irregular pavers seen under a soft key, with pitting masked inside the tile."""
    h*=.5;w*=.5
    a=r.uniform(-.26,.26) if ancient else r.uniform(-.12,.12)
    span=int(max(w,h)*1.9+9)
    ax=np.arange(int(x)-span,int(x)+span+1)
    ay=np.arange(int(y)-span,int(y)+span+1)
    dx=ax[None,:]-x;dy=ay[:,None]-y
    u=(dx*math.cos(a)+dy*math.sin(a));v=(-dx*math.sin(a)+dy*math.cos(a))
    # Rounded rectangle with slight wear; signed distance in pixel space.
    cr=min(w,h)*r.uniform(.20,.47)
    nu=np.abs(u)+.50*np.sin(v*.37+r.uniform(0,6))-(w-cr)
    nv=np.abs(v)+.46*np.sin(u*.26+r.uniform(0,6))-(h-cr)
    d=np.hypot(np.maximum(nu,0),np.maximum(nv,0))+np.minimum(0,np.maximum(nu,nv))-cr
    bounds=(ay%N,ax%N)
    contact=1-smooth(d-.80-.30*np.clip(u/max(1,w)+v/max(1,h),-2,2),-.40,2.2)
    paint(img,bounds,rgb-np.array([19,18,20]),contact*.60*strength)
    inner=1-smooth(d,-.56,.61)
    highlight=np.clip((-u/w*.48-v/h*.67)*8,-8,8)
    pits=2*noise_patch(r,d.shape)
    rim=(1-smooth(np.abs(d+1.0),.2,2.1))*np.clip(-u/w*.40-v/h*.53,-.5,.8)*13
    paint(img,bounds,rgb+(highlight+pits+rim)[...,None],inner*.87*strength)

def noise_patch(r, shape):
    return gaussian_filter(r.standard_normal(shape,dtype=np.float32),.83,mode='reflect')*3.0

def ground(key, shoulder=False):
    ctr,out,hu,pebble,dark,paving,disp = PALETTE[key]
    r=np.random.default_rng(870025 + list(PALETTE).index(key)*201+int(shoulder)*133)
    ctr=np.array(out if shoulder else ctr,np.float32)
    broad=noise(r,46.0)
    fleck=noise(r,9.0)
    grit=noise(r,1.72)
    micro=noise(r,.51)
    wash=np.tanh(broad*1.05)
    # Sand/clay grains remain distinct even on a bilinear game sample; no directional floorplan.
    if key=="autumn":
        furrow = noise(r,(17,7))
        gritty=2.7*wash+2.2*fleck+1.05*grit+.41*micro+2.5*furrow
    elif key=="snow":
        gritty=2.4*wash+1.25*fleck+.85*grit+.27*micro
    else:
        gritty=3.5*wash+1.9*fleck+1.15*grit+.49*micro
    gritty *= disp*(1.13 if shoulder else 1.0)
    img=ctr.reshape(1,1,3) + wash[...,None]*np.asarray(hu)*.31 + gritty[...,None]*np.asarray([1.0,1.015,.965])
    # Muted mineral cloudlets pool in irregular little patches.
    patch=smooth(noise(r,(15,21)),.45,1.85)
    pigment=np.asarray([4,6,-1] if key in ("spring","forest","ancient") else [4,-1,-2])
    img=img+patch[...,None]*pigment*(1.4 if shoulder else .7)
    if key in ('snow','ancient'):
        rows=[39,110,185,258,339,412,485]
        for row,by in enumerate(rows):
            cnt=8 if key=='snow' else 7
            for col in range(cnt):
                if r.random() < (.32 if not shoulder else .60): continue
                x=(col+.5*(row%2))*N/cnt+r.uniform(-14,14)
                y=by+r.uniform(-17,17)
                w=r.uniform(21,39) if key=='snow' else r.uniform(28,50)
                h=r.uniform(10,19) if key=='snow' else r.uniform(15,25)
                clr=np.array(paving)+r.uniform(-9,9)+(0 if not shoulder else -.5*(np.array(PALETTE[key][0])-ctr))
                paver(img,x,y,w,h,clr,r,key=="ancient",.81 if key=="snow" else .66)
    # Aggregate intentionally varied by zone so spring reads as compact earth, not a pebble beach.
    count=(226 if key in ("spring","summer","autumn") else 282 if key=="forest" else 155)
    count=int(count*(1.48 if shoulder else 1))
    for i in range(count):
        x,y = r.uniform(0,N,2)
        s = r.uniform(.6,3.2)*(1.32 if shoulder else 1.0)
        ratio = r.uniform(.45,1.)
        if i%9 == 0: s *= 1.55
        warm = (r.random() > .41)
        clr=np.array(pebble if warm else dark)+r.uniform(-14,14)
        amount = r.uniform(.17,.64)*(1.11 if shoulder else 1.0)
        feature(img,x,y,s,s*ratio,clr,amount,r.uniform(0,math.pi),r.uniform(0,6))
    return img

def wood(key):
    r=np.random.default_rng(30949 if key=="forest" else 35512)
    base=np.array((210,173,140) if key=="forest" else (213,181,149),dtype=np.float32)
    deep=np.array((130,91,66) if key=="forest" else (151,110,76),dtype=np.float32)
    # Each plank occupies an X interval. Different milled widths preserve the long hand-cut timber feel.
    n=22 if key=="forest" else 21
    lengths=r.uniform(.90,1.10,n)
    end=np.concatenate([[0],np.cumsum(lengths/lengths.sum()*N)])
    phase=(X+(end[1]-end[0])*.44)%N
    jo=np.searchsorted(end[1:],phase,side="right")
    a=end[jo];b=end[np.minimum(jo+1,n)]
    lo=phase-a;hi=b-phase;xx=np.minimum(lo,hi)
    wobble=np.sin(2*np.pi*Y/N*5+jo*.31)*.38+np.sin(2*np.pi*Y/N*11+jo*.87)*.18
    # Separate flat-stained planks with warm bevels and a shallow shadow between them.
    waviness=np.where(lo<hi,wobble,-wobble)
    seam=1-smooth(xx+waviness,.28,1.97)
    near_left=np.exp(-((lo-wobble-2.2)/1.47)**2) * 4.7
    near_right=np.exp(-((hi+wobble-1.9)/1.7)**2) * -7.2
    broadgrain=noise(r,(55,1.25))
    finegrain=noise(r,(18.4,.54))
    gathered=noise(r,(26.0,4.25))
    ptones=r.normal(0,8.1,n).clip(-13,14)
    stress=3.5*np.tanh(gathered*.93)
    grain=2.9*broadgrain+1.12*finegrain+.62*noise(r,1.15)
    figure=(np.cos(2*np.pi*phase/4.6 + 1.2*np.sin(2*np.pi*Y/N*3+jo*.71)+(lo<hi)*.11))*.8
    tint=ptones[jo]*.98+near_left+near_right+stress+grain+figure
    img=base+tint[...,None]*np.array([1.07,1.08,1.07],np.float32)
    img=img*(1-seam[...,None]*.83)+deep*(seam[...,None]*.83)
    # Small transverse ring knots laid away from board seams; elongated grain follows the board, not lane.
    for n0 in range(n):
        for j in range(1+(n0%3==1)):
            x=(end[n0]+(end[n0+1]-end[n0])*r.uniform(.40,.63)-(end[1]-end[0])*.44)%N
            y=r.uniform(0,N)
            s=r.uniform(1.5,2.8)
            angle=math.pi/2+r.uniform(-.11,.11)
            for k in [3,2,1]:
                feature(img,x,y,s*(1.55+.35*k),s*k*.54,base+np.array([-20,-26,-31]),.11+.032*k,angle,j+.2,False)
            feature(img,x,y,s*1.25,s*.50,deep,.32,angle,.4,False)
    return img

def save(data, key, slug):
    path=DEST/key/(slug+".png")
    path.parent.mkdir(parents=True,exist_ok=True)
    Image.fromarray(np.rint(data).clip(0,255).astype(np.uint8),"RGB").save(path,optimize=True)
    return path

def verify(p):
    with Image.open(p) as f:
        assert f.size==(N,N) and f.mode=='RGB'
        a=np.asarray(f,dtype=np.float32)
        stats=[]
        for axis in [0,1]:
            before=np.take(a,-1,axis=axis)
            after=np.take(a,0,axis=axis)
            wrap=float(np.mean(abs(before-after)))
            near=float(np.mean(abs(np.diff(a,axis=axis))))
            if wrap>max(near*2.15,4.35):
                raise AssertionError(f"Nonperiodic looking edge: {p.name} {axis}: wrap {wrap:.2f} versus inside {near:.2f}")
            stats.append(f"{wrap:.2f}/{near:.2f}")
        print(f"{str(p.relative_to(DEST)):32s} 512×512 RGB; wrap/interior Δ Y,X: {', '.join(stats)}")

if __name__=="__main__":
    paths=[]
    for theme in PALETTE:
        paths.append(save(ground(theme),theme,'road_tile'))
        paths.append(save(ground(theme,True),theme,'road_shoulder_tile'))
    for theme in ('summer','forest'):
        paths.append(save(wood(theme),theme,'bridge_tile'))
    for p in paths:verify(p)
