import math, os, sys, json, random
from pathlib import Path
D=Path(__file__).resolve().parent
region=sys.argv[-1]
s=(D.parent/'s74fresh/miniatures.py').read_text().split('\nif snow:snow_village()')[0]
s=s.replace('mode=sys.argv[-1] if "--" in sys.argv else "forest"','mode="forest"')
exec(compile(s,str(D/'shared_models'),"exec"))
snow=False
r=random.Random({'spring':501,'summer':1102,'autumn':1449,'ancient':3021}[region])
spec=next(a for a in json.loads((D/'layouts.json').read_text()) if a['theme']==region)
def box(n,xy,z,dim,m,b=.05,angle=0):
 w,l,hg=[d/2 for d in dim]
 pts=[(-w,-l,-hg),(w,-l,-hg),(w,l,-hg),(-w,l,-hg),(-w,-l,hg),(w,-l,hg),(w,l,hg),(-w,l,hg)]
 o=mesh(n,pts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
 o.location=(xy[0],xy[1],z);o.rotation_euler.z=angle
 if b:bevel(o,b)
 return o
def cy(n,x,y,z,r1,r2,height,m,vert=18,soft=.035):
 pts=[(ra*math.cos(i*math.tau/vert),ra*math.sin(i*math.tau/vert),hh) for ra,hh in [(r1,-height/2),(r2,height/2)] for i in range(vert)]
 ff=[tuple(reversed(range(vert))),tuple(range(vert,vert*2))]+[(i,(i+1)%vert,(i+1)%vert+vert,i+vert) for i in range(vert)]
 o=mesh(n,pts,ff,m);o.location=(x,y,z)
 if soft:bevel(o,soft,2)
 return o
cos=.874; sin=(1-cos*cos)**.5; scale=60
def pos(x,y,z=0):return ((x-480)/scale,(270-y-z*scale*sin)/scale/cos)
def gp(x,y,z=0):return (*pos(x,y,z),z)
def loc(g):return (60+56*g[0],88+56*g[1])
def dis(p,a,b):
 x,y=p; X,Y=a; u,v=b[0]-X,b[1]-Y
 k=max(0,min(1,((x-X)*u+(y-Y)*v)/(u*u+v*v or 1)))
 return math.hypot(x-X-k*u,y-Y-k*v)
def roundpath(rr):
 out=[rr[0]]
 for a,b,c in zip(rr,rr[1:],rr[2:]):
  k=27
  l=math.dist(a,b); m=math.dist(b,c)
  k=min(k,min(l,m)*.45)
  p=(b[0]+(a[0]-b[0])*k/l,b[1]+(a[1]-b[1])*k/l)
  q=(b[0]+(c[0]-b[0])*k/m,b[1]+(c[1]-b[1])*k/m)
  out += [((1-t)**2*p[0]+2*t*(1-t)*b[0]+t*t*q[0],(1-t)**2*p[1]+2*t*(1-t)*b[1]+t*t*q[1]) for t in [i/14 for i in range(15)]]
 return out+[rr[-1]]
raw=[]
for row in spec['paths']:
 ar=list(map(loc,row));ar[0]=(-25,ar[0][1]);ar[-1]=(905,ar[-1][1]);raw.append(ar)
routes=list(map(roundpath,raw))
routeseg=[(a,b) for rr in routes for a,b in zip(rr,rr[1:])]
pads=list(map(loc,spec['pads'])); farms=list(map(loc,spec['facilities']))
def rd(x,y):return min(dis((x,y),a,b) for a,b in routeseg)
def pd(x,y):return min(math.hypot(x-a,y-b) for a,b in pads+farms)
o=sc.camera;o.location=(0,-sin*20,cos*20);o.rotation_euler=(Vector((0,0,0))-o.location).to_track_quat('-Z','Y').to_euler();o.data.ortho_scale=16
sc.render.resolution_x=1920;sc.render.resolution_y=1080;sc.render.resolution_percentage=int(os.environ.get("RES","100"))
sc.cycles.samples=int(os.environ.get("SAMPLES","24"));sc.cycles.adaptive_threshold=.075;sc.cycles.max_bounces=5
sc.view_settings.look='AgX - Medium High Contrast'
def material(n,low,hi,sz=6):return mat(n,low,hi,.86,bump=.14,scale=sz)
tints={
# base grass, middle meadow, leaf heights, path soil, worn pavers, water
 'spring':['588747','a7bc75','71974c','bec68a','829d5a','acbd73','9c734a','d7b98a','be986e','e0c799','2d7280','72b1b2'],
 'summer':['477454','81ab6c','649761','acc48a','5e8b6a','99bc8e','8e8060','c6b989','ac9a6f','ddd4a3','178a9b','67d0c8'],
 'autumn':['767d4d','afb369','85854c','c3b879','847d49','bda45e','937454','c8ab7d','b08160','d3a47d','41747a','83a3a0'],
 'ancient':['324e48','607968','376356','81967a','4c6d60','7f967a','6e7271','a29f8c','818b86','bdbdae','215964','50888c']}
t=tints[region]
def daylight():
 if region=='ancient':
  area('Soft light through tall canopy',(-2,7,10),(0,0,0),8,2100,"badfda")
  area('Warm clear quiet light',(-6,-5,10),(0,0,0),9,1850,"f5d6aa")
  area('Blue bounce',(7,-1,8),(0,0,0),9,1380,"b4c8e4")
 else:
  key='ffe3b8' if region!='autumn' else 'ffcf9e'
  area('Soft golden daylight',(-4,-6,10),(0,0,0),8,2650,key)
  area('Blue open sky',(3,6,10),(0,0,0),9,2420,"c2e6ee")
  area('Soft ambient rim',(7,-3,9),(0,0,0),9,1350,"dce6d4")
daylight()
base=material('Regional ground',t[0],t[1],.41)
flats=[material('Low ground wash '+str(k),t[i],t[i+1],.93) for k,i in enumerate((2,4,0))]
edges=material('Compacted road edge',t[6],t[7],8)
middle=material('Quiet walking surface',t[6],t[7],3)
middle.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.88
pav=[material('Paver piece '+str(k),a,b,11) for k,(a,b) in enumerate([(t[8],t[9]),(t[7],t[9]),(t[8],t[7])])]
pond=mat('Region stream stillwater',t[10],t[11],.26,scale=1.45,bump=.08)
lakeedge=mat('Shallow water tinted edge',t[11],t[10],.48,scale=4)
waterlight=mat('Reflective water curl','9fc7b3' if region=='ancient' else 'a9dccb',rough=.45,glow=.07)
box('Ground below the entire board',(0,0),-.32,(22,16,.61),base,.01)
def shape(n,x,y,a,b,z,phase,m,ed=None,dep=.045,soft=.024):
 return slab(n,contour(*pos(x,y,z),a/scale,b/scale/cos,phase),z,dep,m,ed,soft)
def spr(x,y,z,s,typ):
 x,y=pos(x,y,z)
 if typ=='tree':tree(x,y,z,s,'plum' if snow else 'willow')
 elif typ=='hut':cottage(x,y,z,s,'bath' if snow else 'hut')
 elif typ=='shop':cottage(x,y,z,s,'bath' if snow else 'workshop')
 elif typ=='tub':tub(x,y,z,s)
 elif typ=='gr':grasses(x,y,z,s)
 elif typ=='rock':rock(x,y,z,s,snow)
 elif typ=='flowers':flowers(x,y,z,s,3)
 elif typ=='reeds':ditch_reeds(x,y,z,s)
 elif typ=='light':
  tube('Acorn lamp hook',[(x,y,z),(x,y,z+.52*s),(x+.11*s,y,z+.86*s),(x+.30*s,y,z+.94*s),(x+.43*s,y,z+.81*s)],wood[1],.039*s)
  lantern(x+.43*s,y,z+.63*s,.98*s,False)
  pointlight('Honey light',(x+.43*s,y-.03,z+.57*s),'ffbd6d',11*s,.28)
 elif typ=='lily':lily(x,y,z,s)
def steps(x,y,n=3,w=.53):
 for j in range(n):
  z=-.01+j*.048
  box('Rounded courtyard step',pos(x,y-j*7,z),z,(w,.21,.105),stone[(j+1)%3],.036)
def pool(x,y,a,b,phase):
 shape('Sculpted pool bank',x,y,a+7,b+7,.014,phase,soil,flats[2],.056,.04)
 shape('Shallow edge scallop',x,y,a,b,.026,phase,lakeedge,None,.040,.029)
 shape('Brushed deeper water',x,y,a*.95,b*.86,.039,phase,pond,None,.040,.025)
 for k in range(13):
  X=x+r.uniform(-.70,.70)*a;Y=y+r.uniform(-.60,.60)*b
  if rd(X,Y)<41:continue
  sx,sy=pos(X,Y,.04)
  d=r.uniform(.07,.26)
  donut('Surface reflection curl',sx,sy,.042,d,d*r.uniform(.32,.58),waterlight,.008,part=.54,phase=r.uniform(0,6))
def steps(x,y,n=3,w=.53):
 for k in range(n):
  z=.028+k*.039
  box('Rounded stone steps',pos(x,y-k*7,z),z,(w,.21,.082),stone[k%len(stone)],.036)
for i,(x,y,a,b) in enumerate([(82,60,197,141),(380,60,243,143),(665,40,257,159),(915,130,174,169),(27,354,191,146),(255,362,225,161),(520,425,231,169),(792,438,236,175),(977,463,133,147)]):
 # Blended low meadows can overlap, but their planes are at distinct heights.
 shape('Broad field tone',x,y,a,b,-.010+i*.0017,.57*i,flats[i%3],None,.022,.010)
module=D/(region+'.py')
region_scope=globals().copy()
exec(compile(module.read_text(),str(module),"exec"),region_scope)
for key in ("plank","custom_goal"):
 if key in region_scope:globals()[key]=region_scope[key]
import ctypes
G=ctypes.CDLL('libgeos_c.so.1')
def ap(name,ret,*args):
 f=getattr(G,name);f.argtypes=args;f.restype=ret;return f
pp=ctypes.c_void_p; ii=ctypes.c_int;dd=ctypes.c_double; pd0=ctypes.POINTER(dd)
init=ap('initGEOS',None,pp,pp);init(None,None)
read=ap('GEOSGeomFromWKT',pp,ctypes.c_char_p); buf=ap('GEOSBuffer',pp,pp,dd,ii);ring=ap('GEOSGetExteriorRing',pp,pp)
seq=ap('GEOSGeom_getCoordSeq',pp,pp)
size=ap('GEOSCoordSeq_getSize',ii,pp,ctypes.POINTER(ctypes.c_uint))
gx0=ap('GEOSCoordSeq_getX',ii,pp,ii,pd0);gy0=ap('GEOSCoordSeq_getY',ii,pp,ii,pd0)
ng=ap('GEOSGetNumGeometries',ii,pp);geo=ap('GEOSGetGeometryN',pp,pp,ii)
routewkt='MULTILINESTRING('+','.join('('+','.join(f'{x:.5f} {y:.5f}' for x,y in rr)+')' for rr in routes)+')'
geometry=read(routewkt.encode())
def smoothbed(w,z,m):
 g=buf(geometry,w,9)
 for k in range(ng(g)):
  rr=ring(geo(g,k)); c=seq(rr);count=ctypes.c_uint();size(c,ctypes.byref(count))
  ps=[]
  for j in range(count.value-1):
   x=dd();y=dd();gx0(c,j,ctypes.byref(x));gy0(c,j,ctypes.byref(y));ps.append(pos(x.value,y.value,z))
  if sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(ps,ps[1:]+ps[:1]))<0:ps.reverse()
  slab('Continuous carved combat route',ps,z,.053,m,None,.013)
