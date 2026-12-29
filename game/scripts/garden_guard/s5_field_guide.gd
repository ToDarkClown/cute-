extends Control
## One reusable surface. All coordinates originate in this viewport, never screen pixels.
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_onboarding.gd")
const MechanicGuide=preload("res://scripts/garden_guard/s7_mechanic_guide.gd")
const Encounters=preload("res://scripts/garden_guard/s7_enemy_encounter_guide.gd")
const EncounterBossArt=preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const GREEN := Color("5a843c")
const PAPER := Color("fbf4e4")
const INK := Color("4a3221")
const OUTSIDE := Color("b99364")

var app: Node
var close_button: Button
var skip_button: Button
var title: Label
var copy: Label
var portrait: TextureRect
var frame: StyleBoxFlat
var outline: StyleBoxFlat
var bubble: Panel
var anchor := Rect2()
var last_target := Rect2()
var offered := {}
var tail := PackedVector2Array()
var current := ""
# Optional discoveries yield to the normal wave flow. Keep them short, and
# retire them only after a real action or the next committed wave.
const DISCOVERIES := {"M05":"wave.info","route.info":"route.info","talent.entry":"talent.entry","levels.entry":"levels.entry","facility":"facility","plot.third":"plot.third","edamame":"edamame","lanes":"lanes"}
var chapter := "main"
var current_battle: Dictionary = {}
var collapsed := {}
var hint_time := 0.0
var pulse_time := 0.0
var nod_time := 0.0
var first_opening := false
var speed_prompt := false
var practice_battle: Dictionary = {}
var deferred_practice: Dictionary = {}
var deferred_practice_wave := -1

var mechanic_stamp: Array=[]
var mechanic_hint: Dictionary={}
var encounters:=Encounters.new()
var encounter_hold: Dictionary={}
var encounter_blocker: Control
var encounter_card: Panel
var encounter_anchor:=Rect2()
var encounter_art: TextureRect
var encounter_title: Label
var encounter_copy: Label
var encounter_count: Label
var encounter_ok: Button
var encounter_render_key := ""
var encounter_draw_stamp: Array=[]

var route_failed := ""
var losses := 0
var last_loss: Dictionary = {}

var raw_copy := ""
var last_size := Vector2.ZERO
var last_large := false
var hint_hidden := false
var garden := false
var opening_age := 0.0
var watch_kill := false
var nod_badge: TextureRect
var prep_key := 0
var cached_prep := {}
var last_prep_frame := -1

func setup(owner_app: Node, in_garden := false) -> void:
	garden = in_garden
	app = owner_app
	name = "FieldGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 70
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame = Kit.paper(PAPER,OUTSIDE,17,2)
	frame.shadow_color = Color(.20,.11,.03,.20)
	frame.shadow_size = 5
	frame.shadow_offset = Vector2(0,3)
	outline = Kit.paper(Color.TRANSPARENT,GREEN,13,3)
	bubble = Panel.new()
	bubble.mouse_filter = MOUSE_FILTER_IGNORE
	var tooltip_skin := Kit.Journal.style("panel_tooltip")
	if tooltip_skin != null:
		var bcopy := tooltip_skin.duplicate() as StyleBoxTexture
		bcopy.set_content_margin_all(0)
		bubble.add_theme_stylebox_override("panel", bcopy)
	else:
		bubble.add_theme_stylebox_override("panel", frame)
	add_child(bubble)
	title = line("团子兔",GREEN)
	copy = line("",INK)
	portrait = TextureRect.new()
	portrait.texture = app.art.actor_frames("bunny").get_frame_texture("idle",1)
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bubble.add_child(portrait)
	if not garden:
		nod_badge = portrait.duplicate() as TextureRect
		nod_badge.hide()
		add_child(nod_badge)
	close_button = action("收起","FoldHint",fold)
	skip_button = action("跳过本段","SkipChapter",skip)
	if not garden:build_encounter_controls()
	hide()

func line(value: String, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_override("font",app.ui_theme.default_font)
	label.add_theme_constant_override("line_spacing",-2)
	label.text = value
	bubble.add_child(label)
	return label

func action(value: String, key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = key
	button.text = value
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font",app.ui_theme.default_font)
	var styled := false
	for state in ["normal","hover","pressed"]:
		var skin := Kit.Journal.style("btn_secondary_" + state)
		if skin != null:
			styled = true
			var copy := skin.duplicate() as StyleBoxTexture
			copy.content_margin_left = 6
			copy.content_margin_right = 6
			copy.content_margin_top = 1
			copy.content_margin_bottom = 2
			button.add_theme_stylebox_override(state, copy)
		else:
			var shade := Color("f5e9d1") if state=="normal" else Color("e4efcc") if state=="hover" else Color("d6e3b8")
			var style := Kit.borderless(shade,9)
			style.set_content_margin_all(0)
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color", INK if styled else Color("6a513b"))
	button.pressed.connect(callback)
	bubble.add_child(button)
	return button

func fold() -> void:
	if current.begins_with("mechanic."):
		if wants_mechanic_hint() and MechanicGuide.acknowledge(app.model.state.settings,current):app.request_save()
		clear()
		return
	if current=="skill.cast" and owns_skill_pause():
		finish_skill_practice(false)
		return
	collapsed[current] = true
	if current == "M04": first_opening = false
	last_prep_frame = -1
	clear()

func skip() -> void:
	if owns_skill_pause():
		finish_skill_practice(false)
	app.guide_skip(chapter)
	clear()

func clear() -> void:
	if garden and visible: app.update_passthrough()
	if nod_badge: nod_badge.hide()
	if hint_hidden and is_instance_valid(app.main_view.hint) and app.editor_test_backup.is_empty() and not app.main_view.guard_info.visible:
		app.main_view.hint.show()
		app.main_view.refresh()
	hint_hidden = false
	anchor = Rect2()
	current = ""
	hint_time = 0
	hide()

func started(explain: bool, offer_speed := false) -> void:
	first_opening = explain
	speed_prompt = offer_speed
	watch_kill = explain
	opening_age = 0.0

func logged(b: Dictionary) -> void:
	# Opening the wave after an offer retires that introduction even when the
	# player freely picked someone else. This never grants roster ownership.
	if b.phase == "battle" and is_same(b,current_battle):
		for actor in offered: app.guide_mark(actor)
		offered.clear()
	if b.phase == "defeat" and not is_same(last_loss,b):
		losses = losses + 1 if route_failed == b.level else 1
		last_loss = b
		route_failed = b.level
	if b.phase == "victory" or b.level != route_failed:
		losses = 0
		last_loss = {}
		route_failed = ""

func control_rect(control: Control) -> Rect2:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or control.get_viewport()!=get_viewport(): return Rect2()
	if control is BaseButton and control.disabled: return Rect2()
	var rect: Rect2 = get_global_transform_with_canvas().affine_inverse() * control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,control.size)
	var parent := control.get_parent()
	while parent is Control:
		if parent.clip_contents:
			var clip: Rect2 = get_global_transform_with_canvas().affine_inverse() * parent.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,parent.size)
			if not clip.grow(1).encloses(rect): return Rect2()
		parent = parent.get_parent()
	return rect if Rect2(Vector2.ZERO,size).grow(1).encloses(rect) else Rect2()

