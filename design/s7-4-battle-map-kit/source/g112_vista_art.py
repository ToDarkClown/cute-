"""G112 diorama terrain and keyed layout. Original, deterministic procedural landforms.
Run with Python, Pillow and NumPy from the project root. No captured map pixels,
actors, gameplay surfaces or buildings are baked into this transparent texture.
"""
from pathlib import Path
import json, math, hashlib, io, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path.cwd()
BOARD = (960, 540)
W, H = BOARD
S = 3
rng = random.Random(112101)
rand = np.random.default_rng(112101)
p = ROOT / "game"
src = ROOT / "design/s7-4-battle-map-kit/assets/autumn/vistas/g112_terrain.png"
dst = p / "assets/garden_guard_s7_4/autumn/vistas/g112_terrain.png"
out = p / "data/s7_vistas/g112.json"
# Scene groups in painter's order; no decorative pickup or actor placed on the route.
props = [
    ("s74_autumn_hero_harvest_apple_tree",585,12,113,104),
    ("s74_autumn_hero_copper_barn",707,37,144,99),
    ("s74_autumn_sprite_008",855,25,90,93),
    ("s74_autumn_sprite_007",622,118,77,71),
    ("s74_autumn_hero_apple_crate",710,139,31,28),
    ("s74_autumn_hero_apple_crate",742,147,24,22),
    ("s5_scene_prop_barrel",818,137,31,31),
    ("s74_autumn_hero_wheat_bale",200,154,42,31),
    ("s5_scene_prop_haystack",243,132,59,59),
    ("s74_autumn_hero_wheat_bale",283,192,36,26),
    ("s5_scene_prop_bucket",314,449,33,33),
    ("s5_scene_prop_crate",349,437,46,46),
    ("s74_autumn_sprite_037",795,440,90,83),
    ("s74_autumn_hero_harvest_apple_tree",886,407,73,68),
]
data = {"level":"G112","terrain":"s74_g112_vista_terrain",
        "sprites":[{"alias":a,"anchor_board_px":[x,y],"pivot_px":[0,0],"draw_size_board_px":[w,h]}
                   for a,x,y,w,h in props]}

def smooth(t):
    t = np.clip(t, 0., 1.)
    return t*t*(3.-2.*t)
def noise(nx,ny):
    z = rand.normal(0.,1.,(ny,nx)).astype(np.float32)
    return np.array(Image.fromarray(z).resize(BOARD,Image.Resampling.BICUBIC))
y,x = np.mgrid[0:H,0:W].astype(np.float32)
broad = noise(14,11)
grain = noise(113,77)
bump = noise(40,24)
grit = noise(W,H)
mottle = broad*4.8 + bump*2.5 + grain*1.7
outdoors = Image.new("RGBA",BOARD)
def wash(colour,opacity,texture=1.):
    c = np.array(colour,dtype=np.float32)
    z = np.empty((H,W,4),np.uint8)
    z[:,:,:3] = np.clip(c+(mottle*texture)[:,:,None],0,255)
    z[:,:,3] = np.clip(255*opacity,0,255)
    outdoors.alpha_composite(Image.fromarray(z))
def interior(d,start=0,softness=10):
    return smooth(.5+(d-start)/softness)
def patch(a,b,r,s):
    return (1-np.sqrt(((x-a)/r)**2+((y-b)/s)**2))*min(r,s)
