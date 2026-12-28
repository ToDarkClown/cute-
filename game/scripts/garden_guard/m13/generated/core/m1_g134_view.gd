extends "res://scripts/garden_guard/s5_main_view.gd"
## Generated M13 runtime projection; source of truth: tests/m1_g134_view.gd
## G134 only. This view is constructed by the isolated M1 session; the normal
## game does not preload anything under tests. Clicks resolve the foot's cell.
const Ink = preload("res://scripts/garden_guard/m13/generated/core/m1_g134_grid_ink.gd")
const Picker = preload("res://scripts/garden_guard/m13/generated/core/m1_g134_picker.gd")
const JoinedRoad = preload("res://scripts/garden_guard/m13/generated/core/m1_g134_road_surface.gd")
var m1_ink:Node2D
var m1_guide_button:Button
var m1_show_advice:=true
var m1_hover:=-1
var m1_stamp:=""
var m1_cache_rows:Array=[]
var m1_static_states:=PackedStringArray()
var m1_paint_key:=""
var m1_last_faded:Array=[]
const M2Separation=preload("res://scripts/garden_guard/m13/generated/core/m2_g134_occlusion.gd")
var m2_separation:=M2Separation.new()

func m2_enabled()->bool:
	return m1_on() and bool(app.model.get("m2_enabled"))

func m2_actor_geometry(id:int)->Dictionary:
	return m2_separation.geometry(id) if m2_enabled() else {}

func m2_focus_guard()->int:
	return m2_separation.focus if m2_enabled() else -1

func m1_on()->bool:
	return is_instance_valid(app) and app.model.has_method("m1_active") and app.model.m1_active()

func setup(controller:Node)->void:
	super.setup(controller)
	if m1_on():app.campaign_view=Picker.new(app)

func create_route_surface()->Node2D:
	if m1_on() and app.model.m1_mode=="new-road":return JoinedRoad.new()
	return super.create_route_surface()

func fixed_pad_art()->bool:
	return not m1_on()

func build_battlefield()->void:
	super.build_battlefield()
	if not m1_on():return
	m1_stamp="";m1_paint_key="";m1_cache_rows=[];m1_static_states.clear();m1_hover=-1;m1_last_faded=[]
	m1_ink=Ink.new()
	m1_ink.name="M1DeploymentGrid";m1_ink.view=self
	board.add_child(m1_ink)
	board.move_child(m1_ink,actor_layer.get_index())
	board.mouse_exited.connect(func():m1_set_hover(-1))
	# Tiny seed-badge switch stays inside the unused lower board edge, never
	# covers a cell (grid bottom=508) and only shows during placement.
	m1_guide_button=Button.new()
	m1_guide_button.name="M1GuideSwitch"
	m1_guide_button.focus_mode=Control.FOCUS_NONE
	m1_guide_button.position=Vector2(765,510);m1_guide_button.size=Vector2(179,27)
	m1_guide_button.add_theme_font_size_override("font_size",13)
	m1_guide_button.add_theme_stylebox_override("normal",Kit.paper(Color("fff4d8"),Color("af9868"),10,1))
	m1_guide_button.add_theme_color_override("font_color",Color("53462c"))
	m1_guide_button.tooltip_text="只开关推荐标记，所有空草地依旧可用。"
	m1_guide_button.pressed.connect(func():m1_show_advice=not m1_show_advice;m1_stamp="";m1_sync_grid())
	board.add_child(m1_guide_button);m1_guide_button.hide()

func rebuild()->void:
	m2_separation.clear()
	m1_cache_rows=[];m1_stamp="";m1_paint_key="";m1_hover=-1;m1_last_faded=[]
	super.rebuild()

