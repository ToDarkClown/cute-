extends Control
## Generated M13 runtime projection; source of truth: tests/rework_ui_marks.gd
## Glyphs are local to each live guardian, not baked into sprites or skin sheets.
const INK=Color("583e32")
const BRANCH_A=Color("ffe3ad")
const BRANCH_B=Color("c8e8dd")
const LIGHT=Color("fff5d7")
const GREEN=Color("488366")
const CUES={
	"charge":["蓄叶","heal"],"bump":["反撞","push"],"push":["推退","push"],"cover":["挡下","shield"],"brace":["稳住","shield"],
	"relay":["接力治疗","heal"],"rescue":["救急","heal"],"shield":["护盾","shield"],"pierce":["穿垄","line"],
	"aim":["瞄准","line"],"interrupt":["打断","line"],"mist":["雾廊","mist"],"slow":["缓速","mist"],"echo":["二次爆散","area"],
	"burst":["拦截爆散","area"],"mat":["菌毯","ground"],"rebound":["篮板反弹","push"],"pool":["球印","ground"],
	"fold":["折纸盾","shield"],"snare":["纸结","ground"],"beat":["节拍","music"],"duet":["合奏","music"],"watch":["守望","shield"]}
const WARM=["bigmouth_bump","healer_relay","longneck_pierce","fog_corridor","mushroom_burst","deepseek_rebound","claude_fold","bell_duet"]
const COLORS={"heal":Color("aad996"),"shield":Color("a3ddd7"),"push":Color("ffc183"),"line":Color("efcd81"),"mist":Color("cfc4e3"),"area":Color("ffcb9a"),"ground":Color("c4dc91"),"music":Color("dac1ec")}
var app
var bound_id=""
var last_seq:=-1
var spots: Array=[]
var previous_wave=-1
var motion_age:=0.0
var last_phase:=""
var last_tick:=-1
var body_cache:Dictionary={}
var badge_signature:=""
var dirty:=true
var marker_geometry:Dictionary={}
var m10_badge_rects:Dictionary={}
var m10_badge_routes:Dictionary={}
# A presentation-only cursor belongs to the run, not to a board node that can
# be rebuilt during a pick or retry. It never enters simulation or save data.
var growth_cursor:Dictionary={}
var available_geometry:Dictionary={}
var m8_previous_food:=-1
var m8_previous_harvest:=-1
var m8_harvest_light:=0.0
var available_stages:Dictionary={} # purchase represented on each actually drawn arrow
var growth_feedback:Array=[]
const PAID_SECONDS:=1.28
const LEARN_SECONDS:=0.76
var badge_tiers:Dictionary={}
const MASTER_LABELS={
	"bigmouth_bump":"反撞更远","bigmouth_cover":"代挡稳住1秒","healer_relay":"第三跳回复四成","healer_leaf":"急救盾升至6",
	"longneck_pierce":"末箭伤害七成","longneck_snipe":"每波两次打断","fog_corridor":"雾带多留1秒","fog_runner":"传雾补时",
	"mushroom_burst":"次爆全额伤害","mushroom_mat":"旧毯最多炸5只","deepseek_rebound":"落点冲击八成半","deepseek_pool":"球印跟得更远",
	"claude_fold":"传盾升至5","claude_trap":"后排多慢1.5秒","bell_duet":"合奏提前七成","bell_watch":"护盾提前1.5秒"}
const PAID_LABELS={
	"bigmouth_bump":"反撞带击退","bigmouth_cover":"代挡减伤","healer_relay":"治疗再传一人","healer_leaf":"急救添盾",
	"longneck_pierce":"多穿一只","longneck_snipe":"打断投掷","fog_corridor":"雾带延长","fog_runner":"浓雾接力",
	"mushroom_burst":"二次爆散","mushroom_mat":"旧菌毯引爆","deepseek_rebound":"落点追击","deepseek_pool":"球印随行",
	"claude_fold":"破盾传盾","claude_trap":"后排缓速延长","bell_duet":"合奏抢拍","bell_watch":"护盾节拍提前"}

const Field=preload("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")
const SkillInk=preload("res://scripts/garden_guard/m13/generated/core/m45_guard_skill_ink.gd")
const RouteBadge=preload("res://scripts/garden_guard/m13/generated/core/m10_route_badge.gd")
var action_ink:=false

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=11
	name="ReworkMarks"
	action_ink=SkillInk.elected(app.main_view)

