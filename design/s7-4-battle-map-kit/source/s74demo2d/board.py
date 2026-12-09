import sys, math, json, os
from pathlib import Path
D=Path(__file__).resolve().parent
exec(compile((D.parent/'s74fresh/miniatures.py').read_text().split('\nif snow:snow_village()')[0],str(D/'models'),"exec"))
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
P=D
spec=json.loads(next(D.parent.glob('s74work/*/reference/layout_samples.json')).read_text())[int(snow)]
cos=.874; sin=(1-cos*cos)**.5; scale=60
def pos(x,y,z=0):return ((x-480)/scale,(270-y+z*scale*sin)/scale/cos)
def gp(x,y,z=0):return (*pos(x,y,z),z)
def loc(g):return (60+56*g[0],88+56*g[1])
def dis(p,a,b):
 x,y=p; X,Y=a; u,v=b[0]-X,b[1]-Y
 k=max(0,min(1,((x-X)*u+(y-Y)*v)/(u*u+v*v or 1)))
 return math.hypot(x-X-k*u,y-Y-k*v)
def roundpath(rr):
 out=[rr[0]]
 for a,b,c in zip(rr,rr[1:],rr[2:]):
  k=20
  l=math.dist(a,b); m=math.dist(b,c)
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
if snow:
 area('Peach morning',(-4,-6,10),(0,0,0),7,2500,"ffe2ce")
 area('Blue snow bounce',(2,5,11),(0,0,0),10,2500,"c8e2ff")
 area('Broad diffuse',(7,-5,9),(1,0,0),11,1650,"f7dbec")
 base=material('Powder blue lavender ground','9eafca','dce2eb',.44)
 flats=[material('Snow meadow '+str(i),a,b,1.1) for i,(a,b) in enumerate([('bdcdde','e5e6f2'),('b6c9dc','e5e2ed'),('c0c9dd','efe5eb')])]
 edges=material('Warm packed lichen snow','7c7788','aea2ad',8)
 middle=material('Compact powder walkway','988a96','bbadb8',8)
 pav=[material('Hand-cut mauve paving '+str(i),a,b,12) for i,(a,b) in enumerate([('8f8196','ad97a4'),('897f98','a79bab'),('b2a1a7','d0bcc1'),('9d959d','c6b8bd'),('a195a4','c9becb')])]
else:
 area('Lantern season dusk',(-4,-4,9),(0,0,0),8,1600,"f6d8ac")
 area('Jade light over pond',(-5,6,9),(-1,1,0),9,1530,"a8d2ca")
 area('Soft blue sky',(6,4,9),(0,0,0),8,2450,"b9d7c9")
 base=material('Deep moss floor','294e46','426c55',.46)
 flats=[material('Forest moss meadow '+str(i),a,b,.98) for i,(a,b) in enumerate([('436b57','668364'),('3f6556','647f65'),('375c53','587d69')])]
 edges=material('Stained trestle edge','624d42','846650',6)
 middle=material('Round sand and moss lane','9e7753','b29168',8)
 pav=wood
box('World floor',(0,0),-.37,(30,25,.60),base,.025)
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
# Terrain away from route is broken into large quiet brushy masses.
for i,(x,y,a,b) in enumerate([(94,75,177,107),(344,13,211,107),(690,20,236,126),(942,129,116,169),(82,390,210,228),(310,393,251,155),(544,378,227,191),(794,408,235,210),(970,531,105,160)]):
 shape('Sweeping low land color',x,y,a,b,-.034+i*.003,.94*i,flats[i%3],None,.04,.033)
def pool(x,y,a,b,phase,snow):
 top=.021
 pts=contour(*pos(x,y,top),a/scale,b/scale/cos,phase)
 shape('Recessed low shore',x,y,a+7,b+7,.010,phase,stone[1] if snow else flats[2],None,.07)
 shape('Water lip',x,y,a,b,.022,phase,lakeedge,None,.037,.038)
 shape('Opaque pool watercolor',x,y,a*.935,b*.87,.032,phase,pond,None,.037,.037)
 shape('Shallow cove color',x-a*.43,y+b*.34,a*.34,b*.32,.0332,phase+.5,lakeedge,None,.013,.040)
 for i in range(33 if snow else 21):
  k=(i*3+2)%80;xx,yy=pts[k];scx=480+xx*scale;scy=270-yy*scale*cos+.02*scale*sin
  if rd(scx,scy)>37 and pd(scx,scy)>28 and (snow or r.random()<.76):
   rock(xx,yy,.022,r.uniform(.14,.33),snow)
 for k in range(19):
  xx=x+r.uniform(-.73,.73)*a;yy=y+r.uniform(-.59,.63)*b
  if rd(xx,yy)<41:continue
  px,py=pos(xx,yy,.037);sz=r.uniform(.07,.26)
  if not snow and k%2:spr(xx,yy,.038,r.uniform(.65,.92),'lily');continue
  donut('Broken watercolor glint',px,py,.040,sz,sz*r.uniform(.30,.65),waterlight,.008,part=.56,phase=r.random()*6)
