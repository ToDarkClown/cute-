extends "res://scripts/garden_guard/m13/generated/core/m1_g134_view.gd"
## Generated M13 runtime projection; source of truth: tests/m3_map_view.gd
const M32Perf=preload("res://tests/m32_perf_clock.gd")
## Trial-only controller. M1 input and M2 foot selection/occlusion stay live.
const M3Terminal=preload("res://scripts/garden_guard/m13/generated/core/m32_terminal_art.gd")
var m3_home_geometry:Dictionary={}
var m3_home_key:=""
const M3Road=preload("res://scripts/garden_guard/m13/generated/core/m3_road_surface.gd")
const M3Ink=preload("res://scripts/garden_guard/m13/generated/core/m3_scout_ink.gd")
const M3Picker=preload("res://scripts/garden_guard/m13/generated/core/m3_map_picker.gd")
const MODES=["scene","paths","occupancy","range"]
const MODE_NAMES=["实景","路线","占格","射程"]
var m3_ink:Node2D
var m3_goal_ink:Node2D
var m3_base_marks:Node2D
var m3_last_mask:=-1
var m3_level_stamp:=""
var m3_bar_stamp:=Vector4.INF
var m3_bar_flags:=-1
var m3_switch:Button
var preview_mode:="scene"
var preview_lane:=-1
var preview_cell:=-1
var m3_range_actor:="longneck"
# Range inspection is presentation state, deliberately separate from recruit/move input.
var m3_inspect_id:=-1
var m3_inspect_center:=Vector2.ZERO
var m3_inspect_radius:=0.0
var m3_inspect_battle:Dictionary={}
var m3_inspect_guard:Dictionary={}
var m3_queue:Array=[]
var m3_next_ticks:Dictionary={}
var m3_cue_sig:=Vector3i(-1,-1,-1)

func setup(controller:Node)->void:
	super.setup(controller)
	if m1_on():app.campaign_view=M3Picker.new(app)

func create_route_surface()->Node2D:
	if not m1_on():return super.create_route_surface()
	if str(app.model.m3_sample).to_upper()=="S0":return JoinedRoad.new()
	var surface:=M3Road.new()
	surface.m3_layout=app.model.m1_layout()
	return surface

func build_battlefield()->void:
	super.build_battlefield()
	if not m1_on():return
	m3_last_mask=-1;m3_level_stamp="";m3_bar_stamp=Vector4.INF;m3_bar_flags=-1
	m3_base_marks=Node2D.new();m3_base_marks.name="M3StaticEntryMarks"
	board.add_child(m3_base_marks);board.move_child(m3_base_marks,road_arrow_layer.get_index())
	m3_base_marks.draw.connect(m3_paint_static_marks)
	m3_ink=M3Ink.new()
	m3_ink.name="M3ScoutOverlay";m3_ink.view=self
	board.add_child(m3_ink)
	board.move_child(m3_ink,actor_layer.get_index())
	m3_switch=Button.new()
	m3_switch.name="M3PreviewSwitch";m3_switch.focus_mode=Control.FOCUS_NONE
	m3_switch.position=Vector2(8,510);m3_switch.size=Vector2(130,26)
	m3_switch.add_theme_font_size_override("font_size",13)
	m3_switch.add_theme_stylebox_override("normal",Kit.paper(Color("fff4d8"),Color("af9868"),10,1))
	m3_switch.add_theme_color_override("font_color",Color("55492e"))
	m3_switch.tooltip_text="依次查看路线、地块、射程；再次点击回到实景。查看时不会布兵或花粮。"
	m3_switch.pressed.connect(func():m3_preview(MODES[(MODES.find(preview_mode)+1)%MODES.size()]))
	board.add_child(m3_switch)
	m3_goal_ink=Node2D.new()
	m3_goal_ink.name="M3WarehouseHUD"
	# A tall, fully legal back-row guardian can reach the sky strip. The
	# status plate is HUD, not a decoration behind the head/hat.
	m3_goal_ink.z_index=150
	add_child(m3_goal_ink);m3_goal_ink.draw.connect(m3_draw_warehouse_hud)
	m3_preview("scene")