func _process(delta):
	if not is_instance_valid(app) or not app.model.has_method("route_for") or not app.model.active():
		if visible:hide()
		return
	if not visible:show()
	var m=app.model
	var b:Dictionary=m.state.battle
	if bound_id!=str(b.id) or (not is_same(body_cache,b)):
		bound_id=str(b.id);body_cache=b;spots.clear();growth_feedback.clear();last_seq=-1;last_tick=-1;dirty=true
		m8_previous_food=-1;m8_previous_harvest=-1;m8_harvest_light=0.
	if int(b.wave)!=previous_wave or (last_phase=="battle" and b.phase!="battle") or (last_tick>int(b.tick) and int(b.wave)==previous_wave):
		spots.clear();growth_feedback.clear();dirty=true
	previous_wave=int(b.wave);last_phase=str(b.phase);last_tick=int(b.tick)
	if not app.paused:motion_age+=minf(delta,.10)
	var reduced:bool=m.state.settings.reduced_motion
	var events:Array=m.route_events
	update_growth(m,b,events,delta)
	if m.get("m8_fx")==true:
		var now_food:=int(b.get("food",0))
		var crops:=int(b.get("harvest_count",0))
		if m8_previous_food>=0 and m8_previous_food<m.PRICE and now_food>=m.PRICE and crops>m8_previous_harvest and b.phase=="prep":
			m8_harvest_light=.50
		if m8_harvest_light>0.:
			m8_harvest_light=maxf(0.,m8_harvest_light-delta);dirty=true
		m8_previous_food=now_food;m8_previous_harvest=crops
	if is_instance_valid(app.main_view) and app.main_view.has_method("m2_enabled") and app.main_view.m2_enabled():
		dirty=app.main_view.m2_get_hud().refresh(m,app.main_view) or dirty
	# Fast-forward scripts, retries and speed changes never trigger presentation twice.
	# In the current map trial the primary projectile/contact renderer owns every route.
	# Never draw a second, early, wall-clock callout over a healing chain or flying projectile.
	if action_ink and bool(m.get("t10_fx")):
		if not events.is_empty():last_seq=int(events[-1].seq)
	elif not events.is_empty() and int(events[-1].seq)>last_seq:
		for i in range(maxi(0,events.size()-24),events.size()):
			var e:Dictionary=events[i]
			if int(e.seq)<=last_seq:continue
			last_seq=int(e.seq)
			if b.phase!="battle" or app.modal_open or int(e.wave)!=int(b.wave)+1 or int(b.tick)-int(e.tick)>12 or not CUES.has(e.kind):continue
			var at=e.get("point",Vector2.ZERO)
			if not at is Vector2 or not Rect2(Vector2(-12,-12),Vector2(984,564)).has_point(at):continue
			# Max three recent, different guardians; last effect wins for each.
			for j in range(spots.size()-1,-1,-1):
				if spots[j].id==e.id:spots.remove_at(j)
			spots.append({"id":e.id,"point":at,"cue":str(e.kind),"age":motion_age,"amount":int(e.get("amount",0))})
			if spots.size()>3:spots.pop_front()
			dirty=true
	for j in range(spots.size()-1,-1,-1):
		if motion_age-float(spots[j].age)>.62:spots.remove_at(j);dirty=true
	var stamp:=str([b.phase,app.modal_open,reduced,m.state.settings.large_text,int(b.food)>=int(m.PRICE)])
	for g in b.guardians:
		if g.hp<=0:continue
		stamp+="|"+str([g.id,g.pad])
		var rid: String=m.route_for(g.id)
		if rid.is_empty():continue
		var run:Dictionary=read_runtime(m,g.id)
		stamp+="|"+str([g.id,g.pad,rid,m.tier(g.id) if m.t10_growth else int(m.is_trained(g.id)),bool(run.get("leaf",false))])
	if dirty or badge_signature!=stamp or (not spots.is_empty() and not app.paused and not reduced):
		dirty=false;badge_signature=stamp;queue_redraw()

