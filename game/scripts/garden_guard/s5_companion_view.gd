extends Control
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const ResultPanel = preload("res://scripts/garden_guard/s5_arcade_result_panel.gd")
const SeedCatalog = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const SlotView=preload("res://scripts/garden_guard/s5_slot_view.gd")
const LegacyArcadeView=preload("res://scripts/garden_guard/s5_arcade_legacy_view.gd")
const NoticeStyle=preload("res://scripts/garden_guard/s5_notice_style.gd")
const CabinetSounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const CompanionToy = preload("res://scripts/garden_guard/s5_companion_toy.gd")
const PetLife = preload("res://scripts/garden_guard/s5_pet_life.gd")
const PetProfiles = preload("res://scripts/garden_guard/s5_pet_profiles.gd")
const GardenScene = preload("res://scripts/garden_guard/s6_garden_scene.gd")
const CrispBox = preload("res://scripts/garden_guard/s6_crisp_box.gd")
const YardArt = preload("res://scripts/garden_guard/s6_yard_art.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const GARDEN_MENU_TIP := "小院管理中心 · 管理田地、查看仓库和伙伴、调整设置"
class FoodButton extends Button:
	var food_id := "snack"
	func _get_drag_data(_at: Vector2) -> Variant:
		var preview=TextureRect.new();preview.texture=icon;preview.custom_minimum_size=Vector2(40,40);preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;set_drag_preview(preview);return {"food":food_id}
class LifeTarget extends Control:
	var owner_view: Control
	func _has_point(at: Vector2) -> bool:
		if not is_instance_valid(owner_view.pet_life) or owner_view.app.shop_open() or is_dragging_food():
			return Rect2(Vector2.ZERO, size).has_point(at)
		var pet = owner_view.pet_life
		if pet.prop_at(position + at):
			return false
		var sleeping: bool = owner_view.app.model.state.camp.sleep or pet.state in ["sleep", "desk_sleep", "rest", "rock"]
		var top: float = 68.0 if sleeping else pet.config.head + 110.0
		if owner_view.app.model.state.camp.life_clip == "held":
			top -= 11.0
		return Rect2(Vector2(18, top), Vector2(108, 134 - top)).has_point(at)

	func is_dragging_food() -> bool:
		var data: Variant = get_viewport().gui_get_drag_data()
		return data is Dictionary and data.has("food")

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return not owner_view.app.shop_open() and data is Dictionary and data.get("food") is String and owner_view.food_available(data.food)
	func _drop_data(at: Vector2, data: Variant) -> void:
		if is_instance_valid(owner_view.pet_life):
			owner_view.pet_life.offer_food(data.food, position + at)
		else:
			owner_view.feed_selected(data.food)
## A shared child of each game's own viewport (the pack shop uses the main window).
## Intercept before GUI picking and before the flight view's right-button action.
class ArcadeVolumePanel extends Panel:
	var consumed_button := MOUSE_BUTTON_NONE

	func _input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			return
		if consumed_button == event.button_index:
			consumed_button = MOUSE_BUTTON_NONE
			if not event.pressed:
				get_viewport().set_input_as_handled()
				return
		if not event.pressed or not is_visible_in_tree():
			return
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(Vector2.ZERO, size).has_point(local):
			# Leave left press/drag/release to HSlider, even if the drag ends outside.
			if event.button_index == MOUSE_BUTTON_LEFT:
				return
		else:
			var icon := get_parent().get_node_or_null("ArcadeToolbar/Volume") as Button
			if icon != null and event.button_index == MOUSE_BUTTON_LEFT:
				var point: Vector2 = icon.get_global_transform_with_canvas().affine_inverse() * event.position
				if Rect2(Vector2.ZERO, icon.size).has_point(point):
					return
			hide()
		consumed_button = event.button_index
		get_viewport().set_input_as_handled()

	func toggle() -> void:
		if not visible:
			# z_index changes drawing, not GUI picking. Some games add controls later.
			move_to_front()
		visible = not visible

class GardenGlyph extends Control:
	## Small runtime glyph for the one quick-bar entry without painted art.
	var kind := ""
	func _draw() -> void:
		var ink := Color("5c4229")
		if kind == "keyboard":
			var box := Rect2(Vector2(3, 6), Vector2(16, 11))
			draw_rect(box, ink, false, 1.4)
			for row in range(3):
				for column in range(4):
					draw_circle(box.position + Vector2(3 + column * 3.3, 3 + row * 3.1), 0.9, ink)
			draw_rect(Rect2(box.position + Vector2(3, 8), Vector2(10, 1.6)), ink)

class ReactionOverlay extends Control:
	var owner_view: Control
	func _draw() -> void:
		var c=owner_view.app.model.state.camp
		var foot=owner_view.foot_position()
		var goals = owner_view.app.model.camp_goals
		var actor: String = c.selected_companion_id
		var reduced: bool = owner_view.app.model.state.settings.reduced_motion
		var desktop := is_instance_valid(owner_view.pet_life)
		var trim: String = goals.REACTIONS.get(actor, {}).get("trim", "")
		if not goals.affection_pose.is_empty():
			var heart = owner_view.app.art.texture("heart_icon" if desktop or trim.is_empty() else trim)
			if actor == "bell":
				draw_chime(foot + Vector2(36, -105), Color("ab7339"))
			elif heart:
				var extent := 24.0 if goals.affection_pose == "close" else 18.0
				draw_texture_rect(heart, Rect2(foot + Vector2(27, -119), Vector2.ONE * extent), false)
		elif actor == "bell" and owner_view.encounter_clock > .55 and owner_view.encounter_clock < 1.5:
			draw_chime(foot + Vector2(36, -105), Color("ab7339"))
		elif c.life_clip in ["pet_start","pet_loop","pet_end"]:
			var heart=owner_view.app.art.texture("heart_icon")
			var drift := 0.0 if reduced else sin(c.life_elapsed * 4) * 2
			if actor == "bell":
				draw_chime(foot + Vector2(36, -103), Color("ab7339"))
			elif heart:
				draw_texture_rect(heart,Rect2(foot+Vector2(26,-116-drift),Vector2(24,24)),false)
		elif c.life_clip=="eat":
			var food_id: String = goals.reaction_food
			var food = owner_view.app.art.texture(owner_view.food_alias("snack" if food_id.is_empty() else food_id))
			var drift := 0.0 if reduced else sin(c.life_elapsed * 8) * 2
			if food:
				var pet = owner_view.pet_life
				var contact := Vector2(0, -66)
				var extent := 24.0
				if is_instance_valid(pet):
					if pet.visual.get("eat_baked", false) or pet.meal_left <= 0.0:
						return
					var elapsed: float = .96 - pet.meal_left
					var mouth: Vector2 = pet.food_contact()
					var center: Vector2 = pet.meal_origin.lerp(mouth, smoothstep(0.0, .28, elapsed))
					extent = 18.0 * (1.0 - smoothstep(.19, .96, elapsed))
					draw_texture_rect(food, Rect2(center - Vector2.ONE * extent * .5, Vector2.ONE * extent), false)
				else:
					var center: Vector2 = foot + contact + Vector2(drift, 0)
					if is_instance_valid(owner_view.sprite) and owner_view.app.art.has_method("m16_life_active") and owner_view.app.art.m16_life_active():
						var at := PetProfiles.mouth_global(actor, owner_view.sprite, owner_view.app.art)
						if at.is_finite():
							center = get_global_transform().affine_inverse() * at
							extent *= 1.0 - smoothstep(.26, .94, float(c.life_elapsed))
					if extent > .01:
						draw_texture_rect(food, Rect2(center - Vector2.ONE * extent * .5, Vector2.ONE * extent), false)
		elif not desktop and (c.life_clip == "play" or owner_view.favorite_celebration()):
			var color := Color("5a8647") if actor == "healer" else Color("ab7339")
			if actor == "bell":
				draw_chime(foot + Vector2(36, -103), color)
			elif not trim.is_empty():
				var mark: Texture2D = owner_view.app.art.texture(trim)
				if mark != null:
					var rise := 0.0 if reduced else 6 * smoothstep(0.0, .55, c.life_elapsed)
					draw_texture_rect(mark, Rect2(foot + Vector2(29, -104 - rise), Vector2(23, 23)), false)
			else:
				for offset in [Vector2(30, -106), Vector2(42, -94)]:
					var center: Vector2 = foot + offset
					draw_line(center - Vector2(4, 0), center + Vector2(4, 0), color, 2, true)
					draw_line(center - Vector2(0, 4), center + Vector2(0, 4), color, 2, true)
	func draw_chime(at: Vector2, color: Color) -> void:
		for radius in [6.0, 11.0]:
			draw_arc(at, radius, -.92, .92, 10, color, 2, true)
	var was_drawing := false
	func _process(_dt: float) -> void:
		var c: Dictionary = owner_view.app.model.state.camp
		var goals = owner_view.app.model.camp_goals
		var drawing: bool = not goals.affection_pose.is_empty() or c.life_clip in ["pet_start", "pet_loop", "pet_end", "eat", "play"] or owner_view.favorite_celebration() or owner_view.encounter_clock > .55
		if drawing or was_drawing:
			queue_redraw()
		was_drawing = drawing
var app: Node
var sprite: AnimatedSprite2D
var pet_life: Node2D
var pet_reward_cooldowns := {}
var focus_session := preload("res://scripts/garden_guard/s6_focus_session.gd").new()
var head_press := false
var stroke_distance := 0.0
var stroke_turns := 0
var stroke_direction := 0.0
var last_pointer := Vector2i.ZERO
var layout_key=""
var actor_key=""
var shop_pressed = false
var shop_dragged = false
var shop_down = Vector2i.ZERO
var shop_window_down = Vector2i.ZERO
var dragging=false
var pressed=false
var down := Vector2i.ZERO
var window_down := Vector2i.ZERO
var held_for=0.0
var pet_started=false
var hold_attempted := false
var wish_label: Label
var farm_label: Label
var activity_label: Label
var activity_tip: Label
var crop_picture: TextureRect
var planter_picture: TextureRect
var character: Control
var buttons=[]
var cached_polygon=PackedVector2Array()
var polygon_frame=-1
var was_activity=false
var wish_counters=[]
var wish_action: Label
var silhouette_cache={}
var quick_bar: HBoxContainer
var quick_crop: Button
var result_was_shown=false
var garden_menu_button: Button
var garden_plot_button: Button
var production_button: Button
var garden_scene: Control
var garden_guide: Control
var visitor_chip: Button
var garden_quick_tab: Button
var garden_quick_bar: Container
var garden_quick_hold := 0.0
var garden_quick_tween: Tween
var garden_decor := {}
var pose_revision := -1
var play_leaf: TextureRect
var leaf_held := false
var leaf_time := 0.0
var leaf_linger := 0.0
var leaf_side := 0.0
var toy_kind := ""
var toy_art: Control
var toy_spin := 0.0
var release_position := Vector2.ZERO
var screen_facing := 0.0
var overlay_visual_elapsed := 0.0
var typing_cursor := Vector2.INF
var presence := ""
var encounter_delay := 15.0
var encounter_clock := 0.0
var encounter_sprite: AnimatedSprite2D

const TypingView = preload("res://scripts/garden_guard/s5_typing_view.gd")
const LEFT_FACING_PETS := ["bigmouth", "bell"]
var typing_view: Control
var pending_arcade_coins := 0
## 结算页是否在场：app 用它压掉扑在纸面上的金币浮动层。
var result_page_open := false
var record_announced := false
var bubble_symbols := false
var bubble_light_fx := false
var cabinet_sounds := CabinetSounds.new()

func activity_open() -> bool:return not app.typing_mode() and (not app.model.state.camp.activity.is_empty() or not app.model.state.camp.get("activity_result",{}).is_empty())
func setup(controller: Node) -> void:
	app=controller
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func window_factor() -> float:return app.companion_window.size.x/float(app.companion_window.content_scale_size.x)
func foot_position() -> Vector2:
	if app.typing_mode():return Vector2(TypingView.GUARD_X, TypingView.FLOOR_Y)
	if activity_open():return Vector2(app.model.state.camp.activity.get("pet_x",160),194)
	if app.model.state.mode=="garden":return Vector2(398,242)
	return pet_life.foot() if is_instance_valid(pet_life) else PetLife.ORIGIN

func furniture_captured() -> bool:
	return is_instance_valid(pet_life) and pet_life.furniture_captured()

func cancel_furniture_drag() -> void:
	if is_instance_valid(pet_life):
		pet_life.cancel_furniture_drag()

func clear_view() -> void:
	typing_view = null
	typing_cursor = Vector2.INF
	overlay_visual_elapsed = 0.0
	if is_instance_valid(pet_life):
		pet_life.interrupt()
		cancel_furniture_drag()
		pet_life.interrupt()
		if dragging:
			cancel_character_gesture()
		if pressed and pet_started:
			app.model.camp_goals.end_pet()
	pet_life = null
	quick_bar = null
	quick_crop = null
	pressed = false
	dragging = false
	stop_leaf_play()
	end_encounter()
	for child in get_children():remove_child(child);child.queue_free()
	result_page_open = false
	buttons=[];wish_label=null;farm_label=null;activity_label=null;activity_tip=null;crop_picture=null;planter_picture=null;sprite=null;character=null;	garden_menu_button=null
	garden_plot_button = null
	production_button = null
	garden_scene = null
	garden_guide = null
	visitor_chip = null
	garden_quick_tab = null
	# The collapse tween outlives the bar; stop it before the nodes go away.
	if is_instance_valid(garden_quick_tween):
		garden_quick_tween.kill()
	garden_quick_tween = null
	garden_quick_bar = null
	garden_decor.clear()
func add_button(text: String, rect: Rect2, action: Callable, alias: String = "") -> Button:
	var btn=app.button(self,text,rect,action,alias);btn.add_theme_font_size_override("font_size",13);btn.focus_mode=Control.FOCUS_NONE;btn.z_index=20;buttons.append(btn);return btn
const FooterSkin = preload("res://scripts/garden_guard/arcade_footer_skin.gd")

func add_arcade_toolbar(parent: Control, right: float, top: float, height: float = 32,
		extras: Array = [], include_exit: bool = true, hd_footer: bool = false) -> void:
	var items := extras.duplicate()
	var kind: String = app.model.state.camp.activity.get("kind", "")
	var audio_kind: String = app.arcade_audio_kind()
	var exit_text := "结束并结算"
	if kind == "play_pea":exit_text = "退出并放弃未完成局"
	elif kind.is_empty() or kind in Arcade.Slots.NAMES:exit_text = "返回"
	var volume_panel := build_arcade_volume_panel(parent, audio_kind, right, top, height)
	items.append(["Minimize", "最小化窗口", app.minimize_arcade_window])
	items.append(["Volume", "本小游戏音量设置", volume_panel.toggle])
	if include_exit:
		items.append(["Exit", exit_text, func(): exit_activity.call_deferred()])
	var is_marble_crown := hd_footer and kind == "play_marble" and top < 100.0
	var btn_w := 24.0 if is_marble_crown else 36.0
	var gap := 1.0 if is_marble_crown else 6.0
	var row := HBoxContainer.new()
	row.name = "ArcadeToolbar"
	row.z_index = 35
	row.position = Vector2(right - (btn_w * items.size() + gap * (items.size() - 1)), top)
	if audio_kind == "play_pack":
		# 卡包工具条右侧还有独立退出键；左对齐面板，避开顶部结算票据。
		volume_panel.position.x = row.position.x
	row.add_theme_constant_override("separation", int(gap))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	for item in items:
		var button: Button = app.button(row, "", Rect2(), item[2])
		button.name = item[0]
		button.tooltip_text = item[1]
		button.accessibility_name = item[1]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(btn_w, height)
		if hd_footer:
			var tool_family := "pin_tool" if kind == "play_pinball" else ("obsidian_crown" if is_marble_crown else ("stone_tool" if kind == "play_marble" else "tool"))
			FooterSkin.dress(button, tool_family)
			if is_marble_crown:
				button.set_meta("icon_ink", Color("dfc98e"))
			elif kind == "play_marble":
				button.set_meta("icon_ink", Color("36200b"))
			button.draw.connect(FooterSkin.icon.bind(button, item[0]))
		else:
			dress_arcade_toolbar_button(button, item[0])

func dress_arcade_toolbar_button(button: Button, icon: String) -> void:
	button.add_theme_stylebox_override("normal", Kit.Journal.style("btn_round_secondary_normal"))
	button.add_theme_stylebox_override("disabled", Kit.Journal.style("btn_round_secondary_disabled"))
	button.add_theme_stylebox_override("hover", Kit.Journal.style("btn_round_secondary_hover"))
	button.add_theme_stylebox_override("pressed", Kit.Journal.style("btn_round_secondary_pressed"))
	button.add_theme_stylebox_override("hover_pressed", Kit.Journal.style("btn_round_secondary_pressed"))
	button.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(14))
	button.draw.connect(draw_arcade_icon.bind(button, icon))

