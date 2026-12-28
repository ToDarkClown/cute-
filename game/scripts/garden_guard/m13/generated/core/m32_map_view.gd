extends "res://scripts/garden_guard/m13/generated/core/m3_map_view.gd"
## Generated M13 runtime projection; source of truth: tests/m32_map_view.gd
## Isolated second-batch scene; inherits M3 mouse/focus/placement unchanged.
const M32Scene=preload("res://scripts/garden_guard/m13/generated/core/m32_region_scene.gd")
const Terminal=preload("res://scripts/garden_guard/m13/generated/core/m32_terminal_art.gd")
const DoorFit=preload("res://scripts/garden_guard/m13/generated/core/m32_door_fit.gd")
const DirectionArt=preload("res://scripts/garden_guard/m13/generated/core/m32_directional_homes.gd")
var m32_terminal_cache:Dictionary={}
var m32_terminal_key:=""
var m32_dual_stamp:=""
var m32_under
var m32_host_accents:=0
var weather_battle:Dictionary={}
var last_weather:int=-1
var local_weather:=RandomNumberGenerator.new()
var low_signature:=""
var m32_home:Dictionary={}
# Only the isolated P-map view defaults to V2 visual assets. S3 can exercise
# the same paint at the same real roster exclusively from the benchmark CLI.
var m3c_disable := "--no-m3c-art" in OS.get_cmdline_user_args()
var m3c_bench := "--m3c-bench" in OS.get_cmdline_user_args() and "--probe" in OS.get_cmdline_user_args()
func m3c_enabled()->bool:
	if m3c_disable or not is_instance_valid(app) or app.model==null:return false
	if m3c_bench and str(app.model.m3_sample)=="S3":return true
	return app.model.get("m32_scenery")=="B2" and str(app.model.m3_sample).begins_with("P")
func m3c_region()->String:
	return str(M32Scene.SEASONS[clampi(int(app.model.m1_layout().get("zone",3)),1,6)])

var m3c_field_script
func build_battlefield()->void:
	super.build_battlefield()
	if not m3c_enabled() or not is_instance_valid(board):return
	m3c_field_script=load("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")
	if m3c_field_script!=null:m3c_field_script.install(self)
	if not tree_exiting.is_connected(_m3c_release_art):tree_exiting.connect(_m3c_release_art)

func _m3c_release_art()->void:
	if "--probe" in OS.get_cmdline_user_args():
		set_meta("m3c_last_loaded",preload("res://scripts/garden_guard/m13/generated/core/m3c_art.gd").loaded_ids())
	preload("res://scripts/garden_guard/m13/generated/core/m3c_art.gd").release()



const ForestYardRoad=preload("res://scripts/garden_guard/m13/generated/core/m32_home_road_finish.gd")
func create_route_surface()->Node2D:
	if m1_on() and ForestYardRoad.applies(app.model.m1_layout()):
		var surface:=ForestYardRoad.new()
		surface.m3_layout=app.model.m1_layout()
		return surface
	return super.create_route_surface()

func m32_special_kind(kind:String,legacy:String)->bool:
	if not m32_active():return false
	if app.model.m3_sample==legacy:return true
	return str(app.model.m1_layout().get("special",{}).get("kind",""))==kind

func m32_active()->bool:
	return m1_on() and str(app.model.m3_sample).begins_with("P")

func m32_snow_tier(b:Dictionary)->int:
	if not is_same(weather_battle,b):
		weather_battle=b
		# Dedicated presentation RNG; never advance the battle RNG.
		if last_weather<0:
			local_weather.randomize();last_weather=local_weather.randi_range(0,2)
		else:last_weather=(last_weather+1+local_weather.randi_range(0,1))%3
	return last_weather

func clear_decor()->void:
	if is_instance_valid(m32_under):
		if m32_under.get_parent()!=null:m32_under.get_parent().remove_child(m32_under)
		m32_under.queue_free();m32_under=null
	m32_host_accents=0
	super.clear_decor()

func build_scene_decor()->void:
	if not m32_active():super.build_scene_decor();return
	low_signature=""
	M32Scene.paint(self,app.model.m1_layout())

func sync_scene()->void:
	if not m32_active():super.sync_scene();return
	M32Scene.sync(self,app.model.m1_layout())

func active_granary_spec()->Dictionary:
	if not m32_active():return super.active_granary_spec()
	var region:String=app.model.m1_layout().region
	if app.model.m1_layout().get("scenery","")=="B2":return DirectionArt.spec_for(region,app.model.state.profile)
	if m32_home.get("region_id","")!=region:m32_home=LandmarkHomes.default_skin(region)
	return m32_home