func update_growth(m,b:Dictionary,events:Array,delta:float)->void:
	var cursor:int=int(growth_cursor.get("seq",-1))
	if not events.is_empty() and int(events[-1].seq)>cursor:
		# Iterate backwards only over unseen events; a busy combat tick cannot
		# overwrite the receipt of a successful purchase with a generic cue.
		var fresh:Array=[]
		for i in range(events.size()-1,-1,-1):
			var e:Dictionary=events[i]
			if int(e.seq)<=cursor:break
			if e.kind in ["train","learn_route"]:fresh.push_front(e)
		growth_cursor.seq=int(events[-1].seq)
		for e in fresh:
			var g:Dictionary=m.unit(int(e.id))
			if g.is_empty() or int(e.wave)!=int(b.wave)+1 or b.phase not in ["reward","prep","battle"]:continue
			if str(e.route)!=m.route_for(int(e.id)):continue
			var paid:bool=e.kind=="train"
			if paid and not m.is_trained(int(e.id)):continue
			if paid and m.get("m8_fx")==true:continue # M8 purchase already has a real card-side receipt.
			growth_feedback=growth_feedback.filter(func(old):return old.id!=g.id)
			var tier:int=int(e.get("tier",1)) if paid else 0
			if paid and m.t10_growth and tier!=m.tier(g.id):continue
			var labels:Dictionary=MASTER_LABELS if tier==2 else PAID_LABELS
			growth_feedback.append({"id":int(g.id),"pad":int(g.pad),"kind":str(e.kind),"elapsed":0.0,
				"label":str(labels.get(e.route,"技能进化")) if paid else "","tier":tier,"route":str(e.route)})
			dirty=true
	for i in range(growth_feedback.size()-1,-1,-1):
		var fx:Dictionary=growth_feedback[i]
		var g:Dictionary=m.unit(fx.id)
		if b.phase not in ["reward","prep","battle"] or g.is_empty() or int(g.pad)!=int(fx.pad) or m.route_for(fx.id)!=fx.route or (fx.kind=="train" and not m.is_trained(fx.id)):
			growth_feedback.remove_at(i);dirty=true;continue
		# A native objective may still have a modal on screen. Start the short
		# reveal on the actual battlefield, on a wall clock independent of speed.
		if b.phase=="reward" or app.modal_open or not is_visible_in_tree():
			if float(fx.elapsed)>0:growth_feedback.remove_at(i);dirty=true
			continue
		fx.elapsed+=delta
		if float(fx.elapsed)>=(PAID_SECONDS if fx.kind=="train" else LEARN_SECONDS):growth_feedback.remove_at(i)
		dirty=true

func read_runtime(m,id:int)->Dictionary:
	return m.route_runtime_view(id) if m.has_method("route_runtime_view") else {}

func glyph_shape(p:Vector2,tag:String)->PackedVector2Array:
	var shape:Array
	match tag:
		"撞","弹":shape=[[-14,-8],[-5,-12],[0,-8],[9,-13],[14,-5],[13,8],[0,14],[-13,7]]
		"护","折","守","铃":shape=[[-14,-10],[-3,-10],[2,-13],[14,-9],[12,4],[8,10],[0,15],[-10,9],[-14,2]]
		"传","接","穿","奏":shape=[[-14,-7],[-4,-13],[4,-10],[12,-12],[10,-7],[15,0],[8,11],[-7,13],[-14,5]]
		"蓄","叶","缚","绊","纸":shape=[[-12,-7],[-4,-12],[3,-11],[9,-13],[13,-5],[12,7],[5,14],[-6,13],[-14,5]]
		"爆":shape=[[-13,-9],[-6,-8],[0,-15],[6,-9],[13,-11],[12,-3],[16,2],[10,7],[8,13],[0,10],[-7,14],[-9,8],[-15,5],[-12,-1]]
		"毯","菌","雾","廊":shape=[[-15,-1],[-11,-9],[-3,-13],[5,-13],[12,-8],[15,0],[11,3],[10,11],[-10,11],[-11,4]]
		_:shape=[[-12,-7],[-5,-12],[5,-12],[12,-7],[14,2],[9,11],[0,14],[-9,11],[-14,2]]
	var out:=PackedVector2Array()
	for q in shape:out.append(p+Vector2(q[0],q[1]))
	return out

