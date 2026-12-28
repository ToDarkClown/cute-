extends RefCounted
## Generated M13 runtime projection; source of truth: tests/rework_t10_fx_first.gd
## Native canvas ink shapes. All timing here is presentational; there is no model reference.
const INK=Color("#43394b")
const GOLD=Color("#ffcb70")
const CREAM=Color("#fff6d1")
const CORAL=Color("#f57766")
const DARK=Color("#814754")
const FOREST=Color("#285549")
const GREEN=Color("#76c875")
const JADE=Color("#bcec97")

static func poly(c,ps:Array,fill:Color,edge:Color=INK,w:float=1.6):
	var a=PackedVector2Array(ps)
	c.draw_colored_polygon(a,fill)
	a.append(a[0]);c.draw_polyline(a,edge,w,true)

static func silhouette(c,at:Vector2,pts:Array,ang:float,sz:Vector2,fill:Color,edge:Color=INK,w:float=1.5):
	var out:Array=[]
	for p in pts:out.append(at+(p*sz).rotated(ang))
	poly(c,out,fill,edge,w)

static func star(c,at:Vector2,r:float,col:Color,angle:float=.0):
	var pts:Array=[]
	for i in 8:pts.append(at+Vector2.RIGHT.rotated(angle+PI*i/4)*(r if i%2==0 else r*.28))
	c.draw_colored_polygon(PackedVector2Array(pts),col)

static func curve(a:Vector2,b:Vector2,t:float,h:float)->Vector2:
	return a.lerp(b,t)-Vector2(0,h*4*t*(1-t))

static func shadow(c,p:Vector2,x:float,y:float,alpha:float):
	var pts:Array=[]
	for i in 20:pts.append(p+Vector2(cos(TAU*i/20)*x,sin(TAU*i/20)*y))
	c.draw_colored_polygon(PackedVector2Array(pts),Color(.24,.20,.25,alpha))

static func leaf(c,p:Vector2,axis:Vector2,size:float,col:Color):
	var ang=axis.angle()
	silhouette(c,p,[Vector2(-.55,0),Vector2(-.26,-.34),Vector2(.23,-.37),Vector2(.68,-.04),Vector2(.17,.28),Vector2(-.31,.25)],ang,Vector2.ONE*size,col,FOREST,1.15)
	c.draw_line(p-axis*size*.35,p+axis*size*.38,Color("#fff4ba"),1.15,true)

static func bomb(c,p:Vector2,angle:float,sz:Vector2):
	var points=[Vector2(-9,-2),Vector2(-8,-6),Vector2(-4,-9),Vector2(2,-10),Vector2(7,-8),Vector2(10,-4),Vector2(11,0),Vector2(8,4),Vector2(-7,5),Vector2(-10,2)]
	silhouette(c,p,[Vector2(-8,0),Vector2(8,-1),Vector2(7,5),Vector2(3,8),Vector2(-3,8),Vector2(-7,5)],angle,sz,Color("#665164"),INK,2)
	silhouette(c,p,points,angle,sz,CORAL,INK,1.8)
	c.draw_arc(p+(Vector2(0,1)*sz).rotated(angle),5*sz.x,angle+.26,angle+2.58,8,Color("#ffe3b4"),1.2,true)
	for u in [Vector2(-5,-3),Vector2(1,-6),Vector2(6,-2)]:
		c.draw_circle(p+(u*sz).rotated(angle),1.75*sz.x,CREAM,true,-1,true)
	var fuse=p+(Vector2(3,-10)*sz).rotated(angle)
	var twig=Vector2(4,-5).rotated(angle)*sz.x
	c.draw_line(fuse,fuse+twig,INK,2.8,true)
	leaf(c,fuse+twig*.34,Vector2(-.87,-.49).rotated(angle),5*sz.x,GREEN)
	star(c,fuse+twig,3.6*sz.x,GOLD,angle)

static func blast(c,p:Vector2,t:float,r:float,tier:int,echo:bool,reduce:bool):
	var fade=clampf(1-t,0,1);var fac=1.15 if echo and tier==2 else 1.
	var rays=7 if echo else 10
	var outer=clampf(r,18,110)
	if reduce:outer*=.72
	var rr=(8+19*sin(PI*minf(1,t*1.55)))*fac
	if t<.80:
		var shape:Array=[]
		for i in rays*2:
			var a=TAU*i/(rays*2)+.18
			var length=rr*((1.+.12*sin(i*3.1)) if i%2==0 else .52)
			shape.append(p+Vector2(cos(a)*length,sin(a)*length*.78))
		poly(c,shape,Color(CORAL,fade),Color(DARK,fade),2.)
		star(c,p,rr*.75,Color(CREAM,fade),.16)
	for k in (1 if reduce else 3):
		var x=(t-k*.12)/(1.-k*.12)
		if x<=0 or x>=1:continue
		var pts=PackedVector2Array()
		var radius=outer*(.16+.84*(1-pow(1-x,2.0)))
		for i in 41:pts.append(p+Vector2(cos(i*TAU/40)*radius,sin(i*TAU/40)*radius*.47))
		c.draw_polyline(pts,Color(1,.80,.44,(1-x)*.65/(1+k*.25)),2.9-1.2*x,true)
	if reduce:return
	for i in (4 if echo else 5):
		var axis=Vector2.RIGHT.rotated(-PI*(.1+i*.19))
		var q=p+axis*(11+22*t)+Vector2(0,22*t*t)
		c.draw_line(q-axis*4.4,q,Color(CORAL,fade),3.2,true)
		c.draw_line(q-axis*2.5,q,Color(CREAM,fade),1.4,true)

