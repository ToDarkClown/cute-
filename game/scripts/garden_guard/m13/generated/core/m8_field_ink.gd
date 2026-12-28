extends Node2D
## Generated M13 runtime projection; source of truth: tests/m8_field_ink.gd
## One batched CanvasItem under actors; read only the live field and projection.
## No particles as game entities. Each drawn segment follows one authoritative lane.
const FireArt=preload("res://scripts/garden_guard/m13/generated/core/m9_fire_ink.gd")
const BurnState=preload("res://scripts/garden_guard/m13/generated/core/m10_burn_state.gd")
const BurnInk=preload("res://scripts/garden_guard/m13/generated/core/m10_burn_ink.gd")
var m9_ink:=false
var m10_ink:=false
var burn_states
var burn_ink
const Ink=preload("res://scripts/garden_guard/m13/generated/core/rework_t10_fx_first.gd")
var app
var world:Dictionary={}
var old_tick:=-1
var shown:=false
var effects:Array=[]
var positions:Dictionary={}
var prior_fires:Dictionary={}
var fading:Array=[]
var air
class WeatherAir extends Node2D:
	var terrain
	func _draw()->void:
		if is_instance_valid(terrain):terrain.paint_air(self)

func _ready()->void:
	m9_ink=is_instance_valid(app) and app.model.get("m9_enabled")==true
	air=WeatherAir.new();air.name="M8WeatherAir";air.terrain=self;air.z_index=4;add_child(air)
	m10_ink=m9_ink and app.model.has_method("m10_active") and app.model.m10_active()
	if m10_ink:
		burn_states=BurnState.new()
		burn_ink=BurnInk.new();burn_ink.name="M10BurnBody";burn_ink.terrain=self
		# Body effects are local, below status/skill labels. No persistent fire is moved to this pass.
		burn_ink.z_index=1;add_child(burn_ink)

func refresh_ink()->void:
	queue_redraw()
	if is_instance_valid(air):air.queue_redraw()
	if is_instance_valid(burn_ink):burn_ink.queue_redraw()

func _process(_dt:float)->void:
	if not is_instance_valid(app) or not is_instance_valid(app.main_view):return
	var m=app.model
	var b:Dictionary=m.state.battle
	if not is_same(b,world) or b.get("tick",-1)<old_tick:
		world=b;old_tick=-1;effects.clear();positions.clear();prior_fires.clear();fading.clear()
		if m10_ink:burn_states.clear()
		refresh_ink()
	if b.get("phase","")!="battle" or app.main_view.presentation_hidden():
		if m10_ink and not burn_states.rows.is_empty():
			burn_states.clear();burn_ink.queue_redraw()
		if shown:
			shown=false;effects.clear();fading.clear();prior_fires.clear();refresh_ink()
		old_tick=-1
		return
	if int(b.tick)==old_tick:return
	old_tick=int(b.tick)
	var was:=shown
	effects.clear()
	var fires:Dictionary={}
	var live_cats:Dictionary={}
	for g in b.guardians:
		if g.hp<=0 or g.actor not in ["fog","claude","mushroom"]:continue
		var st:Dictionary=m.route_runtime_view(g.id)
		if g.actor=="claude":
			var shot:Dictionary=st.get("m8_shot",{})
			if m9_ink and not shot.is_empty():
				effects.append({"tag":"shadow","from":shot.origin,"to":shot.point,"age":old_tick-int(shot.start),"flight":int(shot.until)-int(shot.start)})
			var fire:Dictionary=st.get("m8_fire",{})
			if m10_ink and (not fire.is_empty() or not st.get("m8_embers",[]).is_empty()):live_cats[g.id]=st
			if not fire.is_empty():
				var token:="%s:%s"%[g.id,fire.born]
				var points:=samples(int(fire.lane),float(fire.lo),float(fire.hi))
				fires[token]=points
				effects.append({"tag":"fire","points":points,"age":old_tick-int(fire.born),"seed":int(g.id),"tier":int(fire.tier),"point":fire.point,"route":fire.route,"span":maxf(1.,float(fire.hi)-float(fire.lo)),"origin_fraction":clampf((float(fire.at)-float(fire.lo))/maxf(1.,float(fire.hi)-float(fire.lo)),0.,1.)})
			for ember:Dictionary in st.get("m8_embers",[]):
				if not m10_ink and (m9_ink or ember.left or ember.jump) and not ember.done:
					effects.append({"tag":"ember","points":PackedVector2Array([Vector2(ember.point)]),"age":old_tick-int(ember.born),"seed":int(ember.target)})
		elif g.actor=="mushroom":
			var trap:Dictionary=st.get("m8_mat",{})
			if not trap.is_empty():
				effects.append({"tag":"spores","points":PackedVector2Array([Vector2(trap.point)]),"age":old_tick-int(trap.born),"due":int(trap.ripe if trap.second<0 else trap.second)-old_tick,"second":trap.second>=0,"seed":int(g.id)})
		elif g.actor=="fog":
			var rain:Dictionary=st.get("m8_cloud",{})
			if rain.get("phase","")=="rain":
				var narrow:bool=absf(float(rain.hi)-float(rain.lo))<1.0
				var p:=Vector2(rain.point)
				var drops:=PackedVector2Array([p+Vector2(-4.,-1.),p,p+Vector2(4.,1.)]) if narrow else samples(int(rain.lane),float(rain.lo),float(rain.hi))
				effects.append({"tag":"rain","points":drops,"age":old_tick-int(rain.start),"seed":int(g.id),"tier":m.tier(g.id)})
	for key in prior_fires:
		if not fires.has(key):fading.append({"points":prior_fires[key],"start":old_tick})
	prior_fires=fires
	for i in range(fading.size()-1,-1,-1):
		if old_tick-int(fading[i].start)>=5:fading.remove_at(i)
	shown=not effects.is_empty() or not fading.is_empty()
	if m10_ink:
		var was_burning:bool=not burn_states.rows.is_empty()
		burn_states.sync(m,live_cats)
		if was_burning or not burn_states.rows.is_empty():burn_ink.queue_redraw()
	if shown or was:refresh_ink()