smoothbed(27.6,.057,edges)
smoothbed(25.0,.085,middle)
def pathlen(rr):
 out=[0]
 for a,b in zip(rr,rr[1:]):out.append(out[-1]+math.dist(a,b))
 return out
def pointat(rr,td,d):
 j=next((j for j in range(len(td)-1) if d<=td[j+1]),len(td)-2)
 a,b=rr[j:j+2];v=(d-td[j])/(td[j+1]-td[j])
 return (a[0]*(1-v)+b[0]*v,a[1]*(1-v)+b[1]*v), math.atan2(b[1]-a[1],b[0]-a[0])
already=[]
plank_pred=globals().get('plank',lambda x,y:False)
for rr in routes:
 td=pathlen(rr)
 for i in range(5,int(td[-1])-30,11):
  (xx,yy),a=pointat(rr,td,i)
  if xx < -11 or xx > 871:continue
  if min((math.hypot(xx-x,yy-y) for x,y in farms),default=500)<20:continue
  if any(math.hypot(xx-X,yy-Y)<8.5 for X,Y in already):continue
  ang=math.atan2(-math.sin(a)/cos,math.cos(a))
  if plank_pred(xx,yy):
   already.append((xx,yy))
   box('Smooth timber bridge plank',pos(xx,yy,.124),.108,(.171,(49+r.uniform(-1,1))/scale/cos,.060),wood[i%len(wood)],.017,ang)
   if (i//11)%4==1:
    for u in [-1,1]:
     x2=xx-u*25*math.sin(a);y2=yy+u*25*math.cos(a)
     if pd(x2,y2)<20:continue
     box('Low timber pegging',pos(x2,y2,.13),.164,(.082,.074,.146),wood[3],.022,ang)
   continue
  if region=='spring':
   if i%33:continue
   cross=r.choice([-1,1])*r.uniform(16,22)
   x2=xx-cross*math.sin(a);y2=yy+cross*math.cos(a)
   if pd(x2,y2)<17:continue
   spr(x2,y2,.092,r.uniform(.043,.088),'rock')
   continue
  if i%22:continue
  already.append((xx,yy))
  for u in [-1,1]:
   if r.random()<.30:continue
   cross=u*r.uniform(14,20)
   x2=xx-cross*math.sin(a);y2=yy+cross*math.cos(a)
   if not (18<rd(x2,y2)<22) or pd(x2,y2)<20:continue
   z=.096+(len(already)%4)*.002+u*.001
   box('Worn path border stone',pos(x2,y2,z),z,(r.uniform(.16,.26),r.uniform(.090,.15),.036),r.choice(pav),.023,ang+r.uniform(-.15,.15))
if 'custom_goal' in globals():custom_goal()
else:
 yy=raw[0][-1][1]
 x,y=pos(915,yy-14,.061)
 cottage(x,y,.061,.71 if region=='summer' else .77,'workshop')
border=mat('Deploy pad frame', 'a7ab77' if region=='spring' else 'a8b4a2' if region=='summer' else 'b29d77' if region=='autumn' else '8d9f93',rough=.79)
inner=material('Deploy pad texture',t[2],t[4],11)
for x,y in pads:
 xx,yy=pos(x,y,.081)
 o=cy('Gameplay deploy pad',xx,yy,.048,.335,.335,.070,inner,38,.024);o.scale.y=.73/cos
 donut('Deploy pad edge',xx,yy,.088,.302,.210/cos,border,.016)
fwood=mat('Facility honey wood','9c704f','c49362',.66,scale=9)
for x,y in farms:
 pp=pos(x,y,.141)
 box('Mechanic plot amber square',pp,.102,(.49,.45,.12),fwood,.067)
 box('Mechanic flat sign face',pp,.164,(.39,.35,.043),inner,.044)
sc.use_nodes=True;n=sc.node_tree.nodes;l=sc.node_tree.links;n.clear()
a=n.new('CompositorNodeRLayers');g=n.new('CompositorNodeGlare');g.glare_type='FOG_GLOW';g.quality='MEDIUM';g.threshold=2.2;g.size=7;g.mix=-.88
out=n.new('CompositorNodeComposite');l.new(a.outputs['Image'],g.inputs['Image']);l.new(g.outputs['Image'],out.inputs['Image'])
sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB';sc.render.image_settings.compression=26
sc.render.filepath=str(D/(spec['id']+'_base'+os.environ.get('SUFFIX','')+'.png'))
print('READY',region,spec['id'],len(bpy.data.objects),flush=True)
if not os.environ.get('NORENDER'):bpy.ops.render.render(write_still=True)