static func arrow(c,p:Vector2,axis:Vector2,weight:float):
	var n=axis.orthogonal()
	var k=weight
	poly(c,[p+axis*12*k,p+axis*4*k-n*4*k,p-axis*4*k-n*5.2*k,p-axis*10*k-n*2*k,p-axis*7*k,p-axis*11*k+n*3*k,p-axis*1*k+n*4*k],GREEN,FOREST,1.8)
	c.draw_line(p-axis*9*k,p+axis*10*k,CREAM,1.65,true)
	c.draw_line(p-axis*4*k,p-axis*1*k-n*3*k,Color("#508b5c"),1.25,true)
	c.draw_line(p-axis*1*k,p+axis*2*k+n*2.7*k,Color("#508b5c"),1.25,true)

static func dew(c,p:Vector2,t:float,sz:float):
	var a=Vector2(cos(t*.4),-1).normalized()
	leaf(c,p+Vector2(-3,3)*sz,Vector2(-.9,-.15).normalized(),7.*sz,GREEN)
	leaf(c,p+Vector2(3,3)*sz,Vector2(.75,-.4).normalized(),6.*sz,JADE)
	silhouette(c,p,[Vector2(0,-9),Vector2(3,-5),Vector2(5,-1),Vector2(4,3),Vector2(1,5),Vector2(-3,4),Vector2(-5,1),Vector2(-4,-3)],-.22,Vector2.ONE*sz,Color("#f8d77d"),FOREST,1.7)
	c.draw_circle(p+Vector2(-1,-2)*sz,1.65*sz,CREAM,true,-1,true)