for args in ([(419,292,96,42,2.2),(515,306,29,21,.45)] if snow else [(129,218,154,74,4.2),(175,358,128,58,1.5),(497,400,188,72,3.1),(845,464,134,76,1.7)]):
 pool(*args,snow)
# Trace road from production centers. A capsule joins each pair of route segments.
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
smoothbed(28,.062,edges)
smoothbed(25.9,.087,middle)
def pathlen(rr):
 out=[0]
 for a,b in zip(rr,rr[1:]):out.append(out[-1]+math.dist(a,b))
 return out
def pointat(rr,td,d):
 j=next((j for j in range(len(td)-1) if d<=td[j+1]),len(td)-2)
 a,b=rr[j:j+2];v=(d-td[j])/(td[j+1]-td[j])
 return (a[0]*(1-v)+b[0]*v,a[1]*(1-v)+b[1]*v), math.atan2(b[1]-a[1],b[0]-a[0])
for rr0 in sorted(routes,key=len,reverse=True):
 # A correctly joined shared trunk for the lower lane: stop the end strip at the merge.
 rr=rr0
 if snow and rr0[0][1]>275:rr=[q for q in rr0 if q[0]<690]
 td=pathlen(rr)
 for i in range(0,int(td[-1])-4,12 if not snow else 21):
  (x,y),a=pointat(rr,td,i)
  if not snow and x<257:
   bw=11.6;rw=49+r.uniform(-1.5,2.8)
   ang=math.atan2(-math.sin(a)/cos,math.cos(a))
   box('Individual softened causeway plank',pos(x,y,.122),.101,(bw/scale,rw/scale/cos,.076),r.choice(pav),.023,ang)
   # Only outside of the lane, and short so marks and enemies are not hidden.
   if i%48==24:
    for u in (-1,1):
     xx,yy=x-u*26*math.sin(a),y+u*26*math.cos(a)
     if pd(xx,yy)<23:continue
     cx,cyy=pos(xx,yy,.13)
     box('Short balcony peg',(cx,cyy),.194,(.095,.09,.26),wood[1],.032,ang)
     orb('Copper peg cap',cx,cyy,.334,(.049,.048,.031),gold)
  elif snow:
   # Worn pavers frame a clean running lane, not a high-frequency tile grid.
   for u in (-1,1):
    if r.random()<.10:continue
    k=r.uniform(9,19)*u
    xx,yy=x-k*math.sin(a),y+k*math.cos(a)
    xx+=r.uniform(-2.5,2.5);yy+=r.uniform(-1.5,1.5)
    zz=.110+(i%7)*.002+u*.001
    if (rr is not rr0 and yy<299) or (410<x<458 and y>411):continue
    box('Scattered baked-clay paver',pos(xx,yy,zz),zz,(r.uniform(.21,.30),r.uniform(.135,.20),.045),r.choice(pav),.032,-a+r.uniform(-.18,.18))
# Shared victory storehouse; mock prop, not a change to the real gate/warehouse.
gx,gy=pos(904,240,.013)
cottage(gx,gy,.013,.72 if snow else .89,'bath' if snow else 'workshop')
for xx in [870,941]:spr(xx,262,.047,.57,'light')
if snow:
 for k,(x,y,a,b,ph) in enumerate([(100,43,157,47,1.41),(269,52,103,35,2.2),(524,35,108,48,.42),(761,38,135,53,1.3),(223,295,115,49,4.32),(570,273,58,41,.77),(916,430,85,68,1.6)]):
  shape('Snow-covered terrace side',x,y,a,b,.077+k*.0016,ph,soil,soil,.14,.07)
  shape('Fold of settled snow',x,y-3,a+1,b,.117+k*.0016,ph,white,drift,.09,.048)
 for x,y,s in [(87,80,.69),(246,87,.60),(523,79,.73),(761,83,.78),(230,302,.78),(568,288,.51),(901,429,.68)]:
  spr(x,y,.123,s,'shop')
 for x,y in [(87,102),(246,104),(523,106),(761,105),(230,327),(568,309)]:
  steps(x,y,3,.45)
 for x,y,s in [(303,302,.54),(507,314,.53),(543,327,.50),(931,463,.56)]:
  spr(x,y,.047,s,'tub')
 for x,y,z,s in [(404,281,.34,.80),(447,293,.42,.77),(306,295,.39,.51),(541,321,.29,.51)]:
  steam(*pos(x,y,z),z,s)
 for x,y,s in [(29,77,.63),(161,46,.74),(321,66,.70),(440,47,.64),(581,40,.75),(731,65,.65),(875,94,.79),(946,126,.70),(63,293,.56),(139,282,.70),(318,245,.78),(557,239,.68),(750,365,.83),(855,381,.68),(25,489,.70),(160,515,.78),(434,506,.81),(685,492,.81),(889,515,.77)]:
  spr(x,y,.043,s,'tree')
 for x,y,s in [(127,110,.40),(263,100,.44),(193,325,.40),(465,330,.36),(609,311,.44),(800,365,.45)]:
  spr(x,y,.043,s,'light')