func badge(p:Vector2,rid:String,tag:String,trained:bool,leaf:bool):
	if Field.enabled(app.main_view) and Field.mark(self,Field.E+("branch_warm_frame" if rid in WARM else "branch_cool_frame"),p,Vector2(30,30)):
		draw_string(app.ui_theme.default_font,p+Vector2(-13,5),tag,HORIZONTAL_ALIGNMENT_CENTER,26,15,INK)
		if leaf:draw_circle(p+Vector2(10,-9),3,Color("6c9452"))
		return
	var poly:=glyph_shape(p,tag)
	var outline:=poly.duplicate()
	outline.append(poly[0])
	draw_colored_polygon(poly,BRANCH_A if rid in WARM else BRANCH_B)
	draw_polyline(outline,INK,2.6,true)
	if trained:
		var inner:=PackedVector2Array()
		for q in outline:inner.append(p+(q-p)*.79)
		draw_polyline(inner,Color("91784e"),1.15,true)
		for side in [-1,1]:
			var tip:=p+Vector2(side*5,15)
			draw_colored_polygon(PackedVector2Array([tip+Vector2(-3,0),tip+Vector2(side*6,-1),tip+Vector2(side*6,5),tip+Vector2(0,4)]),GREEN)
	# An actual stored charge is a single green pip inside the glyph, never an upgrade indicator.
	if leaf:
		draw_circle(p+Vector2(10,-9),4.5,INK);draw_circle(p+Vector2(10,-9),3,Color("8de590"))
	var font=app.ui_theme.default_font
	draw_string(font,p+Vector2(-15,6),tag,HORIZONTAL_ALIGNMENT_CENTER,30,18,INK)

func draw_tier(p:Vector2,tier:int)->void:
	if Field.enabled(app.main_view) and Field.mark(self,Field.E+("tier2_badge" if tier==2 else "tier1_badge"),p+Vector2(9,12),Vector2(15,16)):return
	# Lacquered tab below the route medallion. One / two ivory cuts read as I / II
	# even in grayscale and reduced motion. Never put stars from the talent tree here.
	var at:=p+Vector2(0,12)
	var w:=9.0 if tier==2 else 7.0
	var rim:=PackedVector2Array([at+Vector2(-w,-3),at+Vector2(w,-3),at+Vector2(w-1,5),at+Vector2(0,7),at+Vector2(-w+1,5)])
	draw_colored_polygon(rim,Color("385443"))
	var loop:=rim.duplicate();loop.append(rim[0])
	draw_polyline(loop,Color("edce91"),1.6,true)
	for i in tier:
		var x:float=0.0 if tier==1 else -2.6+5.2*i
		draw_line(at+Vector2(x,-1),at+Vector2(x,4.3),LIGHT,2.6,true)
	if tier==2:
		draw_line(p+Vector2(-13,-4),p+Vector2(-11,-8),LIGHT,2.3,true)
		draw_line(p+Vector2(11,-8),p+Vector2(13,-4),LIGHT,2.3,true)

func position_badge(foot:Vector2,taken:Array,guardians:Array,m)->Vector2:
	var best:=Vector2.ZERO
	var score:=INF
	for offset in [Vector2(-32,16),Vector2(32,16),Vector2(0,34),Vector2(-32,-5)]:
		var at:Vector2=(foot+offset).clamp(Vector2(17,17),Vector2(943,518))
		var rect:=Rect2(at-Vector2(16,15),Vector2(32,35))
		var cost:=at.distance_to(foot+offset)
		for other in taken:cost+=rect.intersection(other).get_area()
		for g in guardians:
			if g.hp<=0:continue
			var face:Vector2=m.pad_position(g.pad)
			cost+=rect.intersection(Rect2(face-Vector2(24,52),Vector2(48,67))).get_area()
		if cost<score:best=at;score=cost
		if cost==0:break
	taken.append(Rect2(best-Vector2(16,15),Vector2(32,35)))
	return best

