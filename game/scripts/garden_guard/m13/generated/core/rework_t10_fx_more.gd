extends RefCounted
## Generated M13 runtime projection; source of truth: tests/rework_t10_fx_more.gd
## Original procedural silhouettes drawn in board space. Read-only presentation.
const ACTORS := ["deepseek","claude","fog","bell","bigmouth"]
const INK := Color("49372f")
const CREAM := Color("fff2d0")
const ORANGE := Color("ed8848")
const RED := Color("c14649")
const TEAL := Color("58b8b2")
const FROST := Color("a3dbea")
const ICE := Color("dcf9ed")
const GOLD := Color("f4c663")

static func xy(v, fallback:=Vector2.ZERO)->Vector2:
	if v is Vector2:return v
	if v is Array and v.size()>=2:return Vector2(v[0],v[1])
	return fallback

static func impact_sound(layer,fx:Dictionary)->void:
	# Only the committed slam/rebound earns an extra short landing cue; base shots stay quiet.
	if fx.sounded or fx.kind not in ["skill","rebound"]:return
	if fx.age<float(fx.duration)*(.58 if fx.kind=="rebound" else .66):return
	fx.sounded=true
	var at:=Time.get_ticks_msec()
	if int(layer.last_sound.get("hoop",-1000))+140>at:return
	layer.last_sound.hoop=at
	layer.app.audio.sound("guard",false,1.19 if fx.kind=="rebound" else .90)

static func contact_fraction(actor:String)->float:
	return float({"deepseek":.66,"claude":.67,"bigmouth":.52,"fog":.72}.get(actor,.68))

static func ingest(layer,e:Dictionary,source,_target)->bool:
	var actor:String=layer.src_actor(source)
	var who:=int(e.get("from",e.get("t10_source",-1)))
	var kind:=str(e.kind)
	if actor not in ACTORS:return false
	var feet:Vector2=layer.coord(who,xy(e.get("position")))
	var to:Vector2=layer.coord(int(e.get("to",-1)),Vector2.INF) if e.has("to") else feet
	var pts:Array=[]
	for point in e.get("t10_points",[]):pts.append(xy(point))
	match kind:
		"s5_guard_action":
			if e.action!="attack" or not to.is_finite() or actor=="bell":return false
			var launch:Vector2=layer.hand(source,actor,to)
			var shot:Dictionary=layer.add_fx(actor,"shot",launch,to+Vector2(0,-16),who,"",0,[],.31 if actor=="bigmouth" else .43)
			var key:="%d:%d:%d"%[int(e.get("wave",layer.wave)),int(e.get("tick",layer.tick)),who]
			layer.prior[key]={"point":to,"delay":float(shot.duration)*contact_fraction(actor),"projectile":shot}
			return true
		"hit":return true # Damage text and hurt/retreat still belong to the normal scene.
		"s5_tide","s5_seal":
			if not e.has("t10_source"):return false
			var at:=xy(e.position)
			layer.add_fx(actor,"skill",layer.hand(source,actor,at),at,who,"tidal" if kind=="s5_tide" else "seal",float(e.get("radius",0)),pts,.59)
			return true
		"s5_skill":
			if e.skill in ["seal","tidal"]:return true # Matching committed tide/seal owns its destination.
			if e.skill=="brace":
				layer.add_fx(actor,"brace",feet,feet,who,"brace",0,[],.48)
				return true
			if e.skill=="thick_mist":
				layer.add_fx(actor,"skill",feet+Vector2(0,-19),feet,who,"mist",0,pts,.64)
				return true
		"bell_pulse":
			var at:=xy(e.position)
			for id in e.targets:pts.append(layer.coord(id,at)+Vector2(0,-18))
			if pts.is_empty():return false
			layer.add_fx(actor,"skill",layer.hand(source,actor,pts[0]),at,who,str(e.get("effect","attack_up")),float(pts.size()),pts,.61)
			return true
	return false

static func col(c:Color,alpha:float)->Color:
	return Color(c,clampf(alpha,0,1))

static func path(c:Node2D,points,paint:Color,w:float=1.6)->void:
	if points.size()>1:c.draw_polyline(PackedVector2Array(points),paint,maxf(w,.025),true)

static func face(c:Node2D,vertices,paint:Color,edge:Color,width:=1.65)->void:
	var p:=PackedVector2Array(vertices)
	c.draw_colored_polygon(p,paint)
	p.append(p[0])
	path(c,p,edge,width)

