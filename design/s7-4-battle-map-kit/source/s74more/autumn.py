# G150 • Copper-roof harvest market. Coordinates in the official 960×540 playfield.
a_soil=material('Russet loam','7f4c31','b4864f',6)
a_moss=material('Golden terrace crown','ad9250','d6b66c',2)
a_grass=material('Autumn verge','70844a','a39451',2)
a_ochre=material('Crumbled golden grass','938246','c5a45d',3)
a_cob=material('Dusty honey-brick yard','ad8256','d7ad74',12)
a_coal=material('Walnut end grain','594235','866349',9)
a_bark=material('Cider wood staves','976645','c79259',12)
a_cream=material('Wheat-gold lime plaster','c79860','efc98d',9)
a_glass=mat('Warm market windows','eab563',None,.43,.36)
a_copper=[material('Fired copper roof '+str(i),a,b,15) for i,(a,b) in enumerate([('944a31','c77348'),('a5563a','d18053'),('ab633e','d78e57'),('8e4433','bc6048')])]
a_amber=[material('Autumn tree tints '+str(i),a,b,10) for i,(a,b) in enumerate([('a24d33','d6754c'),('ae622e','e9a44a'),('d19830','f2bf61'),('8b843b','bb9c48'),('b45b3b','db8857')])]
a_red=material('Cider apple vermilion','9a432d','d46a40',14)
a_pear=material('Russet pear yellow','a47a36','e2b35d',14)
a_wheat=[material('Wheat heads '+str(i),a,b,10) for i,(a,b) in enumerate([('b78e46','e7bd6c'),('d1a650','efd084'),('9f743e','d0a75b')])]
a_straw=material('Harvest gold stem','a5834b','c6a364',12)
a_tw=mat('Flax twine','795334','af7d45',.9,0,.1,25)
def a_box(name,x,y,z,dim,m,b=.04,rot=0):
 return box(name,pos(x,y,z),z,dim,m,b,rot)
def a_orb(name,x,y,z,s,m,rot=0):
 xx,yy=pos(x,y,z)
 return orb(name,xx,yy,z,s,m,rot)
def a_furrow(x,y,w,depth,phase):
 shape('Terraced farm soil cut',x,y,w+4,depth+4,.019,phase,a_soil,a_soil,.086,.02)
 shape('Dry cracked furrow bed',x,y-.8,w,depth,.026,phase,a_moss,a_soil,.023,.018)
 for q in range(-2,3):
  sy=y+q*depth*.31
  half=w*(.83-abs(q)*.11)
  n=max(2,int(half/4.6))
  coords=[(x-half+2*half*j/n,sy+math.sin(j/n*math.pi+phase)*3.3) for j in range(n+1)]
  tube('Scored shallow rut',[(*pos(xx,yy,.033),.033) for xx,yy in coords],a_soil,.025)
  for j,(xx,yy) in enumerate(coords[1:-1]):
   if rd(xx,yy)<39 or pd(xx,yy)<26 or r.random()<.12:continue
   sx,sy2=pos(xx,yy,.04)
   z=.04
   for i in range(2):
    xx0=sx+(i-.45)*.044
    zz=z+r.uniform(.09,.17)
    pole('Wheat stem',(xx0,sy2,z),(xx0+.023,sy2+.02,zz),a_straw,.006)
    c=orb('Brushed clay ear of wheat',xx0+.024,sy2+.02,zz,(.023,.017,.054),r.choice(a_wheat),r.uniform(-.8,.8))
    c.rotation_euler.y=r.uniform(-.36,.36)