func point_rect(point: Vector2, radius: Vector2) -> Rect2:
	var center: Vector2 = get_global_transform_with_canvas().affine_inverse() * app.main_view.board.get_global_transform_with_canvas() * point
	return Rect2(center-radius,2*radius).intersection(control_rect(app.main_view.board))

func target_rect(h: Dictionary) -> Rect2:
	var v: Control = app.main_view
	var m: RefCounted = app.model
	match h.target:
		"world_point": return point_rect(h.position,Vector2(42,51))
		"raid_note": return control_rect(v.raid_overlay.paper) if is_instance_valid(v.raid_overlay) else Rect2()
		"sluice_status": return control_rect(v.sluice_status) if is_instance_valid(v.sluice_status) else Rect2()
		"pad": return point_rect(m.pad_position(h.index),Vector2(31,23))
		"entry":
			var point: Vector2 = m.enemy_position({"lane":h.index,"distance":0})
			return point_rect(point,Vector2(34,22))
		"board": return control_rect(v.board)
		"start": return control_rect(v.start)
		"speed": return control_rect(v.speed_button)
		"skill.menu": return control_rect(v.find_child("ActiveSkillsButton",true,false))
		"facility.menu": return control_rect(v.find_child("BattleFacilities",true,false))
		"forecast": return control_rect(v.forecast)
		"route.info": return control_rect(v.route_upgrade_icon)
		"talent.entry": return control_rect(v.get_node_or_null("TalentButton"))
		"levels.entry": return control_rect(v.find_child("BattleLevels", true, false))
		"guard": return point_rect(m.pad_position(h.index) - Vector2(0,25),Vector2(40,42))
		"plot": return control_rect(v.plot_buttons[h.index]) if h.index < v.plot_buttons.size() else Rect2()
		"tool": return control_rect(v.tool_buttons[h.index]) if h.index < v.tool_buttons.size() else Rect2()
		"element": return control_rect(h.element)
	for card in v.guard_buttons:
		if card.actor_id == h.target: return control_rect(card)
	return Rect2()

func in_modal(b: Dictionary) -> Dictionary:
	var element: Control
	var h := {}
	if b.level in [Rules.FIRST,"G002"] and b.phase in ["victory","defeat"] and is_instance_valid(app.modal_actions):
		if b.phase == "victory" and b.get("first_clear",false) and b.id in app.model.state.profile.settled:
			var opened: Control = app.modal.find_child("ResultOpened", true, false)
			if opened != null and opened.is_visible_in_tree() and not app.model.state.profile.growth_notices.is_empty(): return {}
			element = app.modal_actions.get_node_or_null("ResultContinue")
			h = Rules.hint("M06","element","守住啦！奖励已经到账，去下一关吧。")
			if element == null:
				element = app.modal_actions.get_node_or_null("ResultLevels")
				h.copy = "守住啦！去选关看看新的萝卜田。"
		elif b.phase == "defeat":
			element = app.modal_actions.get_node_or_null("ResultRetryWave")
			if element == null: element = app.modal_actions.get_node_or_null("ResultRestart")
			var loss: Dictionary = app.s4_menu.report_loss(b.get("report",{}))
			var retry := "可以从这里再试一次。"
			if losses >= 2 and not loss.is_empty():
				retry = "来路没守住。把守卫挪到路旁试试。"
			h = Rules.hint("M07","element",retry)
	if element == null and b.level == "G003" and b.level not in app.model.state.profile.cleared and b.phase == "reward" and b.get("reward_kind", "") == "form" and not app.guide_seen("route.pick"):
		element = app.modal.find_child("RewardCardRow", true, false)
		if element != null:
			h = Rules.hint("route.pick","element","流派改造能强化本关守卫或补给，选一张带走吧！",-1,"卡上写着具体效果，只在本关生效，直接点卡选定。")
	if element == null and b.phase=="prep" and Rules.skill_course(app.model) and (app.model.uses_grain_skills() or not b.started or app.model.can_fill_intro_skill() or ("whistle_focus" in b.tools and app.guide_seen("skill.equip"))) and app.modal.find_child("BattleSkillConfig",true,false)!=null:
		if not app.guide_seen("skill.equip") or "whistle_focus" not in b.tools:
			element = app.modal.find_child("Equip_whistle_focus",true,false)
			h = Rules.hint("skill.equip","element","选好 Q 或 W，再点这里装备%s。" % app.model.tool_spec("whistle_focus").name)
		elif is_instance_valid(app.modal_actions) and app.modal_actions.get_child_count()>0:
			element = app.modal_actions.get_child(0)
			h = Rules.hint("skill.ready","element","装备好了。关掉弹窗，回去布阵。")
	if element == null and b.phase == "prep" and b.level == "G003" and b.wave == 1 and app.model.facilities_open() and not finished("facility") and app.modal.find_child("BattleFacilityConfig",true,false) != null:
		var incoming := Rules.lanes(app.model)
		for lane in incoming:
			if app.model.facility_quote(lane,"pod_trap") > b.food: continue
			element = app.modal.find_child("PlaceFacility_%d_pod_trap" % lane, true, false)
			if element != null:
				h = Rules.hint("facility.place","element","放个豆荚陷阱。只挡这一路，每波会自己恢复。")
				break
	if element == null and b.phase == "prep" and b.level=="G002" and not app.guide_seen("recall"):
		element = app.modal_actions.get_node_or_null("RecallGuardian") if is_instance_valid(app.modal_actions) else null
		if element != null:
			h = Rules.hint("refund","element","先看看能返几粮。不想移除就点「关闭」。")
	if element == null and app.model.state.profile.cleared.is_empty() and b.phase == "prep" and b.guardians.is_empty():
		element = app.modal.find_child("CampaignLevel_G001",true,false)
		h = Rules.hint("M00","element","一起守住第一块萝卜田吧！")
	if element == null: return {}
	h.element = element
	return h