func _draw():
	marker_geometry.clear();available_geometry.clear();available_stages.clear();badge_tiers.clear();m10_badge_rects.clear();m10_badge_routes.clear()
	if not is_instance_valid(app) or not app.model.has_method("route_for") or not app.model.active():return
	var m=app.model
	var b:Dictionary=m.state.battle
	var taken:Array=[]
	var m10:bool=RouteBadge.enabled(m)
	var dense:bool=is_instance_valid(app.main_view) and app.main_view.has_method("m2_enabled") and bool(app.main_view.m2_enabled())
	if dense:
		var hud=app.main_view.m2_get_hud()
		if hud.cluster_key.is_empty() and not b.guardians.is_empty():hud.refresh(m,app.main_view)
		hud.paint(self,app.main_view,taken)
	for g in b.guardians:
		if dense and app.main_view.m2_get_hud().clustered.has(int(g.id)):continue
		if g.hp<=0:continue
		var rid: String=m.route_for(g.id)
		if rid.is_empty():continue
		if m10 and RouteBadge.ICONS.has(rid):
			var diameter:float=24. if b.phase=="prep" else 20.
			if m.state.settings.large_text:diameter+=2.
			var at:=RouteBadge.foot_position(app.main_view,m.pad_position(g.pad),diameter,taken,m)
			var tier:int=m.tier(g.id)
			m10_badge_rects[g.id]=RouteBadge.paint(self,at,rid,tier,diameter,bool(read_runtime(m,g.id).get("leaf",false)))
			m10_badge_routes[g.id]=rid
			marker_geometry[g.id]=at
			badge_tiers[g.id]=tier
			continue
		var info:Dictionary=m.route_info(rid)
		var point:=position_badge(m.pad_position(g.pad),taken,b.guardians,m)
		marker_geometry[g.id]=point
		if action_ink and b.phase=="battle":
			SkillInk.sprout(self,point,rid in WARM,bool(read_runtime(m,g.id).get("leaf",false)))
		else:badge(point,rid,str(info.get("mark","芽")),m.is_trained(g.id),bool(read_runtime(m,g.id).get("leaf",false)))
		if m.t10_growth:
			var stage:int=m.tier(g.id)
			badge_tiers[g.id]=stage
			if stage>0:draw_tier(point,stage)
	if m.t10_growth and is_instance_valid(app.main_view.guard_tip):
		taken.append(app.main_view.guard_tip.get_rect())
	if b.phase=="prep" and not app.modal_open:
		for g in b.guardians:
			if dense and app.main_view.m2_get_hud().clustered.has(int(g.id)):continue
			if not m.eligible(g) or int(b.food)<int(m.PRICE):continue
			var foot:Vector2=m.pad_position(g.pad)
			var next_stage:=1
			if m.t10_growth and m.get("t10_r2_ui")==true:next_stage=m.tier(g.id)+1
			var at:=above(foot,Vector2(22,24) if next_stage==2 else Vector2(20,20),taken,b.guardians,m,true).get_center()
			available_geometry[g.id]=at
			available_stages[g.id]=next_stage
			draw_arrow(at,next_stage)
		if m.get("m8_fx")==true:
			if int(b.food)<int(m.PRICE):
				# A muted, open chevron signals a learned route, not an affordable action.
				for g:Dictionary in b.guardians:
					if not m.eligible(g):continue
					var tier:int=int(m.tier(g.id))+1
					var p:Vector2
					if dense and app.main_view.m2_get_hud().clustered.has(int(g.id)):
						if m10:continue # M10 density painter already includes the genuine muted offer.
						var plate:Rect2=app.main_view.m2_get_hud().plates.get(g.id,Rect2())
						if not plate.has_area():continue
						p=plate.position+Vector2(43,10)
					else:p=above(m.pad_position(g.pad),Vector2(16,18),taken,b.guardians,m,true).get_center()
					for n in tier:
						var anchor:=p+Vector2(0,n*3.5)
						var pts:=PackedVector2Array([anchor+Vector2(-3.7,2.),anchor+Vector2(0,-1.8),anchor+Vector2(3.7,2.)])
						draw_polyline(pts,Color("f2efdd"),3.,true);draw_polyline(pts,Color("939587"),1.45,true)
			elif m8_harvest_light>0.:
				var k:=clampf(m8_harvest_light/.50,0.,1.)
				for p:Vector2 in available_geometry.values():
					var sheen:=Color("ffe5a3",minf(1.,k*2.))
					if m.state.settings.reduced_motion:draw_line(p+Vector2(-5,7),p+Vector2(5,7),sheen,1.5,true)
					else:
						for sign_x in [-1.,1.]:
							var v:=Vector2(sign_x,-.45)
							draw_line(p+v*(7.+(1.-k)*5.),p+v*(10.+(1.-k)*6.),sheen,1.8,true)
	if b.phase in ["prep","battle"] and not app.modal_open:
		var reduced:bool=m.state.settings.reduced_motion
		for fx in growth_feedback:
			var g:Dictionary=m.unit(fx.id)
			if g.is_empty():continue
			var foot:Vector2=m.pad_position(g.pad)
			if fx.kind=="learn_route":draw_learn(foot,float(fx.elapsed),reduced)
			elif not action_ink or b.phase=="prep":draw_receipt(foot,fx,reduced,taken,b.guardians,m)
	if app.modal_open or b.phase!="battle":return
	var label_rects:Array=[]
	for hit in spots:
		draw_effect(hit,bool(m.state.settings.reduced_motion),label_rects)

