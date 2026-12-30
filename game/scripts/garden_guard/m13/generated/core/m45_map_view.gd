extends "res://scripts/garden_guard/m13/generated/core/m32_map_view.gd"
## Generated M13 runtime projection; source of truth: tests/m45_map_view.gd
const Q05Cues=preload("res://scripts/garden_guard/m13/generated/core/m45_q05_cue_cache.gd")
const BossAlertPlaque=preload("res://scripts/garden_guard/m13/generated/core/m45_boss_alert.gd")
const OutpostBanner=preload("res://scripts/garden_guard/m13/generated/core/m45_outpost_banner.gd")
var q05_cue_cache:=Q05Cues.new()
var q_ground_cache:Node2D
const LegacyBossAlert=preload("res://scripts/garden_guard/m13/generated/core/m45_v4_boss_alert.gd")
var v5_visual:bool=OS.get_cmdline_user_args().has("--m45-v5")
var v5_guard_profile:Dictionary={}
var boss_alert:Control
var outpost_banner:Control

func paint_automatic_sluice_cues(model,battle:Dictionary,phase:float)->void:
	if m32_active() and model.held_candidate.goal.kind=="sluice":
		q05_cue_cache.paint(road_arrow_layer,model,battle,app.ui_theme.default_font,phase)
	else:super.paint_automatic_sluice_cues(model,battle,phase)
func m32_active()->bool:return m1_on() and app.model.has_method("is_q_candidate") and app.model.is_q_candidate()
func m3c_enabled()->bool:return not m3c_disable and m32_active()
func refresh_level_sign()->void:
	super.refresh_level_sign()
	if not m32_active() or not is_instance_valid(level_chapter):return
	var model=app.model
	var label:String=str(model.held_candidate.get("id",model.m3_sample))+" · "+str(model.m3_level_id())+" 底本"
	if level_chapter.text==label:return
	level_chapter.text=label
	var sign:Button=level_name.get_parent()
	sign.tooltip_text=level_name.text+" · "+label+" · M4/M5冻结地图"
	sign.accessibility_description=sign.tooltip_text

# Q-only roof badge placement. Seal artwork/cost, real treasure footprint
# and physical entrance badges are protected without relocating any gameplay
# object. Keep original HUD dimensions and memoize once per house/skin.
func q_roof_badge_box(center:Vector2)->Rect2:
	# The original goal plate is 118×36 with 4px shadow and 2px drop.
	return Rect2(center-Vector2(63,22),Vector2(126,46))

func q_roof_badge_obstacles(layout:Dictionary)->Array:
	var obstacles:Array=[]
	for k:int in layout.get("seals",[]):
		var p:=Terminal.point(Vector2i(k%15,floori(k/15.0)))
		# Matches m3c_seal_ink: 44x44 body, 15x15 lock, 43x20 cost
		# and a 53x50 confirm ring. Use a little space beyond the 2粮 label.
		obstacles.append({"type":"seal","cell":k,"rect":Rect2(p-Vector2(28,28),Vector2(56,55))})
	for key in layout.get("boxes",{}):
		var feet:Array=layout.get("box_footprints",{}).get(key,[layout.boxes[key]])
		var a:=int(feet.front());var b:=int(feet.back())
		var p:Vector2=(Terminal.point(Vector2i(a%15,floori(a/15.0)))+Terminal.point(Vector2i(b%15,floori(b/15.0))))*.5
		var scale_:float=2.0 if feet.size()==4 else 1.0
		obstacles.append({"type":"treasure","cell":a,"rect":Rect2(p-Vector2(28,28)*scale_,Vector2(56,56)*scale_)})
	for port:Dictionary in preload("res://scripts/garden_guard/m13/generated/core/m3c_gate_ink.gd").geometry(layout,m3c_region()):
		var cell:Vector2i=port.cell
		obstacles.append({"type":"entrance","cell":cell.x+cell.y*15,"rect":Rect2(port.body).grow(1.0)})
		obstacles.append({"type":"entrance_number","cell":cell.x+cell.y*15,"rect":Rect2(port.plate).grow(1.0)})
	return obstacles

