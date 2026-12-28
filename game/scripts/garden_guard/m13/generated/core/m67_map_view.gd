extends "res://scripts/garden_guard/m13/generated/core/m45_map_view.gd"
## Generated M13 runtime projection; source of truth: tests/m67_map_view.gd
## Campaign sign shows the real five-map region, not the former Q/reference alias.
var m67_sign_stamp:=""
var m10_enemy_hud:Node2D
var m11_unlock_feedback:Control
const M10Perf=preload("res://tests/m32_perf_clock.gd")
const M8FormView=preload("res://tests/m8_form_view.gd")
const Mantle=preload("res://scripts/garden_guard/m13/generated/core/m67_regalia.gd")

# Replace the old view-only displacement. The simulation now owns lane offsets.
class PhysicalCrowd extends RefCounted:
	var revision:=0
	var groups:Array=[]
	func clear()->void:revision+=1
	func update(_b:Dictionary,_routes:Array)->void:pass
	func sample(_id:int,_phase:float)->Vector2:return Vector2.ZERO

func build_battlefield()->void:
	crowd_layout=PhysicalCrowd.new()
	super.build_battlefield()
	if app.model.has_method("m10_active") and app.model.m10_active():
		var old:=cast_origins
		var replacement=preload("res://scripts/garden_guard/m13/generated/core/m10_cast_origins.gd").new()
		replacement.font=old.font;replacement.actor_nodes=nodes;replacement.crowd_badge=crowd_badge
		replacement.z_index=old.z_index;replacement.trial_fast_layout=true
		var at:=old.get_index()
		board.remove_child(old);old.queue_free()
		board.add_child(replacement);board.move_child(replacement,at)
		cast_origins=replacement
		m10_enemy_hud=load("res://scripts/garden_guard/m13/generated/core/m12_perf_hud.gd").new() if app.model.m12_perf_enabled() else preload("res://scripts/garden_guard/m13/generated/core/m10_enemy_hud.gd").new()
		m10_enemy_hud.name="M10EnemyHud"
		board.add_child(m10_enemy_hud)
		replacement.enemy_hud=m10_enemy_hud
	if app.model.get("m8_enabled")==true and app.model.get("m8_fx")==true:
		var floor_ink=preload("res://scripts/garden_guard/m13/generated/core/m8_field_ink.gd").new()
		floor_ink.name="M8LivingTerrain";floor_ink.app=app
		board.add_child(floor_ink)
		board.move_child(floor_ink,actor_layer.get_index())

	if app.model.has_method("m11_active") and app.model.m11_active():
		if is_instance_valid(m11_unlock_feedback):m11_unlock_feedback.queue_free()
		m11_unlock_feedback=preload("res://scripts/garden_guard/m13/generated/core/m11_unlock_feedback.gd").new()
		add_child(m11_unlock_feedback)
	if is_instance_valid(m3_goal_ink):m3_goal_ink.z_index=18
	if app.model.state.battle.get("mechanics",{}).has("boss"):
		var warning:=preload("res://scripts/garden_guard/m13/generated/core/m67_threat.gd").new()
		warning.view=self
		warning.z_index=15
		board.add_child(warning)

func _sync_hints(pointer:Vector2)->void:
	super._sync_hints(pointer)
	var tag:Control=phase_title.get_parent()
	tag.z_index=22
	hint_icon.z_index=23
	if app.modal_open:
		tag.hide()
		hint_icon.hide()
	if is_instance_valid(objective_hud):objective_hud.z_index=22
	if is_instance_valid(raid_overlay) and is_instance_valid(raid_overlay.paper):raid_overlay.paper.z_index=22

func _input(event:InputEvent)->void:
	if is_instance_valid(guard_tip) and guard_tip.visible and not app.modal_open and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var p:Vector2=board.get_global_transform_with_canvas().affine_inverse()*event.position
		if guard_tip.get_rect().has_point(p):return
		close_guard_tip()
		get_viewport().set_input_as_handled()
		if Rect2(Vector2.ZERO,board.size).has_point(p):
			var g:=guard_at(p)
			if not g.is_empty():
				if event.button_index==MOUSE_BUTTON_LEFT:m3_inspect_live(g)
				else:app.s4_menu.guardian(g)
		return
	super._input(event)

func sync_guard_animation(view:Actor,entity:Dictionary,battle:Dictionary,first_frame:bool)->void:
	var old:int=view.get_meta("m45_v5_tier",-1)
	super.sync_guard_animation(view,entity,battle,first_frame)
	var tier:int=view.get_meta("m45_v5_tier",0)
	if app.model.m12_active() and entity.actor=="bigmouth":
		load("res://scripts/garden_guard/m13/generated/core/m12_corgi_view.gd").sync(view,app.model,entity,tier)
	if app.model.get("m8_fx")==true:
		M8FormView.sync(view,app.model,entity,tier,old)
	elif tier!=old and tier>0:
		Mantle.equip(view,app.model.route_for(entity.id),tier,old>=0 and not app.model.state.settings.reduced_motion)