# Placement considers other faces and existing badges. Everything is painted on
# the board's passive layer, never as a focusable or mouse-catching Control.
func above(foot:Vector2,extent:Vector2,taken:Array,team:Array,m,small:bool)->Rect2:
	var offsets:Array=[Vector2(24,-42),Vector2(-24,-42),Vector2(19,-62),Vector2(-19,-62)] if small else [Vector2(0,-69),Vector2(-20,-70),Vector2(20,-70),Vector2(0,-94),Vector2(0,-44)]
	var best:=Rect2()
	var lowest:=INF
	for off in offsets:
		var want:Vector2=foot+off-extent*.5
		var pos:=want.clamp(Vector2(3,3),Vector2(957,537)-extent)
		var rect:=Rect2(pos,extent)
		var cost:=pos.distance_to(want)*.25
		for obstacle in taken:cost+=rect.grow(2).intersection(obstacle).get_area()
		for g in team:
			if g.hp<=0:continue
			var center:Vector2=m.pad_position(g.pad)
			cost+=rect.intersection(Rect2(center-Vector2(20,49),Vector2(40,46))).get_area()
		if cost<lowest:lowest=cost;best=rect
		if cost==0:break
	taken.append(best)
	return best

func draw_arrow(at:Vector2,stage:int)->void:
	if Field.enabled(app.main_view) and Field.mark(self,Field.E+("ready_tier2_ok" if stage==2 else "ready_food_ok"),at,Vector2(21,23)):return
	if stage==2:
		# Paired amber chevrons rather than a second green arrow; legible without colour or motion.
		for dy in [2,-6]:
			var mid:=at+Vector2(0,dy)
			var ridge:=PackedVector2Array([mid+Vector2(-7,4),mid+Vector2(0,-2),mid+Vector2(7,4)])
			draw_polyline(ridge,Color("fff4d5"),6.4,true)
			draw_polyline(ridge,Color("734e28"),4.6,true)
			draw_polyline(ridge,Color("f2bb51"),2.3,true)
		return
	# Enamel sprout-arrow: a pale rim separates it from meadow, snow and lamps.
	var poly:=PackedVector2Array()
	for q in [Vector2(0,-8),Vector2(8,0),Vector2(7,2),Vector2(3,2),Vector2(3,7),Vector2(-3,7),Vector2(-3,2),Vector2(-7,2),Vector2(-8,0)]:
		poly.append(at+q)
	var outline:=poly.duplicate();outline.append(poly[0])
	draw_polyline(outline,Color("fff2cf"),4.1,true)
	draw_colored_polygon(poly,Color("70ad65"))
	draw_polyline(outline,Color("375a43"),1.9,true)
	draw_line(at+Vector2(-4,-1),at+Vector2(0,-5),Color("dcf7ae"),1.4,true)

func draw_learn(foot:Vector2,age:float,reduced:bool)->void:
	var t:=clampf(age/LEARN_SECONDS,0,1)
	var pulse:=0.0 if reduced else sin(t*PI)
	var alpha:=1.0 if reduced else 1.0-smoothstep(.60,1.0,t)
	var rx:=23.0+pulse*6.0
	for j in 2:
		var path:=PackedVector2Array()
		for i in 21:
			var a:=PI*j+.18+2.78*i/20.0
			path.append(foot+Vector2(cos(a)*rx,sin(a)*(7.0+pulse*2)))
		draw_polyline(path,Color(Color("486547"),alpha*.95),4.0,true)
		draw_polyline(path,Color(Color("e6f1b0"),alpha),2.2,true)