func q_roof_badge_fit(visible_home:Rect2,obstacles:Array)->Dictionary:
	var base:=Terminal.health(visible_home)
	var dx_max:=59.0
	var roof_x:=visible_home.get_center().x
	var preferred_dx:=maxf(23.0,visible_home.size.x*.46)
	var xs:Array=[base.x,roof_x-dx_max,roof_x+dx_max]
	for dx in range(4,ceili(dx_max)+1,4):
		xs.append(roof_x-float(dx));xs.append(roof_x+float(dx))
	var best:=base;var best_cost:=INF;var best_hits:Array=[]
	# Prefer the unshifted roof center. Search only nearby, never float the
	# plate to a different target or hide labels. Prefer the centre over the
	# roof. Crowded maps may shift slightly farther, still covering at least
	# half the roof horizontally, or hug the roof lip rather than bury a tag.
	for rise in [0.0,4.0,8.0,12.0,16.0,20.0,24.0,28.0,29.0,-4.0,-8.0,-12.0,-16.0,-20.0]:
		for xx in xs:
			var center:=Vector2(clampf(float(xx),63.0,897.0),clampf(base.y-float(rise),22.0,516.0))
			if absf(center.x-roof_x)>dx_max+.01:continue
			var plate:=q_roof_badge_box(center)
			var hits:Array=[]
			var cost:=absf(center.x-base.x)+absf(center.y-base.y)*.72
			cost+=maxf(0.0,absf(center.x-roof_x)-preferred_dx)*2.0+maxf(0.0,center.y-base.y)*3.0
			for item:Dictionary in obstacles:
				var r:Rect2=item.rect
				if not plate.intersects(r):continue
				hits.append(item)
				cost+=10000.0+plate.intersection(r).get_area()
			if cost<best_cost:
				best_cost=cost;best=center;best_hits=hits
	return {"center":best,"base":base,"box":q_roof_badge_box(best),"roof":visible_home,"obstacles":obstacles,"overlaps":best_hits}

func q_roof_badge_receipt()->Dictionary:
	if not m32_active():return {}
	granary_plate_position(active_granary_layout().visible_rect)
	return m32_terminal_cache.get("q_roof_fit",{})

func granary_plate_position(visible_home:Rect2)->Vector2:
	if not m32_active():return super.granary_plate_position(visible_home)
	# Keep even a cleared spot reserved to avoid a HUD jump after opening a
	# seal or breaking a cache. Skin/geometry changes invalidate parent cache.
	if m32_terminal_cache.get("body",Rect2())==visible_home:
		if not m32_terminal_cache.has("q_roof_fit"):
			m32_terminal_cache["q_roof_fit"]=q_roof_badge_fit(visible_home,q_roof_badge_obstacles(app.model.m1_layout()))
		return MAP_ORIGIN+Vector2(m32_terminal_cache.q_roof_fit.center)
	return MAP_ORIGIN+Vector2(q_roof_badge_fit(visible_home,q_roof_badge_obstacles(app.model.m1_layout())).center)

func q04_nest_point(side:String)->Dictionary:
	if not m32_active() or app.model.held_candidate.goal.kind!="counterraid":return {}
	for marker:Dictionary in app.model.m1_layout().get("q04_nests",[]):
		if marker.id==side:return {"point":app.model.enemy_position({"lane":marker.lane,"distance":0.0}),"approach":float(marker.approach_steps)*56.0}
	return {}

