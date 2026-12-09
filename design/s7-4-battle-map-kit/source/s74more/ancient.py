def ancient_build():
 # G300: The old radish grove. Soft hand-cut basalt and fossil driftwood, not a second cabin village.
 a_rng=random.Random(845300)
 a_slate=[material("Grove masonry %d"%k,*c,6+k) for k,c in enumerate([
  ("42545d","697078"),("4c5d62","778387"),("53606c","7c8293"),("5c6870","8a8c91"),("73777e","929ba4")
 ])]
 a_side=material("Split slate terrace side","344c4b","596362",8)
 a_lichen=material("Iridescent root lichens","67735b","acaf74",9)
 a_moss=[material("Ancient moss velvet %d"%k,*c,5) for k,c in enumerate([
  ("465d4b","758069"),("4c6854","758f68"),("636e51","919e70")
 ])]
 a_wood=[material("Silver bark cut %d"%k,*c,5+k) for k,c in enumerate([
  ("82776a","b9ac95"),("a28d76","d5c4a9"),("78695d","a89683")
 ])]
 a_vein=material("Grain cut warm grey","a8937a","dbc9a9",12)
 a_joint=material("Quiet old masonry joints","405058","535e65",13)
 a_clay=material("Coral ceramic ritual pots","966955","c4906d",10)
 a_peach=material("Saffron fired terracotta","ad8c58","dfb477",12)
 a_teal=material("Blue glazed shrine ceramic","446e71","77a09b",11)
 a_inlay=mat("Weathered jade-green radial inlay","7ca89a","98bcaa",.67,.18,.10,14)
 a_dark=material("Sanctum inside","192827","344644",6)
 a_leaves=[material("Ancient sage felt foliage %d"%k,*c,10+k) for k,c in enumerate([
  ("3b6053","628b6d"),("4d7566","7d9b74"),("648274","98ad86"),("426765","608581")
 ])]
 a_spark=mat("Aged apricot glass","e9b769","f5d389",.43,.69,.05,10)

 def a_w(x,y,z=0):
  return (*pos(x,y,z),z)

 def a_rock(x,y,s=.35,z=.025):
  xx,yy=pos(x,y,z)
  orb("Slate pebble",xx,yy,z+.07*s,(.57*s,.39*s,.28*s),a_rng.choice(a_slate[:3]),a_rng.random()*math.tau)
  if a_rng.random()<.66:
   orb("Thin velvety lichen crust",xx-.11*s,yy+.02*s,z+.21*s,(.38*s,.26*s,.11*s),a_rng.choice(a_moss),a_rng.random()*math.tau)

 def a_growth(x,y,s=.62,z=.03):
  xx,yy=pos(x,y,z)
  for j in range(3):
   px=xx+a_rng.uniform(-.15,.15)*s;py=yy+a_rng.uniform(-.11,.12)*s
   for k in range(2):
    dz=a_rng.uniform(.08,.15)*s
    o=orb("Copper fern bead",px+a_rng.uniform(-.06,.06),py+a_rng.uniform(-.06,.06),z+dz,(.04*s,.15*s,.043*s),a_rng.choice(a_leaves),a_rng.random()*math.tau)
    o.rotation_euler.x=a_rng.uniform(.35,.86)
   if a_rng.random()<.24:
    orb("Tiny apricot spore",px,py,z+.13*s,(.038*s,.038*s,.032*s),a_peach)

 def a_root(name, knots, m, grains=True):
  # Smooth, flattened variable-diameter roots shown as continuous carved forms.
  xyz=[a_w(px,py,z) for px,py,z,rad in knots]; radii=[o[3] for o in knots]
  ps=[Vector(p) for p in xyz]; u=[]; rs=[]
  for i in range(len(ps)-1):
   p0,p1,p2,p3=ps[max(i-1,0)],ps[i],ps[i+1],ps[min(i+2,len(ps)-1)]
   for q in range(8):
    t=q/8;v=.5*(2*p1+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t)
    u.append(v); rs.append(radii[i]+(radii[i+1]-radii[i])*t)
  u.append(ps[-1]);rs.append(radii[-1])
  vs=[]; sides=12
  for i,v in enumerate(u):
   d=(u[min(i+1,len(u)-1)]-u[max(i-1,0)]).normalized()
   n=d.cross(Vector((0,0,1)))
   if n.length<.1: n=Vector((0,1,0))
   n.normalize(); b=n.cross(d).normalized()
   for j in range(sides):
    t=j*math.tau/sides
    vv=v+(n*math.cos(t)+b*math.sin(t)*.84)*rs[i]*(1+.07*math.sin(t*3+i*.37))
    vs.append(tuple(vv))
  faces=[tuple(range(sides))]
  for i in range(len(u)-1):
   for j in range(sides):
    a=i*sides+j; v=i*sides+(j+1)%sides
    faces.append((a,a+sides,v+sides,v))
  faces.append(tuple(reversed(range((len(u)-1)*sides,len(u)*sides))))
  root=mesh(name,vs,faces,m);smooth(root)
  if grains:
   for j in [2,3,4]:
    marks=[tuple(Vector(vs[i*sides+j])*1.013-u[i]*.013) for i in range(1,len(u)-2)]
    tube("Soft carved root grain",marks,a_vein,.010 if j%2 else .015)
  return root

 def a_canopy(x,y,s=1):
  # Screen-projected branch tips keep the top and lane silhouette controlled.
  for dx,dy,dz,rad in [(-40,-34,1.32,.48),(-18,-54,1.85,.53),(18,-52,2.03,.59),(46,-35,1.65,.48),(-28,-22,1.65,.50),(19,-29,1.92,.54),(4,-68,2.10,.56)]:
   px,py=x+dx*s,y+dy*s
   if rd(px,py)<29+rad*46*s: continue
   xx,yy=pos(px,py,dz*s)
   for k in range(3):
    w=rad*s*a_rng.uniform(.77,1.13)
    orb("Layered velvet leaf cloud",xx+a_rng.uniform(-.20,.20)*s,yy+a_rng.uniform(-.20,.20)*s,dz*s+a_rng.uniform(-.14,.19)*s,(w,w*.91,w*.57),a_rng.choice(a_leaves),a_rng.random()*2.5)

 def a_tree(x,y,s=1):
  a_root("Rising silver trunk",[(x,y,.13,.48*s),(x-8*s,y-21*s,.62*s,.36*s),(x+4*s,y-41*s,1.12*s,.27*s),
   (x+6*s,y-55*s,1.61*s,.20*s),(x+18*s,y-68*s,2.03*s,.08*s)],a_wood[1])
  for side in [-1,1]:
   a_root("Forked silvery branch",[(x+3*s,y-37*s,.99*s,.24*s),(x+side*25*s,y-49*s,1.36*s,.16*s),
        (x+side*44*s,y-47*s,1.68*s,.08*s),(x+side*55*s,y-48*s,1.72*s,.025*s)],a_wood[0])
  a_canopy(x,y,s)

 def a_plateau(x,y,rx,ry,phase,z):
  shape("Ancient fractured slate lift",x,y+1,rx,ry,z,phase,a_side,a_side,.17,.062)
  shape("Sage moss cushion over stone",x,y-2,rx*.98,ry*.99,z+.042,phase,a_moss[1],a_moss[0],.075,.05)
  for j in range(12):
   theta=(j+1)*math.pi/14; px=x+rx*math.cos(theta);py=y+ry*math.sin(theta)*.88
   if rd(px,py)<34 or pd(px,py)<24:continue
   w=a_rng.uniform(.16,.37); box("Pillowed exposed strata",pos(px,py,z+.014),z+.014,(w,.20,.105),a_rng.choice(a_slate),.041,a_rng.uniform(-.4,.4))

 a_plateau(70,220,77,55,1.4,.085)
 a_plateau(486,230,75,47,.9,.089)
 a_plateau(778,181,136,68,3.4,.092)
 a_plateau(818,441,116,65,2.5,.101)
 a_plateau(241,426,83,35,2.7,.072)
 for x,y,s in [(44,231,.94),(785,201,1.15),(902,202,.92),(865,466,1.22),(602,545,.88),(296,550,.92),(21,557,.83)]:
  a_tree(x,y,s)
 for knots in [
  [(40,222,.26,.44),(75,231,.19,.36),(111,244,.15,.29),(145,248,.10,.15),(176,235,.035,.035)],
  [(44,228,.24,.31),(61,252,.18,.23),(73,273,.09,.14),(104,269,.025,.025)],
  [(790,201,.24,.43),(756,210,.18,.32),(725,223,.12,.25),(688,216,.08,.13),(661,224,.025,.04)],
  [(865,454,.24,.44),(828,462,.19,.29),(793,466,.125,.21),(777,488,.080,.11),(749,495,.02,.025)],
  [(869,454,.26,.36),(908,454,.17,.26),(931,431,.112,.14),(958,429,.03,.031)],
  [(297,547,.29,.38),(281,530,.17,.25),(248,522,.09,.14),(210,542,.035,.02)],
  [(601,543,.23,.39),(557,535,.13,.25),(528,534,.08,.16),(494,543,.018,.031)]
 ]:
  a_root("Silver root gripping earth",knots,a_wood[a_rng.randrange(len(a_wood))])

 def a_stair(name,x,y,w,how=3):
  for j in range(how):
   zz=.081+(how-j)*.042
   box(name,pos(x,y+j*6,zz),zz,(w+j*.09,.20,.12),a_slate[(j+2)%4],.036)

 # Story landmark: an open-sky archive, with a stone radish relief rather than a new character.
 for i,(radius,z,mat0) in enumerate([(.93,.14,a_slate[0]),(.78,.23,a_slate[2]),(.66,.295,a_slate[1])]):
  px,py=pos(487,226,z)
  cy("Octagonal archive foundation",px,py,z,radius,radius,.13,mat0,10,.047)
 a_stair("Ruined archive inset tread",487,245,1.02)
 for i,(ang,hh) in enumerate([(37,.58),(78,.86),(121,.78),(162,.48),(-165,.25),(-23,.25)]):
  t=math.radians(ang); x=487+41*math.cos(t); y=227-31*math.sin(t)
  for j in range(max(1,round(hh/.18))):
   zz=.24+j*.15
   box("Carved broken archive column",pos(x,y-4*j,zz),zz,(.29,.33,.19),a_slate[(j+i)%len(a_slate)],.041,a_rng.uniform(-.12,.12)+t*.20)
 px,py=pos(487,221,.31)
 donut("Faded jade circle set in slab",px,py,.339,.41,.34,a_inlay,.022)
 orb("Carved little radish seal",px,py,.346,(.17,.22,.035),a_inlay)
 for sign in [-1,1]:
  tube("Two incised leaves",[(px,py+.13,.353),(px+sign*.073,py+.234,.353),(px+sign*.20,py+.265,.353)],a_inlay,.018)
 # Low pottery, moss, rubble and cairns stay clear of deploy rings.
 for x,y,s in [(444,249,.52),(522,243,.72),(650,260,.51),(259,399,.58),(271,408,.43),(835,391,.57),(800,405,.57),(719,152,.56)]:
  zz=.06
  xx,yy=pos(x,y,zz)
  cy("Stoneware vessel foot",xx,yy,zz+.06,.12*s,.14*s,.12,a_side,13,.013)
  orb("Half-buried glazed ceramic",xx,yy,zz+.14,(.22*s,.23*s,.16),a_rng.choice([a_clay,a_peach,a_teal]))
  cy("Ring rim",xx,yy,zz+.28,.116*s,.134*s,.047,a_teal,15,.015)
  cy("Black bowl mouth",xx,yy,zz+.309,.093*s,.108*s,.018,a_dark,15,.005)

 for x,y in [(251,429),(223,420),(272,427),(684,112),(702,108),(712,123),(889,148),(918,151),(929,183),(930,400),(947,390),(748,429)]:
  if rd(x,y)>32 and pd(x,y)>23:
   zz=.065
   for j in range(a_rng.randrange(1,4)):
    z=zz+j*.11
    box("Scattered fallen wall length",pos(x+3*j,y-3*j,z),z,(.46-.07*j,.34,.15),a_slate[(j+2)%5],.034,a_rng.uniform(-.55,.55))
 for cx,cy0,n in [(51,251,18),(156,184,18),(176,418,20),(309,418,13),(456,216,14),(521,253,10),(732,145,20),(775,465,29),(932,399,22),(106,521,21),(444,523,14),(34,42,6),(271,32,14),(720,38,20)]:
  for i in range(n):
   px=cx+a_rng.gauss(0,21);py=cy0+a_rng.gauss(0,12)
   if rd(px,py)<35 or pd(px,py)<25:continue
   if a_rng.random()<.50:a_rock(px,py,a_rng.uniform(.22,.57),.04)
   else:a_growth(px,py,a_rng.uniform(.55,1.00),.038)

 def custom_goal():
  # Right-hand gate is a hollow stone lintel embraced by the living roots, not an obstruction in the lane.
  x,y=907,294
  for i in range(3):
   zz=.070+i*.036
   box("Goal worn entrance stair",pos(x,y+17-6*i,zz),zz,(1.66-i*.12,.27,.103),a_slate[i],.048)
  for side in [-1,1]:
   for i in range(5):
    z=.17+i*.195
    box("Rounded gate basalt jamb",pos(x+side*(39-i*.6),y-i*3,z),z,(.47,.63,.25),a_slate[(i+1)%5],.06,side*.05)
   gx=x+side*39
   orb("Small firelight set into the jamb",*pos(gx,y+10,.46),.46,(.075,.09,.08),a_spark)
   a_root("Root wrapping the old stone gate",[ (x+side*48,y+4,.13,.19),(x+side*52,y-10,.28,.17),
         (x+side*41,y-23,.77,.14),(x+side*31,y-32,1.12,.12),(x+side*11,y-43,1.22,.023)],a_wood[side>0])
  for i in range(7):
   ang=(i*22+24)*math.pi/180
   px=x+39*math.cos(ang); py=y-10-20*math.sin(ang);zz=.82+.56*math.sin(ang)
   o=box("Seven tumbled lintel stones",pos(px,py,zz),zz,(.32,.62,.27),a_slate[(i+1)%5],.046)
   o.rotation_euler.y=ang-math.pi/2
  box("Sheltered end wall",pos(x,y-19,.59),.59,(1.14,.21,.98),a_dark,.095)
  px,py=pos(x,y-26,1.37)
  orb("Jade keystone over exit",px,py,1.37,(.13,.11,.12),a_inlay)
 return custom_goal

custom_goal=ancient_build()