func granary_paint_layout(spec:Dictionary,entry:Vector2)->Dictionary:
	if not m32_active():return super.granary_paint_layout(spec,entry)
	var lay:Dictionary=app.model.m1_layout()
	var key:String=str(lay.sample)+"|"+str(lay.revision)+"|"+str(spec.get("battle_alias",""))
	if key!=m32_terminal_key or m32_terminal_cache.is_empty():
		m32_terminal_key=key
		var tex:Texture2D=app.art.texture(str(spec.get("battle_alias","")))
		if tex!=null:
			if app.model.state.battle.get("goal",{}).get("kind","")=="dual":m32_terminal_cache=Terminal.geometry(lay,0,spec,tex)
			elif lay.scenery=="B2":
				m32_terminal_cache=DirectionArt.fit(lay,0,spec)
				# A missing installation is an error, not permission to stretch the
				# old door. Leave the unmodified official original as a safe fallback.
				if m32_terminal_cache.is_empty():
					push_error("Missing four-facing warehouse: "+str(spec.skin_id))
					m32_terminal_cache=LandmarkHomes.layout_rect(spec,entry)
			else:m32_terminal_cache=DoorFit.fit(lay,0,spec,tex)
	if not m32_terminal_cache.is_empty():return m32_terminal_cache
	return super.granary_paint_layout(spec,entry)

func granary_plate_position(visible_home:Rect2)->Vector2:
	if not m32_active():return super.granary_plate_position(visible_home)
	# Keep the status over the roof and avoid covering a neighboring treasure's
	# gold leaf. The width is that of the actual warehouse plate (118 board px).
	if m32_terminal_cache.get("body",Rect2())==visible_home and m32_terminal_cache.has("hp_center"):
		return MAP_ORIGIN+Vector2(m32_terminal_cache.hp_center)
	var base:=Terminal.health(visible_home)
	var best:=base;var cost_best:=INF
	var layout:Dictionary=app.model.m1_layout()
	for rise:float in [0.,7.,14.,22.]:
		for dx:float in [0.,-10.,10.,-20.,20.]:
			var p:=Vector2(clampf(base.x+dx,61.,899.),clampf(base.y-rise,18.,521.))
			var rect:=Rect2(p-Vector2(60,19),Vector2(120,38))
			var cost:float=rise*.6+absf(dx)
			for k:int in preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_footprint.gd").treasure_cells(layout):
				var c:=Terminal.point(Vector2i(k%15,floori(k/15.0)))
				var chest:=Rect2(c-Vector2(24,32),Vector2(52,58))
				if rect.intersects(chest):
					var overlap:=rect.intersection(chest)
					cost+=100.+overlap.get_area()
			if cost<cost_best:cost_best=cost;best=p
	if m32_terminal_cache.get("body",Rect2())==visible_home:m32_terminal_cache["hp_center"]=best
	return MAP_ORIGIN+best

func m1_warehouse_plate_center()->Vector2:
	if not m32_active():return super.m1_warehouse_plate_center()
	return granary_plate_position(active_granary_layout().visible_rect)

func _granary_anchor()->Vector2:
	if not m32_active():return super._granary_anchor()
	return active_granary_layout().get("door",_granary_entry())

func m32_basket_body(lane:int)->Dictionary:
	var lay:Dictionary=app.model.m1_layout()
	var d:=Terminal.directions(lay,lane)
	var id:String=app.cosmetic_visuals.scene_equipped(app.model.state.profile,"scene_basket")
	var tex:Texture2D=app.art.texture(BasketTerminal.base_alias(false,not id.is_empty()))
	var wh:=Vector2(56,45) if tex==null else Vector2(56.,56.*tex.get_height()/maxf(1.,tex.get_width()))
	var toward:=Vector2(d.contact);var end:=Terminal.point(d.end_cell)
	# The sprite is upright in both lanes: the north basket's front foot and
	# the south basket's back rim each overlap the last actual lane cell.
	# Both silhouettes enclose the true arrival, not a spot beyond the road.
	var xstep:=Vector2(d.approach)*3.0
	var foot_y:=3.0 if toward.y>0 else minf(wh.y*.67,28.0)
	var r:=Rect2(end+xstep+Vector2(-wh.x*.5,foot_y-wh.y),wh)
	var touch:=end
	d.merge({"id":lane,"body":r,"foot":Vector2(r.get_center().x,r.end.y),"door":touch,"mirrored":false,"bar":Terminal.health(r)})
	return d