# The actual four-facing warehouse door sets the Q07 cart docking vector.
func build_battlefield()->void:
	super.build_battlefield()
	q05_cue_cache.reset()
	# Experimental pixel parity arm; deliberately off until native equivalence
	# and the pressure receipt have both passed.
	q_ground_cache=null
	if v5_visual and m32_active() and app.model.m3_sample=="Q13" and OS.get_environment("M45_CACHE_ROAD")=="1" and DisplayServer.get_name()!="headless":
		q_ground_cache=preload("res://scripts/garden_guard/m13/generated/core/m45_q_sluice_ground_cache.gd").new()
		q_ground_cache.mount(self,route_surface)
	if is_instance_valid(cast_origins):
		var sluice_q:bool=m32_active() and app.model.held_candidate.goal.kind=="sluice"
		if sluice_q and v5_visual:
			# The formal renderer is not changed. Move its freshly constructed
			# per-view inputs to the isolated subclass before the first draw.
			var old:=cast_origins
			var local:=preload("res://scripts/garden_guard/m13/generated/core/m45_q_sluice_cast.gd").new()
			local.font=old.font;local.actor_nodes=old.actor_nodes
			local.crowd_badge=old.crowd_badge;local.z_index=old.z_index
			local.roles=old.roles;local.cues=old.cues
			local.head_offsets=old.head_offsets;local.protected=old.protected
			local.reduced=old.reduced
			var idx:=old.get_index()
			board.remove_child(old);old.queue_free()
			cast_origins=local
			board.add_child(local);board.move_child(local,idx)
		cast_origins.trial_fast_layout=sluice_q
	if m32_active():
		if app.model.state.battle.get("mechanics",{}).has("boss"):
			if not is_instance_valid(boss_alert) or boss_alert.is_queued_for_deletion() or boss_alert.get_parent()!=self:
				boss_alert=BossAlertPlaque.new() if v5_visual else LegacyBossAlert.new()
				boss_alert.setup(app)
				add_child(boss_alert)
		elif is_instance_valid(boss_alert):
			boss_alert.queue_free();boss_alert=null
		if app.model.state.battle.has("outpost"):
			if not is_instance_valid(outpost_banner) or outpost_banner.is_queued_for_deletion() or outpost_banner.get_parent()!=self:
				outpost_banner=OutpostBanner.new()
				outpost_banner.setup(app)
				add_child(outpost_banner)
		elif is_instance_valid(outpost_banner):
			outpost_banner.queue_free();outpost_banner=null
		var esc_cfg:Dictionary=app.model.state.battle.get("mechanics",{}).get("escort",{})
		if esc_cfg.get("schedule_mode","")=="seven_waves_four_segments" and is_instance_valid(objective_hud):
			objective_hud.position=Vector2(20,62)
	if not m32_active() or app.model.held_candidate.goal.kind!="escort" or not is_instance_valid(escort_cart):return
	var lay:Dictionary=app.model.m1_layout()
	var face:Vector2i=Terminal.directions(lay,0).face
	var door_pos:Vector2=_granary_anchor()
	escort_cart.set_q07_dock(door_pos,-Vector2(face))

func _input(event:InputEvent)->void:
	if m32_active() and is_instance_valid(outpost_banner) and outpost_banner.visible \
			and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT \
			and selected.is_empty() and not app.modal_open and not app.small_mode():
		var m=app.model
		if m.state.battle.has("outpost"):
			var scout_pos:Vector2=MAP_ORIGIN+m.S5Combat.Outpost.point(m)
			if scout_pos.distance_to(get_global_mouse_position())<=36.0:
				outpost_banner.toggle_pinned()

func _v4_escort_plan(battle:Dictionary)->Dictionary:
	var cfg:Dictionary=battle.get("mechanics",{}).get("escort",{})
	if cfg.get("schedule_mode","")!="seven_waves_four_segments" or not cfg.has("wave_plan"):return {}
	var rows:Array=cfg.wave_plan
	if battle.wave<0 or battle.wave>=rows.size():return {}
	return rows[battle.wave]