func encounter_allowed(b: Dictionary) -> bool:
	return not garden and app.model.state.settings.tutorial and not app.guide_seen("skip.main") \
		and app.model.is_balance_v2() and app.model.campaign.positions.has(b.get("level","")) \
		and not app.preview and app.economy_dev==null and not app.save_failure and not app.store.blocked \
		and app.editor_test_backup.is_empty() and not app.model.terminal_payment_pending

func encounter_surface() -> bool:
	return not (app.modal_open or app.card_stage or app.arcade_hub_open or app.small_mode() or app.minimized_to_tray \
		or app.wave_outro_active() or is_instance_valid(app.battle_result_effect) \
		or (is_instance_valid(app.editor_layer) and app.editor_layer.visible)) and app.focused and app.main_view.is_visible_in_tree()

func wants_encounter_spawn() -> bool:
	var b: Dictionary=app.model.state.battle
	if b.get("phase")!="battle" or not encounter_allowed(b):return false
	if not encounter_surface():
		encounters.restored=false
		return false
	return true

func encounter_spawn(b: Dictionary,enemy: Dictionary) -> void:
	encounters.record(b,enemy,app.model.enemy_position(enemy),app.model.state.settings)

func owns_encounter_pause() -> bool:
	return not encounter_hold.is_empty() and is_same(encounter_hold,app.model.state.battle) and app.model.state.battle.phase=="battle"

func check_encounter() -> bool:
	var b: Dictionary=app.model.state.battle
	if encounters.sync(b):encounter_hold={}
	if not deferred_practice.is_empty() and (not is_same(b,deferred_practice) or b.get("wave",-1)!=deferred_practice_wave or b.get("phase")!="battle"):
		deferred_practice={}
	if not encounter_allowed(b) or b.get("phase")!="battle":
		if owns_encounter_pause() and not app.modal_open and not app.save_failure and not app.store.blocked:
			app.paused=false
			app.accumulator=0.0
		encounter_hold={}
		encounters.pending.clear()
		if b.get("phase")!="battle":encounters.restored=false
		return false
	if not encounter_surface():
		encounters.restored=false
		return false
	if owns_skill_pause():return false
	if not deferred_practice.is_empty() and not app.paused and app.aim_tool.is_empty():
		deferred_practice={}
		if try_skill_practice(1):return false
	# After an unseen interval, recover only live arrivals before the next tick.
	# While continuously visible, the resolver notifies inline with no repeated scan.
	encounters.recover_live(b,app.model)
	if encounters.pending.is_empty():return false
	if owns_encounter_pause():return true
	if app.paused or not app.aim_tool.is_empty():return false
	encounter_hold=b
	encounter_render_key=""
	app.paused=true
	app.accumulator=0.0
	return true

func accept_encounter() -> void:
	if not owns_encounter_pause() or not encounter_surface() or encounters.pending.is_empty():return
	if not encounter_allowed(encounter_hold):return
	var tip: String=encounters.pending[0].key
	if tip!=encounter_render_key:return
	encounter_render_key=""
	if Encounters.acknowledge(app.model.state.settings,tip):app.request_save()
	encounters.consume()
	if encounters.pending.is_empty():
		encounter_hold={}
		if not (app.modal_open or app.save_failure or app.store.blocked):
			app.paused=false
			app.accumulator=0.0
		clear()
		app.refresh_active_views()

func encounter_input(event: InputEvent) -> bool:
	if not owns_encounter_pause() or not encounter_surface() or not event is InputEventKey:return false
	# Space/Enter acknowledge once, never repeat-click into the next entry.
	if event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:accept_encounter()
	return true