def a_tree(x,y,s,shade):
 # Dense dry leaf tufts, irregular hand-carved silhouette.
 xx,yy=pos(x,y,.024)
 cy('Sturdy apple trunk',xx,yy,.25*s,.081*s,.055*s,.43*s,a_coal,12,.018*s)
 for j,(dx,dy,zz,d) in enumerate([(-.35,-.04,.61,.33),(.02,.22,.90,.41),(.34,-.10,.65,.33),(-.14,-.29,.65,.27),(.25,.23,.77,.32),(-.28,.10,.83,.28),(.03,-.12,.66,.34)]):
  cx,cyy=xx+dx*s,yy+dy*s
  pole('Knobby twig',(xx,yy,.31*s),(cx,cyy,zz*s),a_bark,.025*s)
  orb('Felt-leaf apple crown',cx,cyy,zz*s,(d*s,.87*d*s,.78*d*s),a_amber[(shade+(j%3==0))%len(a_amber)],j*.77)
  if j in (0,2,3,5,6):
   for ix in (0,1):
    aa=(ix-.5)*.16*s;bb=-.69*d*s
    orb('Tiny red apples on canopy',cx+aa,cyy+bb,zz*s-.31*d*s,(.06*s,.053*s,.053*s),a_red if shade!=0 else a_pear,j)
 for j in range(4):
  u=math.tau*j/4+r.uniform(-.32,.32)
  x2=x+math.cos(u)*s*22;y2=y+math.sin(u)*s*11
  if rd(x2,y2)>30 and pd(x2,y2)>23:
   a_orb('Fallen apple',x2,y2,.039,(.04,.038,.033),a_red if j%3 else a_pear)
def a_woven_crate(x,y,s=.9,z=.064):
 xx,yy=pos(x,y,z)
 box('Harvest tray', (xx,yy),z,(.31*s,.24*s,.09*s),a_coal,.021)
 for dd in (-1,1):
  box('Orchard crate side', (xx,yy+dd*.11*s),z+.057*s,(.32*s,.034*s,.12*s),a_bark,.012)
  box('Orchard crate end', (xx+dd*.145*s,yy),z+.057*s,(.032*s,.20*s,.12*s),a_bark,.012)
 for i in range(3):
  for j in range(2):
   orb('Orchard produce',xx+(i-1)*.083*s,yy+(j-.5)*.082*s,z+.111*s,(.053*s,.051*s,.041*s),a_red if (i+j)%4 else a_pear)
def a_token_bale(x,y,s=1):
 z=.071*s; xx,yy=pos(x,y,z)
 box('Hand-tied wheat bale',(xx,yy),z,(.32*s,.2*s,.16*s),a_wheat[0],.049*s,.13)
 for dx in (-.079,.079):
  tube('Rye split twine',[(xx+dx*s,yy+aa*s,z+bb*s) for aa,bb in [(-.096,-.05),(-.10,.04),(-.073,.082),(.065,.082),(.096,.042),(.096,-.05)]],a_tw,.007*s)
 for i in range(3):
  box('Short straw ends',(xx+.145*s,yy+(i-1)*.045*s),z+.04*s,(.058*s,.018*s,.018*s),a_wheat[i],.007*s,r.uniform(-.18,.18))
