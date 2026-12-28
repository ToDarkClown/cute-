extends RefCounted
## Generated M13 runtime projection; source of truth: tests/rework_r2_contact_ink.gd
## Optional R2 field ink; no RNG, game time mutation, screen shake, or damage calls.
const First=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_first.gd")
const Ink=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_more.gd")
const SOIL=Color("765347")
const CLAY=Color("ae7960")
const DUST=Color("edd2ac")
const HOT=Color("fff4b7")
const EMBER=Color("e97b56")

static func tint(value:Color,opacity:float)->Color:
	return Color(value,clampf(opacity,0,1))

static func tail(e:Dictionary)->float:
	return .20 if e.actor=="mushroom" and e.kind in ["shot","box"] and e.commit else 0.

static func sweep(c,p:Vector2,r:float,y:float,from:float,to:float,col:Color,thick:float):
	Ink.ellipse(c,p,r,r*y,col,thick,from,to)

static func wedge(c,base:Vector2,vec:Vector2,width:float,fill:Color,edge:Color):
	var n:=vec.normalized().orthogonal()
	Ink.face(c,[base-n*width*.75,base+vec*.42-n*width*.4,base+vec,base+vec*.34+n*width*.69,base+n*width],fill,edge,.85)

static func raised_lips(c,p:Vector2,age:float,tier:int,calm:bool,echo:bool):
	# One physical impulse, not another damage tick. A paid shell folds the soil
	# up on both sides; tier II cleaves the groove into a three-pronged pattern.
	if tier<=0 or age<.006:return
	var end:=.19 if tier==1 else .24
	var u:=clampf((age-.006)/end,0,1)
	if u<=0. or u>=1.:return
	var out:=1.-pow(1.-u,2.8)
	var alpha:=smoothstep(0.,.07,u)*(1.-smoothstep(.53,1.,u))
	var lip:=sin(PI*sqrt(u))
	var span:float=(17.+7.*out if tier==1 else 23.+12.*out)*(.75 if echo else .82 if calm else 1.)
	for side in [-1,1]:
		var axis:=Vector2(side,0)
		var n:=Vector2.UP
		var root:=p+axis*(4.+4.*out)+Vector2.DOWN*1.5
		var v:=axis*span*out
		var lift:=n*(3.+lip*(6. if tier==1 else 10.))
		# Tapered illustrated soil curl: a dark umber underside, ochre inner lip.
		var ribbon:=[root,root+v*.41+lift*.14,root+v*.75+lift*.52,root+v+lift,root+v*.91+lift*.33,root+v*.78-lift*.12,root+v*.40-lift*.19]
		Ink.face(c,ribbon,tint(Color("ce9366"),alpha),tint(SOIL,alpha*.91),1.25)
		Ink.path(c,[root+v*.1,root+v*.5+lift*.12,root+v*.78+lift*.54,root+v*.96+lift*.86],tint(HOT,alpha),1.35)
	if tier<2:return
	var fissure:=clampf(age/.13,0,1)
	for i in (2 if calm else 3):
		var dir:=Vector2(-.91 if i==0 else .90 if i==1 else .12,.40 if i<2 else .82)
		var v:=dir*(20.+6.*out)*fissure
		var root:=p+dir*3.
		var n:=dir.orthogonal()*(2.1 if i%2 else -2.1)
		var points:=[root,root+v*.43,root+v*.46+n,root+v*.74+n*.3,root+v]
		Ink.path(c,points,tint(SOIL,alpha*.88),2.25)
		Ink.path(c,[points[0]-Vector2(0,.9),points[1]-Vector2(0,.9),points[2]-Vector2(0,.9)],tint(First.GOLD,alpha),1.)