func build_arcade_volume_panel(parent: Control, kind: String, right: float, top: float, height: float) -> ArcadeVolumePanel:
	const WIDTH := 204.0
	const HEIGHT := 65.0
	var panel := ArcadeVolumePanel.new()
	panel.name = "ArcadeVolumeSettings"
	panel.z_index = 36
	panel.position = Vector2(right - WIDTH, top + height + 6 if top < 100 else top - HEIGHT - 6)
	panel.size = Vector2(WIDTH, HEIGHT)
	var panel_style := Kit.Journal.style("panel_paper")
	panel.add_theme_stylebox_override("panel", panel_style if panel_style != null else Kit.Journal.style("seg_track"))
	parent.add_child(panel)
	var caption: Label = app.label(panel, "", Vector2(12, 6), 13)
	caption.add_theme_color_override("font_color", Kit.INK)
	var slider := HSlider.new()
	slider.name = "ArcadeVolumeSlider"
	slider.position = Vector2(12, 33)
	slider.size = Vector2(WIDTH - 24, 24)
	panel.add_child(slider)
	app.bind_volume_slider(slider, caption, kind, "本小游戏音量")
	Kit.Journal.dress_slider(slider)
	panel.hide()
	return panel

func arcade_volume_has_focus() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus != null and focus.name == "ArcadeVolumeSlider"

func draw_arcade_icon(button: Button, icon: String) -> void:
	var center := (button.size * .5).floor()
	var ink: Color = button.get_meta("icon_ink", Color("563a2c"))
	if icon == "Exit":
		button.draw_polyline(PackedVector2Array([center + Vector2(-1, -7), center + Vector2(-7, -7), center + Vector2(-7, 7), center + Vector2(-1, 7)]), ink, 2, true)
		button.draw_line(center + Vector2(-3, 0), center + Vector2(8, 0), ink, 2, true)
		button.draw_polyline(PackedVector2Array([center + Vector2(4, -4), center + Vector2(8, 0), center + Vector2(4, 4)]), ink, 2, true)
	elif icon == "Pause":
		button.draw_line(center + Vector2(-3, -6), center + Vector2(-3, 6), ink, 3.2, true)
		button.draw_line(center + Vector2(3, -6), center + Vector2(3, 6), ink, 3.2, true)
	elif icon == "Minimize":
		button.draw_line(center + Vector2(-7, 4), center + Vector2(7, 4), ink, 2, true)
	elif icon == "Settings":
		# 齿轮：八齿外圈 + 中心孔，线宽与其它窗口控制图标一致。
		for i in range(8):
			var a := TAU * i / 8.0
			var dir := Vector2.from_angle(a)
			button.draw_line(center + dir * 5.0, center + dir * 7.6, ink, 2.2, true)
		button.draw_arc(center, 5.0, 0, TAU, 20, ink, 2.0, true)
		button.draw_circle(center, 1.9, ink, true, -1, true)
	elif icon == "Volume":
		button.draw_colored_polygon(PackedVector2Array([
			center + Vector2(-8, -3), center + Vector2(-5, -3), center + Vector2(0, -7),
			center + Vector2(0, 7), center + Vector2(-5, 3), center + Vector2(-8, 3)]), ink)
		button.draw_arc(center, 5.0, -PI * .3, PI * .3, 10, ink, 1.4, true)
		button.draw_arc(center, 9.0, -PI * .3, PI * .3, 10, ink, 1.4, true)

func add_window_drag_region(parent: Control, rect: Rect2, show_hint: bool = true) -> Control:
	var handle := Control.new()
	handle.name = "WindowDragHandle"
	handle.position = rect.position
	handle.size = rect.size
	parent.add_child(handle)
	app.enable_window_drag(handle,show_hint)
	return handle

func refresh() -> void:
	if app==null:return
	if app.model.state.mode=="main" and not (app.small_mode() and activity_open()):
		presence=""
		if get_child_count()>0:
			clear_view()
			layout_key=""
		return
	var c=app.model.state.camp
	var key := str([app.model.state.mode, c.activity.get("id", 0), c.get("activity_result", {}).get("id", 0), c.selected_companion_id])
	if app.model.state.mode not in ["pet", "garden"]:
		presence = ""
	if app.typing_mode():
		if app.typing_window_wait_until>0 and app.companion_window.visible:return
		var actor := TypingView.Actors.choice(app.model.state)
		if not is_instance_valid(typing_view):
			layout_key = key
			rebuild()
		elif typing_view.requested_actor != actor:
			typing_view.set_actor(app.art, actor)
		return
	if key!=layout_key:layout_key=key;rebuild()
	var previewing_actor: bool = app.shop_open() and app.shop_view.scope != "toys" and not app.shop_view.is_scene_target()
	if sprite!=null and sprite.sprite_frames!=null and not previewing_actor:
		if is_instance_valid(pet_life):
			pet_life.sync_body()
		else:
			var pose: StringName = c.life_clip
			var revision: int = app.model.camp_goals.animation_revision
			if not pose.is_empty() and (sprite.animation != pose or pose_revision != revision):
				pose_revision = revision
				sprite.play(pose)
				sprite.set_frame_and_progress(0, 0.0)
			if pose == "idle" or (not c.activity.is_empty() and c.activity.kind == "play_pea"):
				sprite.pause()
				sprite.frame = 2 if pose == "idle" and c.activity.is_empty() and fmod(c.life_elapsed, 9.0) > 8.75 else 0
			else:
				sprite.speed_scale = 0 if app.model.state.settings.reduced_motion else .7

	if not previewing_actor and sprite!=null and app.cosmetic_visuals!=null:
		var outfit: Dictionary = app.model.cosmetic_shop.outfit(app.model.state.profile, c.selected_companion_id)
		app.cosmetic_visuals.apply(sprite, c.selected_companion_id, "life", outfit, app.model.state.settings.reduced_motion)
		if is_instance_valid(pet_life):
			pet_life.sync_chicken_art(outfit)
	if is_instance_valid(quick_crop):
		update_quick_crop()
	if not previewing_actor and sprite != null and not activity_open() and not is_instance_valid(pet_life):
		update_reaction_pose()
	if is_instance_valid(garden_menu_button):
		garden_menu_button.tooltip_text = GARDEN_MENU_TIP if c.visitor.is_empty() else GARDEN_MENU_TIP + "\n有访客在等你"
	if is_instance_valid(garden_scene):garden_scene.refresh()
	if is_instance_valid(visitor_chip):
		var visitor: Dictionary=app.model.lookup(app.model.rules.visitors,c.visitor)
		visitor_chip.visible=not visitor.is_empty()
		if not visitor.is_empty():
			visitor_chip.text="访客 · "+String(visitor.name)
			visitor_chip.tooltip_text="接待 %s · 打开伙伴与访客" % visitor.name
	for slot in garden_decor:
		var picture: TextureRect = garden_decor[slot]
		var alias: String = c.decor_slots[slot]
		if picture.get_meta("alias", "") != alias:
			picture.set_meta("alias", alias)
			picture.texture = app.art.texture(alias) if not alias.is_empty() else null
	if wish_label!=null:
		var w=app.model.camp_goals.wish();wish_label.text=w.get("title","选心愿 · 种菜与伙伴互动")+(" · 领取" if app.model.camp_goals.ready() else "")
		for counter in wish_counters:counter.label.text="%d/%d" % [w.materials[counter.material]-app.model.camp_goals.need(counter.material),w.materials[counter.material]]
		if wish_action!=null and not w.is_empty():wish_action.text={"pet":"摸摸","feed":"喂点心","water":"浇水","visitor":"招呼","meal":"喂料理","play_pea":"接种子","play_ball":"弹球消砖"}[w.action]+(" ✓" if app.model.camp_goals.progress(w.id).action else "")
	if is_instance_valid(production_button):
		var plots: Array = app.model.camp_goals.production_plots()
		var ready := int(c.crop and c.remaining <= 0)
		for plot in plots:
			ready += int(not plot.crop_id.is_empty() and plot.remaining <= 0)
		var count := 1 + plots.size()
		production_button.text = "田地 %d 块" % count if ready == 0 else "田地 %d · 可收 %d" % [count, ready]
	if farm_label!=null:
		farm_label.text="播种" if not c.crop else "收获" if c.remaining<=0 else ("%s %d秒" % ["生长" if c.watered else "浇水 ·", ceili(c.remaining)])
		garden_plot_button.tooltip_text = "左键播种%s，右键换种" % app.model.crop_name(c.crop_id) if not c.crop else "左键收获" if c.remaining <= 0 else "本株已浇水" if c.watered else "左键浇水 · 生长缩短 15 秒"
		var material_alias: String = "crop_" + c.crop_id
		if c.crop and c.remaining>0:
			var fraction=1-c.remaining/app.model.camp_goals.production_seconds(c.crop_id)
			material_alias="s5_growth_"+c.crop_id if fraction>=1.0/3 else "sprout_icon"
		var profile: Dictionary = app.model.state.profile
		var plot_id: String = app.cosmetic_visuals.scene_equipped(profile, "scene_plot")
		var seed_id: String = app.cosmetic_visuals.scene_equipped(profile, "scene_seed")
		var show_packet: bool = not c.crop and not seed_id.is_empty()
		var reduced_motion: bool = app.model.state.settings.reduced_motion
		planter_picture.texture = app.cosmetic_visuals.garden_scene_image(profile, "scene_plot")
		planter_picture.material = ShaderFinishes18.neon_material("default", 1.0, reduced_motion, 1.0, true) if (plot_id == "m18_plot_neon" and AbstractSkins18.tube_revision()) else null
		crop_picture.texture = app.cosmetic_visuals.scene_texture("scene_seed", seed_id, c.crop_id) if show_packet else app.art.texture(material_alias)
		crop_picture.material = ShaderFinishes18.neon_material("default", 1.0, reduced_motion, 1.0, true) if (show_packet and seed_id == "m18_seed_neon" and AbstractSkins18.tube_revision()) else null
		crop_picture.visible = c.crop or show_packet
	if activity_label!=null and not c.activity.is_empty() and not Arcade.is_modern(c.activity):
		activity_label.text = "弹球消砖 · %d分 · ♥ %d" % [c.activity.score, c.activity.get("lives", 3)]
		if c.activity.kind=="play_ball":activity_label.text+=" · ♥%d" % c.activity.get("lives",3)
		var tip := "鼠标 / ← → / A D · 接住种子" if c.activity.kind=="play_pea" else "鼠标 / ← → / A D · 反弹球消砖"
		var has_feedback: bool = c.activity.get("feedback_for", 0) > 0 and not c.activity.feedback.is_empty()
		NoticeStyle.arcade_guide(activity_tip, c.activity.kind, c.activity.feedback if has_feedback else tip, has_feedback)
	queue_redraw()