static func ellipse(c:Node2D,at:Vector2,rx:float,ry:float,ink:Color,w:float=1.65,begin:float=0.0,end:float=TAU)->void:
	var p:=PackedVector2Array()
	var n:=clampi(ceili(absf(end-begin)*maxf(rx,ry)*.27),6,44)
	for i in n+1:
		var ang:=lerpf(begin,end,float(i)/n)
		p.append(at+Vector2(cos(ang)*rx,sin(ang)*ry))
	path(c,p,ink,w)

static func ribbon(c:Node2D,a:Vector2,b:Vector2,u:float,lift:float,paint:Color,width:=2.0)->Vector2:
	var p:=PackedVector2Array()
	for i in 10:
		var f:=u*float(i)/9.0
		p.append(a.lerp(b,f)+Vector2(0,-sin(f*PI)*lift))
	path(c,p,paint,width)
	return p[-1]

static func leaves(c:Node2D,p:Vector2,v:Vector2,q:float,pale:Color,dark:Color,count:int)->void:
	for i in count:
		var n:=v.rotated(lerpf(-1.35,1.35,(float(i)+.5)/count))
		var d:=p+n*(6+17*q)+Vector2.DOWN*6*q*q
		var t:=n.orthogonal()
		face(c,[d-n*3,d+t*1.8,d+n*4,d-t*1.2],col(pale,1-q),col(dark,1-q),.9)

static func hoop(c:Node2D,p:Vector2,r:float,a:float,paint:Color)->void:
	ellipse(c,p,r,r*.35,col(paint,a),2.2)
	ellipse(c,p,r*.8,r*.24,col(CREAM,a*.85),1.05,-2.8,-.4)

static func ball(c:Node2D,p:Vector2,r:float,spin:float,squash:float)->void:
	c.draw_set_transform(p,0,Vector2(1+.18*squash,1-.38*squash)*r)
	c.draw_circle(Vector2.ZERO,1,INK,true,-1,true)
	c.draw_circle(Vector2.ZERO,.86,ORANGE,true,-1,true)
	c.draw_arc(Vector2.ZERO,.78,.06,2.8,14,Color("bd5536"),.16,true)
	var n:=Vector2.from_angle(spin)
	var v:=n.orthogonal()
	path(c,[-.84*n,.84*n],INK,.105)
	for sign_ in [-1.0,1.0]:
		var pts:=PackedVector2Array()
		for j in 9:
			var x:float=-1.0+j*.25
			pts.append(v*(x*.8)+n*float(sign_)*(.10+.49*(1-x*x)))
		path(c,pts,INK,.103)
	c.draw_arc(Vector2(-.06,-.04),.60,-2.65,-1.92,7,Color("ffdaa1"),.19,true)
	c.draw_set_transform(Vector2.ZERO)

static func hoops(c:Node2D,e:Dictionary,t:float)->void:
	var a:Vector2=e.a
	var b:Vector2=e.b
	var k:=str(e.kind)
	var tier:=int(e.tier)
	var calm:=bool(e.reduced)
	if k in ["pool","push","rebound"]:
		if k=="pool":
			# First mark is a stationary print. A moved print starts at its old center.
			var at:=a.lerp(b,smoothstep(0,.62,t)) if not e.points.is_empty() else b
			var fade:=sin(PI*t)
			hoop(c,at,17+5*fade,fade,TEAL)
			path(c,[at+Vector2(-9,0),at+Vector2(-3,3),at+Vector2(4,-2),at+Vector2(9,0)],col(INK,fade),1.7)
		elif k=="push":
			hoop(c,b,8+16*t,1-t,TEAL)
		else:
			var u:=clampf(t/.58,0,1)
			if t<.58:
				var at:=ribbon(c,a,b,u,14 if not calm else 3,col(TEAL,.77),1.9)
				ball(c,at,8.8,u*4,0)
			else:
				var q:float=(t-.58)/.42
				hoop(c,b,(12+q*(22+4*tier)),1-q,ORANGE)
				hoop(c,b,6+q*19,1-q*.9,TEAL)
		return
	if k not in ["shot","box","skill"]:return
	var power:=k=="skill"
	var u:=clampf(t/.66,0,1)
	var lift:=minf(a.distance_to(b)*.15,28.0 if power else 16.0)*(0.32 if calm else 1.)
	var p:=a.lerp(b,u)-Vector2(0,sin(u*PI)*lift)
	if t<.66:
		for side in [-1,1]:
			var prev:=maxf(0,u-.19)
			var tail:=a.lerp(b,prev)-Vector2(0,sin(prev*PI)*lift)
			var off:Vector2=(b-a).normalized().orthogonal()*side*4
			path(c,[tail+off,p.lerp(tail,.37)+off*1.7,p],col(TEAL,.85),1.65)
		ball(c,p,11.5 if power else 8.7,u*(7 if not calm else 2),0)
		if tier>=1:ellipse(c,p,11.5,4.8,col(TEAL,.84),1.4,-2.9,-.38)
		if tier>=2:ellipse(c,p,13.4,6.1,col(CREAM,.96),1.4,.10,2.48)
	else:
		var q:float=(t-.66)/.34
		if power:
			hoop(c,b,10+q*30,1-q,TEAL)
			if q<.75:
				ball(c,b-Vector2(0,sin(q/.75*PI)*9),10*(1-q*.85),4+q,1-q)
		else:
			hoop(c,b,5+q*14,1-q,ORANGE)

