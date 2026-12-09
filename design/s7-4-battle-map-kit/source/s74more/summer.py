# G100 · sunny mill creek. Loaded into the shared composition after the base terrain.
sum_bank=material('Creek banks / butter grass','799c61','b8c387',3.1)
sum_lip=material('Shallow travertine and grass','789d77','aabe88',4.4)
sum_deep=mat('Opaque celadon brook','246a81','448a9e',.49,bump=.12,scale=1.35)
sum_blue=mat('Thin turquoise wash','55a8ac','8bc9b8',.56,bump=.095,scale=3.9)
sum_silt=mat('Shallow sand through the water','80b4a9','a0c5ad',.55,bump=.095,scale=3.9)
sum_ripple=mat('Sunlit foam edge','c9e7cc','e3efce',.7,bump=0,scale=6)
sum_high=material('Willow meadow','7c9b68','a8b773',1.2)
sum_mid=material('Pasture moss','6e9767','92ae72',1.2)
sum_green=[mat('Riverside foliage %d'%n,a,b,.85,scale=12) for n,(a,b) in enumerate([('507757','84a570'),('647e4d','a7b371'),('446e5b','7fa576'),('6b9a68','92b880'),('83a878','adba79')])]
sum_roof=[mat('Hand glazed blue slate %d'%n,a,b,.49,scale=15) for n,(a,b) in enumerate([('31596c','598798'),('466e7d','7593a0'),('47736f','7c9b9a'),('3f637e','6188a2')])]
sum_white=mat('Mill warm lime plaster','d8c7a2','f1dfb4',.77,scale=19)
sum_stone=[material('River terrace cobble %s'%i,a,b,15) for i,(a,b) in enumerate([('6a8583','a3afa0'),('7e8d8e','b8bbb0'),('7d8b76','b6baa1')])]
sum_shadow=material('Mill window glass','345359','5f7f6b',6)
sum_flower=mat('Pale yellow summer petals','e5bc66','ffe7a1',.76,scale=14)
sum_cord=mat('Washed linen white','d8caad','f5e7c6',.87,scale=11)

def sum_center(y):
    return 149+33*math.sin((y-120)/117)+.030*y+22*math.exp(-((y-315)/63)**2)-36*math.exp(-((y-200)/25)**2)-8*math.exp(-((y-368)/24)**2)

def sum_width(y):
    return 41+13*math.sin(y/53+.44)**2+15*math.exp(-((y-317)/72)**2)

def plank(x,y):
    # Both production lanes cross the same winding brook; no secondary gameplay links.
    return abs(x-sum_center(y)) < sum_width(y)+9 and (abs(y-144)<45 or abs(y-424)<44)

def sum_ribbon(n,m,z,mul=1,pad=0,off=0,aa=1):
    yy=list(range(-90,646,5))
    qs=[]
    for sign, ys in [(1,yy),(-1,list(reversed(yy)))]:
        for y in ys:
            wid=sum_width(y)*mul + pad + 1.7*math.sin(y/12.9+2*sign)+aa*math.sin(y/6.17+sign)
            qs.append(pos(sum_center(y)+sign*wid+off,y,z))
    # board -> world flips Y; order as seen from above remains CCW for top face
    if sum(p[0]*q[1]-p[1]*q[0] for p,q in zip(qs,qs[1:]+qs[:1]))<0:qs.reverse()
    return slab(n,qs,z,.048,m,None,.010)

for i,(a,b,rx,ry) in enumerate([(56,125,78,102),(312,57,131,83),(435,287,165,126),(681,53,175,104),(827,151,154,124),(356,494,155,93),(582,523,146,117),(817,413,166,156)]):
    shape('Soft pasture terraces %d'%i,a,b,rx,ry,-.013+i*.001,1.2+i*.91,sum_high if i%3 else sum_mid,None,.029,.022)
sum_ribbon('Silhouette of grassy banks',sum_bank,.014,1,10)
sum_ribbon('Shallow water over the travertine rim',sum_silt,.021,1,2)
sum_ribbon('Clear slow turquoise current',sum_blue,.031,.91)
sum_ribbon('Deep central current',sum_deep,.042,.58,-1,2,.45)

