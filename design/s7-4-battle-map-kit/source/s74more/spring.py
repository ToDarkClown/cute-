# Spring seed nursery: orchard blossom, pottery, real rows and a hand-glazed propagation house.
spr_bark=material('Young pear bark','846956','a18c6b',13)
spr_canopy=[material('Soft pear blossom '+str(j),a,b,12) for j,(a,b) in enumerate([
 ('99a870','c6d899'),('a8b773','dce6ab'),('cbd199','eef1cb'),('e0adac','f5d6c9'),('bd8e95','efc1ba'),('87a66f','b6ca82')])]
spr_pink=mat('Single blush petal','eab4b3','ffddd1',.72,scale=10)
spr_cream=mat('Little cream corona','fae7bf','fff4db',.7,scale=11)
spr_loam=material('Cultivated visible loam','816859','9f8264',8)
spr_ridge=material('Raised vegetable row face','927257','b39875',10)
spr_wall=material('Greenhouse milky plaster','d9b58a','efd8ac',12)
spr_glass=[mat('Sea glass pane '+str(i),a,b,.42,scale=12) for i,(a,b) in enumerate([('6faaa1','94ccc2'),('8bbeb3','b5d9c9'),('5a9e93','86bbac'),('a7ccc1','d1e8d0')])]
spr_rim=material('Nursery painted mint frames','548778','80ab8f',9)
spr_tint=material('Raised grass berm','80a061','c2cd82',2.7)
spr_clay=material('Pink terracotta','ac746a','cf9585',12)
spr_aqued=material('Irrigation pale clay lining','93a587','bbc8a0',10)
for k,(x,y,a,b) in enumerate([(85,72,143,77),(434,53,194,66),(728,66,205,87),(110,455,164,92),(338,459,211,117),(684,424,183,91),(899,500,129,85)]):
 shape('Rounded nursery shelf',x,y,a,b,.018+k*.0021,k*.20,spr_tint,soil,.09,.035)

def pear(screen_x,screen_y,z,s,kind):
 x,y=pos(screen_x,screen_y,z)
 pole('Folded little pear trunk',(x,y,z),(x+.08*s,y,z+1.08*s),spr_bark,.10*s)
 for i,(xx,yy,zz) in enumerate([(-.34,.06,1.13),(.15,.08,1.46),(.40,.05,1.21),(-.09,.27,1.48),(.04,-.25,1.19)]):
  X=x+xx*s;Y=y+yy*s;Z=z+zz*s
  pole('Joint in pear scaffold',(x,y,z+.44*s),(X,Y,Z),spr_bark,.042*s)
  m=spr_canopy[[0,1,2,0,5][i] if not kind else [4,3,3,2,4][i]]
  orb('Small rounded clump',X,Y,Z,(.33*s,.32*s,.30*s),m,i*.47)
  for q in range(2):
   X0=X+r.uniform(-.21,.21)*s;Y0=Y+r.uniform(-.17,.18)*s
   Z0=Z+r.uniform(.18,.23)*s
   mm=spr_canopy[2] if not kind else spr_pink
   orb('Hand-painted bud grouping',X0,Y0,Z0,(.13*s,.12*s,.102*s),mm)
   if kind:
    orb('Cream petal heart',X0+.024*s,Y0-.01*s,Z0+.092*s,(.044*s,.046*s,.023*s),spr_cream)
 for j in range(5):
  angle=r.random()*math.tau;dx=math.cos(angle)*r.uniform(.18,.35)*s;dy=math.sin(angle)*r.uniform(.15,.29)*s
  pole('Surface pear root',(x,y,z+.11*s),(x+dx,y+dy,z+.023*s),spr_bark,.04*s)

def plant(x,y,z,s,ix):
 for j,(ex,ey) in enumerate([(-.07,-.04),(.07,-.05),(0,.05)]):
  o=orb('Vegetable leaf',x+s*ex,y+s*ey,z+s*(.076+.012*j),(.080*s,.043*s,.115*s),spr_canopy[(ix+j)%3],(j-1)*.90)
  o.rotation_euler.y=(j-1)*.53
 if ix%3==2:
  orb('Visible radish shoulder',x,y,z+.035*s,(.064*s,.051*s,.047*s),spr_clay)

def field(x0,y0,ww,dd,rows,phase):
 z=.069
 box('Hand-banked nursery plot',pos(x0,y0,z),z,(ww/60,dd/60/cos,.145),spr_loam,.067)
 for k in range(rows):
  y=y0+(k-(rows-1)/2)*dd/(rows+1)
  za=.149+k*.0005
  X,Y=pos(x0,y,za)
  box('Raised soil strip',(X,Y),za,((ww-12)/60,.147,.097),spr_ridge,.044)
  n=int((ww-12)/14)
  for j in range(n):
   xx=x0+(j-(n-1)/2)*(ww-12)/(n+1)+r.uniform(-2,2);yy=y+r.uniform(-1.7,1.7)
   X,Y=pos(xx,yy,za)
   plant(X,Y,za+.045,r.uniform(.73,1.09),(int(phase)+k)%5)
 # green-blue name tile without decorative text
 x,y=pos(x0+ww*.42,y0+dd*.49,z)
 box('Painted vegetable marker',(x,y),z+.17,(.138,.071,.31),spr_rim,.024)
 box('Pale marker inlay',(x,y-.039),z+.265,(.184,.022,.065),spr_wall,.015)