func m32_basket_frame(lane:int)->Rect2:
	return m32_basket_body(lane).body

func basket_warning_plate(lane:int,entry:Vector2)->Vector2:
	if not m32_active():return super.basket_warning_plate(lane,entry)
	return m32_basket_body(lane).bar

func basket_focus(lane:int)->Vector2:
	if not m32_active():return super.basket_focus(lane)
	return board.position+m32_basket_frame(lane).get_center()

func draw_basket_target(origin:Vector2,entry:Vector2,lane:int,hp:int)->void:
	if not m32_active():super.draw_basket_target(origin,entry,lane,hp);return
	var r:=m32_basket_frame(lane);var absfoot:=origin+Vector2(r.get_center().x,r.end.y)
	var id:String=app.cosmetic_visuals.scene_equipped(app.model.state.profile,"scene_basket")
	var base:Texture2D=app.art.texture(BasketTerminal.base_alias(false,not id.is_empty()))
	var key:="basket_%d"%lane
	if base!=null:
		var dest:=Vector2(r.size.x,r.size.x*base.get_height()/base.get_width())
		var box:=Rect2(absfoot-Vector2(dest.x*.5,dest.y),dest)
		var shape:=scenery_feedback.flat_scale(key)
		box=SceneryBounce.anchored_rect(box,absfoot,shape)
		draw_texture_rect(base,box,false,BasketTerminal.basket_tint(hp<=2))
		scenery_feedback.register_flat(key,base,Rect2(box.position-origin,box.size))
		if not id.is_empty():
			var tex:Texture2D=app.cosmetic_visuals.scene_texture("scene_basket",id,"damaged" if hp<=2 else "default")
			if tex!=null:
				var seat:=Rect2(absfoot-Vector2(21,50),Vector2(42,38))
				draw_texture_rect(tex,seat,false,app.cosmetic_visuals.scene_tint(id,hp<=2))
				scenery_feedback.register_flat(key,tex,Rect2(seat.position-origin,seat.size))
	var b:Dictionary=app.model.state.battle
	var stamp:=str([b.goal.hp,b.shield,app.modal_open,app.small_mode(),app.model.state.settings.large_text])
	if stamp!=m32_dual_stamp and is_instance_valid(m3_goal_ink):
		m32_dual_stamp=stamp;m3_goal_ink.queue_redraw()

# Project shared inlet lanes for badges/hooves only. Keep timing and enemy lane IDs intact.
func m32_port_display(lay:Dictionary,lit:PackedInt32Array,ticks:Dictionary)->Dictionary:
	var meta:Array=[];var by_cell:Dictionary={};var visible_ports:=PackedInt32Array()
	var soon:Dictionary={}
	for i in lay.lane_meta.size():
		var lane:Dictionary=lay.lane_meta[i];var cell:Vector2i=lane.start_cell
		if not by_cell.has(cell):by_cell[cell]=meta.size();meta.append(lane)
		var port:int=by_cell[cell]
		if i in lit and port not in visible_ports:visible_ports.append(port)
		if ticks.has(i):soon[port]=mini(int(soon.get(port,100000)),int(ticks[i]))
	return {"meta":meta,"lit":visible_ports,"next":soon}

func throw_lane_name(lane:int)->String:
	if m32_special_kind("sluice","P06") and lane in [0,1,2,3]:
		return "西侧上口" if lane%2==0 else "西侧下口"
	return super.throw_lane_name(lane)

func m3_paint_static_marks()->void:
	if not m32_active():super.m3_paint_static_marks();return
	# Paint entry badges only. Nothing extends the road after its true end.
	var gates:Dictionary=app.model.m1_layout().duplicate()
	gates.goal_cells=[]
	M3Ink.paint_entrances(m3_base_marks,self,gates,entry_lanes,0.0,true)

func m3_draw_warehouse_hud()->void:
	if not m32_active():super.m3_draw_warehouse_hud();return
	if app.modal_open or app.small_mode() or not is_visible_in_tree():return
	var b:Dictionary=app.model.state.battle
	if b.goal.kind=="dual":
		for i in b.goal.hp.size():
			draw_goal_health(MAP_ORIGIN+basket_warning_plate(i,Vector2.ZERO),b.goal.hp[i],6,i,m3_goal_ink)
	else:super.m3_draw_warehouse_hud()