func build_encounter_controls() -> void:
	encounter_blocker=Control.new()
	encounter_blocker.name="EnemyEncounterPause"
	encounter_blocker.mouse_filter=MOUSE_FILTER_STOP
	add_child(encounter_blocker)
	encounter_blocker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	encounter_card=Panel.new()
	encounter_card.mouse_filter=MOUSE_FILTER_IGNORE
	encounter_card.add_theme_stylebox_override("panel",frame)
	encounter_blocker.add_child(encounter_card)
	encounter_art=portrait.duplicate() as TextureRect
	encounter_card.add_child(encounter_art)
	encounter_title=line("",GREEN);encounter_title.reparent(encounter_card,false)
	encounter_copy=line("",INK);encounter_copy.reparent(encounter_card,false)
	encounter_copy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	encounter_count=line("",Color("8c6e4b"));encounter_count.reparent(encounter_card,false)
	encounter_ok=action("继续守护","EncounterOk",accept_encounter);encounter_ok.reparent(encounter_card,false)
	encounter_blocker.hide()

func present_encounter() -> void:
	bubble.hide()
	nod_badge.hide()
	var row: Dictionary=encounters.pending[0]
	var key: String=row.key
	var boss:=key.begins_with("boss.")
	var b: Dictionary=app.model.state.battle
	var m: RefCounted=app.model
	var definition: Dictionary=m.definition(row.actor,false)
	var art_key: String=definition.get("actor",row.actor)
	var actor=app.main_view.nodes.get(row.id)
	var where: Vector2=row.at
	if is_instance_valid(actor):where=actor.position
	var ground:=control_rect(app.main_view.board)
	var stamp: Array=[b.get("id",""),key,row.id,where,ground,m.state.settings.large_text,encounters.pending.size()]
	if encounter_render_key==key and encounter_draw_stamp==stamp and encounter_blocker.visible and visible:return
	encounter_render_key=key
	encounter_draw_stamp=stamp
	encounter_anchor=point_rect(where-Vector2(0,37),Vector2(36,49))
	var loc:=encounter_anchor.get_center() if encounter_anchor.has_area() else ground.get_center()
	var large: bool=m.state.settings.large_text
	var width:=minf(ground.size.x-14,438.0 if large else 394.0)
	var height:=170.0 if large else 145.0
	encounter_card.size=Vector2(width,height)
	encounter_card.position=Vector2(clampf(loc.x-width*.26,ground.position.x+7,ground.end.x-width-7),
		clampf(loc.y+66.0 if loc.y<ground.get_center().y else loc.y-height-60.0,ground.position.y+5,ground.end.y-height-5)).round()
	var name_text: String=definition.get("name",row.actor)
	var tip: String=Encounters.COPY.get(key,"")
	if boss:
		var spec: Dictionary=m.Mechanics.boss_spec(b.mechanics.boss,m.Balance.regional_boss_block_mode(b),b.level)
		name_text=spec.get("name","首领")
		tip=Encounters.BOSS_COPY[key.trim_prefix("boss.")]
		if key=="boss.lantern_warden" and m.has_method("m11_active") and m.m11_active() and "low_fog" not in b.get("mechanics",{}).get("rules",[]):
			tip=tip.trim_prefix("林雾会削弱远程物理攻击。")
		var mode: String=m.Balance.regional_boss_block_mode(b)
		if mode=="hold":tip+=" 大嘴能稳稳拦住它。"
		elif mode=="breakthrough":tip+=" 大嘴能拦住第一下，之后可能破阵。"
	# Regional bosses paint their own non-SpriteFrames body. Never show the
	# slime/roller fallback frame as a portrait for a visually unique leader.
	if boss:
		var boss_art: Texture2D=EncounterBossArt.art(EncounterBossArt.art_profile(b),"idle")
		encounter_art.texture=boss_art if boss_art else Kit.Journal.texture("color/trophy")
	else:
		var frames: SpriteFrames=actor.sprite.sprite_frames if is_instance_valid(actor) else app.art.actor_frames(art_key)
		if frames and frames.has_animation(&"idle") and frames.get_frame_count(&"idle")>0:
			encounter_art.texture=frames.get_frame_texture(&"idle",0)
		else:encounter_art.texture=portrait.texture
	encounter_art.position=Vector2(9,21)
	encounter_art.size=Vector2(63,66)
	encounter_title.text=("首领 · " if boss else "初见 · ")+name_text
	encounter_title.position=Vector2(79,12)
	encounter_title.add_theme_font_size_override("font_size",19 if large else 17)
	encounter_copy.position=Vector2(79,43)
	encounter_copy.size=Vector2(width-91,height-83)
	encounter_copy.add_theme_font_size_override("font_size",17 if large else 16)
	encounter_copy.text=guide_words(tip)
	encounter_count.position=Vector2(17,height-33)
	encounter_count.add_theme_font_size_override("font_size",14 if large else 13)
	encounter_count.text="战斗暂停" if encounters.pending.size()==1 else "战斗暂停 · %d位来客" % encounters.pending.size()
	encounter_ok.position=Vector2(width-111,height-37)
	encounter_ok.size=Vector2(97,27)
	encounter_ok.add_theme_font_size_override("font_size",15)
	modulate.a=1.0
	encounter_blocker.show()
	show()
	queue_redraw()

func owns_skill_pause() -> bool:
	return not practice_battle.is_empty() and is_same(practice_battle,app.model.state.battle) and app.model.state.battle.phase=="battle" and app.paused

func practice_slot() -> int:
	var b: Dictionary = app.model.state.battle
	var slot: int = b.tools.find("whistle_focus")
	if slot < 0 or not app.model.active_skill_ready_to_pay() or not app.model.tool_open("whistle_focus"): return -1
	var target: Dictionary = app.model.quick_tool_target("whistle_focus",Vector2.INF)
	if target.is_empty() or app.model.tool_preview("whistle_focus",target.point,target.id).is_empty(): return -1
	return slot