def glasshouse(sx,sy,s,goal=False):
 z=.035;X,Y=pos(sx,sy,z)
 w=(1.82 if goal else 2.62)*s;dep=(1.17 if goal else 1.41)*s;A=dep*.5;H=.77*s;Z=z+.20
 box('Nursery stone footing',(X,Y),z+.09,(w+.20*s,dep+.16*s,.18),stone[2],.05)
 box('Rounded plaster greenhouse sill',(X,Y),Z+.075*s,(w,dep,.21*s),spr_wall,.038)
 def p(jok,a):
  return (X-w*.5+jok*w, Y+A*math.cos(a), Z+.105*s+H*math.sin(a))
 cuts=12;panels=6 if not goal else 4
 for l in range(cuts):
  a0=math.pi*l/cuts;a1=math.pi*(l+1)/cuts
  for j in range(panels):
   v=[p(j/panels,a0),p((j+1)/panels,a0),p((j+1)/panels,a1),p(j/panels,a1)]
   ob=mesh('Glazed arch pane',v,[(0,1,2,3)],spr_glass[(l+j//2)%len(spr_glass)])
   b=ob.modifiers.new('Frosted glass thickness','SOLIDIFY');b.thickness=.025*s;bevel(ob,.010*s,2)
 for j in range(panels+1):
  tube('Sage arch structural rib',[p(j/panels,math.pi*l/24) for l in range(25)],spr_rim,.038*s)
 for aa in [0,.97,math.pi/2,2.17,math.pi]:
  tube('Arch longitudinal painted strip',[p(k/10,aa) for k in range(11)],spr_rim,.027*s)
 xface=X-w*.5-.009*s
 # Low paneled vestibule on the south-facing wall with window and pots, below the roof edge.
 F=Y-A
 box('Mint front door',(X,F-.063*s),Z+.232*s,(.39*s,.087*s,.48*s),spr_rim,.038*s)
 archwindow(X,F-.117*s,Z+.194*s,.20*s,.25*s,window2)
 box('Twin clay sill',(X,F-.128*s),z+.08,(.61*s,.25*s,.15*s),stone[1],.035*s)
 for sig in [-1,1]:
  xx=X+sig*.39*s; yy=F-.157*s
  cy('Neat row of terracotta pots',xx,yy,z+.14*s,.07*s,.11*s,.19*s,spr_clay,12,.015*s)
  plant(xx,yy,z+.235*s,.78*s,1)
 # The higher glass volume has a few cream reflections that are shaped, not texture decals.
 for aa in [1.71,2.40]:
  aa1=aa+.24
  tube('Soft broad painted glass highlight',[p(.76+t*.10,aa1-.17*t) for t in [0,.25,.50,.75,1]],spr_glass[-1],.015*s)

def custom_goal():
 # The preview's shared visual destination: a small mint nursery storehouse, pure visual.
 glasshouse(906,241,.67,True)

glasshouse(666,105,.81)
glasshouse(671,454,.84)
field(100,337,135,68,3,1)
field(296,385,145,78,3,4)
field(471,449,153,89,3,2)
field(842,461,135,72,2,0)
field(319,65,107,46,2,4)
for x,y,s,k in [(35,120,.93,1),(84,85,1.11,1),(158,120,.86,0),(184,65,.83,1),(449,70,.86,0),(534,65,1,1),(760,101,.92,0),(829,87,1.06,1),(912,135,.86,1),(952,80,.80,0),(29,388,.80,0),(68,486,1.08,1),(111,504,.73,0),(211,501,.96,1),(569,516,1,1),(718,530,.88,0),(790,515,1.01,1),(949,478,1.00,1)]:
 if rd(x,y)>48 and pd(x,y)>33:pear(x,y,.052,s,k)
# Shallow single garden irrigation ribbon below the access path. 
def trench(xy):
 for z,ww,m in [(.030,7.6,spr_aqued),(.043,5.4,pond)]:
  pts=[]
  for k,(x,y) in enumerate(xy):
   a=xy[max(0,k-1)];b=xy[min(len(xy)-1,k+1)];d=math.dist(a,b)
   n=(-(b[1]-a[1])/d,(b[0]-a[0])/d)
   pts.append([pos(x+ww*n[0],y+ww*n[1],z),pos(x-ww*n[0],y-ww*n[1],z)])
  pp=[a[0] for a in pts]+[a[1] for a in pts[::-1]]
  if sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(pp,pp[1:]+pp[:1]))<0:pp=pp[::-1]
  slab('Quiet irrigation ribbon',pp,z,.044,m,None,.020)
trench([(0,412),(68,411),(129,406),(180,402),(202,405),(229,420),(257,437),(311,455),(344,482),(364,511),(372,551)])
for x,y,s in [(193,377,.60),(365,414,.74),(376,91,.48),(750,487,.74),(761,151,.54),(131,452,.61)]:
 if rd(x,y)>37 and pd(x,y)>27:spr(x,y,.045,s,'flowers')
for x,y in [(35,284),(164,275),(197,303),(206,372),(381,345),(408,375),(478,366),(606,410),(753,402),(889,380),(941,425),(914,506),(475,95),(789,143)]:
 for k in range(4):
  xx=x+r.gauss(0,15);yy=y+r.gauss(0,13)
  if rd(xx,yy)<39 or pd(xx,yy)<25:continue
  spr(xx,yy,.035,r.uniform(.29,.58),'gr' if k%3 else 'flowers')
def lowfence(x0,x1,y):
 z=.047; pts=[]
 for xx in range(x0,x1+1,22):
  a,b=pos(xx,y,z);box('Low rounded garden fence picket',(a,b),z+.14,(.080,.075,.33),lightwood,.022)
  pts.append((a,b,z+.185))
 if len(pts)>1:tube('Garden fence crossbar',pts,lightwood,.034)
lowfence(46,135,286);lowfence(419,506,392);lowfence(714,771,462)