func m32_escort_readout()->Dictionary:
	var m=app.model;var b:Dictionary=m.state.battle
	var cfg:Dictionary=b.get("mechanics",{}).get("escort",{})
	if cfg.is_empty() or b.wave>=m.level().waves.size():return {}
	var cart:Dictionary=b.goal.get("cart",{})
	var stops:Array=cfg.stops;var i:=int(cart.get("stop_index",0))
	if i>=stops.size() or cart.get("arrived",false):return {}
	var lane:=int(cfg.lane)
	var dist:float=m.path_length(lane)*float(stops[i].progress)
	var p:Vector2=m.enemy_position({"lane":lane,"distance":dist})
	var coverage:=0
	for g:Dictionary in b.guardians:
		if int(g.get("hp",0))<=0 or str(g.actor) in ["healer","bell"]:continue
		if p.distance_to(m.pad_position(g.pad))<=float(m.guardian_stats(g).radius):coverage+=1
	var ambush:=0;var earliest:=-1
	for row:Dictionary in m.level().waves[b.wave].spawns:
		if not row.has("ambush_progress"):continue
		if b.phase=="battle" and int(row.at_tick)<int(b.tick):continue
		ambush+=1
		if earliest<0 or int(row.at_tick)<earliest:earliest=int(row.at_tick)
	return {"stop":i+1,"total":stops.size(),"point":p,"cover":coverage,"ambush":ambush,"earliest":earliest}

func refresh_phase_tag(battle:Dictionary)->void:
	super.refresh_phase_tag(battle)
	if not m32_special_kind("escort","P11") or battle.phase not in ["prep","battle"] or not is_instance_valid(phase_goal):return
	var r:=m32_escort_readout()
	if r.is_empty():return
	phase_goal.text="下一站 %d/%d · %d 名守卫覆盖"%[r.stop,r.total,r.cover]
	var intro:="全程无须换位，可提前布防。"
	var threat:="本波无待发伏击" if int(r.ambush)==0 else "待发伏击 %d 只，首只约 %.1f 秒后"%( [r.ambush,maxf(0.0,(int(r.earliest)-(int(battle.tick) if battle.phase=="battle" else 0))*0.05)] )
	phase_goal.tooltip_text="%s\n%s。覆盖按当前存活守卫实际射程与下一站点核对。"%[intro,threat]

func repair_badge_origin(point:Vector2,which:int)->Vector2:
	if m32_active() and which>=0 and app.model.state.battle.goal.kind=="dual":return Vector2(basket_warning_plate(which,point).x,clampf(basket_warning_plate(which,point).y-29.,9.,524.))
	return super.repair_badge_origin(point,which)

func fit_automatic_sluice_hud(battle:Dictionary)->void:
	super.fit_automatic_sluice_hud(battle)
	# The original limited-pad HUD scores every free grass foot as a future
	# actor. On P06 it incorrectly parks the phase card across the mill roof.
	# The fixed upper-right sky slot is clear of the dam and warehouse HP.
	if m32_special_kind("sluice","P06") and is_instance_valid(phase_title):
		phase_title.get_parent().position=SCENE_TAG_RECT.position
		if is_instance_valid(sluice_status):
			var strip:Control=sluice_status.get_parent()
			strip.position.y=SCENE_TAG_RECT.position.y

func draw_sluice_plaque()->void:
	if not m32_active():super.draw_sluice_plaque();return
	var b:Dictionary=app.model.state.battle
	if (b.has("sluice_lane") or b.has("sluice_auto")) and is_instance_valid(m3_goal_ink):
		# Ask the single world-anchored overlay for a refresh, never draw a second HP plate.
		draw_goal_health(m1_warehouse_plate_center(),b.hp,10)

func m32_refresh_low()->void:
	var editing:bool=not selected.is_empty() and selected_guard_id<0
	var occupied:Array=[]
	for g:Dictionary in app.model.state.battle.guardians:occupied.append(int(g.pad))
	var sig:=str([editing,m1_hover if editing else -1,occupied])
	if sig==low_signature:return
	low_signature=sig
	for n:Sprite2D in vista_ground_nodes:
		var r:Rect2=n.get_meta("board_rect",Rect2())
		var fade:=false
		for pad:int in occupied:
			if r.grow(10).has_point(app.model.pad_position(pad)):fade=true;break
		if editing and m1_hover>=0:
			var p:=Vector2(60+56*(m1_hover%15),88+56*floori(m1_hover/15.0))
			if r.grow(15).has_point(p):fade=true
		n.self_modulate.a=.34 if fade else 1.0

func m1_set_hover(cell:int)->void:
	var old:=m1_hover
	super.m1_set_hover(cell)
	if m32_active() and cell!=old and not selected.is_empty():m32_refresh_low()

