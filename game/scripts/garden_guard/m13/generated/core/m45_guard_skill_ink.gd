extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_guard_skill_ink.gd
## Presentation only. Existing skill-specific projectiles/links remain the main read.
## Three ambiguous contact shapes are treated locally, without new controls, text or combat events.
const Ink=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_first.gd")
const Field=preload("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")

static func elected(v)->bool:
	if not is_instance_valid(v) or not v.has_method("m3_preview") or not v.m1_on():return false
	var m=v.app.model
	if str(m.m3_sample).begins_with("S"):return m.m3_free_army()
	return Field.enabled(v) # P/B2 and elected Q; B1, old art, M2 and production remain controls.

static func leaf(c,at:Vector2,vec:Vector2,length:float,alpha:float,fill:Color):
	if alpha<.01 or length<.5:return
	var axis:=vec.normalized()
	var n:=axis.orthogonal()
	Ink.poly(c,[at-axis*length*.52,at-axis*length*.22-n*length*.30,at+axis*length*.20-n*length*.34,
		at+axis*length*.60,at+axis*length*.16+n*length*.29,at-axis*length*.24+n*length*.22],
		Color(fill,alpha),Color(Ink.FOREST,alpha),1.2)
	c.draw_line(at-axis*length*.33,at+axis*length*.39,Color(Ink.CREAM,alpha),1.2,true)

# Kept at the existing foot position: not one badge per skill. One sprout = learned;
# a pearl shows an actually stored leaf. Tier I/II use the established paid rank notch.
static func sprout(c,at:Vector2,warm:bool,stored:bool,small:bool=false)->void:
	var scale_:float=.76 if small else 1.
	var tint:=Color("ecb86a") if warm else Color("8cccb4")
	c.draw_line(at+Vector2(-3,3)*scale_,at+Vector2(4,-3)*scale_,Ink.FOREST,1.6,true)
	leaf(c,at+Vector2(.5,-.3)*scale_,Vector2(.87,-.49),10.*scale_,1.,tint)
	if stored:
		c.draw_circle(at+Vector2(-4,-4)*scale_,2.7,Ink.FOREST,true,-1,true)
		c.draw_circle(at+Vector2(-4,-4)*scale_,1.55,Ink.CREAM,true,-1,true)

# Bracing is a shield. Charging a counter-bite is instead a plump blade folding into the jaw.
static func charged_bite(c,e:Dictionary,t:float)->void:
	var calm:bool=e.reduced
	var at:Vector2=e.b+Vector2(0,-13)
	var from:=Vector2(-.78,-.62)
	if e.a.x>e.b.x:from.x=-from.x
	var near:=smoothstep(.05,.80,t)
	var p:=at+from*(4.+(1.-near)*(9. if calm else 18.))
	var fade:=smoothstep(0.,.10,t)*(1.-smoothstep(.70,1.,t))
	leaf(c,p,from.rotated(.60-.85*near),11.+4.*sin(PI*t),fade,Ink.GREEN)
	if not calm and t<.70:
		c.draw_line(p+from*5.,p+from*(9.+3.*near),Color(Ink.CREAM,.7*fade),1.7,true)

# Rescue (as distinct from everyday healing): a pair of leaves opens around the wounded ally.
static func rescue(c,e:Dictionary,t:float)->void:
	if t<.62:return
	var u:=clampf((t-.62)/.38,0.,1.)
	var fade:=1.-smoothstep(.57,1.,u)
	for side in [-1.,1.]:
		var v:=Vector2(side*(.48+.44*u),-.84).normalized()
		var extent:=6.+(4. if e.reduced else 9.)*u
		leaf(c,Vector2(e.b)+v*extent+Vector2(0,4),v,9.+2.*sin(PI*u),fade,Ink.JADE)

# Only the already-committed bomb that burst at an intercepted enemy receives these spore husks.
# This reads at its original ground hit (not at the guardian or at dispatch), no second blast.
static func held_burst(c,e:Dictionary,t:float)->void:
	if t<.62 or not e.commit:return
	var age:float=float(e.age)-float(e.duration)*.62
	if age<0. or age>.23:return
	var u:=age/.23
	var fade:=1.-smoothstep(.47,1.,u)
	for side in [-1.,1.]:
		var d:=Vector2(side*.86,-.52)
		var p:Vector2=e.b+d*(7.+(8. if e.reduced else 16.)*u)+Vector2(0,7*u*u)
		Ink.silhouette(c,p,[Vector2(-4,1),Vector2(-3,-3),Vector2(0,-5),Vector2(3,-3),Vector2(4,1),Vector2(1,2)],
			side*(.17+.48*u),Vector2.ONE*(1.-.3*u),Color(Ink.CORAL,fade),Color(Ink.DARK,fade),1.3)
		c.draw_line(p-Vector2(1,2),p+Vector2(1,-2),Color(Ink.CREAM,fade),1.3,true)