func m3_preview(mode:String,lane:int=-1,cell:int=-1,actor:String="")->void:
	m3_clear_inspect()
	preview_mode=mode if mode in MODES else "scene"
	preview_lane=lane;preview_cell=cell
	if not actor.is_empty() and actor in app.model.guardian_ids_by_food():m3_range_actor=actor
	if preview_mode!="scene" and not selected.is_empty():
		if selected in app.model.guardian_ids_by_food():m3_range_actor=selected
		cancel_drag()
	if is_instance_valid(m3_switch):m3_switch.text="地图 · "+str(MODE_NAMES[MODES.find(preview_mode)])
	if is_instance_valid(m3_ink):m3_ink.queue_redraw()

func m3_clear_inspect()->void:
	if m3_inspect_id<0:return
	m3_inspect_id=-1;m3_inspect_center=Vector2.ZERO;m3_inspect_radius=0.0
	m3_inspect_battle={};m3_inspect_guard={}
	if is_instance_valid(m3_ink):m3_ink.queue_redraw()

func m3_inspect_live(g:Dictionary)->void:
	m3_inspect_id=int(g.id);m3_inspect_guard=g;m3_inspect_battle=app.model.state.battle
	m3_update_inspect()
	if is_instance_valid(m3_ink):m3_ink.queue_redraw()

func m3_update_inspect()->void:
	if m3_inspect_id<0:return
	var m=app.model;var b:Dictionary=m.state.battle
	if not is_same(m3_inspect_battle,b) or b.get("phase","") not in ["prep","battle"] or preview_mode!="scene" or not selected.is_empty() or not app.aim_tool.is_empty() or app.modal_open or app.small_mode() or not is_visible_in_tree() or (is_instance_valid(guard_tip) and guard_tip.visible):
		m3_clear_inspect();return
	var g:Dictionary=m3_inspect_guard
	if int(g.get("hp",0))<=0 or not is_same(g,m.unit(m3_inspect_id)):
		m3_clear_inspect();return
	var foot:Vector2=m.pad_position(g.pad)
	var reach:float=float(m.guardian_stats(g).radius)
	if foot!=m3_inspect_center or not is_equal_approx(reach,m3_inspect_radius):
		m3_inspect_center=foot;m3_inspect_radius=reach
		if is_instance_valid(m3_ink):m3_ink.queue_redraw()

func _process(dt:float)->void:
	super._process(dt)
	# Input modes and deaths can change on a simulation tick without rebuilding the
	# recruitment HUD. No roster scan or range calculation on normal idle frames.
	if m3_inspect_id>=0 and (int(m3_inspect_guard.get("hp",0))<=0 or not is_visible_in_tree() or app.modal_open or app.small_mode() or not app.aim_tool.is_empty() or not selected.is_empty() or not is_same(m3_inspect_battle,app.model.state.battle) or app.model.state.battle.phase not in ["prep","battle"]):
		m3_clear_inspect()

func _input(event:InputEvent)->void:
	if m3_inspect_id>=0:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:m3_clear_inspect()
		elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			# Including clicks on frontmost controls; allow the same press to act normally.
			m3_clear_inspect()
	# A right-click card may already be open. A left click on another foot
	# outside that card must work on the first click; buttons inside still win.
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and is_instance_valid(guard_tip) and guard_tip.visible and is_visible_in_tree() and not app.modal_open and not app.small_mode() and preview_mode=="scene" and selected.is_empty() and app.aim_tool.is_empty() and app.model.state.battle.phase in ["prep","battle"]:
		var p:Vector2=board.get_global_transform_with_canvas().affine_inverse()*event.position
		if Rect2(Vector2.ZERO,board.size).has_point(p) and not guard_tip.get_rect().has_point(p):
			var g:=guard_at(p)
			if not g.is_empty():
				close_guard_tip();m1_set_hover(app.model.m1_cell_at(p))
				m3_inspect_live(g);get_viewport().set_input_as_handled();return
	super._input(event)