func refresh_phase_tag(battle:Dictionary)->void:
	super.refresh_phase_tag(battle)
	if not m32_active() or battle.get("goal",{}).get("kind","")!="escort":return
	var cfg:Dictionary=battle.get("mechanics",{}).get("escort",{})
	if cfg.get("schedule_mode","")!="seven_waves_four_segments" or not cfg.has("wave_plan"):return
	var plan:=_v4_escort_plan(battle)
	if plan.is_empty():return
	var stops:Array=cfg.stops
	var sidx:int=int(plan.station_index)
	var mode:String=str(plan.mode)
	var m11:bool=app.model.has_method("m11_active") and bool(app.model.m11_active())
	var wn:int=int(battle.wave)+1 if m11 else mini(int(battle.wave)+1,7)
	var stop_name:String=str(stops[sidx].name) if sidx<stops.size() else ""
	var lane:int=int(cfg.lane)
	var target_dist:float=app.model.path_length(lane)*float(plan.to_progress)
	var target_pt:Vector2=app.model.enemy_position({"lane":lane,"distance":target_dist})
	var cover:=0
	for g:Dictionary in battle.guardians:
		if int(g.get("hp",0))<=0 or str(g.actor) in ["healer","bell"]:continue
		if target_pt.distance_to(app.model.pad_position(g.pad))<=float(app.model.guardian_stats(g).radius):cover+=1
	var status_line:String
	var detail_line:String
	if battle.goal.cart.arrived:
		status_line="第 %d/7 波 · 运菜车已入仓"%wn
		detail_line="目标 · 清理剩余来客即可通关"
	elif mode=="hold":
		var next_name:String=str(stops[sidx+1].name) if sidx+1<stops.size() else "终仓"
		status_line="第 %d/7 波 · 驻守第 %d 站"%[wn,sidx+1]
		detail_line="本站停靠守卫 · 第 %d 波启程驶向第 %d 站（%s）"%[wn+1,sidx+2,next_name]
	else:
		status_line="第 %d/7 波 · 驶向第 %d 站"%[wn,sidx+1]
		detail_line=("本波冲刺入仓卸货 · 终仓也要守" if sidx==stops.size()-1 else "进站停靠 · %s（下波就地驻守补给）"%stop_name)
	var current_plan:=[]
	if m11:
		current_plan=preload("res://scripts/garden_guard/m13/generated/core/m11_copy.gd").escort_lines(battle,plan,stops,cfg,battle.goal.cart.arrived)
		status_line=current_plan[0]
		detail_line=current_plan[1]
	if is_instance_valid(objective_hud) and objective_hud.visible:
		if objective_hud.status!=status_line or objective_hud.detail!=detail_line:
			objective_hud.status=status_line
			objective_hud.detail=detail_line
			objective_hud.queue_redraw()
	if is_instance_valid(phase_goal) and battle.phase in ["prep","battle"]:
		if mode=="hold":
			phase_goal.text="驻守第%d/4站 · %d位守卫覆盖"%[sidx+1,cover]
		else:
			phase_goal.text="驶向第%d/4站 · %d位守卫覆盖"%[sidx+1,cover]
		if m11:
			phase_goal.tooltip_text="%s\n%s\n%s"%[status_line,detail_line,current_plan[2]]
			phase_goal.accessibility_description=phase_goal.tooltip_text
			return
		phase_goal.tooltip_text="%s\n%s\n4段7波护送：第1/3/5/7波行进，第2/4/6波驻守补给。"%[status_line,detail_line]