func try_skill_practice(previous_spawn: int) -> bool:
	var b: Dictionary = app.model.state.battle
	if b.phase!="battle" or b.wave not in [0,1] or previous_spawn>=2 or b.spawn_cursor<2 or not Rules.skill_course(app.model): return false
	if not encounter_surface():
		deferred_practice=b
		deferred_practice_wave=b.wave
		return false
	if app.paused or app.modal_open or app.small_mode() or app.arcade_hub_open or app.card_stage or app.minimized_to_tray or app.store.blocked or app.save_failure or not app.guide_enabled("main") or not app.editor_test_backup.is_empty(): return false
	if app.guide_seen("skill.cast") or app.guide_seen("skill.pass") or not app.guide_seen("skill.equip") or practice_slot()<0: return false
	practice_battle = b
	app.paused = true
	if app.notice_priority==0 and app.toast.text.begins_with("第1波开始"):
		app.clear_notice()
	app.refresh_active_views()
	return true

func finish_skill_practice(cast: bool) -> void:
	if not owns_skill_pause(): return
	practice_battle = {}
	app.cancel_aim()
	app.guide_checkpoint("skill.cast" if cast else "skill.pass")
	clear()
	if not app.modal_open and not app.save_failure and not app.store.blocked:
		app.paused = false
		app.accumulator = 0.0
		app.refresh_active_views()

func in_battle(b: Dictionary) -> Dictionary:
	if owns_skill_pause() and app.guide_enabled("main"):
		var slot := practice_slot()
		if slot>=0:
			var line := ("按 %s 瞄准豆车，再左键点来客脚下的路。" if app.model.new_skill_kit() else "按 %s 或点哨声瞄准，再左键点来客。") % ("Q" if slot==0 else "W")
			if not app.aim_tool.is_empty(): line="左键选目标。放完就继续。"
			return Rules.hint("skill.cast","tool",line,slot)

	if app.paused or not app.aim_tool.is_empty(): return {}
	if b.level == Rules.FIRST and b.wave == 0 and first_opening:
		if b.leaks > 0 or b.guardians.any(func(g):return g.hp < app.model.guardian_stats(g).hp) or opening_age >= 2.5:
			first_opening = false
		else:
			var paths := Rules.lanes(app.model)
			if paths.is_empty(): return {}
			return Rules.hint("M04","entry","守住这条路，漏过去的会扣仓库耐久。",paths[0])
	if b.level == Rules.FIRST and b.level not in app.model.state.profile.cleared and speed_prompt and not app.guide_seen("speed") and app.model.state.settings.main_speed_index == 0:
		return Rules.hint("speed","speed","点这里可以切换倍速，觉得慢就加速吧！",-1,"每点一次依次切 1.5×、2×、3×，再点回 1×。")
	if b.enemies.any(func(e):return e.has("boss") or e.get("throw_at",-1) >= 0 or e.get("charge_warning",0)>0 or e.get("cast_at",-1)>=0) or not b.get("seed_projectiles",[]).is_empty(): return {}
	return Rules.skill(app.model,app.guide_seen)

func finished(key: String) -> bool:
	return app.guide_seen(key) or collapsed.has("M05" if key == "wave.info" else key)

func preparation(b: Dictionary, selected: String) -> Dictionary:
	if b.level not in app.model.state.profile.cleared and selected.is_empty():
		if not b.get("form","").is_empty() and app.guide_seen("route.pick") and not finished("route.info"):
			return Rules.hint("route.info","route.info","改造选好啦！移到左上角图标看效果，点击查看已选卡片。")
		if Rules.skill_course(app.model) and (b.wave == 0 or b.wave == 1):
			if b.wave == 0 and app.guide_enabled("growth") and not app.guide_seen("growth") and not finished("talent.entry"):
				return Rules.hint("talent.entry","talent.entry","点开天赋树，看看金币能帮伙伴学些什么。")
			if not app.guide_seen("skill.cast") and not app.guide_seen("skill.pass"):
				if (not app.guide_seen("skill.equip") or "whistle_focus" not in b.tools) and app.model.tool_open("whistle_focus") and (app.model.uses_grain_skills() or not b.started or app.model.can_fill_intro_skill()):
					if not collapsed.has("skill.menu"):
						return Rules.hint("skill.menu","skill.menu","上波漏装了？现在可以补装，再打下一波。" if b.started else "点「主动技能」，先装一个技能试试。")
				elif b.wave == 0 and app.guide_seen("skill.equip"):
					if app.model.can_start():
						return Rules.hint("skill.start","start","布阵好了，开始守护。留 2 粮放豆车！" if app.model.new_skill_kit() else "布阵好了，开始守护。记得留 2 粮放哨声！")
					if Rules.deployable(app.model,"bigmouth"):
						return Rules.hint("skill.place","bigmouth","先选大嘴，放上草垫，再开始守护。")
		if b.level=="G003" and b.wave==1 and app.model.facilities_open() and not finished("facility"):
			var reserve: int = app.model.active_skill_food_cost() if not app.guide_seen("skill.cast") and "whistle_focus" in b.tools else 0
			var facility_affordable := Rules.lanes(app.model).any(func(lane): return app.model.facility_quote(lane,"pod_trap") + reserve <= b.food)
			if facility_affordable:
				return Rules.hint("facility","facility.menu","这波路上可以布陷阱。点路线设施看看。")
			var ripe := Rules.harvest(app.model)
			if not ripe.is_empty() and not collapsed.has("harvest"): return ripe
		if b.level=="G002" and b.wave==0 and b.guardians.is_empty() and not finished("levels.entry"):
			return Rules.hint("levels.entry","levels.entry","点战役关卡，可以回看打过的地图。")
		if b.level=="G002" and not b.guardians.is_empty():
			for guard in b.guardians:
				if guard.hp <= 0: continue
				if not finished("shift") and not collapsed.has("shift"):
					return Rules.hint("shift","guard","点守卫再点草垫能换位，右键可移除返粮。",guard.pad)
				if not finished("recall") and not collapsed.has("recall"):
					return Rules.hint("recall","guard","右键点守卫，看看移除后能返多少粮。",guard.pad)
	if Rules.skill_course(app.model) and b.wave==0 and not b.started and app.guide_seen("skill.equip") and not app.model.can_start() and not selected.is_empty() and app.model.stats(selected).damage>0:
		var pick := Rules.recommend(app.model,selected,Rules.lanes(app.model))
		if pick.pad>=0:
			return Rules.hint("skill.pad","pad","把它放在来路旁的草垫上。",pick.pad)
	var ordinary := Rules.prep(app.model,selected,finished)
	if not ordinary.is_empty():
		return ordinary
	if b.level not in ["G001","G002","G003"] and selected.is_empty() and not b.started:
		var ids := Rules.SKILL_LESSONS.keys()
		ids.reverse()
		for id in ids:
			var key: String = "skill."+id
			if not finished(key) and id not in b.tools and app.model.tool_open(id) and id in app.model.state.profile.tools:
				return Rules.hint(key,"skill.menu",Rules.SKILL_LESSONS[id])
	return {}