func board_input(event:InputEvent)->void:
	if preview_mode=="scene" or app.modal_open:
		if not app.modal_open and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			m3_clear_inspect()
			if event.button_index==MOUSE_BUTTON_LEFT and selected.is_empty() and app.aim_tool.is_empty() and app.model.state.battle.phase in ["prep","battle"]:
				# Foot cells are authoritative in a dense army; never take a box,
				# sealed tile, enemy or an aimed command from its normal handler.
				var g:=guard_at(event.position)
				if not g.is_empty():
					seal_click_pad=-1
					m1_set_hover(app.model.m1_cell_at(event.position))
					m3_inspect_live(g);board.accept_event();return
		super.board_input(event);return
	if event is InputEventMouseMotion:
		var cell:int=app.model.m1_cell_at(event.position)
		if cell!=preview_cell:
			preview_cell=cell;m3_ink.queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:m3_preview("scene")
		elif event.button_index==MOUSE_BUTTON_LEFT:
			preview_cell=app.model.m1_cell_at(event.position)
			var occupant:Dictionary=guard_at(event.position)
			if not occupant.is_empty():m3_range_actor=str(occupant.actor)
			m3_ink.queue_redraw()
	board.accept_event()

func status_tooltip(p:Vector2)->String:
	if preview_mode!="scene":
		var cell:int=app.model.m1_cell_at(p)
		if cell<0:return ""
		return "可自由布阵" if app.model.m1_cell_state(cell)=="free" else app.model.m1_reason(cell)
	return super.status_tooltip(p)

var _m32_recruit_stamp:Array=[]
func refresh_recruit_cards(battle:Dictionary)->void:
	# While combat is locked, the eight cards have no constantly changing state.
	# Their layout geometry and every source of availability/price/style still
	# invalidate on rebuild, profile edit, form, selection or viewport change.
	if M32Perf.enabled and is_instance_valid(roster_tag) and battle.phase=="battle":
		var profile:Dictionary=app.model.state.profile
		var stamp:Array=[roster_tag.get_instance_id(),app.model.get_instance_id(),str(battle.id),str(battle.level),
			battle.get("form",""),battle.get("tactics_revision",0),profile.coins,profile.cleared.size(),selected,selected_guard_id,
			hash(profile.get("growth_ranks",{})),hash(battle.get("growth_ranks",{})),hash(profile.get("campaign_recruits",profile.unlocked)),
			hash(battle.get("campaign_recruits",profile.unlocked)),hash(profile.unlocked),get_viewport_rect().size,app.model.state.settings.large_text]
		if stamp==_m32_recruit_stamp:return
		_m32_recruit_stamp=stamp
	else:_m32_recruit_stamp.clear()
	super.refresh_recruit_cards(battle)
	if is_instance_valid(roster_tag):
		roster_tag.tooltip_text="左键点守卫看范围，右键查看属性。上阵后位置固定。"

func refresh()->void:
	super.refresh()
	m3_update_inspect()
	if not m1_on() or not is_instance_valid(hud):return
	var m=app.model
	if is_instance_valid(hint) and hint.text.contains("右键守卫查看属性"):
		hint.text=hint.text.replace("右键守卫查看属性 / 移除","左键看范围 · 右键查看属性").replace("右键守卫查看属性","左键看范围 · 右键查看属性")
	if m.m3_free_army() and m.has_method("m11_active") and m.m11_active() and is_instance_valid(hint) and ("换位" in hint.text or "移动守卫" in hint.text):
		hint.text="守卫位置固定。"+("备战时可撤回再招募。" if m.state.battle.phase=="prep" else "左键看范围，右键看属性。")
	if is_instance_valid(m3_switch):
		m3_switch.visible=m.state.battle.phase=="prep" and not app.small_mode()
		if (not m3_switch.visible or not selected.is_empty()) and preview_mode!="scene":m3_preview("scene")
	if is_instance_valid(m3_ink) and preview_mode!="scene":m3_ink.queue_redraw()

func refresh_roster_header(battle:Dictionary)->void:
	var m=app.model
	if not m1_on() or not m.m3_free_army():
		super.refresh_roster_header(battle);return
	var units:int=battle.guardians.size()
	var free:int=m.m3_free_cells()
	var prep:bool=battle.phase=="prep"
	var stage_text:="备战" if prep else "战斗中"
	var stage_tip:="备战：有空地和足够备粮即可招募已解锁守卫。" if prep else "战斗中：本波结束后可再次招募。"
	var fallen:=0
	if m.has_method("m11_active") and m.m11_active():
		for guard in battle.guardians:
			if guard.hp<=0:fallen+=1
	# The battlefield and command button already show the phase. Casualties take
	# priority in the status chip; its accessible description still gives BOTH.
	# Even the largest 15×8 army fits at large text size without ellipsis or clipping.
	if fallen>0:
		stage_text="倒地%d"%fallen
		stage_tip+=" 在场数包含%d名倒地守卫；备战时可在原位补招。"%fallen
	set_roster_labels("在场%d · 空地%d"%[units,free],
		"已部署%d名守卫%s，可立即布阵的空地有%d格。"%[units,"（含%d名倒地）"%fallen if fallen>0 else "",free],
		Kit.LEAF_DARK,stage_text,stage_tip,Kit.CLAY_DARK if fallen>0 or not prep else Kit.LEAF_DARK)

