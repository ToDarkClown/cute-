extends RefCounted
## Q07/Q18 continuous fixed-roster natural strategy native window probe.
## Supports BOTH legacy 7-stop AND Trial v4 7-wave 4-segment (drive W1/3/5/7, hold W2/4/6).
## This QA driver only uses real recruitment/farms/reward/start/tick APIs; not manual play.
const Policy=preload("res://tests/m32_test_policy.gd")
const Gallery=preload("res://tests/m3_play_gallery.gd")
const Clock=preload("res://tests/m3_dense_qa.gd")
const Grid=preload("res://tests/m1_g134_gallery.gd")

static func _is_v4_four_seg(cfg:Dictionary)->bool:
	return str(cfg.get("schedule_mode",""))=="seven_waves_four_segments" and cfg.has("wave_plan")

static func _wave_bounds(cfg:Dictionary,wi:int,length:float)->Dictionary:
	if _is_v4_four_seg(cfg):
		var plan:Dictionary=cfg.wave_plan[mini(wi,cfg.wave_plan.size()-1)]
		var sidx:int=int(plan.station_index)
		var next_end:float=length
		if wi+1<cfg.wave_plan.size():
			next_end=float(cfg.wave_plan[wi+1].to_progress)*length
		return {
			"mode":str(plan.mode),
			"station_index":sidx,
			"begin":float(plan.from_progress)*length,
			"end":float(plan.to_progress)*length,
			"future":next_end,
			"expected_stop_index":sidx+1,
		}
	var begin:float=0.0 if wi==0 else float(cfg.stops[wi-1].progress)*length
	var end:float=float(cfg.stops[wi].progress)*length
	var future:float=length if wi>=cfg.stops.size()-1 else float(cfg.stops[wi+1].progress)*length
	return {"mode":"drive","station_index":wi,"begin":begin,"end":end,"future":future,"expected_stop_index":wi+1}

static func native_cover(m,p:Vector2)->int:
	var n:=0
	for g:Dictionary in m.state.battle.guardians:
		if int(g.hp)<=0 or g.actor in ["healer","bell"]:continue
		if m.pad_position(g.pad).distance_to(p)<=float(m.guardian_stats(g).radius):n+=1
	return n

static func real_point(m,d:float)->Vector2:
	return m.enemy_position({"lane":m.escort_lane(),"distance":d})

static func position_score(m,actor:String,pad:int,wi:int,style:String)->float:
	var b:Dictionary=m.state.battle
	var cfg:Dictionary=b.mechanics.escort;var radius:float=float(m.stats(actor).radius)
	var center:Vector2=m.pad_position(pad);var lane:int=int(cfg.lane);var length:float=m.path_length(lane)
	var wb:=_wave_bounds(cfg,wi,length)
	var begin:float=wb.begin;var end:float=wb.end;var future:float=wb.future
	var scores:=0.0
	var seg_lo:=minf(begin,end);var seg_hi:=maxf(begin,end)
	for d in range(floori(seg_lo),ceili(seg_hi)+1,14):
		var p:=real_point(m,float(d));var r:float=center.distance_to(p)
		if r>radius:continue
		var current:float=float(native_cover(m,p))
		var weight:=2.5 if style=="stages" else 1.65
		if float(d)<seg_lo+56:weight+=.75
		if absf(float(d)-end)<71:weight+=1.4
		scores+=weight*(1-.30*r/maxf(radius,1.0))/(1+.60*current)
	for row:Dictionary in m.wave_queue():
		if not row.get("cart_hunter",false):continue
		var d:float=float(row.get("ambush_progress",0.0))*length
		var p:=real_point(m,d)
		if center.distance_to(p)<=radius:
			scores+=3.4/(1.0+float(native_cover(m,p)))
	for d in range(roundi(end),ceili(future)+1,28):
		var p:=real_point(m,float(d))
		if center.distance_to(p)<=radius:scores+=1.3/(1.0+float(native_cover(m,p)))
	for l in m.m1_layout().paths.size():
		var lane_len:float=m.path_length(l)
		for d in range(0,ceili(lane_len)+1,56):
			var p:Vector2=m.enemy_position({"lane":l,"distance":d})
			if center.distance_to(p)>radius:continue
			var amt:=2.8 if style=="cross" and l!=lane else .60
			if float(d)>lane_len-224:amt+=(1.8 if style=="cross" else .55)
			scores+=amt/(1.0+float(native_cover(m,p)))
	return scores

static func best_pad(m,actor:String,wi:int,style:String)->int:
	if actor in ["healer","bell"]:return Policy.score_pad(m,actor,"spread",wi)
	var score:=-INF;var best:=-1
	for pid in m.m1_layout().pad_to_cell.size():
		if not m.placement_error(actor,pid).is_empty():continue
		var val:=position_score(m,actor,pid,wi,style)
		if val>score:score=val;best=pid
	return best