func has_prep_followup() -> bool:
	var b: Dictionary = app.model.state.battle
	if b.phase != "prep" or not app.guide_enabled("main") or not app.model.is_balance_v2() or b.level not in app.model.campaign.positions:
		return false
	if not app.editor_test_backup.is_empty(): return false
	var h := preparation(b, app.main_view.selected)
	return not h.is_empty() and not collapsed.has(h.id)

func wants_mechanic_hint() -> bool:
	var b: Dictionary=app.model.state.battle
	return MechanicGuide.can_show(b) and encounter_allowed(b) and not app.model.campaign.overrides.has(b.get("level",""))

func select_mechanic_hint(b: Dictionary) -> Dictionary:
	if not wants_mechanic_hint() or not encounter_surface() or app.main_view.dragging or get_viewport().gui_is_dragging() or not app.aim_tool.is_empty():return {}
	var fresh_stamp:=MechanicGuide.cache_stamp(b)
	fresh_stamp.append_array(app.model.state.settings.get(MechanicGuide.SETTING,[]))
	if fresh_stamp!=mechanic_stamp:
		mechanic_stamp=fresh_stamp
		mechanic_hint=MechanicGuide.select(app.model,func(key:String)->bool:return MechanicGuide.acknowledged(app.model.state.settings,key))
	return mechanic_hint

func select_hint(b: Dictionary) -> Dictionary:
	var v: Control = app.main_view
	if app.arcade_hub_open and not app.small_mode() and not app.card_stage and not app.card_cabinet_loading and app.arcade_hub.is_visible_in_tree():
		if app.modal_open or app.save_failure or app.store.blocked or app.toast_time>0 or not app.guide_enabled("arcade") or app.guide_seen("arcade"): return {}
		var entry := Rules.hint("arcade","element","")
		entry.element = app.arcade_hub.cta
		return entry
	if not app.guide_enabled("main"):return select_mechanic_hint(b)
	if not app.model.is_balance_v2() or b.level not in app.model.campaign.positions: return {}
	if app.card_stage or app.arcade_hub_open or not v.is_visible_in_tree() or app.small_mode() or app.minimized_to_tray: return {}
	if app.save_failure or app.store.blocked or app.model.terminal_payment_pending or is_instance_valid(app.battle_result_effect): return {}
	if owns_skill_pause() and not app.modal_open: return in_battle(b)
	if app.toast_time > 0 or v.board.has_node("BattleFailureFloat") or v.show_order_intro() or not app.editor_test_backup.is_empty(): return {}
	if app.modal_open: return in_modal(b)
	if get_viewport().gui_is_dragging() or v.dragging or not app.aim_tool.is_empty(): return {}
	if v.selected_guard_id>=0:
		if b.phase=="prep" and b.level=="G002" and b.level not in app.model.state.profile.cleared and not finished("shift"):
			for index in app.model.map_data().pads.size():
				if not b.guardians.any(func(g):return g.pad==index):
					return Rules.hint("destination","pad","点空草垫挪过去，点另一位守卫就能互换。",index)
		return {}
	if b.phase == "prep":
		# Placement eligibility is static between transactions. Always re-read
		# visible geometry; never recompute six cards' ranges on an idle frame.
		var stamp := hash([b.wave,b.food,b.guardians,b.plots,b.get("plot_crops",[]),b.commands_left,v.selected,
			b.get("form",""), b.harvest_count,b.tools,b.facilities,app.guide_flags, app.model.state.profile.cleared.size()])
		if last_prep_frame < 0 or prep_key != stamp:
			cached_prep = preparation(b,v.selected)
			last_prep_frame = Engine.get_process_frames()
			prep_key = stamp
		return select_mechanic_hint(b) if cached_prep.is_empty() else cached_prep
	if b.phase == "battle": return in_battle(b)
	return {}