func rebuild() -> void:
	clear_view();wish_counters=[];wish_action=null;pose_revision=-1;cached_polygon=PackedVector2Array();var c=app.model.state.camp;var activity=not c.activity.is_empty();var result=not c.get("activity_result",{}).is_empty();var garden=app.model.state.mode=="garden"
	if app.typing_mode():
		typing_view = TypingView.new()
		typing_view.name = "TypingGuard"
		add_child(typing_view)
		var settings: Dictionary = app.model.state.settings
		typing_view.setup(app.art, settings.typing_key_feedback, settings.reduced_motion, app.ui_theme.default_font,
			TypingView.Actors.choice(app.model.state))
		typing_view.set_feedback_level(settings.get("typing_feedback_level", "standard"))
		typing_view.set_desk_theme(settings.get("typing_desk_theme", "wood"))
		add_window_drag_region(self, Rect2(12, 10, TypingView.CANVAS.x - 24, TypingView.FLOOR_Y - 10), false)
		queue_redraw()
		return
	if activity and Arcade.Slots.is_slot(c.activity):
		var cabinet := SlotView.new()
		add_child(cabinet)
		# Add the handle before the cabinet controls so the toolbar stays clickable.
		var header: int = SlotView.FRUIT_HEADER if c.activity.kind == Arcade.Slots.FRUIT else 0
		add_window_drag_region(cabinet, Rect2(0, -header, SlotView.CANVAS.x, 50 + header))
		cabinet.setup(app,self)
		return
	if activity and c.activity.get("kind") == app.model.camp_goals.SkyProgress.KIND:
		var flight := preload("res://scripts/garden_guard/sky_view.gd").new()
		add_child(flight)
		flight.setup(app,self)
		return
	if activity and Arcade.is_modern(c.activity):
		var arena=app.modern_arcade_view_script().new() if c.activity.get("version")==4 else LegacyArcadeView.new();add_child(arena);arena.setup(app,self)
		# 将顶栏拖动区放在 arena 最底层，保证顶栏按钮（? / 暂停 / 最小化 / 音量 / 退出）和下拉弹层
		# 在 GUI 命中顺序上始终高于拖动区，同时保留顶栏空白和左右边缘拖动；
		# 现代泡泡龙仍按实机验收在窗口控制键左侧截止，连珠小径已在 setup_marble 内自建拖动层。
		if arena.get_node_or_null("WindowDragHandle") == null:
			var drag := Rect2(0, 0, arena.size.x, 52)
			if c.activity.has("bubble"):
				drag = Rect2(0, 0, arena.size.x - 176, 46)
			var handle := add_window_drag_region(arena, drag)
			arena.move_child(handle, 0)
		return
	elif activity:
		var bg=app.panel(self,Rect2(2,2,316,236),Color("fff3db"));bg.show_behind_parent=true;activity_label=app.label(self,"",Vector2(12,8),15)
		activity_tip=app.label(self,"",Vector2(12,32),11)
		activity_tip.name = "ArcadeGuide"
		activity_tip.size=Vector2(296,21)
		activity_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_window_drag_region(self, Rect2(0, 0, 320, 32))
		add_arcade_toolbar(self, 280, 205, 28)
		var play_area=Control.new();play_area.position=Vector2(5,40);play_area.size=Vector2(310,160);play_area.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(play_area)
		play_area.gui_input.connect(func(event):
			if event is InputEventMouseMotion:app.model.camp_goals.activity_input(event.position+play_area.position))
	elif result:
		result_page_open = true
		app.dismiss_resource_floats()
		arcade_result(c.activity_result)
		# 结算页顶部是标题与状态，五个游戏都只保留拖动热区、不显示拖动提示。
		add_window_drag_region(self, Rect2(0, 0, 480, 56), false)
		return
	elif garden:
		build_garden()
	if activity and c.activity.kind!="play_pea":return
	sprite=AnimatedSprite2D.new();var actor=c.selected_companion_id
	if app.art.config.get("life",{}).has(actor) and ResourceLoader.exists(app.art.config.life[actor]):sprite.sprite_frames=app.art.life_frames(actor)
	sprite.position=foot_position()-Vector2(0,24 if activity else 42 if garden else 48);sprite.scale=Vector2.ONE*(.45 if activity else .7 if result else garden_actor_scale(actor) if garden else PetProfiles.life_multiplier(actor, app.art))*app.art.life_render_scale(actor);sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if not activity and not result and not garden:
		pet_life = PetLife.new()
		pet_life.name = "DesktopPet"
		add_child(pet_life)
		pet_life.setup(app, sprite, PetLife.ORIGIN)
	else:
		add_child(sprite)
	if garden and not activity and not result:
		# The diorama draws its props up to z 7; keep the companion above them.
		sprite.z_index = 20
	screen_facing = 0.0
	update_pet_facing(0.18)
	if not activity:
		var reaction=ReactionOverlay.new();reaction.name="InteractionFeedback";reaction.owner_view=self;reaction.mouse_filter=Control.MOUSE_FILTER_IGNORE;reaction.z_index=21 if garden else 10;add_child(reaction)
	if not activity and not result:
		character=LifeTarget.new();character.owner_view=self;character.position=foot_position()-Vector2(72,132);character.size=Vector2(144,154);character.mouse_filter=Control.MOUSE_FILTER_STOP;character.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;character.gui_input.connect(character_input);character.z_index=22 if garden else 0;add_child(character)
	if garden and not activity and not result:
		build_garden_overlay()
		if app.guide_seen("new") and not app.guide_seen("skip.garden"):
			garden_guide = preload("res://scripts/garden_guard/s5_field_guide.gd").new()
			add_child(garden_guide)
			garden_guide.setup(app,true)

func garden_actor_scale(actor: String) -> float:
	var world_scale := .77 if actor in ["longneck", "mushroom", "claude"] else .79 if actor in ["bell", "deepseek"] else .81
	return world_scale * PetProfiles.life_multiplier(actor, app.art)

func build_garden() -> void:
	# The diorama owns the island, the beds and the ambient motion. Only the
	# window drag handle, the management entry and the hover bar are UI.
	garden_scene = GardenScene.new()
	add_child(garden_scene)
	garden_scene.setup(app, self)
	var drag_handle := add_window_drag_region(self, GardenScene.SIGN_BOARD.grow(3), false)
	drag_handle.tooltip_text = "按住左键拖动小院"
	drag_handle.accessibility_name = drag_handle.tooltip_text
	drag_handle.mouse_entered.connect(garden_scene.set_sign_hovered.bind(true))
	drag_handle.mouse_exited.connect(garden_scene.set_sign_hovered.bind(false))
	# Keep the slot dictionary for callers that inspect hung charms.
	for i in range(3):
		garden_decor[["A", "B", "C"][i]] = garden_scene.charms[i]
	garden_plot_button = garden_scene.beds[0]
	garden_plot_button.name = "MainPlot"
	garden_plot_button.tooltip_text = "第一块田 · 右键田地详情"
	garden_scene.refresh()

func play_plot_expand() -> void:
	if is_instance_valid(garden_scene):
		var count: int = garden_scene.plot_count
		garden_scene.refresh()
		garden_scene.play_expand(count - 1)