def sum_is_water(x,y):
    return abs(x-sum_center(y))<sum_width(y)-5

# Sparse asymmetrical lines, not a repetitive wave stamp.
for sy in [10,36,59,86,111,185,209,233,248,267,292,323,343,373,391,461,477,498,524,553]:
    sx=sum_center(sy)
    for j in range(3):
        ox=[-20,10,25][j]+r.uniform(-7,7); y=sy+r.uniform(-8,8)
        if rd(sx+ox,y)<40:continue
        pts=[]
        length=r.uniform(9.5,26)
        for k in range(9):
            t=k/8
            y1=y+(t-.5)*length
            x1=sum_center(y1)+ox+3.4*math.sin(t*math.pi)
            z=.046
            xx,yy=pos(x1,y1,z)
            pts.append((xx,yy,z))
        tube('Faint sun strokes following brook flow',pts,sum_ripple,.010 if j==0 else .005)

for sy in range(4,558,17):
    for ss in [-1,1]:
        ox=ss*(sum_width(sy)+r.uniform(-2,9))
        sx=sum_center(sy)+ox
        if rd(sx,sy)<38 or pd(sx,sy)<29 or 211<sx<267 and 255<sy<322:continue
        a,b=pos(sx,sy,.034)
        if r.random()>.32:
            size=r.uniform(.13,.38)
            orb('Smooth water-tumbled pebble',a,b,.036+size*.22,(size*.55,size*.42,size*.35),r.choice(sum_stone),r.random()*4)
        if r.random()>.36 and sy%3:
            a,b=pos(sx+ss*5,sy+3,.026)
            ditch_reeds(a,b,.026,r.uniform(.43,.77))
        if ss<0 and r.random()<.15 and sy>195 and sy<383:
            a,b=pos(sx+5,sy,.054)
            lily(a,b,.054,r.uniform(.6,1))