func update_guide(dt: float) -> void:
	if owns_encounter_pause() and encounter_surface() and not encounters.pending.is_empty():
		present_encounter()
		return
	if is_instance_valid(encounter_blocker) and encounter_blocker.visible:
		encounter_blocker.hide()
		clear()
	var b: Dictionary = app.model.state.battle
	if not practice_battle.is_empty() and (not owns_skill_pause() or not app.guide_enabled("main")):
		practice_battle = {}
	if not is_same(current_battle,b):
		if not current_battle.is_empty():
			watch_kill = false
			first_opening = false
			speed_prompt = false
		current_battle = b
		last_prep_frame = -1
		nod_time = 0
		collapsed.clear()
		offered.clear()
		clear()
		if b.get("level","") != route_failed:
			losses = 0
			route_failed = ""
			last_loss = {}
	var h := select_hint(b)
	if watch_kill and b.get("kills",0) > 0:
		watch_kill = false
		if b.level==Rules.FIRST and b.phase=="battle" and app.guide_enabled("main") and not app.model.state.settings.reduced_motion:
			nod_time = .38
	if h.is_empty() and nod_time>0 and not app.modal_open and app.focused and not app.paused and b.phase=="battle" and app.toast_time<=0 and app.main_view.is_visible_in_tree() and not app.small_mode() and app.guide_enabled("main") and not app.model.state.settings.reduced_motion:
		if not current.is_empty(): clear()
		nod_time = maxf(0,nod_time-dt)
		var board := control_rect(app.main_view.board)
		nod_badge.position = board.position + Vector2(50,12+5*sin(nod_time*PI/.38))
		nod_badge.size = Vector2(44,44)
		nod_badge.show()
		bubble.hide()
		modulate.a = minf(nod_time*12,1.0)
		show()
		return
	nod_badge.hide()
	if h.get("id")=="M04" and app.focused: opening_age += minf(dt,.1)
	present(h,dt)

func present(h: Dictionary,dt: float) -> void:
	if h.is_empty() or collapsed.has(h.id):
		if visible: clear()
		return
	var rect := target_rect(h)
	if not rect.has_area():
		clear()
		return
	if current != h.id:
		clear()
		current = h.id
		raw_copy = ""
		chapter = "garden" if garden else "arcade" if current=="arcade" else "main"
		bubble.visible = current != "arcade"
		close_button.text = "知道了" if current.begins_with("mechanic.") else ("继续" if current=="skill.cast" else "收起")
		skip_button.visible=not current.begins_with("mechanic.")
		show()
		pulse_time = 0.0
	if current in ["M01","M02","M03","healer_first","shortage"]:
		app.main_view.hint.text = "右键取消选中" if current == "M02" else "右键守卫查看属性 / 移除"
		hint_hidden = true
	var reduced: bool = app.model.state.settings.reduced_motion
	var large: bool = app.model.state.settings.large_text
	var active: bool = app.companion_window.has_focus() if garden else app.focused and not app.main_view.dragging
	if active:
		hint_time += minf(dt,.1)
	if hint_time >= .45:
		if current in Rules.LATER or current.begins_with("skill.") and Rules.SKILL_LESSONS.has(current.trim_prefix("skill.")): offered[current] = true
		elif current in DISCOVERIES: offered[DISCOVERIES[current]] = true
		elif current == "refund": offered["recall"] = true
	if (current in DISCOVERIES or (current.begins_with("skill.") and Rules.SKILL_LESSONS.has(current.trim_prefix("skill.")))) and hint_time >= 5.0 and not bubble.get_rect().has_point(get_local_mouse_position()):
		fold()
		return
	if hint_time >= 6 and hint_time < 6.6 and not reduced:
		pulse_time = sin((hint_time-6)*PI/.6)
		queue_redraw()
	elif pulse_time != 0:
		pulse_time = 0.0
		queue_redraw()
	if hint_hidden and app.main_view.phase_goal.text=="从右侧招募，点草垫布阵":
		app.main_view.phase_goal.text = "目标 · 守住仓库"
	var value: String = h.extra if hint_time >= 12 and not h.extra.is_empty() else h.copy
	if current=="arcade":
		if rect != anchor:
			anchor = rect
			tail = PackedVector2Array()
			queue_redraw()
	elif value != raw_copy or last_size != size or rect != last_target or large != last_large:
		last_target = rect
		layout_hint(value,large,rect,h.target)
		if garden: app.update_passthrough()
	modulate.a = 1.0 if reduced or garden else minf(hint_time/.15,1.0)
	if nod_time > 0:
		nod_time = maxf(nod_time-dt,0)
		portrait.position.y = 14 if reduced else 14 + 4*sin(nod_time*PI/.38)

# Called at the actual display boundary, before manual font measurement/wrapping;
# raw_copy remains the source stamp so a renamed label is not relaid-out every frame.
func guide_words(value:String)->String:
	return value

