extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_contact_ink.gd
## Short-lived, event-driven strokes. No simulated damage, guessed rescue, or gameplay callbacks.
const Ink=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_first.gd")
const More=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_more.gd")
const FireArt=preload("res://scripts/garden_guard/m13/generated/core/m9_fire_ink.gd")
const Field=preload("res://scripts/garden_guard/m13/generated/core/m8_field_ink.gd")
const FIRE=Color("e66b36")
const RED=Color("a74031")
const WHEAT=Color("ffdc8a")
const INK=Color("633e3a")
const AQUA=Color("81c2cf")

static func add_receipt(layer,e:Dictionary,a:Vector2,b:Vector2,actor:String)->bool:
	var kind:=str(e.kind)
	if kind in ["rain_lift","rain_start","rain_return","rain_extend"]:
		# Persistent live shapes are painted from the sim, not repeated once per victim.
		return true
	var dur:float=0.
	match kind:
		"fire_throw":dur=.25
		"fire_impact":dur=.28
		"fire_tick":
			if float(e.amount)<=0.:return true
			# M10 consumes this exact receipt once, on the recipient’s live body.
			# Do not also draw a stale second foot spark at the pre-movement world point.
			if layer.app.model.has_method("m10_active") and layer.app.model.m10_active():return true
			dur=.22
		"ember_spread","rain_relay":dur=.30
		"m8_leaf_saved","m8_watch_absorb","m8_duet_return":dur=.34
		"echo":
			if str(e.get("m8_leg","")) in ["mature","aftershock"]:dur=.36
		_:
			return false
	if dur<=0:return false
	var item:Dictionary=layer.add_fx(actor,kind,a,b,int(e.id),str(e.get("m8_leg","")),float(e.amount),e.get("m8_targets",[]),dur)
	item.m8_event=true
	item.m9_fire=layer.app.model.get("m9_enabled")==true
	item.m8_birth=int(e.tick)
	item.tier=int(e.get("tier",0))
	item.route=str(e.route)
	layer.ledger[-1].m8_event=true
	return true

static func radish(c,p:Vector2,spin:float,scale_:float)->void:
	var verts=[Vector2(9,0),Vector2(7,-2),Vector2(4,-4),Vector2(0,-5),Vector2(-4,-4),Vector2(-6,-2),Vector2(-6,1),Vector2(-3,4),Vector2(.8,4),Vector2(5,2)]
	Ink.silhouette(c,p,verts,spin,Vector2.ONE*scale_,FIRE,INK,1.6)
	var axis:=Vector2.from_angle(spin)*scale_
	var n:=axis.orthogonal()
	var root:=p-axis*5.
	Ink.leaf(c,root-axis*2.8-n*2.3,(-axis-n*.95).normalized(),6.,Color("73975c"))
	Ink.leaf(c,root-axis*3.0+n*.4,(-axis+n*.45).normalized(),5.,Color("aabd66"))
	c.draw_line(p+n*1.9-axis*1.9,p+n*1.3+axis*.25,WHEAT,1.2,true)
	c.draw_polyline(PackedVector2Array([p+axis*6.,p+axis*9.+n*.6,p+axis*10.-n]),INK,1.,true)

static func fire_shot(c,a:Vector2,b:Vector2,t:float,calm:bool)->void:
	var h:=clampf(a.distance_to(b)*.26,12.,42.)*(.48 if calm else 1.)
	var p:=Ink.curve(a,b,t,h)
	var trail:=PackedVector2Array()
	for i in 5:trail.append(Ink.curve(a,b,maxf(0.,t-(4-i)*.045),h))
	c.draw_polyline(trail,Color(.91,.35,.14,.82),8.4,true)
	c.draw_polyline(trail,Color(1.,.86,.39,.98),3.4,true)
	if not calm:
		var axis:=Ink.curve(a,b,minf(1.,t+.04),h)-p
		var spark:=trail[0]+axis.normalized().orthogonal()*2.4*sin(t*23.)
		c.draw_line(spark-axis.normalized()*3.,spark,WHEAT,1.3,true)
	radish(c,p,a.direction_to(b).angle()+t*TAU*(.6 if calm else 1.3),1.86)