func build_garden_overlay() -> void:
	# Added after the companion sprite so the bar and chips always read on top.
	garden_menu_button = garden_round_button("", Vector2(438, 8), func() -> void: app.open_manage_center("overview"))
	garden_menu_button.name = "GardenMenuButton"
	garden_menu_button.icon = Kit.Journal.texture("color/house")
	garden_menu_button.expand_icon = true
	garden_menu_button.flat = false
	garden_menu_button.tooltip_text = GARDEN_MENU_TIP
	garden_menu_button.accessibility_name = "小院管理中心"
	production_button = garden_chip("田地", Vector2(159, 4), func() -> void: app.open_manage_center("planting"), false)
	production_button.name = "ProductionPlots"
	production_button.tooltip_text = "查看全部地块、扩建与自动种植"
	production_button.icon = Kit.Journal.texture("color/sickle")
	production_button.expand_icon = false
	production_button.add_theme_constant_override("icon_max_width", 15)
	production_button.add_theme_constant_override("h_separation", 9)
	visitor_chip = garden_chip("访客", Vector2(159, 32), func() -> void: app.open_manage_center("companions"), true)
	visitor_chip.name = "GardenVisitor"
	visitor_chip.icon = Kit.Journal.texture("color/bell")
	visitor_chip.expand_icon = false
	visitor_chip.add_theme_constant_override("icon_max_width", 15)
	visitor_chip.add_theme_constant_override("h_separation", 9)
	visitor_chip.visible = false
	garden_quick_tab = garden_round_button("", Vector2(393, 8), toggle_garden_quick_bar)
	garden_quick_tab.name = "GardenQuickTab"
	garden_quick_tab.tooltip_text = "模式快捷栏 · 悬停展开，快速前往其他模式"
	garden_quick_tab.accessibility_name = "模式快捷栏"
	garden_quick_tab.icon = Kit.Journal.texture("color/gamepad")
	garden_quick_tab.expand_icon = true
	var quick_grid := GridContainer.new()
	quick_grid.columns = 3
	quick_grid.add_theme_constant_override("h_separation", 9)
	quick_grid.add_theme_constant_override("v_separation", 9)
	garden_quick_bar = quick_grid
	garden_quick_bar.name = "GardenQuickBar"
	garden_quick_bar.position = Vector2(361, 52)
	garden_quick_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	garden_quick_bar.modulate.a = 0.0
	garden_quick_bar.visible = false
	garden_quick_bar.z_index = 24
	add_child(garden_quick_bar)
	for entry in [["主战场", "sword", func() -> void: app.switch_mode("main"), "继续守护萝卜田的关卡"],
			["游乐园", "gamepad", func() -> void: app.s4_menu.play_menu(), "挑选一个小游戏"],
			["桌宠模式", "paw", func() -> void: app.switch_mode("pet"), "未锁定时可拖动。右键打开菜单，点「返回游戏」"],
			["打字模式", "keyboard", func() -> void: app.switch_mode("typing"), "伙伴跟着敲键或点击。右键返回游戏，有多位可选时还可更换伙伴"],
			["装扮商城", "shop", func() -> void: app.open_shop(), "购买或更换装扮"]]:
		var entry_button := garden_round_button("", Vector2.ZERO, entry[2])
		entry_button.reparent(garden_quick_bar, false)
		entry_button.custom_minimum_size = Vector2(31, 30)
		entry_button.tooltip_text = "%s · %s" % [entry[0], entry[3]]
		entry_button.accessibility_name = entry[0]
		entry_button.icon = Kit.Journal.texture("color/" + String(entry[1]))
		entry_button.expand_icon = true
		entry_button.flat = false
	garden_quick_bar.mouse_entered.connect(func() -> void: garden_quick_hold = 6.0)
	garden_quick_bar.mouse_exited.connect(func() -> void: garden_quick_hold = 1.0)

func garden_round_button(glyph: String, at: Vector2, action: Callable, alias: String = "") -> Button:
	var button := Button.new()
	button.flat = true
	button.text = glyph
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.position = at
	button.size = Vector2(34, 34)
	dress_garden_round_button(button)
	if not alias.is_empty():
		button.icon = app.art.texture(alias)
		button.expand_icon = true
	button.pressed.connect(action)
	button.mouse_entered.connect(func() -> void: garden_quick_hold = 6.0)
	button.mouse_exited.connect(func() -> void: garden_quick_hold = 1.0)
	add_child(button)
	return button

func garden_round_style(state: String) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = YardArt.texture("btn_round_garden_" + state, "scene/garden/btn_round_garden_" + state)
	box.expand_margin_left = 3
	box.expand_margin_top = 3
	box.expand_margin_right = 3
	box.expand_margin_bottom = 5
	return box

func dress_garden_round_button(button: Button) -> void:
	button.flat = false
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_theme_color_override("font_color", Kit.INK)
	button.add_theme_color_override("font_hover_color", Kit.INK)
	button.add_theme_color_override("font_pressed_color", Kit.INK)
	var normal := garden_round_style("normal")
	var hover := garden_round_style("hover")
	var pressed := garden_round_style("pressed")
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_constant_override("icon_max_width", 19)

func garden_chip(value: String, at: Vector2, action: Callable, visitor: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.position = at
	button.custom_minimum_size = Vector2(0, 25)
	button.z_index = 13 # In front of the cottage, fence and tree.
	dress_garden_chip(button, visitor)
	button.pressed.connect(action)
	button.mouse_entered.connect(func() -> void: garden_quick_hold = 6.0)
	button.mouse_exited.connect(func() -> void: garden_quick_hold = 1.0)
	add_child(button)
	return button

func dress_garden_chip(button: Button, visitor: bool = false) -> void:
	button.add_theme_font_size_override("font_size", 13 if not app.model.state.settings.large_text else 15)
	button.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .45))
	button.add_theme_color_override("font_color", Kit.INK)
	button.add_theme_color_override("font_hover_color", Kit.INK)
	button.add_theme_color_override("font_pressed_color", Kit.INK)
	var normal := garden_chip_style("normal", visitor)
	var hover := garden_chip_style("hover", visitor)
	var pressed := garden_chip_style("pressed", visitor)
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, normal)
	for state in ["hover", "focus"]:
		button.add_theme_stylebox_override(state, hover)
	for state in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, pressed)

func garden_chip_style(state: String, visitor: bool) -> StyleBox:
	var stem := "scene/garden/chip_visitor_" if visitor else "scene/garden/chip_garden_"
	var skin := YardArt.texture(stem.get_file() + state)
	if skin == null:
		return Kit.Journal.style(stem + state)
	return CrispBox.make(skin, Vector4(60, 31, 32, 32), Vector4(3, 3, 3, 5), Vector4(4.5, 1, 13, 5))

func toggle_garden_quick_bar() -> void:
	if not is_instance_valid(garden_quick_bar):
		return
	if garden_quick_bar.visible and garden_quick_bar.modulate.a > .5:
		garden_quick_hold = 0.0
		return
	garden_quick_bar.visible = true
	app.update_passthrough()
	garden_quick_hold = 6.0
	if not is_instance_valid(garden_quick_tween) or not garden_quick_tween.is_running():
		garden_quick_tween = create_tween()
		garden_quick_tween.tween_property(garden_quick_bar, "modulate:a", 1.0, .16)

func update_garden_quick_bar(dt: float) -> void:
	if not is_instance_valid(garden_quick_bar):
		return
	garden_quick_hold -= dt
	# Screen coordinates stay correct even while the management window has focus.
	var pointer := Vector2(DisplayServer.mouse_get_position() - app.companion_window.position) / maxf(.1, window_factor())
	var over_tab := is_instance_valid(garden_quick_tab) and garden_quick_tab.get_rect().grow(4).has_point(pointer)
	var inside := (garden_quick_bar.visible and garden_quick_bar.get_rect().grow(6).has_point(pointer)) or over_tab
	if inside:
		garden_quick_hold = 2.2
		# Hovering the tab is enough to reveal the bar; clicking only pins it.
		if not garden_quick_bar.visible:
			garden_quick_bar.visible = true
			app.update_passthrough()
			if not is_instance_valid(garden_quick_tween) or not garden_quick_tween.is_running():
				garden_quick_tween = create_tween()
				garden_quick_tween.tween_property(garden_quick_bar, "modulate:a", 1.0, .16)
	if garden_quick_hold <= 0.0 and garden_quick_bar.visible and garden_quick_bar.modulate.a > 0.0:
		if not is_instance_valid(garden_quick_tween) or not garden_quick_tween.is_running():
			garden_quick_tween = create_tween()
			garden_quick_tween.tween_property(garden_quick_bar, "modulate:a", 0.0, .22)
			garden_quick_tween.tween_callback(func() -> void:
				if is_instance_valid(garden_quick_bar):
					garden_quick_bar.visible = false
					app.update_passthrough())

func request_bed_action(index: int) -> void:
	var camp: Dictionary = app.model.state.camp
	if index == 0:
		if not camp.crop:
			sow_bed(index, String(camp.crop_id))
		elif float(camp.remaining) > 0.0:
			water_plot()
		else:
			farm()
		return
	var plots: Array = app.model.camp_goals.production_plots()
	if index - 1 >= plots.size():
		return
	var plot: Dictionary = plots[index - 1]
	if String(plot.crop_id).is_empty():
		sow_bed(index, String(app.model.camp_goals.auto_seed()))
	elif float(plot.remaining) > 0.0:
		var message: String = app.model.camp_goals.tend_plot(index - 1)
		if message == "已浇水" and app.commit("已浇水 · 生长缩短 15 秒"):
			garden_scene.play_water(index)
		elif not message.is_empty():
			app.notify(message)
	else:
		var message: String = app.model.camp_goals.tend_plot(index - 1)
		if message.begins_with("已收获") and app.commit(message, "harvest"):
			app.guide_checkpoint("garden.pick")
			garden_scene.play_pop(index)
		elif not message.is_empty() and not message.begins_with("已收获"):
			app.notify(message)

func sow_bed(index: int, crop: String) -> void:
	var camp: Dictionary = app.model.state.camp
	var plots: Array = app.model.camp_goals.production_plots()
	if index == 0 and not camp.crop:
		if app.commit(app.model.camp_farm(crop), "sow") and camp.crop: app.guide_checkpoint("garden.sow")
	elif index > 0 and index <= plots.size() and String(plots[index - 1].crop_id).is_empty():
		if app.commit(app.model.camp_goals.tend_plot(index - 1, crop), "sow") and not plots[index-1].crop_id.is_empty(): app.guide_checkpoint("garden.sow")

func open_bed_detail(index: int) -> void:
	app.open_manage_center("planting", index)

func favorite_celebration() -> bool:
	var c: Dictionary = app.model.state.camp
	return c.life_clip == "celebrate" and app.model.camp_goals.reaction_food == app.model.s5.favorite_meals.get(c.selected_companion_id)

func update_pet_facing(_dt: float) -> void:
	if sprite == null or app.model.state.mode != "pet" or activity_open() or app.shop_open():
		return
	# These sprites are drawn facing left. The other companions face forward.
	var actor: String = app.model.state.camp.selected_companion_id
	if is_instance_valid(pet_life) and (pet_life.state in ["desk_board","desk_glance"] or pet_life.desk_napping()):
		# Keep the reserved pose's facing instead of turning at screen center.
		return
	if is_instance_valid(pet_life) and actor == "claude":
		if absf(pet_life.speed) > 1.0:
			sprite.flip_h = pet_life.speed < 0.0
		return
	if actor not in LEFT_FACING_PETS:
		return
	var window: Window = app.companion_window
	var screen := window.current_screen
	var screen_width := DisplayServer.screen_get_size(screen).x
	if screen_width <= 0:
		return
	var screen_center_x := DisplayServer.screen_get_position(screen).x + screen_width * 0.5
	var pet_x := window.position.x + foot_position().x * window_factor()
	var side := -1.0 if pet_x < screen_center_x else 1.0
	if is_instance_valid(pet_life) and absf(pet_life.speed) > 1.0:
		sprite.flip_h = pet_life.speed > 0.0
	elif screen_facing != side:
		sprite.flip_h = side < 0.0
	screen_facing = side