# Cropped ridge with a sunlit field, curving earthen bank and mellow grassy apron.
ridge=173-.136*x-.00056*x*x+7*np.sin(x/66)-y+broad*2.1+bump*1.7+grain*.75
wash((151,149,86),.51*interior(ridge,-32,54))
wash((125,120,73),.64*interior(ridge,-14,11))
wash((174,164,83),.85*interior(ridge,-8,6))
wash((236,194,98),.84*interior(ridge,-1,6))
wash((166,107,58),.94*interior(ridge,3,4))
wash((206,151,67),.95*interior(ridge,8,6))
# Threshing area and orchard. The edges use worn grass, not outlines or paths.
bay = patch(268,170,93,48) + broad*4+bump*2+grain
wash((180,147,82),.57*interior(bay,-10,28))
wash((226,186,109),.76*interior(bay,0,12))
wash((241,208,128),.48*interior(bay,8,15))
orch = np.maximum(patch(827,55,285,124),patch(731,113,154,80))+bump*3+grain
wash((136,139,76),.54*interior(orch,-9,45))
wash((149,154,77),.60*interior(orch,8,24))
wash((178,173,93),.42*interior(orch,24,26))
yard = patch(774,122,111,61)+bump*4+grain
wash((161,117,79),.42*interior(yard,-2,23))
wash((215,168,103),.79*interior(yard,3,15))
wash((235,198,138),.73*interior(yard,11,13))
# Fragments of grassy scallops at the near edge; open in the middle.
hill=patch(931,552,216,122)+broad*5+bump*3
wash((136,145,74),.53*interior(hill,-8,46))
wash((130,133,71),.47*interior(hill,12,15))
wash((177,164,84),.66*interior(hill,26,13))
# Fertile low bank. The warm beds are built under the rambling vines, not as paths.
squash = patch(85,551,249,126) + 10*np.sin(x/74)+bump*2.7+grain
wash((161,148,76),.55*interior(squash,-17,35))
wash((136,134,66),.74*interior(squash,-3,13))
wash((177,157,82),.86*interior(squash,5,8))
wash((164,113,66),.89*interior(squash,14,8))
wash((187,133,73),.79*interior(squash,24,13))
work=patch(352,472,64,30) + 3*bump+grain
wash((191,152,96),.6*interior(work,-5,20))
# Dappled shadows under future sprites, attached to their footprints, not their tops.
for a,xx,yy,w,h in props:
    foot=yy+h*.89
    tree = ("sprite_" in a or "apple_tree" in a)
    if tree:
        shade=patch(xx+.59*w,foot-.06*h,.51*w,.20*h)+bump*1.6+grain*.6
        wash((99,95,57), .43*interior(shade,-3,13))
        wash((93,78,51), .20*interior(shade,2,8))
    shade=patch(xx+w*.5,foot,w*.45,max(3,h*.08))
    wash((98,73,43),.44*interior(shade,-1,max(3,h*.073)))
ink = Image.new("RGBA",(W*S,H*S))
d = ImageDraw.Draw(ink)
def pt(u,v): return (round(u*S),round(v*S))
def line(points,c,w=1):
    d.line([pt(*p) for p in points],fill=c,width=max(1,round(S*w)),joint="curve")
def oval(u,v,hx,hy,c):
    d.ellipse((pt(u-hx,v-hy),pt(u+hx,v+hy)),fill=c)
def poly(points,c):
    d.polygon([pt(*p) for p in points],fill=c)
def leaf(u,v,a,ln,wide,colour):
    c,s = math.cos(a),math.sin(a)
    poly([(u,v),(u+ln*.4*c-s*wide,v+ln*.4*s+c*wide),
          (u+ln*c,v+ln*s),(u+ln*.64*c+s*wide,v+ln*.64*s-c*wide)],colour)
pick=rng.choice
U=rng.uniform
# Thin, irregular half-harvested terrace rows. The rows thin towards the ridge lip.
def seamy(u):
    return 173-.136*u-.00056*u*u+7*math.sin(u/66)
def field_y(u,k):
    return k*14.5+9*math.sin((u+53)/91)+.05*u+.00024*u*u
for k in range(-5,13):
    curve = [(u,field_y(u,k)) for u in range(-14,510,3) if 0 <= field_y(u,k) < seamy(u)-8]
    if len(curve)>1:
        line(curve,"#b47738",4.7);line([(u,v-2.5) for u,v in curve],"#ecc269",4.1)
    for i in range(-2,111):
        u=i*4.3+U(-1.5,1.5)
        v=field_y(u,k)+U(-2,2)
        if u<0 or v<0 or v+2>seamy(u)-8: continue
        cropped=(u>212+24*math.sin(v/28)+U(-8,8) and v>43+U(-5,5)) or (v>117+U(-7,7) and u>111+U(-13,13))
        stalk=U(.82,1.1)
        if cropped:
            for j in range(3):
                q=u+U(-2.5,2.5)
                line([(q,v),(q+U(-1,1),v-U(2,5))],pick(["#ffe197","#e2ae5a","#b27b3b"]),1.1)
            continue
        for j in range(3):
            xx=u+U(-2,2);yy=v+U(-2,2)
            sy=U(8,14)*stalk
            lean=U(1,4)
            line([(xx,yy),(xx+lean,yy-sy)],pick(["#ae7635","#c38832","#e3a442"]),1)
            leaf(xx,yy-1,U(-2.4,-1.95),U(3,7),1.05,pick(["#d09436","#f5c75d","#ffda78"]))
            leaf(xx+lean*.65,yy-sy*.62,-1.18,7.3,1.6,pick(["#ffe687","#f3be51","#efae33","#ffe197","#edb350"]))
            line([(xx+lean*.7,yy-sy*.67),(xx+lean+1.5,yy-sy-3)],"#ffeb9f",.6)