static func fight(t,style:String)->Dictionary:
	var m=t.app.model;var app=t.app;var v=app.main_view;var b:Dictionary=m.state.battle
	var cfg:Dictionary=b.mechanics.escort
	var is_v4:=_is_v4_four_seg(cfg)
	app.set_process(false);app.paused=false
	var rows:Array=[];var original:Dictionary={};var screenshot_prefix:="convoy-"+style
	var lane_len:float=m.path_length(m.escort_lane())
	for wi in range(7):
		if b.phase!="prep":break
		var prior:Dictionary=b.goal.cart.duplicate(true);var actions:Array=[]
		Policy.tend(m,wi,"spread",actions)
		var roster:Array=["longneck","mushroom","bigmouth","fog","claude","deepseek","longneck","healer"] if style=="stages" else ["mushroom","longneck","bigmouth","healer","mushroom","longneck","bigmouth","healer"]
		var alive:int=b.guardians.filter(func(g):return g.hp>0).size()
		var target:int=4+2*wi
		v.rebuild();v.sync_actors();await t.frames(2)
		for nn in range(alive,target):
			var found:=false
			for who:String in [roster[nn%roster.size()],"longneck","mushroom","bigmouth"]:
				if who not in m.state.profile.unlocked or not m.can_recruit(who) or b.food<int(m.definition(who).cost):continue
				if wi>=1 and nn>=alive+1 and b.food-int(m.definition(who).cost)<4 and int(prior.hp)>7:continue
				var pad:=best_pad(m,who,wi,style)
				if pad<0:continue
				var cell:int=m.m1_layout().pad_to_cell[pad];var before:int=b.food
				var id:int=-1
				if wi==0 and nn==alive:
					id=await Gallery.buy(t,who,cell)
				elif m.place(who,pad):id=int(b.guardians.back().id)
				if id>=0:
					actions.append(["recruit",who,cell,before,b.food]);found=true;break
			if not found:break
		if wi>0:
			for g:Dictionary in b.guardians:
				if int(g.hp)>0 and m.eligible(g) and m.train(m.quote(g.id)):actions.append(["evolve",g.id,m.tier(g.id),b.food]);break
		var wb:=_wave_bounds(cfg,wi,lane_len)
		var target_dist:float=wb.end;var coord:=real_point(m,target_dist)
		var coverage:=native_cover(m,coord);var guards:Array=b.guardians.filter(func(g):return g.hp>0)
		for g:Dictionary in guards:
			if original.has(g.id):t.verify(int(original[g.id])==int(g.pad),"same existing guard never moved")
			original[g.id]=g.pad
		var row:={"wave":wi+1,"mode":wb.mode,"station_index":wb.station_index,"before":prior,"prepared_food":b.food,"actions":actions,"guards":guards.map(func(g):return [g.id,g.actor,m.m1_layout().pad_to_cell[g.pad]]),"stop_coverage":coverage,"actual_queue_count":m.wave_queue().size(),"queue_sha256":JSON.stringify(m.wave_queue()).sha256_text(),"warn":[],"ambush":[],"arrivals":[],"completed":[],"damage":[],"first_move":-1,"last_distance":float(prior.distance),"warehouse_before":b.hp}
		t.verify(row.actual_queue_count>=15,"Q07 actual direct queue floor W"+str(wi+1))
		v.rebuild();v.sync_actors();await t.frames(3);await t.shot(screenshot_prefix+"-W%02d-prep"%(wi+1))
		app.paused=false
		if not m.start_wave():t.verify(false,"Q07 real Start called");break
		var previous_report:int=b.report.mechanics.size();var bench_done:=false
		for k in range(6000):
			if b.phase!="battle":break
			var stamp:int=b.tick;m.events.clear();m.tick()
			var now:Dictionary=b.goal.cart
			if row.first_move<0 and float(now.distance)>float(prior.distance):row.first_move=stamp
			if float(now.distance)+.01<float(row.last_distance):t.verify(false,"Q07 cart distance nondecreasing")
			row.last_distance=float(now.distance)
			var snap:=""
			for i in range(previous_report,b.report.mechanics.size()):
				var event:Dictionary=b.report.mechanics[i]
				match str(event.get("kind","")):
					"ambush_warning":row.warn.append(event.duplicate(true));snap="warning" if row.warn.size()==1 else snap
					"ambush_spawn":
						var spawn_dist:float=event.progress*lane_len
						var separation:float=absf(spawn_dist-now.distance)
						if is_v4:
							t.verify(separation>=200.0 and separation<=380.0,"v4 safe 4-6 cell cart clearance at spawn ("+str(separation)+")")
						else:
							t.verify(separation>=90.0 and separation<=176.0,"actual cart clearance at spawn")
						var hit:=event.duplicate(true)
						hit["clearance_px"]=separation
						row.ambush.append(hit)
					"cart_stop":row.arrivals.append(event.duplicate(true));snap="stop"
					"cart_stage","cart_delivery","cart_hold_done":row.completed.append(event.duplicate(true));snap="complete"
					"cart_hit":row.damage.append(event.duplicate(true))
			previous_report=b.report.mechanics.size()
			if not snap.is_empty():
				v.refresh();v.sync_actors();app.dispatch_battle_events(wi,stamp);await t.frames(4)
				if wi==1 and snap=="warning":
					v._sync_hints(v.hint_icon.get_global_rect().get_center())
					t.verify(v.objective_hud.visible and v.phase_title.get_parent().visible and not v.hint_icon.visible,"hover reveals live objective and phase")
					v._sync_hints(Vector2.ZERO)
					t.verify(not v.objective_hud.visible and not v.phase_title.get_parent().visible and v.hint_icon.visible,"pointer exit folds hints")
				await t.shot(screenshot_prefix+"-W%02d-%s"%[wi+1,snap])
			if wi>=4 and not bench_done and b.enemies.size()>=8 and b.phase=="battle":
				bench_done=true;v.refresh();v.sync_actors();app.set_process(true);await t.frames(3)
				var perf:=await Clock.clock_frames(t,60);app.set_process(false);row["frame_sample"]=perf
				await t.shot(screenshot_prefix+"-W%02d-live"%(wi+1))
			if k%180==0:await t.frames(1)
			if k==5999:t.verify(false,"Q07 bounded actual wave")
		row["after"]=b.goal.cart.duplicate(true);row["warehouse_after"]=b.hp;row["terminal"]=b.phase
		if b.phase!="defeat":
			if is_v4 and wb.mode=="hold":
				t.verify(row.completed.size()==1 and row.arrivals.size()==0 and row.after.stop_index==wb.expected_stop_index and absf(float(row.after.distance)-target_dist)<.5,"v4 hold wave stays docked at station W"+str(wi+1))
			else:
				t.verify(row.completed.size()==1 and row.arrivals.size()==1 and row.after.stop_index==wb.expected_stop_index and absf(float(row.after.distance)-target_dist)<.5,"native arrival and full station stop W"+str(wi+1))
			for amb in row.ambush:
				t.verify(row.warn.any(func(w):return w.enemy==amb.enemy and is_equal_approx(float(w.progress),float(amb.progress)) and int(amb.tick)-int(w.tick)==60),"same point native 60 tick ambush warning")
		row["rewards"]=Policy.cards(t,m,"spread");rows.append(row);b=m.state.battle
	var result:={"policy":style,"phase":b.phase,"warehouse":b.hp,"cart":b.goal.cart.duplicate(true),"waves":rows,"moved_units":0}
	if b.phase in ["victory","defeat"]:
		app.show_result();await t.frames(6);await t.shot(screenshot_prefix+"-result")
	if b.phase=="defeat":
		t.verify(m.restart_campaign() and m.state.battle.wave==0 and m.state.battle.goal.cart.hp==14 and m.state.battle.guardians.is_empty(),"real Q07 defeat restart, cart/guards reset")
		app.close_modal();v.rebuild();await t.frames(3)
	return result