func layout_hint(value: String, large: bool, rect: Rect2, target: String) -> void:
	anchor = rect
	raw_copy = value
	value = guide_words(value)
	last_size = size
	last_large = large
	var px := (16 if large else 14) if garden else (20 if large else 18)
	var width := (266.0 if large else 246.0) if garden else (346.0 if large else 316.0)
	if current.begins_with("mechanic."):width=454.0 if large else 411.0
	var height := 70.0 if garden else (106.0 if large else 98.0)
	var inset := 48.0 if garden else 68.0
	var limit := width-inset-12.0
	var first := ""
	var second := ""
	for c in value:
		if not second.is_empty() or app.ui_theme.default_font.get_string_size(first+c,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
			if second.is_empty() and c in "，。！？、：":
				second = first.right(1)
				first = first.left(-1)
			second += c
		else: first += c
	copy.add_theme_font_size_override("font_size",px)
	copy.text = first + ("\n"+second if not second.is_empty() else "")
	copy.position = Vector2(inset,36)
	copy.size = Vector2(limit,height-43.0)
	title.add_theme_font_size_override("font_size",16 if large else 15)
	title.position = Vector2(inset,9)
	portrait.position = Vector2(6,14)
	portrait.size = Vector2(40,42) if garden else Vector2(58,64)
	var btn_px := (13 if large else 12) if garden else (15 if large else 14)
	for button in [close_button,skip_button]:
		button.add_theme_font_size_override("font_size", btn_px)
	if garden:
		close_button.position = Vector2(width - 58, 9)
		close_button.size = Vector2(48, 25)
		skip_button.position = Vector2(width - 140, 9)
		skip_button.size = Vector2(76, 25)
	else:
		close_button.position = Vector2(width-64,8)
		close_button.size = Vector2(52,27)
		skip_button.position = Vector2(width-153,8)
		skip_button.size = Vector2(82,27)
	bubble.size = Vector2(width,height)
	var center := rect.get_center()
	var x := clampf(center.x-width*.5,12,size.x-width-12)
	# Keep the arrival at the lower-left road mouth visible during the lesson.
	# The leftmost slot still gets a short, vertical pointer within its button.
	if current=="skill.cast" and rect.position.x<100:
		x = clampf(rect.end.x-46,12,size.x-width-12)
	if current == "route.pick":
		var box := control_rect(app.active_box)
		x = clampf(box.position.x if box.has_area() else rect.position.x,12,size.x-width-12)
	var y := clampf(center.y-height*.5,12,size.y-height-12)
	var above := Vector2(x,rect.position.y-height-18)
	var below := Vector2(x,rect.end.y+18)
	var left := Vector2(rect.position.x-width-18,y)
	var right := Vector2(rect.end.x+18,y)
	var options := [above,below,left,right]
	if garden:
		options = [left,above,below,right] if current=="garden.pet" else [below,right,above,left] # 气泡让开院门招牌和小屋。
	elif current=="M04": options = [below,above,right,left]
	elif current=="heal.pad":
		options = [below,above,right,left]
		var guards: Array = app.model.state.battle.get("guardians", []).filter(func(g): return g.hp > 0)
		var clear_options: Array = options.filter(func(pos):
			var box := Rect2(pos, bubble.size)
			return not guards.any(func(g): return box.intersects(point_rect(app.model.pad_position(g.pad) - Vector2(0,25), Vector2(40,42)))))
		if not clear_options.is_empty(): options = clear_options + options
	elif current=="skill.equip": options = [right,below,above,left]
	elif current in ["refund","route.pick","skill.ready"]: options = [above,below,left,right]
	elif target=="element": options = [right,left,above,below]
	elif target in ["talent.entry","levels.entry","guard"]: options = [below,above,left,right]
	elif target=="route.info": options = [right,below,left,above]
	# Start and speed sit below the crop panel; allow the bubble over the panel so
	# they can use the same short tail as any target with room directly above it.
	elif target not in ["pad","tool","entry","start","speed","skill.menu"]: options = [left,right,above,below]
	var safe := Rect2(Vector2.ZERO,size).grow(-10)
	bubble.position = Vector2(x, 96)
	tail = PackedVector2Array()
	if target == "board":
		anchor = Rect2()
	else:
		for option in options:
			if not safe.encloses(Rect2(option,bubble.size)): continue
			bubble.position = option
			var vertical: bool = option == above or option == below
			var edge: Vector2 = (option + Vector2(clampf(center.x-option.x,21,width-21),height-2 if option==above else 2)) if vertical else (option + Vector2(width-2 if option==left else 2,clampf(center.y-option.y,21,height-21)))
			var axis := Vector2.RIGHT if vertical else Vector2.DOWN
			var side := Vector2.DOWN if option == above else Vector2.UP if option == below else Vector2.RIGHT if option==left else Vector2.LEFT
			tail = PackedVector2Array([edge - axis*10,edge + side*13,edge + axis*10])
			break
	queue_redraw()

func _draw() -> void:
	if is_instance_valid(encounter_blocker) and encounter_blocker.visible:
		var field:=control_rect(app.main_view.board)
		draw_rect(field,Color(.18,.12,.06,.12))
		if encounter_anchor.has_area():
			outline.border_color=Color("ffe5a5")
			draw_style_box(outline,encounter_anchor.grow(1).intersection(field))
		return
	if not anchor.has_area(): return
	if current!="M04":
		outline.border_color = Color("ffed9c")
		draw_style_box(outline,anchor.grow(6+pulse_time*3))
		outline.border_color = GREEN
		draw_style_box(outline,anchor.grow(3+pulse_time*3))
	if tail.size() == 3:
		draw_colored_polygon(tail,PAPER)
		draw_polyline(tail,OUTSIDE,2,true)

func update_garden(view: Control, dt: float) -> void:
	var reward_active: bool = app.resource_badges.is_visible_in_tree() and app.resource_badges.get_child_count()>0
	if reward_active or not app.guide_enabled("garden") or not app.garden_idle() or not app.garden_surface_visible() or app.manage_open() \
			or app.modal_open or app.shop_open() or app.toast_time>0 or app.store.blocked or app.save_failure or app.minimized_to_tray \
			or view.garden_quick_bar.visible or view.pressed or view.dragging or is_instance_valid(view.play_leaf) or app.window_drag_handle != null:
		if visible: clear()
		return
	var h := Rules.garden(app.model,app.guide_seen)
	if not h.is_empty():
		h.element = view.character if h.index<0 else view.garden_scene.beds[h.index]
	present(h,dt)