func build_scene_decor()->void:
	if not m1_on():
		super.build_scene_decor();return
	clear_decor()
	var layout:Dictionary=app.model.m1_layout()
	vista_plan={"mode":"m1_footprints","revision":layout.get("revision","")}
	# Low landscape pieces paint beneath the actors and are never consulted
	# by the placement model. Actual upright obstacles are handled separately.
	for decor:Dictionary in layout.get("decors",[]):
		var tex:Texture2D=app.art.texture(str(decor.alias))
		if tex==null:
			push_error("M1 ground decor missing registered image: "+str(decor.alias));continue
		var atlas:=AtlasTexture.new()
		atlas.atlas=tex;atlas.region=decor.source_rect;atlas.filter_clip=true
		var r:Rect2=decor.rect
		var low:=Sprite2D.new()
		low.name="M1Ground_"+str(decor.alias).trim_prefix("s74_autumn_")
		low.texture=atlas;low.centered=false
		low.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		low.position=r.position;low.scale=r.size/atlas.region.size
		low.modulate.a=float(decor.get("alpha",1.0))
		scenery_under_layer.add_child(low);vista_ground_nodes.append(low)
	for obj:Dictionary in layout.props:
		var rect:=Rect2(Vector2(32,60)+Vector2(obj.origin)*56.0,Vector2(obj.size)*56.0)
		var node:=Ink.Obstacle.new()
		node.name="M1Prop_"+str(obj.alias).trim_prefix("s74_autumn_hero_")
		node.setup(obj,rect,app.art,route_surface.theme)
		scenery_under_layer.add_child(node)
		decor_nodes.append(node)

func m1_warehouse_plate_center()->Vector2:
	# This is UI chrome, not an invisible blocked cell: sit in the same top
	# margin as the phase badge, to its left. Board cells start at y=60.
	return MAP_ORIGIN+Vector2(685,5)

func draw_goal_health(center:Vector2,hp:int,maximum:int,index:int=0,canvas:CanvasItem=null)->void:
	if m1_on() and maximum==10 and index==0:
		center=m1_warehouse_plate_center()
	super.draw_goal_health(center,hp,maximum,index,canvas)

func draw_ground_markers()->void:
	if not m1_on():super.draw_ground_markers();return
	# In M1 an empty patch of grass is not a legacy pad. Plot signs are drawn
	# separately and remain visible before placing and in battle.
	return

func m1_grid_visible()->bool:
	return m1_on() and not selected.is_empty() and (not m2_enabled() or selected_guard_id<0) and app.model.state.battle.phase=="prep" and app.aim_tool.is_empty() and not app.modal_open and not app.small_mode() and is_visible_in_tree()

func m1_recommendations()->Array:
	if not m1_grid_visible() or not m1_show_advice:return []
	m1_sync_grid()
	return m1_cache_rows

func m1_sync_grid()->void:
	if not is_instance_valid(m1_ink) or not m1_on():return
	var m=app.model;var b:Dictionary=m.state.battle
	var editing:=m1_grid_visible()
	var team:Array=[]
	if editing:
		for g:Dictionary in b.guardians:
			team.append([int(g.id),int(g.pad),g.actor,int(g.hp),m.route_for(g.id),m.tier(g.id)])
	# No scan of 120 cells during battle, idle frames or hover. Only discrete
	# placement changes invalidate the cell overlay/recommendation ranking.
	var sig:=str([b.id,b.wave,b.phase,b.food if (editing or (has_method("m3c_enabled") and call("m3c_enabled"))) else 0,m1_show_advice,selected if editing else "",selected_guard_id if editing else -1,
		m.left if editing else {},m.GrainPads.sealed(b),team if editing else [],editing,
		m.chosen_routes if editing and m.m2_enabled else {}])
	if sig==m1_stamp:return
	m1_stamp=sig
	m1_static_states.clear()
	m1_cache_rows=[]
	if editing:
		for cell in 120:m1_static_states.append(m.m1_cell_state(cell))
		if m1_show_advice:m1_cache_rows=m.m1_recommend(selected,selected_guard_id)
	m1_guide_button.visible=editing;m1_guide_button.text="✓  推荐标记：开" if m1_show_advice else "推荐标记：关"
	m1_ink.queue_redraw()
	m1_separate_neighbors()

func m1_set_hover(cell:int)->void:
	if cell==m1_hover:return
	m1_hover=cell
	m2_separation.invalidate()
	if is_instance_valid(m1_ink):m1_ink.queue_redraw()