static func run(t)->void:
	var m=t.app.model;var b:Dictionary=m.state.battle
	var cfg:Dictionary=b.mechanics.escort
	var is_v4:=_is_v4_four_seg(cfg)
	var expected_stops:int=4 if is_v4 else 7
	t.verify(b.goal.kind=="escort" and b.goal.cart.max_hp==14 and cfg.stops.size()==expected_stops,"native %d station cart and warehouse separate state"%expected_stops)
	var v=t.app.main_view
	var cart=v.escort_cart
	if is_instance_valid(cart):
		var facing:String=m.held_candidate.route.home_facing
		var direction:Vector2={"west":Vector2.RIGHT,"east":Vector2.LEFT,"north":Vector2.DOWN,"south":Vector2.UP}[facing]
		var anchor:Vector2=v._granary_anchor()
		t.verify(cart.door.distance_to(anchor+direction*12.0)<.01 and cart.doorstep.distance_to(anchor-direction*34.0)<.01,"Q07 native loading points align with actual four-facing warehouse, no asset resize")
		t.observations.append({"native_dock":{"face":facing,"threshold":str(anchor),"door":str(cart.door),"doorstep":str(cart.doorstep)}})
	else:t.verify(false,"Q07 visible cart")
	t.verify(v.escort_road_marks().filter(func(mark):return mark.tone in ["current","later","done"]).size()==expected_stops,"native %d station marks, not placeholder projection"%expected_stops)
	await t.shot("convoy-opening")
	var one:=await fight(t,"stages")
	t.observations.append({"escort_continuous":one})
	if one.phase!="victory":
		var two:=await fight(t,"cross")
		t.observations.append({"escort_continuous":two})
		t.verify(two.phase=="victory" and two.cart.arrived and two.cart.stop_index==expected_stops,"Q07 fixed formation legal normal economy completes all %d stations"%expected_stops)
	else:
		t.verify(one.cart.hp>0 and one.cart.arrived and one.cart.stop_index==expected_stops,"Q07 fixed formation legal normal economy completes all %d stations"%expected_stops)