static func ground_impact(c,p:Vector2,time:float,tier:int,radius:float,calm:bool,echo:bool=false):
	# Clustered low contact shadow, interrupting paper-like core and raised dirt.
	# Core expires first, impressions run out across the ground, only dust remains.
	var life:=maxf(time,0.)
	var q:=clampf(life/.115,0,1)
	var wave:=clampf(life/(.128 if echo else .21),0,1)
	var fall:=clampf(life/(.23 if echo else .34),0,1)
	var dust:=clampf((life-.051)/(.19 if calm else .30),0,1)
	var power:=int(clampi(tier,0,2))
	var s:=.76 if echo else .87 if calm else 1.
	var centre:=p+Vector2(0,1)
	if wave<1.:
		var out:=1.-pow(1.-wave,2.4)
		var r:=lerpf(5.,clampf(radius*.65,16.,61.)*s,out)
		First.shadow(c,centre,9.+21*out,2.+3*out,(1.-wave)*.24)
		for i in (2 if calm else 4):
			var start:float=.23+i*1.6
			sweep(c,centre,r,.38,start,start+1.06,tint(SOIL,(1.-wave)*.65),2.6-1.2*wave)
			sweep(c,centre-Vector2(0,1),r,.38,start+.12,start+1.21,tint(First.CREAM,1.-wave),2.4-wave)
		if power>0 and wave>.16 and not calm:
			var v:float=(wave-.16)/.84
			sweep(c,centre,4.+r*v,.38,-.03,2.82,tint(First.GOLD,1.-v),1.6)
	raised_lips(c,centre,life,power,calm,echo)
	if dust>0. and dust<1.:
		# Two banks, not a screen-wide grey cloud. Draw behind debris; end by evaporation.
		var density:=2 if calm else 3+power
		for i in density:
			var side:=(-1. if i%2==0 else 1.)
			var member:=float(i/2)
			var arch:=sin(PI*dust)
			var bp:=centre+Vector2(side*(4.+member*3.+dust*(9.+member*6.))*s,-(2.+12.*dust+member*4.*arch)*s)
			var spread:=s*(2.+arch*(4.+member*.8))
			var cloud:=[Vector2(-1,.40),Vector2(-.91,-.14),Vector2(-.53,-.68),Vector2(-.13,-.80),Vector2(.13,-1.),Vector2(.66,-.74),Vector2(1.,-.18),Vector2(.86,.42),Vector2(.27,.57),Vector2(-.47,.59)]
			First.silhouette(c,bp,cloud,side*.14,Vector2(spread,spread*.80),tint(DUST,arch*.88),tint(CLAY,arch*.57),.95)
	if fall<1. and not calm:
		var count:=4+power*2 if not echo else 4
		for i in count:
			var side:=(-1. if i%2==0 else 1.)
			var f:=float(i+1)/(count+1.)
			var vel:=Vector2(side*(15.+18.*f),-22.-15.*sin(i*2.1))
			var offset:=vel*fall+Vector2.DOWN*(29.+4.*f)*fall*fall
			var bp:=centre+offset*s
			var orientation:=vel.normalized().rotated(side*(.23+3.*fall))
			wedge(c,bp,orientation*(2.8+f*3.)*s,1.3*s,tint(CLAY,1.-fall),tint(SOIL,1.-fall))
	if q>=1.:return
	var snap:float=sin(sqrt(maxf(q,.001))*PI)
	var points:=[Vector2(-17,3),Vector2(-10,0),Vector2(-20,-9),Vector2(-7,-5),Vector2(-10,-15),Vector2(-2,-9),Vector2(1,-21),Vector2(4,-8),Vector2(10,-16),Vector2(8,-5),Vector2(19,-9),Vector2(12,-1),Vector2(17,3),Vector2(4,5),Vector2(-6,5)]
	var stretch:=Vector2((.49+.62*snap)*s,(.45+.67*snap)*s)
	First.silhouette(c,centre,points,0.,stretch,tint(EMBER,1.-q*.8),tint(First.DARK,1.-q),1.6)
	First.silhouette(c,centre+Vector2(0,1),points,0.,stretch*.55,tint(HOT,1.-q*.9),tint(First.GOLD,1.-q),1.)
	if power==2 and not calm:
		for i in [-1,1]:
			wedge(c,centre+Vector2(i*5,-3),Vector2(i*(11.+7.*snap),-13.+6.*snap)*s,2.2,tint(First.GOLD,1.-q),tint(CLAY,1.-q))

static func looking_at(a:Vector2,b:Vector2,t:float,arc:float)->Vector2:
	# Lingers fractionally near crest, accelerating into the landing. Endpoints unchanged.
	var u:=clampf(t,0.,1.)
	var leg:float=u*.80 if u<.46 else .368+(u-.46)*(.91+.48216735*(u-.46))
	if u>=1.:leg=1.
	return First.curve(a,b,clampf(leg,0,1),arc)