func refresh_level_sign()->void:
	if not m1_on() or not is_instance_valid(level_name):
		super.refresh_level_sign();return
	var m=app.model
	var stamp:="%s:%s:%s"%[m.m3_sample,m.state.battle.wave,m.state.profile.cleared.size()]
	if stamp==m3_level_stamp:return
	m3_level_stamp=stamp;super.refresh_level_sign()
	var lay:Dictionary=m.m1_layout()
	level_name.text="%s · %s"%[str(lay.sample),str(lay.name)]
	level_chapter.text="M3 地图试玩 · "+str(lay.progress_id)
	var sign_button:Button=level_name.get_parent()
	sign_button.tooltip_text=level_name.text+" · "+level_chapter.text
	sign_button.accessibility_description=sign_button.tooltip_text

func throw_lane_name(lane:int)->String:
	if m1_on():
		var meta:Array=app.model.m1_layout().get("lane_meta",[])
		if lane>=0 and lane<meta.size():return str(meta[lane].label)
	return super.throw_lane_name(lane)

# Preview entrances that actually spawn in the first group; brief waves of light
# in battle come from upcoming spawn records, never from the route count.
func update_entry_light(delta:float)->void:
	if not m1_on() or str(app.model.m3_sample).to_upper()=="S0":
		super.update_entry_light(delta);return
	var m=app.model
	var b:Dictionary=m.state.battle
	var queue_changed:=not is_same(entry_battle,b) or entry_wave!=int(b.wave)
	super.update_entry_light(delta)
	if b.phase not in ["prep","battle"]:
		m3_next_ticks.clear();return
	if is_instance_valid(throw_preview) and throw_preview.visible:
		var hp_x:float=m1_warehouse_plate_center().x-MAP_ORIGIN.x
		throw_preview.position=Vector2(280 if hp_x<325.0 else 56,10)
	if queue_changed:
		m3_queue=m.wave_queue()
		m3_cue_sig=Vector3i(-1,-1,-1)
	var now:int=int(b.tick) if b.phase=="battle" else 0
	var cursor:int=int(b.get("spawn_cursor",0)) if b.phase=="battle" else 0
	var sig:=Vector3i(int(b.wave),int(b.phase=="prep"),cursor)
	if sig!=m3_cue_sig:
		m3_cue_sig=sig;m3_next_ticks.clear()
		for i in range(cursor,m3_queue.size()):
			var spawn:Dictionary=m3_queue[i]
			var lane:int=spawn.lane
			if not m3_next_ticks.has(lane):m3_next_ticks[lane]=int(spawn.at_tick)
	# 4 s of advance notice; at rest, aligned to the first spawn, even if
	# the stage begins with a longer approach. Dormant numbered gates stay dull.
	entry_lanes.clear()
	var origin:int=int(m3_queue[0].at_tick) if b.phase=="prep" and not m3_queue.is_empty() else now
	for lane:int in m3_next_ticks:
		if int(m3_next_ticks[lane])<=origin+80:entry_lanes.append(lane)

func trial_leak_feedback(event:Dictionary)->Dictionary:
	# The reaction is near the *actual* shared target, not the old right barn.
	# Its point is visual only. Damage and lane still come from the combat event.
	var lane:int=int(event.get("lane",0))
	var layout:Dictionary=app.model.m1_layout()
	if lane<0 or lane>=layout.lane_meta.size():return {}
	var vis:Rect2=active_granary_layout().visible_rect
	var at:=Vector2(clampf(vis.end.x+2,2,923),clampf(vis.position.y-13.0,4,491))
	return {"lane":str(layout.lane_meta[lane].label)+"入口","rect":Rect2(at,Vector2(35,43))}

func m3_render_audit()->Dictionary:
	return preload("res://scripts/garden_guard/m13/generated/core/m3_view_geometry_checks.gd").run(self)