func sync_actors()->void:
	super.sync_actors()
	if is_instance_valid(m10_enemy_hud):
		var m10_started:=M10Perf.clock()
		for e:Dictionary in app.model.state.battle.get("enemies",[]):
			var n=nodes.get(e.id)
			if is_instance_valid(n):n.position=app.model.enemy_position(e)
		m10_enemy_hud.sync(app.model.state.battle,nodes,board.size)
		M10Perf.count("m10_enemy_hud",m10_started)
		return
	var labels:Array[Vector2]=[]
	for e in app.model.state.battle.get("enemies",[]):
		var node=nodes.get(e.id)
		if not is_instance_valid(node):continue
		node.position=app.model.enemy_position(e)
		if not is_instance_valid(node.status_overlay) or node.statuses.is_empty():continue
		var shift:=Vector2.ZERO
		for p in labels:
			if (node.position+shift).distance_squared_to(p)<625:shift.y-=16
		node.status_overlay.position=shift
		labels.append(node.position+shift)

var recent_numbers:Array=[]
func present(event:Dictionary)->void:
	if event.has("position") and event.get("hp_change",0)!=0:
		var now:=Time.get_ticks_msec()
		while not recent_numbers.is_empty() and recent_numbers[0][0]<now:recent_numbers.pop_front()
		var p:=Vector2(event.position[0],event.position[1])
		for row in recent_numbers:
			if absf(row[1].x-p.x)<34 and absf(row[1].y-p.y)<20:p.y-=21
		recent_numbers.append([now+430,p])
		event=event.duplicate()
		event.position=[p.x,p.y]
	super.present(event)

func refresh_level_sign()->void:
	if not m32_active() or not app.model.m67_active() or not is_instance_valid(level_name):
		super.refresh_level_sign();return
	var m=app.model
	var c:Dictionary=m.held_candidate
	var stamp:="%s:%s:%s:%s"%[c.id,m.state.battle.wave,m.state.profile.cleared.size(),level_name.get_instance_id()]
	if stamp==m67_sign_stamp:return
	m67_sign_stamp=stamp
	super.refresh_level_sign()
	var n:=int(str(c.id).substr(1));var first:=((n-1)/5)*5+1
	var caption:="%s · 第 %d–%d 关"%[str(c.brief.region_title),first,first+4]
	var title:=str(c.brief.title)
	if m.m12_active():title=load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").heading(c.id,c.candidate_id)
	if not title.begins_with(str(c.id)):title=str(c.id)+" · "+title
	level_name.text=title
	level_chapter.text=caption
	var sign_button:Button=level_name.get_parent()
	sign_button.tooltip_text=caption+" · "+title
	if m.m12_active():sign_button.tooltip_text+="\n"+load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").intro(c.id)
	sign_button.accessibility_description=sign_button.tooltip_text

func refresh_recruit_cards(battle:Dictionary)->void:
	super.refresh_recruit_cards(battle)
	if not app.model.m12_active():return
	for card in guard_buttons:
		if card.actor_id=="bigmouth":
			load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").project_visible_copy(card)
			card.accessibility_description=load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").player_copy(card.accessibility_description)
			break

# Keep the original foot, hitbox and real range. Only M8 changes the description.
func guard_combat_description(actor:String,stats:Dictionary)->String:
	if app.model.has_method("m11_active") and app.model.m11_active():
		var new_copy:String=preload("res://scripts/garden_guard/m13/generated/core/m11_copy.gd").recruit_role(app.model,actor,stats)
		if not new_copy.is_empty():return new_copy
	if app.model.get("m8_enabled")==true:
		if actor=="claude":
			return ("火萝卜 · 术式伤害%d / 枚"%int(stats.damage) if stats.has("damage") else "火萝卜 · 术式攻击")+"\n投中后沿路燃烧两次。留在火里的怪物才会继续受伤。"
		if actor=="fog":
			return ("薄雾与阵雨 · 术式伤害%d / 次"%int(stats.damage) if stats.has("damage") else "薄雾与阵雨 · 范围减速")+"\n薄雾拖慢附近来客。云朵飞到同一路的怪物上方降雨，落雨更慢；减速不叠加。"
	return super.guard_combat_description(actor,stats)

func play_guard_voice(actor:String,action:StringName)->void:
	if app.model.has_method("m11_active") and app.model.m11_active() and app.model.m11_fx_enabled and action=="attack":return
	if actor=="claude" and app.model.get("m8_enabled")==true and action=="attack":
		app.audio.sound("root_rustle",false,1.17)
		return
	super.play_guard_voice(actor,action)