func draw_escort_road_marks()->void:
	if m32_active() and is_instance_valid(escort_road_mark_layer):
		var b:Dictionary=app.model.state.battle
		var cfg:Dictionary=b.get("mechanics",{}).get("escort",{})
		if cfg.get("schedule_mode","")=="seven_waves_four_segments" and b.phase=="prep" and not b.goal.cart.arrived:
			var rows:Array=cfg.get("wave_plan",[])
			var preview_plan:Dictionary={}
			if b.wave<rows.size():
				preview_plan=rows[b.wave]
				if str(preview_plan.get("mode",""))=="hold" and b.wave+1<rows.size():
					preview_plan=rows[b.wave+1]
			if not preview_plan.is_empty():
				var lane:int=int(cfg.lane)
				var total:float=app.model.path_length(lane)
				var d0:float=float(preview_plan.from_progress)*total
				var d1:float=float(preview_plan.to_progress)*total
				var step:=24.0
				var cur:=d0
				var col:=Color("f4c45c",0.68) if str(rows[b.wave].get("mode",""))=="drive" else Color("a9d88b",0.58)
				while cur<d1-10.0:
					var p0:Vector2=app.model.enemy_position({"lane":lane,"distance":cur})
					var p1:Vector2=app.model.enemy_position({"lane":lane,"distance":minf(d1,cur+12.0)})
					escort_road_mark_layer.draw_line(p0,p1,col,4.0,true)
					cur+=step
	super.draw_escort_road_marks()


# Opt-in short native-frame diagnostic. No clock read unless explicitly profiling.
func _process(delta:float)->void:
	var started:=M32Perf.clock()
	super._process(delta)
	if m32_active() and is_instance_valid(phase_title):_sync_hints(get_global_mouse_position())
	M32Perf.count("q_view_process",started)

var hint_icon:Panel
func _sync_hints(pointer:Vector2)->void:
	var b:Dictionary=app.model.state.battle
	var tag:Control=phase_title.get_parent()
	if not is_instance_valid(hint_icon):
		hint_icon=Panel.new()
		hint_icon.name="TrialObjectiveHint"
		hint_icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		hint_icon.size=Vector2(32,32)
		hint_icon.add_theme_stylebox_override("panel",Kit.paper(Color("fff7e5"),Color("ba9369"),16,1,2))
		hint_icon.z_index=101
		add_child(hint_icon)
		var glyph:=phase_icon.duplicate() as TextureRect
		glyph.position=Vector2(7,7)
		glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
		hint_icon.add_child(glyph)
	hint_icon.position=tag.position+Vector2(tag.size.x-32,4)
	var active_phase:bool=b.get("phase","") in ["prep","battle"]
	var initial:bool=b.get("phase","")=="prep" and b.get("wave",0)==0
	var hover:bool=hint_icon.get_global_rect().has_point(pointer) and not app.modal_open
	var expanded:bool=initial or hover or not active_phase
	tag.z_index=100
	tag.visible=expanded
	hint_icon.visible=not expanded
	if hint_icon.visible:hint_icon.get_child(0).texture=phase_icon.texture
	if is_instance_valid(objective_hud):
		objective_hud.z_index=100
		var v4_esc:bool=b.get("mechanics",{}).get("escort",{}).get("schedule_mode","")=="seven_waves_four_segments"
		var show_esc:bool=(expanded or (v4_esc and b.get("phase","")=="prep")) and not app.modal_open and not app.small_mode()
		objective_hud.visible=show_esc and b.get("goal",{}).get("kind","")=="escort"
	if is_instance_valid(raid_overlay) and raid_overlay.visible:
		raid_overlay.paper.z_index=100
		raid_overlay.paper.visible=(expanded or raid_overlay.north.visible or raid_overlay.direction!="") and not app.modal_open and not app.wave_outro_active()
		raid_overlay.self_modulate.a=0.0 if b.phase=="battle" else 1.0
		for i in raid_overlay.badges.size():
			var badge:Label=raid_overlay.badges[i]
			badge.visible=b.phase=="prep"
			if i<raid_overlay.centers.size():
				badge.position=raid_overlay.centers[i]+Vector2(-38,37)

# The measured pressure probe reads these opt-in buckets, all zero-cost clocks
# outside the explicit isolated profiler. Inclusive refresh/view totals overlap.
func refresh()->void:
	var at:=M32Perf.clock()
	super.refresh()
	M32Perf.count("q_refresh",at)