func update_reaction_pose() -> void:
	var c: Dictionary = app.model.state.camp
	var actor: String = c.selected_companion_id
	var rest_y := 42.0 if app.model.state.mode == "garden" else 48.0
	if app.model.state.mode == "garden" and app.art.has_method("m16_life_active") and app.art.m16_life_active():
		rest_y = PetProfiles.rest_foot(actor, app.art, sprite.sprite_frames) * garden_actor_scale(actor)
	sprite.position = foot_position() - Vector2(0, rest_y)
	sprite.rotation = 0.0
	if app.model.state.settings.reduced_motion:
		return
	var time: float = c.life_elapsed
	var affection_pose: String = app.model.camp_goals.affection_pose
	if leaf_held:
		sprite.rotation = leaf_side * .12
		sprite.position.x += leaf_side * 4
	elif not affection_pose.is_empty():
		var close := affection_pose == "close"
		var beat := sin(PI * smoothstep(0.0, .62, time))
		match c.selected_companion_id:
			"bigmouth":
				sprite.position += Vector2(-8, 3 if close else -5) * beat
			"healer":
				sprite.rotation = -.19 * beat
				sprite.position.y -= 5 * beat if close else 0
			"longneck":
				sprite.position += Vector2(9 if close else 3, 6 if close else -3) * beat
				sprite.rotation = .11 * beat
			"fog":
				sprite.position += Vector2(-8 if close else 4, -3) * beat
				sprite.rotation = -.10 * beat
			"mushroom":
				sprite.rotation = .20 * sin(time * 17) * beat
				sprite.position.y -= 6 * beat
			"bell":
				sprite.rotation = (.22 if close else .13) * sin(time * 22) * (1.0 - smoothstep(.2, .65, time))
			"deepseek":
				sprite.rotation = .16 * sin(time * 13) * beat
				sprite.position += Vector2(6 if close else -4, -7) * beat
			"claude":
				sprite.rotation = -.20 * beat
				sprite.position += Vector2(-5, 4 if close else -5) * beat
	elif c.life_clip == "pet_start":
		match c.selected_companion_id:
			"bigmouth":
				var lean := sin(PI * smoothstep(.15, .62, time))
				sprite.position += Vector2(5, 4) * lean
			"healer":
				sprite.rotation = -.10 * sin(PI * smoothstep(0.0, .63, time))
			"longneck":
				sprite.position += Vector2(7, 6) * sin(PI * smoothstep(0.0, .38, time))
			"fog":
				sprite.position.y -= 5 * sin(PI * smoothstep(0.0, .38, time))
			"mushroom":
				sprite.rotation = .16 * sin(time * 24) * (1.0 - smoothstep(.12, .35, time))
			"bell":
				sprite.rotation = .15 * sin(time * 19) * (1.0 - smoothstep(.14, .58, time))
			"deepseek":
				sprite.position.x += 5 * sin(PI * smoothstep(0.0, .40, time))
				sprite.rotation = -.12 * sin(PI * smoothstep(0.0, .40, time))
			"claude":
				sprite.rotation = .16 * sin(PI * smoothstep(0.0, .40, time))
				sprite.position.y += 3 * sin(PI * smoothstep(0.0, .40, time))
	elif favorite_celebration() or c.life_clip == "play":
		var bounce := sin(PI * clampf(time / .55, 0.0, 1.0))
		match c.selected_companion_id:
			"bigmouth":
				sprite.position += Vector2(leaf_side * 7 if c.life_clip == "play" else 0.0, -9) * bounce
			"healer":
				sprite.position.y -= 4 * bounce
				sprite.rotation = -.15 * bounce
			"longneck":
				sprite.position += Vector2(leaf_side * 12, -5) * bounce
				sprite.rotation = .12 * bounce
			"fog":
				sprite.position += Vector2(sin(time * 15) * 7, -4) * bounce
			"mushroom":
				sprite.position.y -= 7 * absf(sin(time * 14)) * bounce
				sprite.rotation = .12 * sin(time * 15) * bounce
			"bell":
				sprite.rotation = .18 * sin(time * 20) * (1.0 - smoothstep(.12, .66, time))
			"deepseek":
				sprite.position += Vector2(leaf_side * 8, -9) * bounce
				sprite.rotation = .17 * sin(time * 17) * bounce
			"claude":
				sprite.position += Vector2(-4, -5) * bounce
				sprite.rotation = -.20 * bounce
		if c.life_clip == "play" and is_instance_valid(play_leaf):
			if toy_kind == "bell_ball":
				sprite.position.x += leaf_side * 5 * bounce
			elif toy_kind == "pinwheel":
				sprite.rotation += leaf_side * .09 * bounce
	elif encounter_sprite != null and encounter_clock > .55:
		var glance := sin(PI * smoothstep(.55, 1.5, encounter_clock))
		sprite.rotation = .09 * glance
		sprite.position.x += 5 * glance

func start_leaf_play(kind: String = "leaf") -> void:
	if app.model.state.mode not in ["pet", "garden"] or app.modal_open or activity_open() or character == null or pressed:
		return
	if kind != "leaf" and kind not in app.model.state.camp.companion_affection.toys:
		return
	if is_instance_valid(pet_life):
		pet_life.show_toy(kind)
		return
	if kind not in ["leaf", "bell_ball", "pinwheel"]:
		return
	stop_leaf_play()
	end_encounter()
	toy_kind = kind
	leaf_time = 9.0
	play_leaf = TextureRect.new()
	play_leaf.name = "PlayLeaf"
	if kind == "leaf":
		play_leaf.texture = app.art.texture("crop_leafy")
	else:
		toy_art = CompanionToy.new()
		toy_art.kind = kind
		toy_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_leaf.add_child(toy_art)
		toy_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	play_leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	play_leaf.size = Vector2(40, 40)
	play_leaf.position = foot_position() + Vector2(-70, -78)
	play_leaf.z_index = 15
	play_leaf.mouse_filter = Control.MOUSE_FILTER_STOP
	play_leaf.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play_leaf.tooltip_text = "拖动玩具 · 右键收起"
	play_leaf.gui_input.connect(leaf_input)
	add_child(play_leaf)

func stop_leaf_play() -> void:
	if is_instance_valid(play_leaf):
		play_leaf.hide()
		play_leaf.queue_free()
	play_leaf = null
	toy_art = null
	toy_kind = ""
	toy_spin = 0.0
	leaf_held = false
	leaf_side = 0.0
	leaf_linger = 0.0

func leaf_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			leaf_held = true
			leaf_linger = 0.0
			leaf_time = 9.0
		elif leaf_held:
			leaf_held = false
			leaf_linger = .85
			release_position = play_leaf.position
			if toy_kind == "pinwheel":
				toy_spin = maxf(toy_spin, 5.0)
			if app.model.camp_goals.play_together(toy_kind == "leaf"):
				if toy_kind == "leaf":
					app.commit("", "")
				if toy_kind == "bell_ball" or app.model.state.camp.selected_companion_id == "bell":
					app.audio.sound("bell_chime", false)
	elif event is InputEventMouseMotion and leaf_held:
		leaf_time = 9.0
		var foot := foot_position()
		var center: Vector2 = play_leaf.position + event.position
		center = center.clamp(foot + Vector2(-51, -106), foot + Vector2(51, -30))
		play_leaf.position = center - play_leaf.size * .5
		leaf_side = (center.x - foot.x) / 51.0
		if toy_kind == "pinwheel":
			toy_spin = minf(event.relative.length() * .8, 22.0)
		play_leaf.mouse_default_cursor_shape = Control.CURSOR_DRAG
	play_leaf.accept_event()

func update_toy_motion(dt: float) -> void:
	if not is_instance_valid(toy_art) or app.model.state.settings.reduced_motion:
		return
	if toy_kind == "pinwheel":
		toy_art.angle += toy_spin * dt
		toy_spin = move_toward(toy_spin, 0.0, 20.0 * dt)
	elif leaf_linger > 0:
		var roll := smoothstep(0.0, .66, .85 - leaf_linger)
		var landing := foot_position() + Vector2(-22, -52)
		play_leaf.position = release_position.lerp(landing, roll)
		toy_art.angle = (play_leaf.position.x - release_position.x) / 14.0
	toy_art.queue_redraw()

func end_encounter() -> void:
	if is_instance_valid(encounter_sprite):
		encounter_sprite.hide()
		encounter_sprite.queue_free()
	encounter_sprite = null
	encounter_clock = 0.0

func update_ambient(dt: float) -> void:
	var c: Dictionary = app.model.state.camp
	var goals = app.model.camp_goals
	var mode: String = app.model.state.mode
	if mode not in ["pet", "garden"] or app.modal_open or app.minimized_to_tray or not app.companion_window.visible or activity_open() or pressed or c.sleep or is_instance_valid(play_leaf) or c.life_clip != "idle":
		end_encounter()
		return
	var visit := mode + "/" + str(c.selected_companion_id)
	if presence != visit:
		presence = visit
		if (mode == "garden" or (is_instance_valid(pet_life) and pet_life.may_greet())) and goals.show_affection("greet"):
			return
	if mode != "garden":
		return
	if encounter_sprite == null:
		encounter_delay -= dt
		if encounter_delay > 0:
			return
		var unlocked: Array = app.model.state.profile.unlocked
		var neighbor: String = goals.REACTIONS.get(c.selected_companion_id, {}).get("neighbor", "")
		if neighbor not in unlocked:
			neighbor = ""
			for actor in app.model.s5.companions:
				if actor != c.selected_companion_id and actor in unlocked:
					neighbor = actor
					break
		if neighbor.is_empty():
			encounter_delay = 15.0
			return
		encounter_delay = 55.0
		encounter_sprite = AnimatedSprite2D.new()
		encounter_sprite.sprite_frames = app.art.life_frames(neighbor)
		encounter_sprite.scale = Vector2.ONE * .77 * PetProfiles.life_multiplier(neighbor, app.art) * app.art.life_render_scale(neighbor)
		encounter_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(encounter_sprite)
		encounter_sprite.play("pet_end" if c.selected_companion_id == "bell" else "idle")
		if app.model.state.settings.reduced_motion:
			encounter_sprite.pause()
	encounter_clock += dt
	var arrival := smoothstep(0.0, .55, encounter_clock)
	var departure := smoothstep(1.5, 2.05, encounter_clock)
	if app.model.state.settings.reduced_motion:
		encounter_sprite.position = Vector2(350, 240)
	else:
		encounter_sprite.position = Vector2(452 - 102 * (arrival - departure), 240)
		encounter_sprite.modulate.a = minf(arrival, 1.0 - departure)
		encounter_sprite.rotation = -.12 * sin(PI * smoothstep(.55, 1.5, encounter_clock))
	if encounter_clock >= 2.05:
		end_encounter()
## 出征补给 / 徽章 / 分数档位的说明文字。规则在模型里算好，这里只负责说法。
func supply_summary(result: Dictionary) -> String:
	if result.full:
		return "出征补给 +%d（其余档位继续保留）" % result.reward if result.reward > 0 else "补给已满（未领档位继续保留）"
	var used: Array=app.model.state.camp.get("play_rewards",[])
	var goals: Array=Arcade.GOALS[result.kind]
	if result.reward>0:return "出征补给 +%d" % result.reward
	if goals.all(func(goal):return result.kind+"_"+str(goal) in used):return "两档出征补给均已领完"
	return "首次达到目标分数可领取补给"

## 五款小游戏共用的结算页。所有美术、排版和演出都在 s5_arcade_result_panel.gd，
## 这里只把模型算好的结果翻译成面板数据，不重算金币、不改任何奖励。
func arcade_result(result: Dictionary) -> void:
	var payload: Dictionary = arcade_result_payload(result)
	var panel := ResultPanel.new()
	panel.name = "ArcadeResultPanel"
	panel.setup(app, payload)
	add_child(panel)
	if bool(payload.record.get("fresh", false)) and payload.get("kind") != "play_pea" and not record_announced:
		record_announced = true
		app.audio.sound("wish_complete")
	# 结算工具条与右下角缩放手柄之间留 8 像素。
	add_arcade_toolbar(self, 438, 338, 38)
	# 结算页顶部是标题与状态，拖动热区只保留在标题带，且不压气泡。
	add_window_drag_region(self, Rect2(0, 0, 480, 56), false)

## 面板数据：金币、余额、纪录、统计、补给、徽章、伙伴反馈与按钮全部来自结算记录。
func arcade_result_payload(result: Dictionary) -> Dictionary:
	var kind: String = result.kind
	if kind == "play_pea" and result.get("version") == 4:
		return _seed_result_payload(result)
	var bubble: Dictionary = result.get("bubble", {})
	var ladder: Dictionary = result.get("breakout", {})
	var score: int = result.score
	var best := maxi(score, int(bubble.get("best", app.model.state.camp.get("arcade_best", {}).get(kind, 0))))
	if result.get("version") != 4:
		for previous in app.model.state.camp.activity_records:
			if previous.kind == kind:
				best = maxi(best, previous.score)
	var status := "挑战完成" if result.get("won", false) else "本局结束"
	if not ladder.is_empty():
		status = "本局结束 · 到达第 %d 关" % int(ladder.get("stage", result.stage))
		if bool(ladder.get("record", false)):
			status = "新纪录！到达第 %d 关" % int(ladder.get("stage", result.stage))
	if not bubble.is_empty():
		var reason: String = bubble.get("reason", "")
		status = "%s · 到达第 %d 关" % [status if reason.is_empty() else reason, result.stage]
	if result.has("level_done"):
		status = "第 %d 关已通关" % result.level if result.level_done else "第 %d 关结束" % result.level
	if int(result.get("cleared_count", 0)) > 0:
		status += " · 本局通关 %d" % result.cleared_count
	var coins: int = app.model.Economy.presented_amount(result, "coins")
	var amount := clampi(pending_arcade_coins, 0, coins)
	pending_arcade_coins = 0
	var fresh := bool(bubble.get("record", false)) or bool(ladder.get("record", false)) or bool(result.get("fresh_record", false))
	return {
		"kind": kind,
		"mode": "page",
		"title": {"play_ball": "弹球消砖", "play_bubble": "田园泡泡龙"}.get(kind, Arcade.NAMES[kind]),
		"status": status,
		"chip": _result_chip(result, fresh, ladder, bubble),
		"coins": coins,
		"coins_paid": true,
		"coin_from": coins - amount,
		"balance": int(app.model.state.profile.coins),
		"zero_hint": "本局没有金币入账 · 再来一局吧",
		"stats": _result_stats(result, bubble, ladder),
		"record": _result_record(result, score, best, ladder, bubble, fresh),
		"rewards": _result_rewards(result, bubble, ladder),
		"reply": _result_reply(result, coins),
		"actions": _result_actions(kind),
		"register_button": _register_result_button,
	}