static func stamp(c:Node2D,p:Vector2,r:float,alpha:float)->void:
	var u:=Vector2(r,-r*.22)
	var v:=Vector2(r*.22,r)
	path(c,[p-u-v,p+u-v,p+u+v,p-u+v,p-u-v],col(RED,alpha),1.8)
	path(c,[p-u*.56-v*.23,p+u*.55-v*.23,p+u*.2+v*.47,p-u*.4+v*.47],col(RED,alpha),1.2)

static func shard(c:Node2D,p:Vector2,ang:float,size:float,flip:float)->void:
	c.draw_set_transform(p,ang,Vector2(size,size*(.36+.64*absf(flip))))
	face(c,[Vector2(-10,-6),Vector2(12,0),Vector2(-8,7),Vector2(-3,1)],CREAM,INK)
	face(c,[Vector2(-10,-6),Vector2(12,0),Vector2(-3,1)],Color("e2bd83") if flip<0 else Color("f6dab4"),INK,1.1)
	c.draw_line(Vector2(-4,-2),Vector2(.8,-.5),RED,2,true)
	c.draw_set_transform(Vector2.ZERO)

static func paper(c:Node2D,e:Dictionary,t:float)->void:
	var k:=str(e.kind)
	var a:Vector2=e.a
	var b:Vector2=e.b
	var direction:=a.direction_to(b)
	var u:=clampf(t/.67,0,1)
	if k in ["shot","box"]:
		if t<.67:
			var at:=ribbon(c,a,b,u,6.0,col(RED,.54),1.8)
			shard(c,at,direction.angle(),1.12,cos(u*TAU*(1 if e.reduced else 2)))
			if int(e.tier)>0:
				var tail:=at-direction*13
				path(c,[at,tail-Vector2(0,2),tail-direction*4],col(RED,.83),1.7)
				if int(e.tier)>1:path(c,[at,tail+Vector2(0,2),tail-direction*7+Vector2(0,3)],col(CREAM,.94),1.7)
		else:
			var q:float=(t-.67)/.33
			stamp(c,b,5+sin(q*PI)*2,1-q*.88)
		return
	if k in ["shield","fold"]:
		b-=Vector2(0,20)
		if u<1:
			var corner:=Vector2(a.x+(b.x-a.x)*.44,b.y-12)
			var p:=a.lerp(corner,u*2) if u<.5 else corner.lerp(b,(u-.5)*2)
			path(c,[a,p] if u<.5 else [a,corner,p],col(RED,.65),2)
			shard(c,p,.38,.58,u)
		else:
			var q:float=(t-.67)/.33
			c.draw_set_transform(b,0,Vector2.ONE*(.90+.15*sin(q*PI)))
			face(c,[Vector2(-12,-7),Vector2(0,-12),Vector2(13,-7),Vector2(9,4),Vector2(0,11),Vector2(-9,5)],col(CREAM,1-q*.68),col(INK,1-q*.62))
			path(c,[Vector2(-11,-7),Vector2.ZERO,Vector2(12,-7)],col(RED,1-q*.7),1.7)
			c.draw_set_transform(Vector2.ZERO)
		return
	if k not in ["slow","snare","skill"]:return
	if k=="skill":
		var n:=direction.orthogonal()
		var p1:=a.lerp(b,u*.38)+n*5*sin(PI*u)
		var p2:=a.lerp(b,u*.73)-n*4*sin(PI*u)
		var end:=a.lerp(b,u)
		path(c,[a,p1,p2,end],col(INK,(1-t)*.7),4.4)
		path(c,[a,p1,p2,end],col(CREAM,(1-t)*.86),2.6)
		if u>=1:stamp(c,b,10+7*(t-.67),1-(t-.67)*2.6)
	else:
		var q:=sin(PI*t)
		ellipse(c,b,8+5*q,4+2*q,col(RED,q),2)
		path(c,[b+Vector2(-7,-4),b+Vector2(0,3),b+Vector2(8,-5)],col(CREAM,q),2)
		stamp(c,b,3.8,q)
	if k=="skill" and t>.57:
		var alpha:=sin(clampf((t-.57)/.43,0,1)*PI)
		for marker in e.points:
			var p:Vector2=marker
			ellipse(c,p,6,2.5,col(RED,alpha),1.7)