func m1_separate_neighbors()->void:
	if m2_enabled():
		m2_separation.invalidate()
		return
	# Existing R2 marks already avoid other faces. Pull only the visually
	# occluding guardian back when selecting the foot behind it.
	for id in m1_last_faded:
		if is_instance_valid(nodes.get(id)):nodes[id].modulate=Color.WHITE
	m1_last_faded=[]
	if not m1_grid_visible() or selected_guard_id<0:return
	var m=app.model;var g:Dictionary=m.unit(selected_guard_id)
	if g.is_empty():return
	if is_instance_valid(nodes.get(g.id)):
		nodes[g.id].modulate=Color(1.14,1.10,1.03,1)
		m1_last_faded.append(g.id)
	var p:Vector2=m.pad_position(g.pad)
	for other:Dictionary in m.state.battle.guardians:
		if other.id==g.id or not is_instance_valid(nodes.get(other.id)):continue
		var d:Vector2=m.pad_position(other.pad)-p
		if d.y>0 and d.y<60 and absf(d.x)<40:
			nodes[other.id].modulate=Color(1,1,1,.57)
			m1_last_faded.append(other.id)

func _process(dt:float)->void:
	super._process(dt)
	if not is_instance_valid(m1_ink) or not m1_on():return
	m1_sync_grid()
	if m2_enabled():m2_separation.mount(self)

# Deployment prompts are session-only. Never write a guide bit into player saves.
var m2_picked_once:=false
var m2_box_run:=""
var m2_seen_boxes:Dictionary={}
var m2_open_message_until:=0
func m2_deploy_error(cell:int)->String:
	var m=app.model
	var state:String=m.m1_cell_state(cell)
	if state not in ["free","occupied"]:return m.m1_reason(cell)
	if m.state.battle.phase!="prep":return "等到备战时再布阵"
	if selected.is_empty():return "先从右侧选一位守卫"
	var pad:int=m.m1_layout().cell_to_pad[cell]
	if selected_guard_id>=0:return "守卫上阵后位置固定"
	return m.placement_error(selected,pad)

func m2_deploy_footer()->void:
	var m=app.model;var b:Dictionary=m.state.battle
	if m2_box_run!=str(b.id):
		m2_box_run=str(b.id);m2_seen_boxes=m.left.duplicate();m2_open_message_until=0
	for k in m.left:
		if int(m2_seen_boxes.get(k,0))>0 and int(m.left[k])==0:m2_open_message_until=Time.get_ticks_msec()+3600
		m2_seen_boxes[k]=m.left[k]
	if app.modal_open or not app.aim_tool.is_empty() or app.small_mode() or not hint.visible or not selected.is_empty():return
	if m2_open_message_until>Time.get_ticks_msec() and b.phase in ["battle","prep"]:
		hint.text="金币箱原来那格空出来了\n"+"现在就能布阵" if b.phase=="prep" else "金币箱原来那格空出来了\n下次备战就能布阵"
		if app.model.has_method("m11_active") and app.model.m11_active():hint.text="宝物已清除，腾出的空地可在备战时布阵。"
	elif b.phase=="prep" and not m2_picked_once:
		hint.text="右侧选守卫，再点空草地\n相邻能放，上阵后位置固定"

func placement_hint(actor:String)->String:
	if not m1_on():return super.placement_hint(actor)
	if app.model.m2_enabled:
		m2_picked_once=true
		return "左键布阵 · 右键或 Esc 取消\n叶签只是建议，空地可相邻站"
	return "%s · 点任意空草地布阵\n叶签是建议，可相邻站位" % str(app.model.definition(actor).name)