## 丰收果园：评价沿用 s5_seed_catalog 的既有分数档，统计是四项接取数据。
func _seed_result_payload(result: Dictionary) -> Dictionary:
	var score: int = int(result.score)
	var best := maxi(score, int(app.model.state.camp.get("arcade_best", {}).get("play_pea", 0)))
	var grade := seed_grade(score)
	var coins: int = app.model.Economy.presented_amount(result, "coins")
	var amount := clampi(pending_arcade_coins, 0, coins)
	pending_arcade_coins = 0
	var fresh: bool = bool(result.get("fresh_record", score > 0 and score >= best))
	var stage: Dictionary = SeedCatalog.stage(SeedCatalog.stage_of(int(result.get("stage", 1))))
	return {
		"kind": "play_pea",
		"mode": "page",
		"title": "接种子",
		"status": "本局结束 · %s" % str(stage.name),
		"chip": {"label": "新纪录", "tone": "record"} if fresh else {"label": grade.label, "tone": "grade", "tier": grade.tier},
		"coins": coins,
		"coins_paid": true,
		"coin_from": coins - amount,
		"balance": int(app.model.state.profile.coins),
		"zero_hint": "第一档需要 %d 分 · 再来一局" % int(SeedCatalog.COIN_GOALS[0]),
		"grade": {"label": grade.label, "note": grade.note, "tier": grade.tier},
		"stats": [["最终得分", app.model.Economy.format(score)],
			["最高连击", "×%d" % int(result.get("best_combo", 0))],
			["黄金种子", "%d 颗" % int(result.get("goldens", 0))],
			["丰收时刻", "%d 次" % int(result.get("harvests", 0))]],
		"record": {"caption": "最高纪录", "value": app.model.Economy.format(best),
			"note": "本局刷新纪录" if fresh else "本局 %s · 差 %s 分" % [app.model.Economy.format(score), app.model.Economy.format(best - score)] if score < best else "达到最高",
			"ratio": clampf(float(score) / maxf(1.0, float(best)), 0.0, 1.0), "fresh": fresh},
		"rewards": _result_rewards(result, {}, {}),
		"reply": _result_reply({"actor": result.get("actor", ""), "won": true}, coins),
		"actions": _result_actions("play_pea"),
		"register_button": _register_result_button,
	}

## 评价：与接种子既有规则一致（三档目标分数 + 60 分保底）。
func seed_grade(score: int) -> Dictionary:
	var tier := 0
	if score >= int(SeedCatalog.COIN_GOALS[SeedCatalog.COIN_GOALS.size() - 1]):
		tier = 3
	elif score >= int(SeedCatalog.COIN_GOALS[0]):
		tier = 2
	elif score >= 60:
		tier = 1
	var labels := ["刚开园", "小有收获", "丰收", "大丰收"]
	var notes := ["果子还挂在树上 · %d 分" % score, "再快一点就能满档 · %d 分" % score,
		"稳稳接住了一整篮 · %d 分" % score, "整篮都是好种子 · %d 分" % score]
	return {"label": labels[tier], "note": notes[tier], "tier": tier}

## 状态徽章：通关 / 失守 / 普通结束各有自己的颜色，失败不再读成庆祝。
## 新纪录由纪录栏自己的金色徽章表达，不在标题行重复。
func _result_chip(result: Dictionary, fresh: bool, ladder: Dictionary, bubble: Dictionary) -> Dictionary:
	if result.get("level_done", false) or result.get("won", false):
		return {"label": "通关", "tone": "clear"}
	if result.has("level_done"):
		return {"label": "失守", "tone": "failed"}
	return {"label": "本局结束", "tone": "ended"}

func _result_stats(result: Dictionary, bubble: Dictionary, ladder: Dictionary) -> Array:
	var stats: Array = [["本局得分", "%s 分" % app.model.Economy.format(int(result.score))]]
	if result.has("best_combo"):
		stats.append(["最高连击", "×%d" % result.best_combo])
	if not bubble.is_empty():
		stats.append_array([["单次消除", "%d 颗" % bubble.max_pop], ["悬空掉落", "%d 颗" % bubble.max_fall]])
	# 跳关纪录已经写在右侧纪录栏，统计里不再重复一次「到达关卡」。
	if result.has("stage") and stats.size() < 4 and ladder.is_empty():
		if result.has("level"):
			stats.append(["关内波次", "%d / %d" % [result.get("wave", result.stage), maxi(1, int(result.get("waves", 1)))]])
		elif result.kind != "play_pinball":
			stats.append(["到达关卡", "第 %d 关" % result.stage])
	if result.has("missions"):
		stats.append(["完成任务", "%d 项" % result.missions])
	return stats

func _result_record(result: Dictionary, score: int, best: int, ladder: Dictionary, bubble: Dictionary, fresh: bool) -> Dictionary:
	if not ladder.is_empty():
		var stage_reached: int = int(ladder.get("stage", 0))
		var best_stage: int = maxi(int(ladder.get("best_stage", stage_reached)), stage_reached)
		var ladder_note := "刷新关卡纪录" if fresh else "到达最高" if stage_reached >= best_stage else "距纪录 %d 关" % (best_stage - stage_reached)
		return {"caption": "最高关卡", "value": "第 %d 关" % best_stage, "note": ladder_note,
			"ratio": clampf(float(stage_reached) / maxf(1.0, float(best_stage)), 0.0, 1.0), "fresh": fresh}
	var note := "刷新纪录" if fresh else "达到最高" if score == best and best > 0 else "相差 %s 分" % app.model.Economy.format(best - score) if score < best else "尚无纪录"
	return {"caption": "最高纪录", "value": app.model.Economy.format(best), "note": note,
		"ratio": clampf(float(score) / maxf(1.0, float(best)), 0.0, 1.0), "fresh": fresh}

func _result_rewards(result: Dictionary, bubble: Dictionary, ladder: Dictionary) -> Dictionary:
	var rewards := {"supply": supply_summary(result), "supply_full": bool(result.get("full", false)),
		"token": "", "tiers": ""}
	if bool(result.get("token_earned", false)):
		var token: Dictionary = app.model.Cosmetics.ARCADE_TOKENS[result.kind]
		rewards.token = "%s +1" % token.name
	if bubble.is_empty() and ladder.is_empty():
		var goals: Array = Arcade.GOALS[result.kind]
		var score: int = int(result.score)
		var tiers := PackedStringArray()
		for i in range(goals.size()):
			tiers.append("补给目标 %d 分%s" % [goals[i], " ✓" if score >= goals[i] else ""])
		rewards.tiers = "  ·  ".join(tiers)
	return rewards

## 伙伴反馈：失败或零金币不再报喜，只做轻量鼓励。
func _result_reply(result: Dictionary, coins: int) -> Dictionary:
	var actor := str(result.get("actor", ""))
	if actor.is_empty():
		return {}
	# 通关且有金币才报喜；失守、零金币都只安慰。新纪录例外，那确实是好消息。
	var won: bool = bool(result.get("won", false)) or bool(result.get("level_done", false))
	if str(result.get("kind", "")) == "play_pinball":
		var pin_goals: Array = Arcade.GOALS.get("play_pinball", [50])
		won = won or int(result.get("score", 0)) >= int(pin_goals[0]) or int(result.get("missions", 0)) > 0
	var mood := "cheer" if won and coins > 0 else "comfort"
	if bool(result.get("breakout", {}).get("record", false)) or bool(result.get("bubble", {}).get("record", false)) or bool(result.get("fresh_record", false)):
		mood = "cheer"
	var text: String = app.model.camp_goals.reaction_line(actor, mood)
	if actor == "bigmouth" and M13Id.enabled_for(app.model):
		text = "菜叶柯基把脑袋靠过来，等你再来一局" if mood == "comfort" else "菜叶柯基高兴地蹦了一下"
	if text.is_empty():
		return {}
	return {"actor": actor, "text": text, "mood": mood}

func _result_actions(kind: String) -> Array:
	var actions: Array = [{"label": "再玩一局", "primary": true,
		"callback": func() -> void: replay_from_result(kind)}]
	if kind in ["play_ball", "play_bubble"]:
		var checkpoint: int = app.model.camp_goals.checkpoint_for(kind)
		if checkpoint > 1:
			actions.append({"label": "续玩第 %d 关" % checkpoint, "primary": false,
				"callback": func() -> void: replay_from_result(kind, checkpoint)})
	return actions

## 结算页按钮也要进穿透多边形，否则透明窗口上点不到。
func _register_result_button(button: Button) -> void:
	buttons.append(button)

func replay_from_result(kind: String, stage: int = 1) -> void:
	app.model.camp_goals.animate("idle")
	if app.model.camp_goals.start_activity(kind, app.model.state.settings.easy_play, stage):
		app.resize_companion()
		app.commit("新一局开始", "")

func play_arcade_coin_tick(pitch: float) -> void:
	app.audio.cabinet_sound(cabinet_sounds.clip("coin_count"), pitch)

func exit_activity() -> void:
	if not app.small_mode() or not activity_open():
		return
	var active: Dictionary=app.model.state.camp.activity
	var previous_coins: int = app.model.state.profile.coins
	var previous_rounds: int = app.model.state.profile.arcade_completed
	var result: Dictionary = app.model.state.camp.get("activity_result", {})
	var show_reaction: bool = not result.is_empty() or active.get("ended", false) or active.get("level_done", false)
	var partner: String = result.get("actor", active.get("actor", ""))
	var flew: bool = active.get("phase")=="flight" and app.model.camp_goals.sky_run != null and app.model.camp_goals.sky_run.cards != null
	app.model.camp_goals.stop_activity()
	if activity_open():
		if not is_same(active, app.model.state.camp.activity):
			layout_key = ""
			refresh()
		app.notify("小游戏结算失败，请重试退出")
		return
	if flew and app.guide_enabled("sky"): app.guide_mark("sky.done")
	var completed: bool = not result.is_empty() or active.get("phase") in ["clear", "lost"] or app.model.state.profile.arcade_completed > previous_rounds
	var message: String="已返回，得分与奖励已保存" if completed else "已退出本局，未发放奖励"
	if Arcade.Slots.is_slot(active):
		message = "已返回，金币交易已保存"
	was_activity=false
	pending_arcade_coins = 0
	app.arcade_gain_pending = app.model.state.profile.coins > previous_coins
	layout_key=""
	if app.model.state.mode != "main" and completed and show_reaction and partner == app.model.state.camp.selected_companion_id:
		app.model.camp_goals.play_together()
	app.return_from_arcade(message)
func claim_or_manage() -> void:
	var goals=app.model.camp_goals
	if goals.ready():
		var w=goals.wish().duplicate(true)
		if goals.claim() and app.commit("心愿收藏已收下","wish_complete"):app.s4_menu.story(w)
	else:app.s4_menu.camp_menu()
func water_plot() -> void:
	if app.model.water():
		if is_instance_valid(garden_scene):garden_scene.play_water(0)
		app.commit("已浇水 · 生长缩短15秒")
	else:
		app.notify("这株作物已经浇过水" if app.model.state.camp.watered else "作物生长时可浇水")

func farm() -> void:
	var c=app.model.state.camp
	if not c.crop: sow_bed(0,c.crop_id);return
	if c.remaining > 0:
		water_plot()
		return
	var result: String = app.model.camp_farm(c.crop_id)
	if not c.crop and is_instance_valid(garden_scene):garden_scene.play_pop(0)
	if app.commit(result, "harvest" if not c.crop else "click") and not c.crop: app.guide_checkpoint("garden.pick")