# Windrows of loose kernels in the bay and soft flecks at the orchard's feet.
for j in range(330):
    u=U(176,355);v=U(121,220)
    if bay[int(v),int(u)]<6:continue
    leaf(u,v,U(-1.4,1.5),U(1.5,4),U(.4,.85),pick(["#ffe7a5","#c7944c","#ead693","#e2ab58"]))
for cx,cy,rx,ry in [(626,107,42,15),(657,183,51,16),(907,112,56,18),(839,512,75,25),(930,469,52,22),(556,52,34,19),(170,183,53,16)]:
    for _ in range(31):
        a=U(0,6.28);r=U(.44,1.02)
        u,v=cx+r*rx*math.cos(a),cy+r*ry*math.sin(a)
        leaf(u,v,U(-3.14,3.14),U(2.6,6.4),U(.8,1.7),pick(["#bb713a","#edab46","#e2c773","#d8893c","#967035","#eecb56"]))
# Curved, planted rows of squash: foliage and runners laid over darker soil.
def squash_y(u,k): return 442+16*math.sin((u-146)/66)+k*36+.00068*(u-80)**2
def gourd(cx,cy,r):
    oval(cx+1,cy+r*.48,r*1.13,.43*r,"#815829")
    hue=pick([("#a54e2c","#d76a28","#f59d36","#ffcd65"),
              ("#a25327","#e08529","#ffb73e","#ffe184"),
              ("#944627","#c56029","#eb8227","#ffb954")])
    oval(cx,cy,r,r*.79,hue[0])
    for i in [-2,2,-1,1,0]:
        qx=cx+i*r*.316
        rr=r*(.40-abs(i)*.042);rh=r*(.77-abs(i)*.10)
        oval(qx,cy,rr+.46,rh,hue[0]);oval(qx,cy-.9,rr,rh-1,hue[1] if abs(i)==2 else hue[2])
        oval(qx-rr*.15,cy-rh*.56,.61*rr,.15*rh,hue[3])
    line([(cx,cy-.57*r),(cx-1,cy-.91*r),(cx+1,cy-r*1.13)],"#6a5729",2.1)
    leaf(cx,cy-.83*r,-.41,5.1,1.8,"#788343")
for k in range(5):
    for i in range(-4,19):
        u=i*19+U(-5,5);v=squash_y(u,k)+U(-6,5)
        if u<0 or u>320 or v>554 or squash[min(539,int(v)),int(u)]<14: continue
        line([(u-7,v+2),(u+4,v-5),(u+11,v-7)],"#657138",1.6)
        for _ in range(10):
            a=U(-3.14,3.14);q=U(1.5,10)
            xx=u+q*math.cos(a);yy=v+.60*q*math.sin(a)
            cc=pick(["#68773e","#8a913e","#556535","#7f8f45","#9aa54c","#b5b656"])
            leaf(xx,yy,a,U(7,13),U(3,5),cc)
            line([(xx,yy),(xx+6*math.cos(a),yy+6*math.sin(a))],"#bdc066",.6)
        if i%2 == k%2 and rng.random()>.10:
            gourd(u,v,U(8.5,14.5))
            if rng.random()>.72:gourd(u+13,v+5,U(5,8))