func update_recruit_preview()->void:
	super.update_recruit_preview()
	if not m1_on() or not is_instance_valid(recruit_preview) or not recruit_preview.visible:return
	# Do not put a second copy under the cursor or in a panel. Snap the soft
	# held sprite to the exact candidate's foot, with the actual reach below it.
	var m=app.model
	var cell:int=m.m1_cell_at(board.get_local_mouse_position())
	if m1_hover>=0:cell=m1_hover
	var pad:int=m.m1_pad_at(board.get_local_mouse_position()) if cell>=0 else -1
	if m.m2_enabled:
		pad=int(m.m1_layout().cell_to_pad.get(cell,-1))
		if cell<0 or not m2_deploy_error(cell).is_empty():
			recruit_preview.hide();return
	var fallen_ok:bool=pad>=0 and not m.fallen_guard_on_pad(pad).is_empty() and m.placement_error(selected,pad).is_empty()
	if cell<0 or (m.m1_cell_state(cell)!="free" and not fallen_ok):
		recruit_preview.hide()
		return
	var center:=Vector2(60+(cell%15)*56,88+floori(cell/15.0)*56)
	recruit_preview.position=MAP_ORIGIN+center-recruit_preview.size*.5+Vector2(0,-21)
	recruit_preview.modulate.a=.54
	recruit_preview.z_index=2

func refresh_recruit_cards(battle:Dictionary)->void:
	super.refresh_recruit_cards(battle)
	if m2_enabled() and is_instance_valid(roster_tag):
		roster_tag.tooltip_text="准备阶段可在空地招募。已上阵的守卫位置固定。" if battle.phase=="prep" else "本波结束后才能招募；点击场上伙伴可查看属性。"

func refresh()->void:
	if m2_enabled() and selected_guard_id>=0:cancel_drag()
	super.refresh()
	if not m1_on() or not is_instance_valid(hint):return
	if m2_enabled():m2_deploy_footer()
	elif selected_guard_id>=0 and app.model.state.battle.phase=="prep" and guard_info.visible:
		guard_info.text=guard_info.text.replace("点空草垫移位","点空草地移位")
	m1_sync_grid()

func guard_at(point:Vector2)->Dictionary:
	if not m1_on():return super.guard_at(point)
	var pad:int=app.model.m1_pad_at(point)
	if pad>=0:
		for g:Dictionary in app.model.state.battle.guardians:
			if g.pad==pad and g.hp>0:return g
	return {}

func nearest_pad(p:Vector2)->int:
	return app.model.m1_pad_at(p) if m1_on() else super.nearest_pad(p)

func sealed_pad_at(p:Vector2)->int:
	if not m1_on():return super.sealed_pad_at(p)
	var m=app.model;var cell:int=m.m1_cell_at(p)
	return m.m1_pad_at(p) if cell>=0 and m.m1_cell_state(cell)=="sealed" else -1

func status_tooltip(p:Vector2)->String:
	if not m1_on():return super.status_tooltip(p)
	var m=app.model
	var cell:int=m.m1_cell_at(p)
	if cell>=0:
		var state:String=m.m1_cell_state(cell)
		if m.m2_enabled:
			if state=="sealed":
				if has_method("m3c_enabled") and call("m3c_enabled"):return "备战时双击木栅，花 %d 粮开地" % m.GrainPads.COST
				return "备战时双击木签，花 2 粮开地"
			if state=="treasure":return "击碎金币箱，下一次备战这里就能放守卫"
			if m1_grid_visible():
				var denied:=m2_deploy_error(cell)
				if not denied.is_empty():return denied
		if state=="prop" or state=="goal" or state=="treasure":return m.m1_reason(cell)
		if state=="free" and m1_grid_visible():
			for row:Dictionary in m1_cache_rows:
				if row.cell_id==cell:return str(row.reason)
			return "可布阵 · 不必选推荐位置"
	return super.status_tooltip(p)

func drop_actor(actor:String,pad:int)->void:
	if m2_enabled() and selected_guard_id>=0:
		cancel_drag()
		app.notify_battle_failure("守卫上阵后位置固定")
		return
	super.drop_actor(actor,pad)