func samples(lane:int,lo:float,hi:float)->PackedVector2Array:
	var key:=Vector3i(lane,roundi(lo),roundi(hi))
	if positions.has(key):return positions[key]
	var result:=PackedVector2Array()
	var span:=maxf(0.,hi-lo)
	var count:=clampi(ceili(span/11.),1,24)
	for i in count+1:
		result.append(app.model.enemy_position({"lane":lane,"distance":lerpf(lo,hi,float(i)/count)}))
	if positions.size()>512:positions.clear()
	positions[key]=result
	return result

static func tongue(c,p:Vector2,h:float,w:float,lean:float,fade:float)->void:
	# Keep the narrow impact silhouette simple when a strong lean points against
	# its notch; self-intersecting polygons are not triangulatable by Canvas.
	lean=clampf(lean,-.6*w,.85*w)
	var a:=Vector2(-w,0);var b:=Vector2(w*.88,0)
	var tip:=Vector2(lean,-h)
	var flank:=Vector2(lean*.5+w*.7,-h*.47)
	var notch:=Vector2(lean*.4+w*.14,-h*.37)
	var outer:=PackedVector2Array([p+a,p+Vector2(-w*1.05,-h*.33),p+Vector2(-w*.5,-h*.6),p+Vector2(-w*.34,-h*.40),p+tip,p+notch,p+flank,p+Vector2(w,-h*.21),p+b,p+Vector2(0,1)])
	c.draw_colored_polygon(outer,Color(.81,.30,.12,fade))
	var heart:=PackedVector2Array([p+a*.61,p+Vector2(-w*.58,-h*.26),p+Vector2(lean*.48,-h*.60),p+Vector2(lean*.25+w*.19,-h*.22),p+Vector2(w*.52,-h*.32),p+b*.62])
	c.draw_colored_polygon(heart,Color(1.,.81,.34,fade))
	c.draw_line(p+a*.39,p+b*.4,Color(1.,.95,.70,fade),1.2,true)