# Restrained broken vegetation, never a continuous shoulder.
for cx,cy,rx,ry in [(70,205,45,20),(338,130,35,10),(470,71,30,19),(524,127,25,18),(140,391,33,14),(379,489,29,18),(716,484,48,21),(893,499,44,23),(921,181,21,10),(477,517,40,16)]:
    for n in range(11):
        u=U(cx-rx,cx+rx);v=U(cy-ry,cy+ry)
        for _ in range(5):
            leaf(u+U(-1,1),v,U(-2.42,-.65),U(2,7),.92,pick(["#b5b05a","#89944c","#acb462","#ded078"]))
        if rng.random()<.23:
            for a in range(5): oval(u+math.sin(a*1.257)*2,v-6+math.cos(a*1.257)*1.6,1.3,1.0,"#fff1bd")
            oval(u,v-6,.9,.85,"#d88941")
# Last drops of fruit beneath the orchard; clustered where the canopy ends.
for cx,cy,n in [(618,109,3),(667,108,2),(894,118,3),(700,172,2),(818,518,2)]:
    for idx in range(n):
        ax,ay=cx+U(-6,6),cy+U(-3,3)
        oval(ax+1,ay+1.7,3.4,1.6,"#886136")
        oval(ax,ay,2.8,2.65,"#b34427")
        oval(ax-.35,ay-.5,2.2,1.85,"#d96135")
        oval(ax-.9,ay-1.1,.70,.65,"#ffce80")
        leaf(ax,ay-2,-.54,3.1,1.05,"#656a30")
# Composite and grain. All keep-outs below are at full-resolution board coordinates.
ink=ink.resize(BOARD,Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(.35))
outdoors.alpha_composite(ink)
recipe=json.loads((p/"data/campaign_s7/s7_3/region-03/g112.json").read_text(encoding="utf-8-sig"))["recipe"]
def to_px(cell):return (60+cell[0]*56,88+cell[1]*56)
pads=list(map(to_px,recipe["pad_cells"]))
facilities=list(map(to_px,recipe["facility_cells"]))
lanes=[list(map(to_px,path)) for path in recipe["variants"][0]["paths"]]
assert lanes==[[(60,312),(340,312),(340,256),(564,256),(564,312),(844,312)]]
road=np.full((H,W),999.,np.float32)
for lane in lanes:
    for (u,v),(a,b) in zip([(0,lane[0][1])]+lane,lane):
        road=np.minimum(road,np.hypot(x-np.clip(x,min(u,a),max(u,a)), y-np.clip(y,min(v,b),max(v,b))))
safe=road-32.5
for pts,r in [(pads,29.5),(facilities,35.5),([(60,312)],51.5)]:
    for u,v in pts:safe=np.minimum(safe,np.hypot(x-u,y-v)-r)
safe=np.minimum(safe,np.hypot(x-np.clip(x,812,960),y-np.clip(y,189,370)))
z=np.array(outdoors)
z[:,:,:3]=np.clip(z[:,:,:3].astype(np.float32)+(grit*4.+grain*1.7)[:,:,None],0,255).astype(np.uint8)
z[:,:,3]=(z[:,:,3]*smooth(safe/18)).astype(np.uint8)
z[z[:,:,3]==0]=0
assert not np.any(z[safe<=0,3])
art=Image.fromarray(z)
# Check every placement against local aliases, image bounds, one another and all exclusions.
library=json.loads((p/"data/art_library.json").read_text(encoding="utf-8-sig"))["textures"]
rects=[]
for a,u,v,w,h in props:
    assert (p/library[a].split("res://")[-1]).is_file()
    assert 0<=u and 0<=v and u+w<=W and v+h<=H
    assert np.all(safe[v:v+h+1,u:u+w+1]>0),a
    for l,t,r,b in rects: assert u>=r or u+w<=l or v>=b or v+h<=t,a
    rects.append((u,v,u+w,v+h))
buf=io.BytesIO()
art.save(buf,format="PNG",optimize=True)
png=buf.getvalue()
print("G112",len(props),"sprites",len(png),"bytes",hashlib.sha256(png).hexdigest())
if __name__=="__main__":
    for f in (src,dst,out):f.parent.mkdir(parents=True,exist_ok=True)
    for f in (src,dst):f.write_bytes(png)
    out.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")