def sum_gable(sx,sy,s,house=True):
    z=.038
    a,b=pos(sx,sy,z)
    w=(1.94 if house else 1.37)*s;d=(1.25 if house else .98)*s
    # Low stone plinth, white walls and bean-brown hard edging.
    box('Millstone foundation',(a,b),z+.105*s,(w+.12*s,d+.1*s,.22*s),sum_stone[0],.056*s)
    box('Limewashed mill walls',(a,b),z+.565*s,(w,d,.92*s),sum_white,.050*s)
    for p in [-1,1]:
        box('Oak timber framing',(a+p*(w/2-.052*s),b-d*.503),z+.580*s,(.102*s,.061*s,.88*s),dark,.016*s)
    box('Solid bottom threshold',(a,b-d*.511),z+.265*s,(w,.075*s,.094*s),wood[0],.019*s)
    box('Deep wooden lintel',(a,b-d*.515),z+1.009*s,(w+.065*s,.085*s,.09*s),dark,.018*s)
    if house:
        archwindow(a-.50*s,b-d*.526,z+.370*s,.34*s,.40*s,sum_shadow)
        archwindow(a+.50*s,b-d*.526,z+.370*s,.34*s,.40*s,sum_shadow)
        box('Rounded painted mill door',(a,b-d*.524),z+.495*s,(.39*s,.055*s,.55*s),sum_roof[1],.027*s)
        box('Mill door footing',(a,b-d*.626),z+.14*s,(.54*s,.19*s,.15*s),sum_stone[2],.035*s)
        orb('Brass door handle',a+.115*s,b-d*.562,z+.466*s,(.036*s,.028*s,.035*s),gold)
    else:
        archwindow(a,b-d*.526,z+.37*s,.34*s,.40*s,sum_shadow)
    # Blue ceramic roof tiles on two sloping planes. Project enough roof geometry to read in the oblique 2D view.
    hw=w*.5+.144*s;span=d*.52+.112*s;rim=z+1.064*s;peak=rim+.43*s
    for sign in [-1,1]:
        coords=[(a-hw,b,peak),(a+hw,b,peak),(a+hw,b+sign*span,rim),(a-hw,b+sign*span,rim)]
        if sign<0:coords.reverse()
        o=mesh('Glazed mill roof plane',coords,[(0,1,2,3)],sum_roof[0])
        sol=o.modifiers.new('Roof thickness','SOLIDIFY');sol.thickness=.05*s;bevel(o,.013*s,2)
        n=7 if house else 5
        angle=-sign*math.atan2(peak-rim,span)
        for i in range(1,6):
            q=(i-.43)/5.25
            for j in range(n):
                x=a-hw+(j+.5)*2*hw/n+(.012*s if i%2 else 0)
                y=b+sign*span*q;zz=peak-(peak-rim)*q+.035*s
                o=box('One glazed slate tile',(x,y),zz,(2*hw/n-.012*s,span/5+.017*s,.055*s),sum_roof[(i+j+r.randint(0,2))%4],.018*s)
                o.rotation_euler.x=angle
        tube('Deep wooden gutter',[(a-hw,b+sign*span,rim),(a+hw,b+sign*span,rim)],wood[0],.040*s)
    tube('Roof rolled ridge cap',[(a-hw-.01*s,b,peak+.058*s),(a+hw+.01*s,b,peak+.058*s)],sum_roof[1],.050*s)
    # Low masonry chimney breaks the roof silhouette.
    x=a+w*.27;y=b+d*.17
    box('Mill chimney',(x,y),peak+.06*s,(.228*s,.228*s,.40*s),sum_stone[1],.031*s)
    box('Chimney capping stone',(x,y),peak+.275*s,(.287*s,.282*s,.077*s),sum_stone[2],.023*s)
    if not house:return
    # Broad face-on wheel, tilted a little towards the board camera. Axle joins visibly to mill side.
    wx=a-w*.57-.10*s; wy=b-d*.51; wz=z+.56*s
    rr=.62*s
    def rp(t,rad=rr,thick=0):
        # x/z circle, leaned toward viewer by 32 degrees as hand-painted silhouette
        return (wx+rad*math.cos(t),wy+rad*.45*math.sin(t)+thick,wz+rad*.89*math.sin(t))
    shade_axis=[(wx,wy-.17*s,wz),(wx+.49*s,wy+.16*s,wz)]
    pole('Solid timber wheel axle',shade_axis[0],shade_axis[1],wood[0],.079*s)
    for off in [-.135,.078]:
        aa=[rp(i*math.tau/36,rr,off*s) for i in range(36)]
        tube('Bent laminated wheel rim',aa,wood[0],.055*s,True)
        tube('Copper wheel ferrule',[rp(i*math.tau/36,rr*.88,(off-.016)*s) for i in range(36)],wood[4],.022*s,True)
    for k in range(12):
        angle=k*math.tau/12+.13
        aa=rp(angle,rr,-.14*s)
        pole('Rim-spoke end joint',(wx,wy-.147*s,wz),aa,wood[k%len(wood)],.034*s)
        pole('Endgrain paddle',rp(angle,rr*1.007,-.151*s),rp(angle,rr*1.007,.097*s),wood[2],.053*s)
    orb('Pinned wheel hub',wx,wy-.162*s,wz,(.129*s,.085*s,.112*s),wood[1])
    orb('Copper axle pin',wx,wy-.244*s,wz,(.052*s,.028*s,.051*s),gold)
    # Tiny white splash beads and curved foam strokes mark contact with water.
    for k in range(9):
        ww=wx+r.uniform(-.47,.16)*s;y=wy-r.uniform(.06,.39)*s
        ss=r.uniform(.017,.046)*s
        zz=max(.062,z+r.uniform(-.002,.07)*s)
        orb('Water wheel splash',ww,y,zz,(ss*1.68,ss,ss*.45),sum_ripple)