func interact(kind: String) -> void:
	if kind in ["garden","main"]:app.switch_mode(kind);return
	if kind=="feed":app.s4_menu.food();return
	if kind=="play":app.s4_menu.play_menu();return
	if kind == "desk_wake":
		# A menu built for a local nap can outlive its cushion.
		if is_instance_valid(pet_life):
			pet_life.wake_desk_nap()
		return
	if is_instance_valid(pet_life):
		pet_life.interrupt()
	if app.model.care(kind):
		if kind == "pet":
			if is_instance_valid(pet_life):
				pet_life.stroked()
			commit_pet_response()
		else:
			app.commit("", "s5_pet_sleep" if not is_instance_valid(pet_life) or pet_life.life.mode == "free" else "")

func commit_pet_response() -> void:
	var bell: bool = app.model.state.camp.selected_companion_id == "bell"
	var audible: bool = not is_instance_valid(pet_life) or pet_life.life.mode == "free"
	if app.commit("", "click" if audible and not bell else ""):
		if app.garden_idle(): app.guide_checkpoint("garden.pet")
		if bell and audible: app.audio.sound("bell_chime", false)
func visitor_portrait(visitor: Dictionary) -> Texture2D:
	var actor := String(visitor.get("actor", ""))
	var icon: Texture2D = app.art.portrait(actor) if not actor.is_empty() else null
	return icon if icon != null else app.art.texture("speech_bubble")

func visitor_menu() -> void:
	var c: Dictionary = app.model.state.camp
	var goals = app.model.camp_goals
	var v: Dictionary = app.model.lookup(app.model.rules.visitors, c.visitor)
	if v.is_empty():
		app.notify("现在没有来访的小客人")
		return
	var mat: String = goals.visitor_material_name(String(v.get("gift_material", "")))
	var stock: int = goals.visitor_gift_stock(v)
	var desc_lines: Array[String] = []
	var story := String(v.get("story", ""))
	if not story.is_empty():
		desc_lines.append(story)
	var status := "喜欢 %s（库存 %d 份）· 赠礼可收到额外回信" % [mat, stock]
	if goals.wish_needs_visitor():
		status += " · 可完成当前心愿互动"
	elif String(v.id) in c.visitor_gifted:
		status += " · 已收过它的回信"
	elif String(v.id) in c.visitor_seen:
		status += " · 已在访客册中认识"
	desc_lines.append(status)
	var max_h := 520 if app.model.state.settings.large_text else 480
	var body = app.open_companion_menu("小院访客", true, max_h) if app.small_mode() else app.s4_menu.page("小院访客")
	var card = app.s4_menu.info_card(body, String(v.name), "\n".join(desc_lines), visitor_portrait(v))
	var labels := {
		"hello": "打招呼",
		"gift": "赠送 1 份%s（现有 %d）" % [mat, stock],
		"later": "下次再来",
	}
	for kind in ["hello", "gift", "later"]:
		app.s4_menu.choice(card, labels[kind], func():
			var snapshot: Dictionary = v.duplicate(true)
			var first_seen: bool = String(snapshot.id) not in c.visitor_seen
			var wish_before: bool = goals.wish_needs_visitor()
			var wish_title := String(goals.wish().get("title", ""))
			if goals.visitor_interact(kind):
				var wish_done: bool = wish_before and not goals.wish_needs_visitor()
				var notice: String = goals.visitor_feedback(snapshot, kind, wish_done, first_seen)
				app.commit(notice, "visitor_note")
				if kind == "later":
					app.close_modal()
				else:
					show_visitor_reply(snapshot, kind, wish_done, wish_title, first_seen)
			else:
				app.notify("库存里没有%s，可以先打招呼" % mat))

func show_visitor_reply(visitor: Dictionary, kind: String, wish_done: bool, wish_title: String, first_seen: bool) -> void:
	var c: Dictionary = app.model.state.camp
	var goals = app.model.camp_goals
	var mat: String = goals.visitor_material_name(String(visitor.get("gift_material", "")))
	var title := "收到 %s 的回信" % visitor.name if kind == "gift" else "已向 %s 打招呼" % visitor.name
	var lines: Array[String] = []
	if kind == "gift":
		var reply := String(visitor.get("reply", ""))
		if not reply.is_empty():
			lines.append(reply)
		lines.append("已送出 1 份%s，回信已收入访客册。" % mat)
	else:
		var story := String(visitor.get("story", ""))
		if not story.is_empty():
			lines.append(story)
		lines.append("已收录进访客册。" if first_seen else "老朋友又来小院串门了。")
		if String(visitor.get("id", "")) in c.visitor_gifted:
			lines.append(String(visitor.get("reply", "")))
		else:
			lines.append("下次准备 1 份%s送给它，可以收到它的额外回信。" % mat)
	if wish_done:
		lines.append("当前心愿「%s」的招呼访客互动已完成！" % wish_title if not wish_title.is_empty() else "当前心愿的招呼访客互动已完成！")
	var max_h := 480 if app.model.state.settings.large_text else 420
	var body = app.open_companion_menu("访客回应", true, max_h) if app.small_mode() else app.s4_menu.page("访客回应")
	var card = app.s4_menu.info_card(body, title, "\n".join(lines), visitor_portrait(visitor), Color("edf1dd"))
	if app.garden_idle():
		app.s4_menu.choice(card, "查看访客册", func():
			app.close_modal()
			app.open_manage_center("companions")
			if is_instance_valid(app.manage_center):
				app.manage_center.pages.select_companion_tab("visitor"))
func character_input(event: InputEvent) -> void:
	if app.shop_open():
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			shop_pressed = true
			shop_dragged = false
			shop_down = DisplayServer.mouse_get_position()
			shop_window_down = app.companion_window.position
		return
	if app.modal_open or not app.model.state.camp.activity.is_empty():return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and app.model.state.mode=="pet":
		if pressed and dragging:release_character()
		pressed=false;app.model.camp_goals.end_pet()
		if is_instance_valid(pet_life) and not pet_life.desk_napping():
			pet_life.interrupt()
		app.s4_menu.call_deferred("pet_menu");accept_event();return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			stop_leaf_play()
			if is_instance_valid(pet_life):
				var napping: bool = pet_life.desk_napping()
				if not napping:
					pet_life.interrupt()
				var local: Vector2 = character.position + event.position - foot_position()
				head_press = not napping and local.y < pet_life.config.head + 7.0 and absf(local.x) < 42.0 and not app.model.state.camp.sleep
			pressed=true;down=DisplayServer.mouse_get_position();window_down=app.companion_window.position;held_for=0;pet_started=false;hold_attempted=false
			last_pointer = down
			stroke_distance = 0
			stroke_turns = 0
			stroke_direction = 0
		else:release_character()
func move_character(mouse: Vector2i) -> void:
	if not pressed:return
	var offset := mouse - down
	var step := Vector2(mouse - last_pointer) / maxf(.1, window_factor())
	last_pointer = mouse
	if is_instance_valid(pet_life):
		if pet_started:
			return
		var displacement := Vector2(offset) / maxf(.1, window_factor())
		if head_press and not dragging and absf(displacement.x) < 19.0 and absf(displacement.y) < 9.0:
			if absf(step.x) >= 1.4 and absf(step.x) >= absf(step.y):
				var direction := signf(step.x)
				if stroke_direction != 0 and direction != stroke_direction:
					stroke_turns += 1
				stroke_direction = direction
				stroke_distance += absf(step.x)
			if held_for >= .14 and stroke_distance >= 14 and stroke_turns >= 1 and app.model.care("pet"):
				pet_started = true
				app.model.state.camp.pet_held = true
				pet_life.stroked()
				commit_pet_response()
			return
		if app.position_locked():
			return
		pet_life.drag_tilt = clampf(step.x * .012, -.15, .15)
	if float(offset.length()) / (maxf(.1, window_factor()) if is_instance_valid(pet_life) else 1.0) >= 6.0 and not dragging:
		dragging=true;app.model.camp_goals.end_pet()
		if is_instance_valid(pet_life):
			if pet_life.desk_napping():
				pet_life.interrupt()
			else:
				app.model.state.camp.sleep = false
		app.model.camp_goals.animate("held")
	if dragging:
		var target := window_down + offset
		if is_instance_valid(pet_life) and app.desk_furniture.area.has_area():
			target = app.DeskSpace.clamp_window(target, app.companion_window.size, app.desk_furniture.area)
		if app.companion_window.position != target:
			app.companion_window.position = target

func cancel_character_gesture() -> void:
	pressed = false
	if dragging:
		dragging = false
		if is_instance_valid(pet_life):
			pet_life.released()
		app.model.camp_goals.animate("land", "idle")
		app.clamp_window()
		app.update_passthrough()

func release_character() -> void:
	if not pressed:return
	if dragging:
		cancel_character_gesture()
		if is_instance_valid(pet_life):
			app.update_pet_home()
		app.commit()
		return
	pressed=false
	if pet_started:app.model.camp_goals.end_pet();app.commit();return
	if not app.pending_food.is_empty():feed_selected(app.pending_food);return
	if is_instance_valid(pet_life):
		if held_for < .45:
			if pet_life.desk_napping():
				pet_life.wake_desk_nap()
			else:
				pet_life.poke()
	elif not hold_attempted:
		interact("pet")
func food_alias(id: String) -> String:
	if id == "snack":
		return "s5_camp_snack"
	if id in app.model.state.camp.meals:
		return "s5_meal_" + id
	return "crop_" + id

func feed_selected(id: String) -> void:
	if app.shop_open() or app.store.blocked or app.save_failure:
		return
	var success: bool
	if id == "snack":
		success = app.model.care("feed")
	elif id in app.model.state.camp.meals:
		success = app.model.camp_goals.feed_meal(id)
	elif is_instance_valid(pet_life):
		success = app.model.camp_goals.feed_crop(id)
	if success:
		if is_instance_valid(pet_life):
			pet_life.fed(id)
		app.pending_food = ""
		app.commit("", "s5_pet_eat" if not is_instance_valid(pet_life) or pet_life.life.mode == "free" else "")
	elif not food_available(id):
		app.notify("这份食物已经用完")

func food_available(id: String) -> bool:
	return id == "snack" or int(app.model.state.camp.meals.get(id, 0)) > 0 or (is_instance_valid(pet_life) and crop_stock(id) > 0)

func crop_stock(id: String) -> int:
	if app.model.crop(id).is_empty():
		return 0
	var goals = app.model.camp_goals
	return app.model.state.camp.materials.get(goals.Garden.material(id), 0)

func update_quick_crop() -> void:
	var id: String = pet_life.config.food
	if crop_stock(id) <= 0:
		for crop_id in app.model.state.profile.crops:
			if crop_stock(crop_id) > 0:
				id = crop_id
				break
	if quick_crop.food_id != id or quick_crop.icon == null:
		quick_crop.food_id = id
		quick_crop.icon = app.art.texture(food_alias(id))
	var stock := crop_stock(id)
	quick_crop.disabled = stock <= 0
	quick_crop.tooltip_text = "%s　库存 %d · 拖给伙伴" % [app.model.crop_name(id), stock]