else:
 for k,(x,y,a,b,ph) in enumerate([(100,73,128,65,1.7),(405,39,166,66,2.8),(663,74,210,64,1.1),(864,96,120,86,.8),(93,442,113,89,1.22),(655,494,136,62,1.8)]):
  shape('Raised moss rim shadow',x,y,a,b,.09+k*.0015,ph,soil,soil,.15,.050)
  shape('Rounded green nursery bank',x,y-3,a+1,b,.134+k*.0015,ph,flats[0],ground2,.11,.065)
 for x,y,s,tt in [(98,116,.82,'shop'),(167,96,.62,'hut'),(391,81,.65,'hut'),(661,111,.92,'shop'),(793,105,.70,'hut'),(646,488,.89,'shop'),(708,470,.62,'hut')]:
  spr(x,y,.130,s,tt)
 for x,y in [(96,138),(165,115),(652,131),(792,129),(644,514)]:
  steps(x,y,3,.44)
 for x,y,s in [(15,108,.95),(53,57,.76),(127,27,.83),(212,66,.84),(283,69,.73),(336,52,.73),(441,54,.72),(520,53,.89),(583,68,1.01),(708,48,.91),(808,49,.89),(913,94,1.02),(959,154,.84),(28,327,.87),(54,383,1.02),(68,505,1.02),(253,472,1.10),(306,528,.89),(402,496,.82),(584,510,.88),(764,528,.92),(907,501,1.00),(964,399,.98)]:
  spr(x,y,.045,s,'tree')
 for x,y,s in [(50,169,.64),(155,240,.76),(255,254,.75),(328,110,.51),(474,106,.56),(563,162,.73),(749,225,.61),(95,441,.68),(352,451,.75),(603,458,.61),(723,448,.59),(833,415,.68)]:
  if rd(x,y)>29 and pd(x,y)>22:spr(x,y,.039,s,'light')
# Small environmental brushwork in loose clumps. No free clutter inside pads or on route.
centers=([(46,51),(170,100),(339,78),(720,93),(92,262),(279,265),(312,321),(540,351),(644,301),(770,405),(915,373),(27,515),(333,494),(531,513),(844,488)] if snow else [(31,114),(134,126),(252,85),(376,77),(570,109),(817,134),(913,138),(67,456),(78,346),(279,421),(330,327),(434,462),(601,363),(704,404),(799,367),(921,439)])
for px,py in centers:
 for i in range(9):
  x=px+r.gauss(0,20);y=py+r.gauss(0,14)
  if rd(x,y)<37 or pd(x,y)<29:continue
  if snow and (math.hypot((x-418)/2.1,y-292)<42 or math.hypot((x-512)/1.4,y-306)<24):continue
  if not snow and any(((x-a)/u)**2+((y-b)/v)**2<1 for a,b,u,v in [(129,218,150,72),(175,358,125,56),(497,400,179,65),(845,464,127,67)]):continue
  spr(x,y,.016,r.uniform(.33,.68),r.choice(['rock','flowers','rock','gr'] if not snow else ['rock','rock','flowers']))
# Real deploy anchors read as quiet inset paving. No map decoration is placed on the anchor.
border=mat('Inset pads rim paint','b4b28a' if not snow else '8d839e','c7c7a5' if not snow else 'b5a4b8',.80,scale=13)
inner=mat('Inset grounded pads','526955' if not snow else '929eb4','74866a' if not snow else 'b4b7c9',.81,scale=13)
for x,y in pads:
 xx,yy=pos(x,y,.081)
 o=cy('Build anchor flush ground seal',xx,yy,.047,.336,.336,.073,inner,38,.024);o.scale.y=.73/cos
 donut('Light build ring',xx,yy,.087,.303,.210/cos,border,.015)
# Existing facility locations, represented with low distinct amber-and-leaf posts.
fwood=mat('Facility honey wood','9c704f','c49362',.66,scale=9)
for x,y in farms:
 pp=pos(x,y,.141)
 box('Mechanic plot amber square',pp,.102,(.49,.45,.12),fwood,.067)
 box('Mechanic flat sign face',pp,.164,(.39,.35,.043),inner,.044)
# White-emission render layer is added in 2D for legible directions.
sc.use_nodes=True;n=sc.node_tree.nodes;l=sc.node_tree.links;n.clear();a=n.new('CompositorNodeRLayers')
g=n.new('CompositorNodeGlare');g.glare_type='FOG_GLOW';g.quality='MEDIUM';g.threshold=1.55 if not snow else 2.25;g.size=7;g.mix=-.79
out=n.new('CompositorNodeComposite');l.new(a.outputs['Image'],g.inputs['Image']);l.new(g.outputs['Image'],out.inputs['Image'])
sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB';sc.render.image_settings.compression=28
sc.render.filepath=str(D/f"{spec['id']}_base{os.environ.get('SUFFIX','')}.png")
print('READY',mode,len(bpy.data.objects),flush=True)
bpy.ops.render.render(write_still=True)