func refresh()->void:
	super.refresh()
	if m32_active() and is_instance_valid(board):m32_refresh_low()
	if m3c_field_script!=null and is_instance_valid(board):m3c_field_script.sync(self)

func m32_terminal_probe()->Dictionary:
	var lay:Dictionary=app.model.m1_layout();var b:Dictionary=app.model.state.battle
	var targets:Array=[]
	for i in lay.goal_cells.size():
		var d:Dictionary
		if b.goal.kind=="dual":d=m32_basket_body(i)
		else:
			d=active_granary_layout().duplicate()
			d.erase("tex");d["bar"]=m1_warehouse_plate_center()-MAP_ORIGIN
		d["hp"]=int(b.goal.hp[i]) if b.goal.kind=="dual" else int(b.hp)
		d["max_hp"]=6 if b.goal.kind=="dual" else 10
		targets.append(d)
	var e:={"active":b.goal.kind=="escort"}
	if e.active:
		e["moving_hp"]=int(b.goal.get("cart",{}).get("hp",0))
		if is_instance_valid(escort_cart):e["position"]=escort_cart.position;e["bar"]=escort_cart.position+Vector2(0,escort_cart._badge_y())
	return {"sample":lay.sample,"scenery":lay.get("scenery","B1"),"ladder":false,"targets":targets,"escort":e,"cap_mesh":route_surface.m3_cap_mesh_audit()}

func m32_atmosphere_probe()->Dictionary:
	var lay:Dictionary=app.model.m1_layout()
	var row:={"sample":str(lay.sample),"region":str(lay.region),"visual_id":str(route_surface.visual_theme_id),
		"mode":str(atmosphere_pilot.mode),"home":str(active_granary_spec().get("battle_alias","")),
		"paused":app.paused,"reduce_motion":app.model.state.settings.reduced_motion,
		"clock":atmosphere_pilot.clock,"torches":Array(atmosphere_pilot.torches),
		"torch_atlas":atmosphere_pilot.torch_atlas!=null,"petals":atmosphere_pilot.petals.size(),
		"insects":atmosphere_pilot.insect_debug(),"stars":0,"pines":0,"squirrels":0,
		"snow":atmosphere_snow.visible,"winter_tier":atmosphere_snow_tier}
	if is_instance_valid(app.audio) and app.audio.main_story_music!=null and app.audio.main_story_music.stream!=null:
		row["music"]=app.audio.main_story_music.stream.resource_path
	if is_instance_valid(snowbank):
		for obj:Dictionary in lay.props:
			row.stars+=int(obj.alias==snowbank.FIR);row.pines+=int(obj.alias==snowbank.PINE)
		row.squirrels=snowbank.animals.size();row["squirrel_anchors"]=snowbank.anchors.duplicate()
		row["squirrel_routes"]=snowbank.paths.duplicate(true);row["squirrel_active"]=snowbank.active
		row["squirrel_bounces"]=snowbank.bounces;row["snowflakes"]=str(atmosphere_snow.debug_counts())
		row["squirrel_status"]=snowbank.last_status;row["squirrel_clock"]=snowbank.clock_s
		var positions:Array=[]
		for a in snowbank.animals:positions.append([a.here,a.destination,a.feet,a.elapsed,a.sprite.visible,a.landings])
		row["squirrel_positions"]=positions
	if atmosphere_ancient.visible:row["fog"]=atmosphere_ancient.debug_snapshot()
	if atmosphere_summer_life.visible:
		row["summer_life"]=atmosphere_summer_life.debug_snapshot();row["summer_wind"]=summer_breeze.debug_snapshot()
	if atmosphere_autumn.visible:row["autumn"]=atmosphere_autumn.debug_snapshot()
	row["scenery"]=lay.get("scenery","B1");row["groups"]=int(lay.get("scenery_groups",0))
	row["host_accents"]=m32_host_accents
	if is_instance_valid(m32_under):
		row["rim_parts"]=m32_under.rim.size();row["rim_rejected"]=m32_under.blocked_edges
		row["underpainting_shadows"]=m32_under.shadows.size();row["ground_tufts"]=m32_under.ground.size()
	if lay.sample=="P06" or lay.get("special",{}).get("kind","")=="sluice":
		var ports:=m32_port_display(lay,entry_lanes,m3_next_ticks)
		row["gate_count"]=ports.meta.size();row["gate_lanes"]=ports.lit;row["gate_next"]=ports.next
	if app.model.state.battle.goal.kind=="dual":
		row["basket_centers"]=[m32_basket_frame(0).get_center(),m32_basket_frame(1).get_center()]
	return row