func refresh_sluice_river()->void:
	var at:=M32Perf.clock()
	super.refresh_sluice_river()
	M32Perf.count("q_river_present",at)

func draw_chestnut_cues()->void:
	var at:=M32Perf.clock()
	super.draw_chestnut_cues()
	M32Perf.count("q_chestnut_draw",at)

func draw_entry_cues()->void:
	var at:=M32Perf.clock()
	super.draw_entry_cues()
	M32Perf.count("q_entry_cues_draw",at)

func draw_mechanism_cues()->void:
	var at:=M32Perf.clock()
	super.draw_mechanism_cues()
	M32Perf.count("q_mechanism_draw",at)

func draw_ground_arrows()->void:
	var started:=M32Perf.clock()
	super.draw_ground_arrows()
	M32Perf.count("q_ground_draw",started)

# Only Q trial actors receive these metadata. Retain original actor/foot/hat
# transforms and animation poses; M2 composes one scaling factor per instance.
func sync_guard_animation(view:Actor,entity:Dictionary,battle:Dictionary,first_frame:bool)->void:
	if v5_visual and m32_active():
		if v5_guard_profile.is_empty():
			v5_guard_profile=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m45_v5_guard_scale.json"))
		var paid:Dictionary=app.model.trained.get(entity.id,{})
		var tier:=clampi(int(paid.get("tier",0 if paid.is_empty() else 1)),0,2)
		if not view.has_meta(&"m45_v5_tier") or int(view.get_meta(&"m45_v5_tier"))!=tier:
			var original:float=float(view.get_meta(&"m45_v5_native",view.sprite_factor))
			var base:float=original*float(v5_guard_profile.actors[entity.actor].ratio)
			var stage:float=float(v5_guard_profile.tier_scale[tier])
			# Combat art only. Never change the foot cell, range, blocking or UI metrics.
			if tier==0 and entity.actor=="bigmouth" and app.model.has_method("m12_active") and app.model.m12_active() and preload("res://scripts/garden_guard/m16r_corgi_impact.gd").active():
				stage*=preload("res://scripts/garden_guard/m16r_corgi_impact.gd").E0_BATTLE_SCALE
			view.set_meta(&"m45_v5_native",original)
			view.set_meta(&"m45_v5_rest",base)
			view.set_meta(&"m45_v5_stage",stage)
			view.set_meta(&"m45_v5_tier",tier)
			var fitted:float=float(m2_separation.actors.get(int(entity.id),{}).get("fit",1.0))
			view.sprite_factor=base*stage*fitted
			m2_separation.invalidate()
	super.sync_guard_animation(view,entity,battle,first_frame)

# Text only: an unplaced recruit has its selected shared base route, but has
# neither paid instance evolution nor a highland tile. Do not preview another
# unit's tier/height bonuses; preserve V4 and every disabled preview.
func _sync_guard_card(card:RecruitButton,definition:Dictionary,permissions:Array)->void:
	super._sync_guard_card(card,definition,permissions)
	if not v5_visual or card.disabled or not m32_active():return
	var m=app.model
	var actor:String=str(card.actor_id)
	var preview_unit:Dictionary={"id":-1,"actor":actor,"pad":-999}
	var stats:Dictionary=m.guardian_stats(preview_unit)
	var title:String=str(m.lookup(m.data.guardians,actor).name)
	var target_kind:="友方范围" if actor in ["bell","healer"] else "范围"
	var txt:="%s\n%d粮 · %s\n%s\n普通地%s %d"%[title,definition.cost,GUARD_OUTPUT_TYPES[actor],guard_combat_description(actor,stats),target_kind,stats.radius]
	if m.chosen_routes.has(actor):
		txt+="\n4粮进化："+m.v5_evolution_quote_line(preview_unit,0)
	card.tooltip_text=txt
	card.accessibility_description=txt