static func swirl(c:Node2D,p:Vector2,r:float,turn:float,alpha:float)->void:
	var pts:=PackedVector2Array()
	for i in 20:
		var z:=float(i)/19
		var a:=turn+z*TAU*1.19
		pts.append(p+Vector2(cos(a),sin(a)*.73)*r*(1-z*.83))
	path(c,pts,col(Color("597f99"),alpha*.77),3.7)
	path(c,pts,col(ICE,alpha*.94),1.8)

static func mist(c:Node2D,e:Dictionary,t:float)->void:
	var k:=str(e.kind)
	var a:Vector2=e.a
	var b:Vector2=e.b
	if k in ["shot","box"]:
		var u:=clampf(t/.72,0,1)
		var p:=a.lerp(b,u)-Vector2(0,5*sin(u*PI))
		if t<.72:
			swirl(c,p,8+int(e.tier),u*2,.92)
			if int(e.tier)>0:ellipse(c,p,10.5,5.2,col(ICE,.77),1.5,-2.8,-.5)
			if int(e.tier)>1:ellipse(c,p,12,6,col(FROST,.78),1.4,.4,2.5)
		else:hoop(c,b,7+16*(t-.72),1-(t-.72)/.28,FROST)
		return
	if k=="mist" and str(e.route)=="fog_corridor":
		var pts:Array=e.points
		if pts.is_empty():pts=[b]
		for i in pts.size():
			var q:=clampf(t*1.5-i*.055,0,1)
			if q<=0:continue
			var at:Vector2=pts[i]
			ellipse(c,at,10+4*q,4+q,col(FROST,sin(q*PI)*.67),2.5,-2.8,1.5)
		return
	if k in ["mist","slow"]:
		var u:=clampf(t/.60,0,1)
		var point:=a.lerp(b,u)-Vector2(0,8*sin(u*PI))
		if t<.6:swirl(c,point,7,u*2,.92)
		else:
			var q:float=(t-.6)/.4
			hoop(c,b,15-7*q,1-q*.83,FROST)
		return
	if k=="skill":
		var q:=sin(PI*t)
		swirl(c,a,7+7*q,t*2,q)
		for marker in e.points:
			var dest:Vector2=marker
			var u:=clampf(t/.70,0,1)
			if t<.7:
				var p:=a.lerp(dest,u)
				swirl(c,p,6+2*q,t*3,.8*q)
			else:
				hoop(c,dest,8+7*(t-.7)/.3,(1-t)/.3,FROST)

static func note(c:Node2D,p:Vector2,angle:float,s:float,alpha:float)->void:
	c.draw_set_transform(p,angle,Vector2.ONE*s)
	c.draw_circle(Vector2(-2,1),3.5,col(INK,alpha),true,-1,true)
	c.draw_circle(Vector2(-2,1),2.1,col(GOLD,alpha),true,-1,true)
	path(c,[Vector2(.65,.5),Vector2(.65,-10),Vector2(6,-7),Vector2(4,-5)],col(INK,alpha),2.8)
	path(c,[Vector2(.65,-1),Vector2(.65,-9),Vector2(5,-7)],col(GOLD,alpha),1.35)
	c.draw_set_transform(Vector2.ZERO)