func draw_receipt(foot:Vector2,fx:Dictionary,reduced:bool,taken:Array,team:Array,m)->void:
	var t:=clampf(float(fx.elapsed)/PAID_SECONDS,0,1)
	var a:=1.0 if reduced else 1.0-smoothstep(.76,1.0,t)
	var font=app.ui_theme.default_font
	var fs:int=18 if m.state.settings.large_text else 16
	var label:String=fx.label
	var extent:=Vector2(ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+22,fs+10)
	var at:=foot if reduced else foot-Vector2(0,5*minf(t*4,1))
	var r:=above(at,extent,taken,team,m,false)
	var ends:=r.size.y*.5
	var left:=r.position+Vector2(ends,ends)
	var right:=r.end-Vector2(ends,ends)
	var fill:=Color(Color("345e4b"),a)
	var rim:=Color(Color("f2d394"),a)
	draw_line(left,right,rim,r.size.y,true)
	for p in [left,right]:draw_circle(p,ends,rim,true,-1,true)
	draw_line(left,right,fill,r.size.y-3,true)
	for p in [left,right]:draw_circle(p,ends-1.5,fill,true,-1,true)
	draw_string(font,r.position+Vector2(0,ends+(font.get_ascent(fs)-font.get_descent(fs))*.5),label,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,fs,Color(Color("fff8df"),a))

func draw_effect(hit:Dictionary,reduced:bool,rects:Array):
	var p:Vector2=hit.point
	var cue:Array=CUES[hit.cue]
	var family:String=cue[1]
	var tint:Color=COLORS[family]
	var t:=clampf((motion_age-float(hit.age))/.62,0,1)
	if not reduced or action_ink:
		if reduced:t=.40 # Static low-motion silhouette if full guardian FX was disabled.
		var c:=Color(tint,1-t*.78)
		var radius:=11+9*t
		match family:
			"heal":
				for j in 2:
					var q:=p+Vector2((j*2-1)*8,-14-9*t-j*6)
					draw_line(q+Vector2(-4,0),q+Vector2(4,0),c,2.6,true)
					draw_line(q+Vector2(0,-4),q+Vector2(0,4),c,2.6,true)
			"shield":
				var q:=p-Vector2(0,10)
				draw_polyline(PackedVector2Array([q+Vector2(-11,-7),q+Vector2(0,-11),q+Vector2(11,-7),q+Vector2(9,1),q+Vector2(0,9),q+Vector2(-9,1),q+Vector2(-11,-7)]),c,2.8,true)
			"push","line":
				var g=app.model.unit(hit.id)
				var from:Vector2=p-Vector2.RIGHT if g.is_empty() else app.model.pad_position(g.pad)
				var axis:=from.direction_to(p)
				if axis==Vector2.ZERO:axis=Vector2.RIGHT
				for j in 2:
					var q:=p+axis*(3+7*j+t*8)
					draw_polyline(PackedVector2Array([q-axis*6+axis.orthogonal()*4,q,q-axis*6-axis.orthogonal()*4]),c,2.5,true)
			"area","ground":
				for j in 2:
					var pts:=PackedVector2Array()
					var r:=radius*(1.15+.4*j)
					for i in 29:pts.append(p+Vector2(cos(TAU*i/28.0)*r,sin(TAU*i/28.0)*r*.43))
					draw_polyline(pts,Color(c,c.a*(1.0-.28*j)),2.6-j*.7,true)
			"music":
				for j in 2:draw_arc(p-Vector2(0,5),radius+j*5,-1.35,-.2,10,c,2,true)
			"mist":
				for j in 3:draw_arc(p+Vector2((j-1)*7,-5),radius*.58,PI,TAU,10,c,2,true)
	if action_ink:return
	var label:String=cue[0]
	var font=app.ui_theme.default_font
	var width:float=ceil(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+10
	var r:=Rect2(Vector2(clampf(p.x-width*.5,3,957-width),clampf(p.y-62,2,504)),Vector2(width,21))
	for other in rects:
		if r.intersects(other):r.position.y=clampf(other.position.y-23,2,504)
	rects.append(r)
	draw_rect(r,Color("4d4433e8"))
	draw_rect(Rect2(r.position,Vector2(3,r.size.y)),tint)
	draw_string(font,r.position+Vector2(5,16),label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,LIGHT)