def sum_willow(sx,sy,s):
    z=.026
    a,b=pos(sx,sy,z); t=a-.10*s
    pole('Bankside bent trunk',(a,b,z),(t,b+.035*s,z+.72*s),wood[3],.116*s)
    for j,(dx,dy,dz) in enumerate([(-.45,.04,1.16),(-.12,.23,1.52),(.17,-.06,1.27),(.42,.14,1.31),(.05,.43,1.38)]):
        x=a+dx*s;y=b+dy*s;zz=z+dz*s
        pole('Willow sweeping branch',(t,b+.035*s,z+.53*s),(x,y,zz+.12*s),wood[1],.042*s)
        orb('Summer canopy cluster',x,y,zz,(.33*s,.34*s,.30*s),sum_green[j])
        for k in range(3):
            x2=x+(-.16+k*.14)*s;y2=y-.095*s+(k%2)*.096*s;z2=zz-.20*s-r.uniform(0,.12)*s
            orb('Drooping willow tassel',x2,y2,z2,(.137*s,.133*s,.299*s),sum_green[(j+1)%5],j*.2)
    for j in range(5):
        aa=j*math.tau/5
        pole('Willow surface root',(a+math.cos(aa)*.09*s,b+math.sin(aa)*.08*s,z+.10*s),(a+math.cos(aa)*(.23+r.random()*.09)*s,b+math.sin(aa)*.19*s,z+.018*s),wood[1],.044*s)

# The mill hangs above an actual widening of the same ribbon, not a centerpiece pond.
sum_gable(282,309,1.00)
sum_gable(468,319,.66,False)
sum_gable(788,118,.67,False)
sum_gable(820,450,.74,False)

for sx,sy,ss in [(42,111,.82),(85,61,.84),(293,88,.84),(485,61,.77),(560,89,.84),(648,66,.95),(723,110,.76),(862,135,.78),(937,84,1.15),(58,334,.90),(42,509,1.02),(293,527,.85),(411,519,.95),(593,525,.86),(714,502,.78),(921,416,.87),(947,512,1.02)]:
    if rd(sx,sy)>49 and pd(sx,sy)>38:sum_willow(sx,sy,ss)

# Grouped low detail leaves the central defence field quiet.
for sx,sy in [(96,83),(310,109),(359,106),(450,76),(552,91),(742,89),(896,151),(935,173),(58,289),(63,363),(351,293),(394,309),(515,298),(549,345),(734,321),(793,346),(885,389),(847,485),(781,506),(571,481),(336,478),(84,474)]:
    for k in range(4):
        x=sx+r.gauss(0,14);y=sy+r.gauss(0,12)
        if rd(x,y)<44 or pd(x,y)<27 or sum_is_water(x,y):continue
        a,b=pos(x,y,.025)
        if k%2:
            grasses(a,b,.025,r.uniform(.32,.58))
        else:
            sz=r.uniform(.14,.35)
            orb('Grass-softened bank pebbles',a,b,.026+sz*.18,(sz*.52,sz*.39,sz*.28),r.choice(sum_stone),r.random()*3)
        if k in (1,3):
            r1=r.uniform(.018,.032);zz=.10+r.uniform(.030,.050)
            pole('Yellow brook flower stems',(a,b,.031),(a,b,zz),sum_green[2],.009)
            for j in range(5):
                q=math.tau*j/5
                orb('Summer buttercup petals',a+r1*math.cos(q),b+r1*math.sin(q),zz,(r1*.81,r1*.72,r1*.44),sum_flower,q)

for sx,sy in [(344,324),(358,328),(442,336),(844,464)]:
    if rd(sx,sy)<41 or pd(sx,sy)<25:continue
    a,b=pos(sx,sy,.034)
    sz=.25+r.random()*.11
    cy('Small mill supply barrel',a,b,.033+sz*.50,sz*.46,sz*.45,sz,wood[2],13,.021)
    donut('Dark barrel hoop',a,b,.033+sz*.25,sz*.46,sz*.46,dark,.012)
    donut('Dark barrel top hoop',a,b,.033+sz*.74,sz*.46,sz*.46,dark,.012)