static func draw(c,e:Dictionary,t:float):
	var a:Vector2=e.a;var b:Vector2=e.b;var kind=String(e.kind)
	var tier=int(e.tier);var reduced=bool(e.reduced);var sz=.88 if reduced else 1.
	var actor=String(e.actor);var dir=a.direction_to(b)
	if dir.length_squared()<.4:dir=Vector2.RIGHT
	var span=a.distance_to(b);var phase=clampf((t-.08)/.54,0.,1.)
	var hit=clampf((t-.62)/.38,0.,1.)
	if actor=="mushroom":
		if kind in ["mat","echo","burst"]:
			if kind=="mat" or (kind=="echo" and e.route=="mushroom_mat"):
				var r=clampf(float(e.amount) if kind=="mat" else 46.,15.,65.)
				var f=sin(PI*t);var mid=b-Vector2(0,2)
				for i in (4 if reduced else 7):
					var ax=Vector2.RIGHT.rotated(TAU*i/(4 if reduced else 7))
					var q=mid+Vector2(ax.x,ax.y*.46)*r*(.52+.44*t if kind=="mat" else 1.-.67*t)
					leaf(c,q,ax,7*f+.5,Color("#81ba97"))
				if kind=="echo" and t>.42:blast(c,b,(t-.42)/.58,54,tier,true,reduced)
			elif kind=="echo":blast(c,b,t,68,tier,true,reduced)
			return
		if kind not in ["shot","box"]:return
		var h=clampf(span*.23,17.,56.)*sz
		var p=curve(a,b,phase,h)
		if t<.625:
			shadow(c,a.lerp(b,phase)+Vector2(0,5+(1-phase)*14),4.+phase*4,1.7+phase,.15)
			var tangent=curve(a,b,clampf(phase+.025,0,1),h)-p
			if not reduced:
				for i in 3:
					var q=curve(a,b,maxf(0.,phase-.033*(i+1)),h)
					c.draw_circle(q+Vector2(0,i*.48),2.6-.56*i,Color(1,.86,.61,.65-.16*i),true,-1,true)
			var squash=1. if t>.56 else 0.
			var spin=(phase*4.8+.2)*signf(dir.x)
			bomb(c,p,spin,Vector2(1.+.19*squash,1.-.32*squash)*sz)
			if tier>=1:
				var badge=p+Vector2(0,4).rotated(spin)
				c.draw_line(badge-Vector2(3,0).rotated(spin),badge+Vector2(3,0).rotated(spin),GOLD,1.5,true)
				if tier==2:star(c,p+Vector2(5,-10).rotated(spin),4.5,CREAM,spin)
		elif e.get("commit",true):blast(c,b,hit,float(e.get("radius",28.)),tier,false,reduced)
	elif actor=="longneck":
		if kind in ["aim","interrupt"]:
			var r=11.+6*t
			for i in 4:
				var start=PI*.5*i+.16+t*.32
				c.draw_arc(b+Vector2(0,-15),r,start,start+.57,6,Color(GOLD,1-t),2,true)
			if kind=="interrupt":
				var off=Vector2(3+6*t,-4)
				c.draw_line(b+Vector2(-4,-8)-off,b+Vector2(1,-19)-off,Color(FOREST,1-t),3,true)
				c.draw_line(b+Vector2(2,-14)+off,b+Vector2(7,-24)+off,Color(CREAM,1-t),2,true)
			return
		if kind not in ["shot","box","pierce"]:return
		var power=e.tag=="power" or kind=="pierce"
		var h=minf(8.,span*.04)
		var q=curve(a,b,phase,h)
		var n=dir.orthogonal()
		if t<.62:
			if t<.13:
				leaf(c,a-dir*4+n*3,(-dir+n*.8).normalized(),9.,GREEN)
				leaf(c,a-dir*4-n*3,(-dir-n*.8).normalized(),8.,JADE)
				if power:star(c,a,9.,GOLD)
			var length=minf(25.+(12 if power else 0),a.distance_to(q))
			c.draw_line(q-dir*length+n*2,q+n*2,Color("#cdf2a1cc"),2.6,true)
			if not reduced:c.draw_line(q-dir*length*.72-n*2,q-n*2,Color("#35796ea8"),1.5,true)
			arrow(c,q,dir,sz*(1.25 if power else 1.))
			if tier>=1:
				c.draw_line(q-dir*8+n*4,q-dir*2+n*2,GOLD,1.2,true)
				if tier==2:c.draw_line(q-dir*8-n*4,q-dir*2-n*2,GOLD,1.2,true)
		else:
			var blade=(dir*.57-n*.82).normalized()
			var side=blade.orthogonal()
			var alpha=1.-hit
			# A tapered diagonal incision, clearly distinct from a healing bloom.
			var half=(14. if power else 11.)*(.72+.52*sin(PI*hit))
			poly(c,[b-blade*half,b+side*(1.9+.6*tier),b+blade*half,b-side*.8],Color(CREAM,alpha),Color(FOREST,alpha),1.1)
			if not reduced:c.draw_line(b-blade*half*.55+side*3,b+blade*half*.77+side*3,Color(JADE,alpha*.86),1.4,true)
			for i in [-1,1]:
				var out=(dir*.32+n*float(i)).normalized()
				var size=9.*(1.-hit)
				if size>1.:leaf(c,b+out*(4+hit*14),out,size,Color(JADE,alpha))
	elif actor=="healer":
		if kind in ["shield","charge"]:
			var at=b+Vector2(0,-17)
			var order=1.-t if kind=="charge" else t
			for i in [-1,1]:
				var d=Vector2(float(i)*.8,-.6)
				leaf(c,at+d*(6+order*8),d,8+5*sin(PI*t),GREEN)
			if kind=="shield":c.draw_arc(at,18.+3*t,-PI+.36,-.36,16,Color(JADE,1-t),3.,true)
			return
		if kind not in ["shot","relay","rescue"]:return
		var scale_factor=(.73 if e.tag=="relay2" else .86 if kind=="relay" else 1.)*sz
		var lift=clampf(span*.19,10.,30.)
		var q=curve(a,b,phase,lift)
		if t<.62:
			for i in (2 if reduced else 4):
				var back=maxf(0.,phase-.048*(i+1))
				var prev=curve(a,b,back,lift)
				c.draw_circle(prev,maxf(.8,3.1-i*.65)*scale_factor,Color(.83,.96,.56,.66-.12*i),true,-1,true)
			dew(c,q,t,scale_factor)
			if tier>=1:
				leaf(c,q+Vector2(-5,-1)*scale_factor,Vector2(-.85,-.53),4.6*scale_factor,JADE)
				if tier==2:star(c,q+Vector2(5,-5)*scale_factor,3.1*scale_factor,CREAM)
		else:
			for i in [-1,1]:
				var ax=Vector2(i*.86,-.4)
				leaf(c,b+ax*(3+11*hit),ax,10*(1-hit)+.2,Color(JADE,1-hit))
			if e.amount>0:
				var at=b+Vector2(0,-4-8*hit)
				c.draw_line(at+Vector2(-3.4,0),at+Vector2(3.4,0),Color(CREAM,1-hit),2.5,true)
				c.draw_line(at+Vector2(0,-3.4),at+Vector2(0,3.4),Color(CREAM,1-hit),2.5,true)