static func mushroom(c,e:Dictionary,t:float):
	var a:Vector2=e.a;var b:Vector2=e.b;var calm:bool=e.reduced
	var power:=int(e.tier)
	var dir:=a.direction_to(b)
	if dir.length_squared()<.25:dir=Vector2.RIGHT
	var h:=clampf(a.distance_to(b)*.28,21.,57.)*(.60 if calm else 1.)
	if t>=.62:
		if e.commit:ground_impact(c,b,float(e.age)-float(e.duration)*.62,power,float(e.get("radius",34.)),calm)
		return
	var u:=clampf((t-.045)/.527,0,1)
	var contact:=smoothstep(.562,.619,t)
	var foot:=b-Vector2(0,5.) # shell touches the road with its bottom, not centre
	var at:=looking_at(a,foot,u,h)
	var nudge:float=(1.-smoothstep(.00,.073,t))*3.4
	at-=dir*nudge
	# A grounded shadow sharpens under the falling shell. No full-map lighting.
	var gap:float=sin(PI*u)
	First.shadow(c,Vector2(at.x,lerpf(a.y+14.,b.y+2.,u)),4.+4.*u-1.2*gap,1.4+u*.9,.15+.12*contact)
	if not calm and u>.04 and u<1.:
		var trail:=PackedVector2Array()
		for i in 8:
			var back:=maxf(0.,u-(1.-float(i)/7.)*(.10+.055*u))
			trail.append(looking_at(a,foot,back,h))
		Ink.path(c,trail,tint(First.GOLD,.60),2.0 if power==0 else 2.8)
		if power>0:
			var trail2:=PackedVector2Array()
			for v in trail:trail2.append(v+Vector2(-dir.y,dir.x)*2.5)
			Ink.path(c,trail2,tint(First.CREAM,.68),1.3)
	if t<.11:
		var a0:=1.-t/.11
		wedge(c,a-dir*4.,-dir.rotated(-.42)*(7.+4*a0),1.6,tint(First.CREAM,a0),tint(CLAY,a0))
	var spin:float=lerp_angle((u*3.7-.32)*signf(dir.x),0.,contact)
	var body:=Vector2(1.+.27*contact,1.-.38*contact)
	First.bomb(c,at+Vector2(0,contact*1.5),spin,body*(.86 if calm else 1.))
	if power>0:
		var band:=at+Vector2(0,4).rotated(spin)
		c.draw_line(band-Vector2(4,0).rotated(spin),band+Vector2(4,0).rotated(spin),First.GOLD,1.85,true)
		if power==2:
			c.draw_line(band-Vector2(3,2).rotated(spin),band+Vector2(3,-2).rotated(spin),First.CREAM,1.5,true)
			if not calm and u>.04 and u<.99:
				var prev:=looking_at(a,foot,maxf(0.,u-.057),h)
				var back:=at.direction_to(prev)
				if back.length_squared()>.5:wedge(c,at+back*7.,back*9.,2.05,tint(First.GOLD,.86),tint(First.DARK,.74))
	if contact>.04:
		var r:=6.+3.*contact
		for s in [-1,1]:
			Ink.path(c,[b+Vector2(s*r,1.),b+Vector2(s*(r+4.),1.-2.*contact)],tint(SOIL,contact*.81),1.6)