static func draw(c,e:Dictionary,t:float)->void:
	var a:Vector2=e.a;var b:Vector2=e.b
	var calm:bool=e.reduced
	var newer:bool=e.get("m9_fire",false)
	if e.get("m8_box",false):
		var owner=c.get("fx_root") if "fx_root" in c else c
		newer=owner!=null and owner.app.model.get("m9_enabled")==true
	if newer:
		match str(e.kind):
			"fire_throw":FireArt.flight(c,a,b,t,calm,int(e.source));return
			"fire_impact":return # One real blast lives strictly in the ground pass at field birth.
			"fire_tick":FireArt.foot(c,b,t,calm);return
			"ember_spread":FireArt.relay(c,a,b,t,calm);return
			"box":
				if t<.62:FireArt.flight(c,a,b,t/.62,calm,int(e.source))
				else:FireArt.foot(c,b,(t-.62)/.38,calm)
				return
	match str(e.kind):
		"fire_throw":
			fire_shot(c,a,b,t,calm)
		"box":
			if t<.62:fire_shot(c,a,b,t/.62,calm)
			else:
				var q:float=(t-.62)/.38
				More.hoop(c,b,3.+11.*q,1.-q,WHEAT)
				Ink.star(c,b-Vector2(0,3.),4.*(1.-q)+.2,Color(FIRE,1.-q),q*.5)
		"fire_impact":
			var alpha:=1.-t
			for i in (4 if calm else 7):
				var axis:=Vector2.from_angle(i*TAU/7.)
				var p:=b+Vector2(axis.x,axis.y*.46)*(4.+t*22.)
				Field.tongue(c,p,(10.5+float(i%3)*3.8)*alpha+.2,3.8,axis.x*3.,alpha)
			More.hoop(c,b,4.+18.*t,alpha,WHEAT)
		"fire_tick":
			# Only actual additional HP deltas produce this readable contact.
			var a0:=1.-t
			var p:=b-Vector2(0.,9.+5.*t)
			for sign_x in [-1.,1.]:
				var q:=p+Vector2(sign_x*(6.+t*5.),0.)
				Field.tongue(c,q,9.+5.*a0,3.5,sign_x*1.3,a0)
			Ink.star(c,p-Vector2(0,6),4.5*a0+.2,Color("ffe79b",a0),t*.6)
		"ember_spread":
			var p:=More.ribbon(c,a-Vector2(0,8),b-Vector2(0,10),t,12.,Color(.98,.47,.16,.90),2.)
			Ink.star(c,p,3.4+2.*sin(PI*t),WHEAT,t*1.9)
		"rain_relay":
			More.ribbon(c,a-Vector2(0,20),b-Vector2(0,18),t,5.,Color(AQUA,.76),1.6)
		"m8_leaf_saved":
			var p:=b-Vector2(0,20)
			for sign_ in [-1.,1.]:
				var v:=Vector2(sign_*(.35+.47*t),-.8)
				Ink.leaf(c,p+v*(7.+6*t),v,12.*sin(PI*t)+.6,Color("99c86b"))
			More.ellipse(c,p,9.+7.*t,10.+5.*t,Color("ffdf88",1.-t),1.6,-2.7,.8)
		"m8_watch_absorb":
			var at:=b-Vector2(0,18)
			for sign_ in [-1.,1.]:
				var drift:=Vector2(sign_*t*5.,-t*4.)
				More.ellipse(c,at+drift,11.,13.,Color("9ad4cc",1.-t),2.,-.5*PI if sign_>0 else .5*PI,.5*PI if sign_>0 else PI*1.5)
		"m8_duet_return":
			var p:=b-Vector2(0,25.+8.*t)
			More.note(c,p,t*.25,.8,1.-t)
			if e.tier==2:More.note(c,p+Vector2(7,-4),-.2,.56,1.-t)
		"echo":
			var after:bool=e.tag=="aftershock"
			var alpha:=1.-t
			var r:float=(9.+t*(27. if after else 21.))
			More.ellipse(c,b,r,r*.40,Color(Color("86b989") if after else Color("c89d66"),alpha),2.4)
			for hit in e.get("points",[]):
				# These points belong to distinct opponents whose HP was actually spent.
				var at:=Vector2(hit)-Vector2(0,8.+4.*t)
				c.draw_arc(at,2.2+3.2*t,PI,TAU,7,Color("f8e8a6",alpha),1.5,true)
				c.draw_line(at,at+Vector2(0,2.8),Color("b1cc96",alpha),1.2,true)
			for i in (4 if calm else 7):
				var v:=Vector2.from_angle(float(i)*TAU/(4 if calm else 7))
				var dest:=b+Vector2(v.x,v.y*.53)*(5.+t*(22. if after else 15.))-Vector2(0,8.*sin(PI*t))
				c.draw_circle(dest,2.2*alpha+.4,Color(.98,.85,.59,alpha),true,-1.,true)