var m8_toast:Label
func show_m8_receipt(card_rect:Rect2,route:String,tier:int)->void:
	# Exactly one passive receipt by the card; a second committed purchase replaces it.
	# Selection/insufficient funds never reach this method. No modal and no battle clock writes.
	if is_instance_valid(m8_toast):
		m8_toast.hide();m8_toast.queue_free()
	var note:=Label.new()
	m8_toast=note
	note.name="M8EvolutionReceipt"
	note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	note.z_index=24
	note.add_theme_font_size_override("font_size",16 if not app.model.state.settings.large_text else 19)
	note.add_theme_color_override("font_color",Color("fff6db"))
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("36594e");panel.border_color=Color("e1be79")
	panel.set_border_width_all(2);panel.set_corner_radius_all(8)
	panel.content_margin_left=10;panel.content_margin_right=10;panel.content_margin_top=4;panel.content_margin_bottom=4
	note.add_theme_stylebox_override("normal",panel)
	var info:Dictionary=app.model.route_info(route)
	var short_name:String={"claude_fold":["火垄蔓延","双段火路"],"claude_trap":["余烬附身","火星接力"],"mushroom_mat":["成熟孢爆","连环孢爆"],"fog_runner":["接棒追雨","续追领队"],"fog_corridor":["雨带延长","两段阵雨"]}.get(route,[info.get("name","进化"),info.get("name","进化")])[clampi(tier-1,0,1)]
	note.text=(("进化 · " if tier==1 else "超级进化 · ") if app.model.has_method("m11_active") and app.model.m11_active() else ("一进 · " if tier==1 else "二进 · "))+short_name
	board.add_child(note)
	note.reset_size()
	var py:=card_rect.position.y-note.size.y-5 if card_rect.position.y>note.size.y+6 else card_rect.end.y+5
	note.position=Vector2(card_rect.position.x,py).clamp(Vector2(3,3),(board.size-note.size-Vector2(3,3)).max(Vector2(3,3)))
	var tw:=note.create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(note,"modulate:a",0.,.22)
	tw.tween_callback(note.queue_free)

# Readable M8 recruit captions even for a locked preview; legacy cards remain unchanged.
func _sync_guard_card(card:RecruitButton,definition:Dictionary,permissions:Array)->void:
	super._sync_guard_card(card,definition,permissions)
	var actor:String=card.actor_id
	if app.model.get("m8_enabled")!=true or actor not in ["claude","fog"]:return
	var short_name:="火路灼烧" if actor=="claude" else "飞雨减速"
	var detail=card.get_node_or_null("RecruitDetails")
	if is_instance_valid(detail):detail.text=short_name
	card.tooltip_text=card.tooltip_text.replace(str(GUARD_OUTPUT_TYPES[actor]),short_name)
	card.accessibility_description=card.accessibility_description.replace(str(GUARD_OUTPUT_TYPES[actor]),short_name)
	if app.model.has_method("m11_active") and app.model.m11_active():
		var preview=card.get_node_or_null("GuardPreview_"+actor)
		if is_instance_valid(preview):
			preview.tooltip_text=card.tooltip_text
			preview.accessibility_description=card.accessibility_description

func show_guard_preview(actor:String,back:Callable=Callable())->void:
	super.show_guard_preview(actor,back)
	if app.model.get("m8_enabled")!=true or actor not in ["claude","fog"]:return
	var page=app.find_child("GuardPreviewPage",true,false)
	if not is_instance_valid(page):return
	var short_name:="火路灼烧" if actor=="claude" else "飞雨减速"
	for label:Label in page.find_children("*","Label",true,false):
		if label.name=="GuardPreviewEffect":label.text=guard_combat_description(actor,{}).get_slice("\n",1)
		elif label.text.contains(str(GUARD_OUTPUT_TYPES[actor])):label.text=label.text.replace(str(GUARD_OUTPUT_TYPES[actor]),short_name)

## A free direction is acknowledged by the actual successful UI commit only.
func m11_show_direction(route:String,source:String)->void:
	var m=app.model
	if not m.m11_active() or not is_instance_valid(m11_unlock_feedback):return
	var info:Dictionary=m.route_info(route)
	var actor:String=str(info.get("actor",""))
	if actor.is_empty() or str(m.chosen_routes.get(actor,""))!=route:return
	var b:Dictionary=m.state.battle
	var local:Transform2D=m11_unlock_feedback.get_global_transform_with_canvas().affine_inverse()
	var board_global:Transform2D=board.get_global_transform_with_canvas()
	var members:Array=[]
	for g:Dictionary in b.guardians:
		if g.actor!=actor or int(g.hp)<=0:continue
		var foot:Vector2=m.pad_position(g.pad)
		var head:Vector2=foot-Vector2(0,32)
		var v=nodes.get(g.id)
		if is_instance_valid(v) and v.has_method("head_anchor"):head=v.head_anchor()
		members.append({"id":g.id,"foot":local*(board_global*foot),"head":local*(board_global*head)})
	var anchor:Vector2=local*(board_global*(board.size*Vector2(.85,.3)))
	for card in guard_buttons:
		if is_instance_valid(card) and card.actor_id==actor:
			anchor=local*(card.get_global_transform_with_canvas()*(card.size*.5))
			break
	var key:="%s:%s:%s"%[b.id,source,route]
	if m11_unlock_feedback.present(key,route,members,anchor,bool(m.state.settings.reduced_motion)):
		var bank=app.find_child("M11FieldAudio",true,false)
		if is_instance_valid(bank):bank.cue("unlock","draft")