def a_house(x,y,s,stall=False,goal=False):
 # Copper tile barn with eaves, divided glazing, stone sill and recessed counter.
 xx,yy=pos(x,y,.065)
 w=(1.53 if stall else 1.70)*s;d=(.69 if stall else .82)*s
 z=.07; wall=(.47 if stall else .61)*s
 box('Stacked chipped stucco foundation',(xx,yy),z+.028*s,(w*1.055,d*1.12,.135*s),a_cob,.065*s)
 box('Market barn plaster body',(xx,yy),z+wall*.55,(w,d,wall),a_cream,.074*s)
 for dx in [-.45,-.16,.16,.45]:
  box('Rounded exposed timber batten',(xx+dx*w,yy-d*.505),z+wall*.56,(.045*s,.046*s,wall*.93),a_coal,.017*s)
 for i in [-1,1]:
  box('Window pastry frame',(xx+i*.28*w,yy-d*.55),z+wall*.63,(.25*s,.042*s,.24*s),a_coal,.021*s)
  box('Amber glazing',(xx+i*.28*w,yy-d*.58),z+wall*.63,(.21*s,.018*s,.195*s),a_glass,.015*s)
  box('Window narrow muntin',(xx+i*.28*w,yy-d*.60),z+wall*.63,(.024*s,.020*s,.183*s),a_bark,.009*s)
  box('Window chalk sill',(xx+i*.28*w,yy-d*.60),z+wall*.42,(.30*s,.09*s,.027*s),a_cream,.012*s)
 if not stall:
  box('Battened pointed barn double door',(xx,yy-d*.52),z+wall*.4,(.39*s,.06*s,wall*.74),a_coal,.038*s)
  for j in range(4):
   box('Wide oak doorboard',(xx+(j-1.5)*.084*s,yy-d*.56),z+wall*.42,(.068*s,.022*s,wall*.64),a_bark,.012*s)
  box('Cider barn threshold',(xx,yy-d*.64),z+.015,(.43*s,.16*s,.09*s),a_cob,.035*s)
 else:
  box('Broad timber market counter',(xx,yy-d*.61),z+wall*.40,(w*.75,.18*s,.09*s),a_coal,.023*s)
  for i in range(3):
   orb('Fruit under copper shelter',xx+(i-1)*.15*s,yy-d*.65,z+wall*.40+.069*s,(.058*s,.045*s,.043*s),a_red)
 # Shallow gable body.
 eave=z+wall*1.04;top=eave+.33*s;rw=w*1.12;hh=d*.62
 vs=[(xx-rw*.5,yy-hh,eave),(xx-rw*.5,yy,eave+.33*s),(xx-rw*.5,yy+hh,eave),(xx+rw*.5,yy-hh,eave),(xx+rw*.5,yy,top),(xx+rw*.5,yy+hh,eave)]
 ob=mesh('Solid clay gable',vs,[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)],a_copper[0]);bevel(ob,.035*s,3)
 for sg in (-1,1):
  for j in range(5):
   f=(j+.50)/5
   z0=top-.33*s*f+.028*s
   cy0=yy+sg*hh*f
   for i in range(8):
    cx=xx+rw*((i+.5)/8-.5)
    o=box('Overlapping warm kiln roof tiles',(cx,cy0),z0,(rw*.134,hh*.269,.060*s),a_copper[(i+2*j+r.randrange(3))%4],.016*s)
    o.rotation_euler.x=-sg*math.atan2(.33*s,hh)
  box('Solid drip stone eave',(xx,yy+sg*(hh+.011*s)),eave,(rw*1.026,.062*s,.073*s),a_coal,.023*s)
 box('Rounded ridge copper roll',(xx,yy),top+.037*s,(rw*1.024,.11*s,.075*s),a_copper[1],.034*s)
 if not stall:
  box('Small square apple kiln chimney',(xx+rw*.29,yy+.09*s),top-.02*s,(.16*s,.16*s,.33*s),a_copper[3],.038*s)
  box('Cider chimney rim',(xx+rw*.29,yy+.09*s),top+.143*s,(.208*s,.206*s,.058*s),a_copper[2],.025*s)
 if goal:
  orb('Round apple mark on stores',xx,yy-d*.645,z+wall*.81,(.092*s,.025*s,.073*s),a_red)
  o=orb('Apple mark leaf',xx+.02*s,yy-d*.65,z+wall*.89,(.031*s,.019*s,.023*s),a_amber[3]);o.rotation_euler.y=.28
def a_fence(pts):
 for j,(x,y) in enumerate(pts):
  if rd(x,y)<35 or pd(x,y)<28:continue
  z=.13
  xx,yy=pos(x,y,.04)
  box('Sanded orchard fence post',(xx,yy),z,(.071,.066,.26),a_bark,.022)
  if j:
   a1,b1=pts[j-1]
   if rd(a1,b1)<35 or pd(a1,b1)<28:continue
   ax,ay=pos(a1,b1,.04)
   for zz in (.074,.162):
    pole('Soft orchard fence crossrail',(ax,ay,zz),(xx,yy,zz),a_bark,.023)
# Broad, quietly painted masses beyond the lanes and beneath orchard pockets.
for i,(x,y,w,hh,ph) in enumerate([(93,176,115,62,.9),(263,195,107,78,2.1),(130,367,114,44,.75),(328,408,168,54,2.1),(513,248,101,113,3.2),(902,125,180,100,2.4),(854,430,179,125,.62),(580,42,113,48,2.8),(783,525,196,40,1.3)]):
 shape('Dry harvest orchard terrace',x,y,w,hh,-.036+i*.004,ph,[a_grass,a_ochre,a_moss][i%3],a_soil,.051,.033)