func toggle_quick_bar() -> void:
	if not is_instance_valid(pet_life):
		return
	if is_instance_valid(quick_bar):
		buttons.erase(quick_bar)
		remove_child(quick_bar)
		quick_bar.queue_free()
		quick_bar = null
		quick_crop = null
		app.update_passthrough()
		return
	quick_bar = HBoxContainer.new()
	quick_bar.name = "PetQuickBar"
	quick_bar.position = Vector2(48, 5)
	quick_bar.add_theme_constant_override("separation", 5)
	quick_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick_bar.z_index = 20
	add_child(quick_bar)
	for id in ["snack", "crop"]:
		var entry := FoodButton.new()
		entry.food_id = id
		entry.custom_minimum_size = Vector2(32, 30)
		entry.focus_mode = Control.FOCUS_NONE
		entry.add_theme_constant_override("icon_max_width", 21)
		quick_bar.add_child(entry)
		if id == "snack":
			entry.icon = app.art.texture(food_alias(id))
			entry.tooltip_text = "免费点心 · 拖给伙伴"
		else:
			quick_crop = entry
		entry.pressed.connect(func(): feed_selected(entry.food_id))
	for entry in [["s5_camp_ball", "玩具", app.s4_menu.companion_toys_menu], ["hand_icon", "收起快捷栏", toggle_quick_bar]]:
		var button: Button = app.button(quick_bar, "", Rect2(), entry[2], entry[0])
		button.custom_minimum_size = Vector2(32, 30)
		button.add_theme_constant_override("icon_max_width", 21)
		button.tooltip_text = entry[1]
		button.focus_mode = Control.FOCUS_NONE
	buttons.append(quick_bar)
	update_quick_crop()
	app.update_passthrough()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and is_instance_valid(pet_life) and app.model.state.mode == "pet":
		pet_life.note_desk_action(app.companion_window, event)
	if furniture_captured():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			cancel_furniture_drag()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				cancel_furniture_drag()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(play_leaf):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			stop_leaf_play()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			var on_leaf := play_leaf.get_global_rect().has_point(event.position)
			stop_leaf_play()
			if on_leaf:
				get_viewport().set_input_as_handled()
				return
	if shop_pressed and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		shop_pressed = false
		if app.shop_open() and not shop_dragged: app.shop_view.random_action()
		return
	if app!=null and app.companion_menu.visible and not app.shop_open() and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		app.call_deferred("dismiss_companion_menu")
		get_viewport().set_input_as_handled()
		return
	if app!=null and not app.modal_open and event is InputEventMouseButton and event.pressed:
		var mode=app.model.state.mode
		if mode in ["garden", "typing"] and not activity_open() and not pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			if mode=="typing":
				if is_instance_valid(typing_view):
					typing_view.cancel_head_tap()
				app.s4_menu.typing_menu.call_deferred()
			elif is_instance_valid(garden_scene):
				var index: int = garden_scene.bed_at(event.position)
				if index >= 0:
					open_bed_detail.call_deferred(index)
				else:
					app.open_manage_center.call_deferred("overview")
			get_viewport().set_input_as_handled()
			return
		if event.ctrl_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var amount:=.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.1
			if activity_open():app.call_deferred("adjust_arcade_scale",amount)
			else:
				app.call_deferred("set_companion_scale",mode,app.companion_scale(mode)+amount)
			get_viewport().set_input_as_handled();return
	if app!=null and activity_open() and not app.modal_open and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D] and not app.model.state.camp.activity.is_empty() and not Arcade.Slots.is_slot(app.model.state.camp.activity) and not app.model.state.camp.activity.kind in Arcade.KINDS and not app.model.state.camp.activity.has("breakout"):
			var a=app.model.state.camp.activity;var direction=-1 if event.keycode in [KEY_LEFT,KEY_A] else 1
			app.model.camp_goals.activity_input(Vector2(a.pet_x+18*direction,180));get_viewport().set_input_as_handled();return
	if pressed and event is InputEventMouseMotion:
		move_character(DisplayServer.mouse_get_position())
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and pressed:
		move_character(DisplayServer.mouse_get_position())
		release_character()
func _exit_tree() -> void:
	focus_session.cancel()

func take_focus_notice() -> bool:
	if focus_session.deadline <= 0 or app == null or app.modal_open or not app.desktop_overlay():
		return false
	if app.overlay_hidden or app.minimized_to_tray or not app.companion_window.visible or app.companion_window.mode == Window.MODE_MINIMIZED:
		return false
	return focus_session.take_due(app.model.state.settings.get("focus_reminder",true))

func advance_typing_frame(dt: float, cursor: Vector2, low_power: bool, reduced: bool) -> void:
	var moved := not typing_cursor.is_finite() or typing_cursor.distance_squared_to(cursor) >= 16.0
	# Time accumulated before an input must never consume that first strike.
	var fresh: bool = moved or typing_view.input_animating()
	overlay_visual_elapsed = dt if fresh else overlay_visual_elapsed + dt
	if not low_power or fresh or typing_view.active_pose() or overlay_visual_elapsed >= .08:
		var elapsed := overlay_visual_elapsed
		if typing_view.last_key_at == typing_view.clock or (typing_view.mouse_engaged() and typing_view.clock == typing_view.last_activity):
			# Expose the first contact even after a long render frame.
			elapsed = minf(elapsed, TypingView.CONTACT_AT + .0001)
		typing_view.advance(elapsed, cursor, reduced)
		if take_focus_notice():
			typing_view.show_focus_notice()
		typing_cursor = cursor
		overlay_visual_elapsed = 0.0

func _process(dt: float) -> void:
	if app==null or not app.small_mode():return
	# Shop and typing skip the life tick; never suspend a window lease there.
	if is_instance_valid(pet_life) and pet_life.window_glance != null and (app.typing_mode() or app.shop_open()):
		pet_life.revoke_window_snapshot()
	if app.desktop_overlay() and (not app.companion_window.visible or app.companion_window.mode == Window.MODE_MINIMIZED):
		if is_instance_valid(pet_life) and not pet_life.suspended:
			pet_life.advance(0.0, false, true)
		return
	if app.typing_mode():
		if is_instance_valid(typing_view) and app.typing_listening:
			var mouse := DisplayServer.mouse_get_position()
			var cursor := Vector2(mouse - app.companion_window.position) / window_factor()
			advance_typing_frame(dt, cursor, app.model.state.settings.get("pet_low_power", true), app.model.state.settings.reduced_motion)
		return
	if not app.shop_open(): shop_pressed = false
	if shop_pressed:
		var shop_offset = DisplayServer.mouse_get_position() - shop_down
		if shop_offset.length() >= 6: shop_dragged = true
		if shop_dragged:
			app.companion_window.position = shop_window_down + shop_offset
			app.clamp_window()
	var camp=app.model.state.camp
	if is_instance_valid(play_leaf):
		leaf_time -= dt
		if app.modal_open or app.minimized_to_tray or activity_open():
			stop_leaf_play()
		elif leaf_linger > 0:
			leaf_linger = maxf(0.0, leaf_linger - dt)
			play_leaf.modulate.a = 1.0 if app.model.state.settings.reduced_motion else smoothstep(0.0, .25, leaf_linger)
			if leaf_linger == 0.0:
				stop_leaf_play()
		elif leaf_time <= 0:
			stop_leaf_play()
		update_toy_motion(dt)
	update_ambient(minf(dt, .1))
	if app.model.state.mode == "garden":
		update_garden_quick_bar(dt)
		if is_instance_valid(garden_guide): garden_guide.update_garden(self,dt)
	if is_instance_valid(pet_life):
		var hidden: bool = app.minimized_to_tray or not app.companion_window.visible or app.companion_window.mode == Window.MODE_MINIMIZED
		if furniture_captured() and (hidden or app.modal_open or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			cancel_furniture_drag()
		if (hidden or app.modal_open) and pressed:
			cancel_character_gesture()
			app.model.camp_goals.end_pet()
		if not app.shop_open():
			overlay_visual_elapsed += dt
			var calm: bool = pet_life.state in ["idle", "sleep", "desk_sleep"] and not pressed and not pet_life.motion.falling and pet_life.effect_time <= 0.0 and camp.life_clip in ["idle", "sleep_loop"]
			if is_instance_valid(sprite) and sprite.has_meta(&"cosmetic_rig"):
				var rig = sprite.get_meta(&"cosmetic_rig")
				if is_instance_valid(rig):
					rig.m18_low_power_idle = calm and not app.modal_open and bool(app.model.state.settings.get("pet_low_power", true))
			if not calm or not app.model.state.settings.get("pet_low_power", true) or overlay_visual_elapsed >= .05:
				pet_life.advance(minf(overlay_visual_elapsed, .1), pressed or app.modal_open, hidden)
				overlay_visual_elapsed = 0.0
		character.position = foot_position() - Vector2(72, 132)
	var has_activity=not app.model.state.camp.activity.is_empty()
	if was_activity and not has_activity and not camp.get("activity_result",{}).is_empty() and app.companion_window.visible and app.companion_window.mode!=Window.MODE_MINIMIZED:app.resize_companion()
	was_activity=has_activity
	if has_activity and not Arcade.Slots.is_slot(camp.activity) and not Arcade.is_modern(camp.activity):
		var a=camp.activity;var direction=float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A))
		if direction!=0:app.model.camp_goals.activity_input(Vector2(a.pet_x+direction*240*minf(dt,.1),180))
		if sprite!=null:sprite.position=Vector2(a.pet_x,170)
	if pressed:
		held_for+=dt
		move_character(DisplayServer.mouse_get_position())
		if not is_instance_valid(pet_life) and not dragging and held_for>=.28 and not hold_attempted and app.pending_food.is_empty():
			hold_attempted = true
			if app.model.care("pet"):
				camp.pet_held=true;pet_started=true;commit_pet_response()
	if not is_instance_valid(pet_life) and app.model.state.mode != "garden":
		refresh()
	update_pet_facing(dt)
func input_polygon() -> PackedVector2Array:
	var factor=window_factor()
	if app.typing_mode():
		var outline := PackedVector2Array([
			Vector2(72, 10), Vector2(195, 10), Vector2(222, 105),
			Vector2(241, 145), Vector2(241, 198), Vector2(227, 243),
			Vector2(58, 247), Vector2(43, 196), Vector2(43, 131)
		])
		if is_instance_valid(typing_view) and typing_view.anchors.has("outline"):
			outline.clear()
			for coords: Array in typing_view.anchors.outline:
				outline.append(TypingView.point(coords))
		for i in outline.size():
			outline[i] *= factor
		return outline
	if app.model.state.mode=="garden":
		if is_instance_valid(garden_scene):
			# Scale a private copy; the scene caches its outline between frames.
			var points: PackedVector2Array = garden_scene.input_polygon().duplicate()
			for i in points.size():
				points[i] *= factor
			return points
		var sz=Vector2(app.companion_window.size);return PackedVector2Array([Vector2.ZERO,Vector2(sz.x,0),sz,Vector2(0,sz.y)])
	var points=PackedVector2Array()
	if app.toast_back.is_visible_in_tree() and app.toast_back.get_viewport()==app.companion_window:
		var r=app.toast_back.get_rect()
		for p in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:points.append(p*factor)
	# Windows clips drawing to this OS region. Keep it stable across all frames,
	# including the small autonomous walk, and include the whole input target.
	var pet_rect := PetLife.s6_pet_rect(foot_position())
	for p in [pet_rect.position,Vector2(pet_rect.end.x,pet_rect.position.y),pet_rect.end,Vector2(pet_rect.position.x,pet_rect.end.y)]:points.append(p*factor)
	if is_instance_valid(pet_life):
		for rect in pet_life.prop_bounds():
			for p in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
				points.append(p * factor)
	for btn in buttons:
		if not is_instance_valid(btn):continue
		var rect=btn.get_rect()
		for p in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]:points.append(p*factor)
	if points.size()<3:
		for p in [Vector2(15,40),Vector2(145,40),Vector2(145,180),Vector2(15,180)]:points.append(p*factor)
	return Geometry2D.convex_hull(points)
func _draw() -> void:
	if app==null or app.typing_mode():return
	var a=app.model.state.camp.activity
	if a.is_empty() or a.get("kind") == app.model.camp_goals.SkyProgress.KIND or Arcade.Slots.is_slot(a) or Arcade.is_modern(a):return
	if a.kind=="play_pea":
		if not a.pea.is_empty():
			var pea=app.art.texture("s5_camp_pea")
			if pea:draw_texture_rect(pea,Rect2(a.pea.x-12,a.pea.y-12,24,24),false)
	else:
		var ball=app.art.texture("s5_camp_ball")
		if ball:draw_texture_rect(ball,Rect2(a.ball[0]-7,a.ball[1]-7,14,14),false)
		for brick in a.get("bricks",[]):
			if brick.hp>0:draw_style_box(arcade_brick(Color("c3d39e") if brick.y<80 else Color("f0c68f") if brick.y<98 else Color("d1c1dd")),Rect2(brick.x,brick.y,54,15))
		draw_style_box(arcade_brick(Color("99b68b")),Rect2(a.pet_x-(40 if a.easy else 30),181,80 if a.easy else 60,8))
func arcade_brick(color: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new();style.bg_color=color;style.border_color=Color("795247");style.set_border_width_all(1);style.set_corner_radius_all(5);return style