static func detail(c,e:Dictionary,t:float):
	var actor:=str(e.actor);var k:=str(e.kind);var a:Vector2=e.a;var b:Vector2=e.b
	if actor=="mushroom" or (not e.commit):return
	var hit:=.62 if actor in ["longneck","healer"] else Ink.contact_fraction(actor)
	if t<hit:return
	var q:float=(t-hit)/(1.-hit)
	if q>=1.:return
	var dir:=a.direction_to(b)
	if dir==Vector2.ZERO:dir=Vector2.RIGHT
	var n:=dir.orthogonal()
	var f:=1.-q
	var power:=int(e.tier)
	match actor:
		"longneck":
			if k not in ["shot","pierce","box"]:return
			# Carved entry notch and forward splinters indicate the arrow's travel.
			for side in [-1,1]:
				var v:Vector2=dir.rotated(side*(.40+.22*q))
				var start:=b+v*(2.+q*(8.+2.*power))
				wedge(c,start,v*(5.+2.*power)*(1.-q*.7),1.6,tint(First.JADE,f),tint(First.FOREST,f))
		"healer":
			if k not in ["shot","rescue","relay"] or e.amount<=0:return
			# A small upward-opening calyx, not a strike or a health number.
			for side in [-1,1]:
				var v:=Vector2(side*.70,-.71)
				var start:=b+Vector2(side*2.,-1.)+v*7.*q
				wedge(c,start,v*(5.+power*1.2),1.9,tint(HOT,f),tint(First.FOREST,f*.9))
		"deepseek":
			if k not in ["shot","skill","box"]:return
			# Two chalk slaps at the rim; the moving ball is unchanged.
			for side in [-1,1]:
				wedge(c,b+n*side*(4.+q*7.),(n*side-dir*.28)*(6.+power),1.8,tint(Ink.ORANGE,f),tint(SOIL,f))
		"bigmouth":
			if k!="shot":return
			for side in [-1,1]:
				wedge(c,b+n*side*(4.+q*6.),(dir*.26+n*side)*(5.+power),1.7,tint(First.CREAM,f),tint(SOIL,f))
		"claude":
			if k not in ["shot","box"]:return
			for side in [-1,1]:
				Ink.path(c,[b+n*side*5.,b+n*side*9.+dir*(2.+q*3.),b+n*side*(12.+q*3.)],tint(Ink.RED,f),1.5)
		"fog":
			if k not in ["shot","box"]:return
			for side in [-1,1]:
				var at:=b+Vector2(side*(5.+5.*q),0)
				sweep(c,at,3.+3.*q,.60,.13,PI*1.31,tint(Ink.FROST,f),1.9)
		"bell":
			if k not in ["skill","duet","watch"]:return
			for recipient in e.points:
				var target:Vector2=recipient
				sweep(c,target,5.+10*q,.73,-1.24,-.23,tint(Ink.GOLD,f),1.95)

static func treasure(c,e:Dictionary,t:float):
	var kind:=str(e.get("chip_style",""))
	if kind=="":return
	var a:Vector2=e.a;var b:Vector2=e.b;var ease:=smoothstep(0.,.62,t)
	var cool:bool=e.reduced;var theme:=Color("bb8648")
	var dir:=a.direction_to(b)
	if dir==Vector2.ZERO:dir=Vector2.RIGHT
	var p:Vector2=a.lerp(b,ease)
	var fly:=t<.62
	match kind:
		"bomb":
			mushroom(c,e,t)
			return
		"bite":
			Ink.teeth(c,b-dir*(2.+5.*(1.-ease)),dir,.85,1.-ease,1.-smoothstep(.62,1.,t))
		"leaf":
			# Dry brushing leaves away from the latch; never a green '+'.
			if fly:
				var path:=First.curve(a,b,ease,13.)
				First.leaf(c,path,dir.rotated(sin(PI*ease)*.5),11.,First.JADE)
		"resonate":
			if fly:
				Ink.note(c,First.curve(a,b,ease,10.),ease*.26,.78,1.)
			else:
				var q:float=(t-.62)/.38
				sweep(c,b,4.+9.*q,.66,-1.3,2.1,tint(Ink.GOLD,1.-q),1.75)
		"mist":
			if fly:Ink.swirl(c,p,6.4,ease*2.,1.)
			else:theme=Ink.FROST
		"arrow":
			if fly:First.arrow(c,p,dir,.87)
		"bounce":
			if fly:Ink.ball(c,First.curve(a,b,ease,18.),7.4,3.*ease,0.)
			else:theme=Ink.ORANGE
		"charm":
			if fly:Ink.shard(c,First.curve(a,b,ease,7.),dir.angle(),.84,cos(PI*ease))
			else:theme=Ink.RED
	if fly:return
	var q:=clampf((t-.62)/.38,0,1)
	for s in [-1,1]:
		var axis:=Vector2(s*.72,-.68)
		var start:=b+axis*(3.+7.*q)
		wedge(c,start,axis*(3.8-2.*q),1.4,tint(First.CREAM,1.-q),tint(theme,1.-q))