for x,y,w,h0,ph in [(242,178,75,30,2.37),(303,252,56,20,1.40),(118,377,56,19,.8),(271,418,51,28,.41),(516,381,96,21,2.12),(848,424,79,30,.64),(888,131,61,29,2.78)]:
 a_furrow(x,y,w,h0,ph)
for x,y,w,h0,ph in [(78,243,68,41,.4),(525,236,77,38,1.2),(833,198,104,40,2.7)]:
 shape('Honey-brick orchard market yard',x,y,w,h0,.035,ph,a_cob,a_soil,.052,.023)
for x,y,s,stall in [(69,247,.89,True),(536,253,1.00,False),(819,204,.91,True),(884,192,.77,False),(68,423,.65,True)]:
 a_house(x,y,s,stall)
# Asymmetrical, hand-pruned orchard groves around play space.
for x,y,s,i in [(18,32,.79,0),(121,35,.79,1),(204,28,.82,2),(330,35,.91,0),(398,34,.69,3),(590,35,.63,1),(702,61,.90,2),(785,79,.85,0),(925,94,.93,2),(951,168,.75,1),(22,169,.96,1),(67,174,.77,3),(119,177,.83,0),(155,223,.69,2),(364,249,.58,1),(451,190,.89,2),(576,183,.65,0),(773,165,.74,3),(859,243,.69,1),(933,235,.88,0),(13,367,.82,0),(79,356,.60,3),(193,412,.68,2),(369,455,.67,0),(470,522,.90,1),(548,526,.65,2),(739,442,.73,3),(913,420,.93,0),(942,445,.74,1),(929,529,.94,1),(863,512,.68,2),(762,525,.81,0),(683,530,.76,3)]:
 if rd(x,y)>34 and pd(x,y)>31:a_tree(x,y,s,i)
for x,y,s in [(36,260,.95),(108,262,.85),(119,248,.75),(467,246,1),(477,262,.90),(560,273,.83),(574,269,.78),(771,209,.86),(813,228,.91),(827,231,.8),(874,221,.77),(27,437,.82),(45,443,.77),(816,466,.9),(815,482,.8),(905,463,1)]:
 if rd(x,y)>31 and pd(x,y)>24:a_woven_crate(x,y,s)
for x,y,s in [(157,247,1.05),(145,256,1),(475,229,.89),(587,217,.85),(109,391,1),(127,395,.86),(238,439,1),(261,451,.87),(365,390,1.1),(378,383,.8),(842,397,1.03),(866,395,.86),(938,477,1.09)]:
 if rd(x,y)>33 and pd(x,y)>26:a_token_bale(x,y,s)
a_fence([(133,275),(151,276),(170,274),(190,274),(208,272)])
a_fence([(444,272),(462,274),(479,276),(500,276)])
a_fence([(798,374),(817,382),(836,385),(853,385),(872,383),(891,380)])
for i in range(88):
 x,y=r.uniform(6,954),r.uniform(12,537)
 if rd(x,y)<39 or pd(x,y)<27 or (x>846 and 258<y<349):continue
 if any(((x-a)/w)**2+((y-b)/hh)**2<1.05 for a,b,w,hh in [(242,178,75,30),(303,252,56,20),(118,377,56,19),(271,418,51,28),(516,381,96,21),(848,424,79,30),(888,131,61,29)]):continue
 for j in range(r.choice((2,3,4))):
  x0=x+r.uniform(-6,6);y0=y+r.uniform(-4,4)
  a_orb('Scattered fallen leaves',x0,y0,.006,(.035,.017,.007),a_amber[r.randrange(5)],r.random()*math.tau)
def custom_goal():
 a_house(903,298,.93,False,True)
 a_woven_crate(850,324,1.1)
 a_woven_crate(858,333,.86)
 a_token_bale(942,332,1.13)