func _draw()->void:
	var calm:bool=app.model.state.settings.reduced_motion
	for fx in effects:
		if m9_ink and fx.tag=="shadow":
			FireArt.shadow(self,fx);continue
		var pts:PackedVector2Array=fx.points
		if pts.is_empty():continue
		if m9_ink and fx.tag=="fire":
			FireArt.ground(self,fx,calm);continue
		if m9_ink and fx.tag=="ember":
			FireArt.ember(self,fx,calm);continue
		if fx.tag=="fire":
			draw_polyline(pts,Color(.55,.26,.15,.32),7.,true)
			draw_polyline(pts,Color(.98,.55,.18,.43),3.2,true)
			for i in pts.size():
				var p:=pts[i];var phase:float=i*1.83+float(fx.seed)*.57
				var wind:=.5 if calm else sin(fx.age*.33+phase)
				var h:float=7.+2.*sin(phase)+3.*wind
				tongue(self,p+Vector2(0,1.5*sin(phase)),h,3.7,2.1*wind,1.)
				if not calm and (i+int(fx.age/3))%3==0:
					var drift:=fposmod(float(fx.age)*.13+phase,1.)
					draw_line(p+Vector2(1.+drift*4,-h-5*drift),p+Vector2(2.+drift*4,-h-7*drift),Color(1.,.65,.22,1.-drift),1.2,true)
		elif fx.tag=="spores":
			# The beads tighten only on an armed, still-valid mat. This is charge,
			# not an explosion; hit waves only arrive via the real echo event.
			var center:=pts[0]
			var u:=clampf(1.-float(fx.due)/12.,0.,1.)
			for i in (4 if calm else 7):
				var angle:float=TAU*i/(4 if calm else 7)+float(fx.seed)*.31
				var axis:=Vector2.from_angle(angle);axis.y*=.61
				var p:=center+axis*lerpf(43.,21.,u)
				var tint:=Color("f2b762") if not fx.second else Color("96ce93")
				draw_line(p,p-axis*(2.6+3.*u),tint,1.4,true)
				draw_circle(p,1.5+u,tint,true,-1.,true)
		elif fx.tag=="ember":
			var pt:=pts[0]+Vector2(6.,-7.)
			var lean:=.7 if calm else sin(float(fx.age)*.25)
			tongue(self,pt,5.4+lean,2.0,lean*.9,.9)
		else:
			draw_polyline(pts,Color(.35,.66,.74,.20),7.,true)
			for i in pts.size():
				var cycle:float=fposmod(fx.age*.164+i*.38+fx.seed*.1,1.) if not calm else .42
				# Readable falling streaks live on the air pass; ground ripples stay below the crowd.
				if cycle>.64:
					var u:float=(cycle-.64)/.36
					draw_set_transform(pts[i],0,Vector2(1.,.32))
					draw_arc(Vector2.ZERO,3.+4.*u,-2.65,2.75,10,Color(.63,.88,.95,1.-u),1.6,true)
					draw_set_transform(Vector2.ZERO)
	for fx in fading:
		var t:=clampf(float(old_tick-int(fx.start))/5.,0.,1.)
		for i in range(0,fx.points.size(),2):
			var p:Vector2=fx.points[i]
			draw_line(p+Vector2(-2,-2-t*3),p+Vector2(1,-3-t*4),Color(.93,.45,.18,1.-t),1.,true)

func paint_air(canvas:Node2D)->void:
	# One canvas atop the crowd, with the same authoritative geometry and timer.
	var calm:bool=app.model.state.settings.reduced_motion
	for fx in effects:
		# Never paint M9 ground fires in the air canvas, even when an enemy or guard overlaps.
		if m9_ink and fx.tag in ["fire","ember","shadow"]:continue
		var pts:PackedVector2Array=fx.points
		if fx.tag=="rain":
			for i in pts.size():
				var cycle:float=fposmod(fx.age*.164+i*.38+fx.seed*.1,1.) if not calm else .42
				var at:=pts[i]+Vector2(cycle*4.,-32.*(1.-cycle))
				canvas.draw_line(at-Vector2(-3.,9.),at,Color(.17,.43,.56,.80),2.8,true)
				canvas.draw_line(at-Vector2(-1.2,5.),at,Color(.85,.98,1.,.96),1.35,true)
		elif fx.tag=="fire":
			for i in range(0,pts.size(),2):
				var phase:float=float(i)*1.83+float(fx.seed)*.57
				var wind:=.5 if calm else sin(float(fx.age)*.33+phase)
				var p:=pts[i]+Vector2(3.8*sin(phase),-2.)
				tongue(canvas,p,11.6+2.6*wind,4.0,1.9*wind,.95)