func board_input(event:InputEvent)->void:
	if not m1_on():super.board_input(event);return
	var m=app.model
	if m2_enabled() and selected_guard_id>=0:cancel_drag()
	if event is InputEventMouseMotion:
		m1_set_hover(m.m1_cell_at(event.position))
		super.board_input(event);return
	if app.modal_open:return
	if not (event is InputEventMouseButton and event.pressed):
		super.board_input(event);return
	if event.button_index==MOUSE_BUTTON_RIGHT and not selected.is_empty() and app.aim_tool.is_empty():
		cancel_drag();refresh();board.accept_event();return
	if event.button_index!=MOUSE_BUTTON_LEFT or not app.aim_tool.is_empty():
		super.board_input(event);return
	var p:Vector2=event.position
	var c:int=m.m1_cell_at(p);var state:String=m.m1_cell_state(c)
	m1_set_hover(c)
	if state=="sealed":
		click_grain_pad(m.m1_pad_at(p),event.double_click)
		if has_method("m3c_enabled") and call("m3c_enabled"):
			preload("res://scripts/garden_guard/m13/generated/core/m3c_seal_ink.gd").interact(self,c,true)
		m1_sync_grid();board.accept_event();return
	seal_click_pad=-1
	if state=="treasure":
		if m1_grid_visible():app.notify_battle_failure(m.m1_reason(c))
		elif trial_click.is_valid():
			# Foot-cell hit, not a misleading radius that misses its corners.
			var at:=Vector2(60+(c%15)*56,88+floori(c/15.0)*56)
			if not trial_click.call(at,event.double_click) and m.state.battle.phase=="battle":
				# Enemy manual targeting still belongs to the normal combat input.
				super.board_input(event);return
		board.accept_event();return
	if m1_grid_visible() and state not in ["free","occupied"]:
		app.notify_battle_failure(m.m1_reason(c))
		board.accept_event();return
	if selected.is_empty() and state=="occupied":
		var g:=guard_at(p)
		if not g.is_empty():
			if m2_enabled():
				# Inspect this instance without entering the old placement/move mode.
				app.s4_menu.guardian(g)
				board.accept_event();return
			selected=g.actor;selected_guard_id=g.id;selected_pad=g.pad
			refresh()
			app.s4_menu.guardian(g)
			if b_prep() and is_instance_valid(guard_tip):
				var actions=guard_tip.find_children("*","HBoxContainer",true,false)
				if not actions.is_empty():
					var move_btn:Button=app.s4_menu.menu_button(actions.back(),"换位",close_guard_tip)
					move_btn.name="M1MoveGuard"
			board.accept_event();return
	super.board_input(event)

func b_prep()->bool:
	return app.model.state.battle.phase=="prep"

func cancel_drag()->void:
	super.cancel_drag()
	if m1_on():m1_sync_grid()

# Isolated G134 hook: no scene, controls or simulations in A use these helpers.
var m2_hud
func m2_get_hud():
	if m2_hud==null:m2_hud=preload("res://scripts/garden_guard/m13/generated/core/m2_g134_hud.gd").new()
	return m2_hud

func _input(event:InputEvent)->void:
	if has_method("m2_enabled") and call("m2_enabled") and is_instance_valid(guard_tip) and guard_tip.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			close_guard_tip();cancel_drag();get_viewport().set_input_as_handled();return
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			var p:Vector2=board.get_global_transform_with_canvas().affine_inverse()*event.position
			if guard_tip.get_rect().has_point(p):
				if event.button_index==MOUSE_BUTTON_RIGHT:
					close_guard_tip();cancel_drag();get_viewport().set_input_as_handled();return
				# Preserve normal GUI delivery to real evolution and recall
				# controls, not to the board's global input path.
				return
			var target:=guard_at(p) if Rect2(Vector2.ZERO,board.size).has_point(p) else {}
			if event.button_index==MOUSE_BUTTON_RIGHT and not target.is_empty() and int(target.id)!=int(guard_tip.get_meta("m2_guard_id",-1)):
				close_guard_tip();cancel_drag();app.s4_menu.guardian(target)
				get_viewport().set_input_as_handled();return
			close_guard_tip();cancel_drag()
			# A dismissal press cannot share a dispatch with placement/
			# unlocking/targeting or opening the modal under the mouse.
			get_viewport().set_input_as_handled();return
	super._input(event)