static func music(c:Node2D,e:Dictionary,t:float)->void:
	var k:=str(e.kind)
	var a:Vector2=e.a
	var b:Vector2=e.b
	var pts:Array=e.points
	var shield:bool=(k=="shield" or (e.tag=="shield" and k=="skill"))
	if k in ["beat","watch","duet"]:
		if k!="duet" or pts.is_empty():pts=[a if k!="duet" else b-Vector2(0,18)]
	elif k=="shield":pts=[b-Vector2(0,16)]
	elif k!="skill":return
	# A single downbeat even when several allies receive a note.
	var alpha:=sin(PI*t)
	ellipse(c,a,5+t*11,4+t*6,col(GOLD,1-t),2.2,-2.5,-.28)
	for i in pts.size():
		var dest:Vector2=pts[i]
		var u:=clampf(t/.68,0,1)
		if u<1:
			var end:=a.lerp(dest,u)-Vector2(0,sin(u*PI)*(12+3*(i%2)))
			note(c,end,(u-.5)*.45,.87+.065*int(e.tier),1)
			if int(e.tier)>=1:c.draw_circle(end+Vector2(3,2),1.8,CREAM)
			if int(e.tier)>=2:note(c,end+Vector2(6,-4),-.15,.58,.8)
			if k=="duet":ribbon(c,a,dest,u,14,col(GOLD,alpha*.74),1.5)
		else:
			var q:float=(t-.68)/.32
			if shield:
				ellipse(c,dest,13-2*q,16-3*q,col(Color("73aac0"),1-q*.65),2.2,-3.0,0)
				ellipse(c,dest,13-2*q,16-3*q,col(GOLD,1-q*.65),1.7,0,2.8)
			else:
				ellipse(c,dest,10-4*q,5-2*q,col(GOLD,1-q*.8),1.9,0,TAU*(.25+.75*q))

static func teeth(c:Node2D,p:Vector2,dir:Vector2,size:float,opening:float,alpha:float)->void:
	c.draw_set_transform(p,dir.angle(),Vector2.ONE*size)
	for side in [-1,1]:
		var y:float=side*(1.9+opening*5)
		path(c,[Vector2(-10,side*4),Vector2(-6,y+side*2),Vector2(2,y),Vector2(9,y-side*1.5)],col(INK,alpha),3.3)
		for i in 3:
			var x:float=-4.5+5*i
			face(c,[Vector2(x-2.6,y),Vector2(x+.2,y-side*4.4),Vector2(x+2.4,y-side*.25)],col(CREAM,alpha),col(INK,alpha),.85)
	c.draw_set_transform(Vector2.ZERO)

static func bite(c:Node2D,e:Dictionary,t:float)->void:
	var k:=str(e.kind)
	var a:Vector2=e.a
	var b:Vector2=e.b
	var dir:=a.direction_to(b)
	if dir==Vector2.ZERO:dir=Vector2.RIGHT
	if k=="shot":
		var p:=b-dir*minf(8,a.distance_to(b))*(1-clampf(t/.52,0,1))
		if t<.72:
			teeth(c,p,dir,1.05+.05*int(e.tier),1-smoothstep(.22,.61,t),1)
			if int(e.tier)>=1:
				var n:=dir.orthogonal()
				path(c,[p-dir*12-n*7,p-dir*8-n*4],CREAM,1.8)
				if int(e.tier)>=2:path(c,[p-dir*11+n*9,p-dir*5+n*4],ORANGE,2)
		if t>=.52:
			var q:float=(t-.52)/.48
			leaves(c,b,dir,q,Color("c5da8f"),INK,3 if e.reduced else 5)
		return
	if k in ["bump","push"]:
		var p:=a.lerp(b,smoothstep(0,.7,t))
		var n:=dir.orthogonal()
		for i in (1 if e.reduced else 2):
			var at:=p-dir*i*6
			path(c,[at-n*8-dir*5,at-n*4+dir*2,at+dir*4,at+n*4+dir*2,at+n*8-dir*5],col(CREAM,sin(t*PI)),2.6)
		if k=="bump" and t>.65:leaves(c,b,dir,(t-.65)/.35,ORANGE,INK,4)
		return
	if k in ["cover","charge","brace"]:
		var p:=b-Vector2(0,18)
		if k=="cover" and t<.55:
			var dest:=p
			p=ribbon(c,a,dest,t/.55,12,col(TEAL,.8),2)
		var n:=Vector2.UP.rotated(-.25)
		var side:=n.orthogonal()
		var q:=sin(PI*t)
		var r:=7+4*q
		if k=="cover" and t>.68:
			# Resolved bodyguard was struck: the shield breaks here, not on the intended ally.
			var shatter:float=(t-.68)/.32
			leaves(c,p,Vector2.UP,shatter,Color("b3da97"),INK,3 if e.reduced else 5)
			r*=1.-.6*shatter
		face(c,[p-n*r,p+side*r*.69,p+n*r*1.55,p-side*r*.66],col(Color("a9ce85"),q),col(INK,q))
		path(c,[p-n*r*.6,p+n*r],col(CREAM,q),1.6)

static func draw(c:Node2D,e:Dictionary,t:float)->void:
	if t<=0 or t>=1:return
	match e.actor:
		"deepseek":hoops(c,e,t)
		"claude":paper(c,e,t)
		"fog":mist(c,e,t)
		"bell":music(c,e,t)
		"bigmouth":bite(c,e,t)