func m3_paint_static_marks()->void:
	if not m1_on() or app.model.m3_sample=="S0":return
	M3Ink.paint_entrances(m3_base_marks,self,app.model.m1_layout(),entry_lanes,0.0,true)

const FieldVisuals=preload("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")
func paint_ground_flow_arrow(c:CanvasItem,p:Vector2,dir:Vector2,scale_:float,opacity:float,progress:float)->void:
	if not FieldVisuals.route(self,c,p,dir,opacity,progress):
		super.paint_ground_flow_arrow(c,p,dir,scale_,opacity,progress)

func m3c_glyph(c:CanvasItem,id:String,p:Vector2,size_:Vector2)->bool:
	return FieldVisuals.enabled(self) and FieldVisuals.mark(c,FieldVisuals.S+id,p,size_)

func m3c_sync_order()->void:
	FieldVisuals.order(self)

func draw_ground_arrows()->void:
	super.draw_ground_arrows()
	if not m1_on() or app.model.m3_sample=="S0":return
	var mask:=0
	for lane in entry_lanes:mask|=1<<lane
	if mask!=m3_last_mask and is_instance_valid(m3_base_marks):
		m3_last_mask=mask;m3_base_marks.queue_redraw()
	# The final spawn still has a short arrival ripple after the warning mask empties.
	if mask or (has_method("m3c_enabled") and call("m3c_enabled") and app.model.state.battle.phase=="battle"):
		M3Ink.paint_entrances(road_arrow_layer,self,app.model.m1_layout(),entry_lanes,entry_light_time/ENTRY_CUE_PERIOD,false)

# Draw the roof-bound health tag after the units, without intercepting input.
func m3_draw_warehouse_hud()->void:
	if not m1_on() or app.modal_open or app.small_mode() or not is_visible_in_tree():return
	var battle:Dictionary=app.model.state.battle
	if battle.is_empty() or battle.get("goal",{}).get("kind")=="dual":return
	super.draw_goal_health(m1_warehouse_plate_center(),int(battle.hp),10,0,m3_goal_ink)

func draw_goal_health(center:Vector2,hp:int,maximum:int,index:int=0,canvas:CanvasItem=null)->void:
	if m1_on() and canvas==null and maximum==10 and index==0 and is_instance_valid(m3_goal_ink):
		var bar=goal_health.get(0)
		if bar==null:return
		var stamp:=Vector4(float(hp),float(bar.trail),float(bar.hit_time),float(app.model.state.battle.shield))
		var flags:=int(app.modal_open)+2*int(app.small_mode())+4*int(app.model.state.settings.large_text)
		if stamp!=m3_bar_stamp or flags!=m3_bar_flags:
			m3_bar_stamp=stamp;m3_bar_flags=flags;m3_goal_ink.queue_redraw()
		return
	super.draw_goal_health(center,hp,maximum,index,canvas)

func m1_warehouse_plate_center()->Vector2:
	if not m1_on() or str(app.model.m3_sample).to_upper()=="S0":return super.m1_warehouse_plate_center()
	return MAP_ORIGIN+M3Terminal.health(active_granary_layout().visible_rect)

func granary_plate_position(visible_home:Rect2)->Vector2:
	if not m1_on() or str(app.model.m3_sample).to_upper()=="S0":return m1_warehouse_plate_center()
	return MAP_ORIGIN+M3Terminal.health(visible_home)

func granary_paint_layout(spec:Dictionary,entry:Vector2)->Dictionary:
	if not m1_on() or str(app.model.m3_sample).to_upper()=="S0":return super.granary_paint_layout(spec,entry)
	var lay:Dictionary=app.model.m1_layout()
	if lay.get("goal_cells",[]).is_empty():return super.granary_paint_layout(spec,entry)
	var alias:String=str(spec.get("battle_alias",""))
	var key:String=str(lay.sample)+"|"+str(lay.revision)+"|"+alias
	if m3_home_key!=key or m3_home_geometry.is_empty():
		m3_home_key=key
		var tex:Texture2D=app.art.texture(alias)
		if tex!=null:m3_home_geometry=M3Terminal.geometry(lay,0,spec,tex,true)
	if not m3_home_geometry.is_empty():return m3_home_geometry
	return super.granary_paint_layout(spec,entry)

func sync_actors()->void:
	var started:=M32Perf.clock()
	super.sync_actors()
	M32Perf.count("sync_actors",started)
