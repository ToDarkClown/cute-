extends Control
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const SlotView=preload("res://scripts/garden_guard/s5_slot_view.gd")
const ArcadeView=preload("res://scripts/garden_guard/s5_arcade_view.gd")
const LegacyArcadeView=preload("res://scripts/garden_guard/s5_arcade_legacy_view.gd")
const CompanionToy = preload("res://scripts/garden_guard/s5_companion_toy.gd")
class FoodButton extends Button:
	var owner_view: Control
	var food_id="snack"
	func _get_drag_data(_at: Vector2) -> Variant:
		var preview=TextureRect.new();preview.texture=icon;preview.custom_minimum_size=Vector2(40,40);preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;set_drag_preview(preview);return {"food":food_id}
class LifeTarget extends Control:
	var owner_view: Control
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:return not owner_view.app.shop_open() and data is Dictionary and data.has("food")
	func _drop_data(_at: Vector2, data: Variant) -> void:owner_view.feed_selected(data.food)
class ReactionOverlay extends Control:
	var owner_view: Control
	func _draw() -> void:
		var c=owner_view.app.model.state.camp;var foot=owner_view.foot_position()
		var goals = owner_view.app.model.camp_goals
		var actor: String = c.selected_companion_id
		var reduced: bool = owner_view.app.model.state.settings.reduced_motion
		if not goals.affection_pose.is_empty():
			var heart = owner_view.app.art.texture("heart_icon")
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
			var food = owner_view.app.art.texture("s5_camp_snack" if food_id.is_empty() else "s5_meal_" + food_id)
			var drift := 0.0 if reduced else sin(c.life_elapsed * 8) * 2
			if food:draw_texture_rect(food,Rect2(foot+Vector2(-12+drift,-78),Vector2(24,24)),false)
		elif actor in goals.PLAY_PILOT_ACTORS and (c.life_clip == "play" or owner_view.favorite_celebration()):
			var color := Color("5a8647") if actor == "healer" else Color("ab7339")
			if actor == "bell":
				draw_chime(foot + Vector2(36, -103), color)
			else:
				for offset in [Vector2(30, -106), Vector2(42, -94)]:
					var center: Vector2 = foot + offset
					draw_line(center - Vector2(4, 0), center + Vector2(4, 0), color, 2, true)
					draw_line(center - Vector2(0, 4), center + Vector2(0, 4), color, 2, true)
	func draw_chime(at: Vector2, color: Color) -> void:
		for radius in [6.0, 11.0]:
			draw_arc(at, radius, -.92, .92, 10, color, 2, true)
	func _process(_dt: float) -> void:queue_redraw()
var app: Node
var sprite: AnimatedSprite2D
var layout_key=""
var actor_key=""
var shop_pressed = false
var shop_dragged = false
var shop_down = Vector2i.ZERO
var shop_window_down = Vector2i.ZERO
var dragging=false
var pressed=false
var down=Vector2i.ZERO
var window_down=Vector2i.ZERO
var held_for=0.0
var pet_started=false
var hold_attempted := false
var wish_label: Label
var farm_label: Label
var activity_label: Label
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
var autonomous_time=0.0
var autonomous_index=0
var autonomous_offset=0.0
var pointer_offset=Vector2.ZERO
var result_was_shown=false
var garden_menu_button: Button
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
var presence := ""
var encounter_delay := 15.0
var encounter_clock := 0.0
var encounter_sprite: AnimatedSprite2D

const TypingView = preload("res://scripts/garden_guard/s5_typing_view.gd")
var typing_view: Control

func activity_open() -> bool:return not app.typing_mode() and (not app.model.state.camp.activity.is_empty() or not app.model.state.camp.get("activity_result",{}).is_empty())
func setup(controller: Node) -> void:app=controller;set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);mouse_filter=Control.MOUSE_FILTER_IGNORE;refresh()
func window_factor() -> float:return app.companion_window.size.x/float(app.companion_window.content_scale_size.x)
func foot_position() -> Vector2:
	if app.typing_mode():return Vector2(164, 280)
	if activity_open():return Vector2(app.model.state.camp.activity.get("pet_x",160),194)
	if app.model.state.mode=="garden":return Vector2(335,218)
	return Vector2(80,169)
func clear_view() -> void:
	typing_view = null
	stop_leaf_play()
	end_encounter()
	for child in get_children():remove_child(child);child.queue_free()
	buttons=[];wish_label=null;farm_label=null;activity_label=null;crop_picture=null;planter_picture=null;sprite=null;character=null;garden_menu_button=null
func add_button(text: String, rect: Rect2, action: Callable, alias: String = "") -> Button:
	var btn=app.button(self,text,rect,action,alias);btn.add_theme_font_size_override("font_size",13);btn.focus_mode=Control.FOCUS_NONE;btn.z_index=20;buttons.append(btn);return btn
func add_arcade_toolbar(parent: Control, right: float, top: float, height: float = 32) -> void:
	var row := HBoxContainer.new()
	row.name = "ArcadeToolbar"
	row.position = Vector2(right - 36, top)
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	for item in [["Exit", "退出小游戏", 0.0]]:
		var button: Button = app.button(row, "", Rect2(), func(): exit_activity.call_deferred())
		button.name = item[0]
		button.tooltip_text = item[1]
		button.accessibility_name = item[1]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(36, height)
		button.draw.connect(draw_arcade_icon.bind(button, item[0]))

func draw_arcade_icon(button: Button, icon: String) -> void:
	var center := (button.size * .5).floor()
	var ink := Color("563a2c")
	if icon == "Exit":
		button.draw_polyline(PackedVector2Array([center + Vector2(-1, -7), center + Vector2(-7, -7), center + Vector2(-7, 7), center + Vector2(-1, 7)]), ink, 2, true)
		button.draw_line(center + Vector2(-3, 0), center + Vector2(8, 0), ink, 2, true)
		button.draw_polyline(PackedVector2Array([center + Vector2(4, -4), center + Vector2(8, 0), center + Vector2(4, 4)]), ink, 2, true)

func add_window_drag_region(parent: Control, rect: Rect2, show_hint: bool = true) -> void:
	var handle := Control.new()
	handle.name = "WindowDragHandle"
	handle.position = rect.position
	handle.size = rect.size
	parent.add_child(handle)
	app.enable_window_drag(handle,show_hint)

func refresh() -> void:
	if app==null:return
	var c=app.model.state.camp;var key=str([app.model.state.mode,c.activity.get("id",0),c.get("activity_result",{}).get("id",0),c.selected_companion_id,c.active_wish,c.claimed.size()])
	if app.model.state.mode not in ["pet", "garden"]:
		presence = ""
	if app.typing_mode():
		if not is_instance_valid(typing_view):
			layout_key = key
			rebuild()
		return
	if key!=layout_key:layout_key=key;rebuild()
	var previewing_actor: bool = app.shop_open() and app.shop_view.scope != "toys" and not app.shop_view.is_scene_target()
	if sprite!=null and sprite.sprite_frames!=null and not previewing_actor:
		var pose=c.life_clip
		var revision: int=app.model.camp_goals.animation_revision
		if sprite.animation!=pose or pose_revision!=revision:
			pose_revision=revision
			sprite.play(pose)
			sprite.set_frame_and_progress(0,0.0)
		if pose=="idle" or (not c.activity.is_empty() and c.activity.kind=="play_pea"):
			sprite.pause();sprite.frame=2 if pose=="idle" and c.activity.is_empty() and fmod(c.life_elapsed,9.0)>8.75 else 0
		else:sprite.speed_scale=0 if app.model.state.settings.reduced_motion else .7
	if not previewing_actor and sprite!=null and app.cosmetic_visuals!=null:
		app.cosmetic_visuals.apply(sprite,c.selected_companion_id,"life",app.model.cosmetic_shop.outfit(app.model.state.profile,c.selected_companion_id),app.model.state.settings.reduced_motion)
	if not previewing_actor and sprite != null and not activity_open():
		update_reaction_pose()
	if garden_menu_button!=null:garden_menu_button.text="菜单 · 访客" if not c.visitor.is_empty() else "☰ 菜单"
	if wish_label!=null:
		var w=app.model.camp_goals.wish();wish_label.text=w.get("title","选心愿 · 种菜与伙伴互动")+(" · 领取" if app.model.camp_goals.ready() else "")
		for counter in wish_counters:counter.label.text="%d/%d" % [w.materials[counter.material]-app.model.camp_goals.need(counter.material),w.materials[counter.material]]
		if wish_action!=null and not w.is_empty():wish_action.text={"pet":"摸摸","feed":"喂点心","water":"浇水","visitor":"招呼","meal":"喂料理","play_pea":"接种子","play_ball":"弹球消砖"}[w.action]+(" ✓" if app.model.camp_goals.progress(w.id).action else "")
	if farm_label!=null:
		farm_label.text="播种" if not c.crop else "收获" if c.remaining<=0 else "生长 %d秒" % int(ceil(c.remaining))
		var material_alias={"leafy":"crop_leafy","daikon":"crop_daikon","edamame":"crop_edamame"}[c.crop_id]
		if c.crop and c.remaining>0:
			var fraction=1-c.remaining/app.model.crop(c.crop_id).desktop_seconds
			material_alias="s5_growth_"+c.crop_id if fraction>=1.0/3 else "sprout_icon"
		var profile: Dictionary = app.model.state.profile
		var seed_id: String = app.cosmetic_visuals.scene_equipped(profile, "scene_seed")
		var show_packet: bool = not c.crop and not seed_id.is_empty()
		planter_picture.texture = app.cosmetic_visuals.scene_image(profile, "scene_plot")
		crop_picture.texture = app.cosmetic_visuals.scene_texture("scene_seed", seed_id, c.crop_id) if show_packet else app.art.texture(material_alias)
		crop_picture.visible = c.crop or show_packet
	if activity_label!=null and not c.activity.is_empty() and not Arcade.is_modern(c.activity):
		activity_label.text=("接种子" if c.activity.kind=="play_pea" else "弹球消砖")+" · %d秒 · %d分" % [int(ceil(30-c.activity.elapsed)),c.activity.score]
		if c.activity.kind=="play_ball":activity_label.text+=" · ♥%d" % c.activity.get("lives",3)
	queue_redraw()
func rebuild() -> void:
	clear_view();wish_counters=[];wish_action=null;pose_revision=-1;cached_polygon=PackedVector2Array();var c=app.model.state.camp;var activity=not c.activity.is_empty();var result=not c.get("activity_result",{}).is_empty();var garden=app.model.state.mode=="garden"
	if app.typing_mode():
		typing_view = TypingView.new()
		typing_view.name = "TypingGuard"
		add_child(typing_view)
		typing_view.setup(app.art, app.typing_actor(), app.ui_theme.default_font)
		add_window_drag_region(self, Rect2(4, 16, 280, 270), false)
		queue_redraw()
		return
	if activity and Arcade.Slots.is_slot(c.activity):
		var cabinet := SlotView.new()
		add_child(cabinet)
		# Add the handle before the cabinet controls so the toolbar stays clickable.
		add_window_drag_region(cabinet, Rect2(0, 0, SlotView.CANVAS.x, 50))
		cabinet.setup(app,self)
		return
	if activity and Arcade.is_modern(c.activity):
		var arena=ArcadeView.new() if c.activity.get("version")==4 else LegacyArcadeView.new();add_child(arena);arena.setup(app,self)
		add_window_drag_region(self, Rect2(0, 0, arena.size.x, 52))
		return
	elif activity:
		var bg=app.panel(self,Rect2(2,2,316,236),Color("fff3db"));bg.show_behind_parent=true;activity_label=app.label(self,"",Vector2(12,8),15)
		app.label(self,"鼠标移动 / ← → / A D · 接住种子" if c.activity.kind=="play_pea" else "鼠标移动 / ← → / A D · 反弹球消砖",Vector2(12,32),12)
		add_window_drag_region(self, Rect2(0, 0, 320, 32))
		add_arcade_toolbar(self, 308, 205, 28)
		var play_area=Control.new();play_area.position=Vector2(5,40);play_area.size=Vector2(310,160);play_area.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(play_area)
		play_area.gui_input.connect(func(event):
			if event is InputEventMouseMotion:app.model.camp_goals.activity_input(event.position+play_area.position))
	elif result:
		var r=c.activity_result
		if r.get("version")==4:
			arcade_result(r)
			add_window_drag_region(self, Rect2(0, 0, 480, 64))
			return
		app.panel(self,Rect2(2,2,316,236),Color("fff3db"));app.label(self,"陪玩完成 · %d分" % r.score,Vector2(22,16),22)
		add_window_drag_region(self, Rect2(0, 0, 320, 52))
		var best=maxi(r.score,c.get("arcade_best",{}).get(r.kind,0))
		for record in c.activity_records:
			if record.kind==r.kind:best=maxi(best,record.score)
		app.label(self,"最高 %d分 · 心愿动作已记录" % best,Vector2(22,54),14)
		app.label(self,"本局获得 %d 金币 · 余额 %d" % [r.get("coins",0),app.model.state.profile.coins],Vector2(22,81),15)
		app.label(self,supply_summary(r),Vector2(22,114),13)
		app.label(self,Arcade.NAMES[r.kind],Vector2(22,145),18)
		show_play_reply(r.actor, Vector2(22, 175))
		add_button("再玩一局",Rect2(12,205,118,28),func():var kind=r.kind;app.model.camp_goals.animate("idle");app.model.camp_goals.start_activity(kind,app.model.state.settings.easy_play);layout_key="";app.resize_companion();refresh();app.commit("新一局开始"))
		add_arcade_toolbar(self, 308, 205, 28);return
	elif garden:
		add_window_drag_region(self,Rect2(0,0,480,300),false)
		var theme=c.theme;var background="desktop_island" if theme.is_empty() else theme
		app.picture(self,background,Rect2(0,35,480,240))
		var title_rect := Rect2(12,8,146,42)
		app.panel(self,title_rect,Color("fff3db"))
		var title: Label = app.label(self,"萝卜小院",title_rect.position,20)
		title.name="GardenTitle"
		title.size=title_rect.size
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		add_window_drag_region(self,title_rect,false)
		var shop_button := add_button("商城",Rect2(166,10,78,36),app.open_shop,"supply_satchel")
		shop_button.add_theme_constant_override("icon_max_width",20)
		var pet_button := add_button("桌宠模式",Rect2(252,10,96,36),func():app.switch_mode("pet"),"s5_mode_pet")
		pet_button.add_theme_constant_override("icon_max_width",20)
		garden_menu_button=add_button("☰ 菜单",Rect2(356,10,108,36),func():app.s4_menu.garden_menu("伙伴" if not app.model.state.camp.visitor.is_empty() else ""))
		var plot=add_button("",Rect2(48,102,144,124),farm)
		planter_picture=app.picture(plot,"planter",Rect2(8,38,128,60));crop_picture=app.picture(plot,"crop_daikon",Rect2(38,6,68,68));farm_label=app.label(plot,"",Vector2(12,98),14);farm_label.size=Vector2(120,24);farm_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		add_button("浇水",Rect2(48,244,128,40),func():
			if app.model.water():app.commit("已浇水 · 生长缩短15秒")
			else:app.notify("每株仅浇一次，成熟株无需浇水"),"water_icon")
		add_button("陪玩",Rect2(192,244,128,40),app.s4_menu.play_menu)
		add_button("主线",Rect2(336,244,128,40),func():app.switch_mode("main"))
	if activity and c.activity.kind!="play_pea":return
	sprite=AnimatedSprite2D.new();var actor=c.selected_companion_id
	if app.art.config.get("life",{}).has(actor) and ResourceLoader.exists(app.art.config.life[actor]):sprite.sprite_frames=app.art.life_frames(actor)
	sprite.position=foot_position()-Vector2(0,24 if activity else 48);sprite.scale=Vector2.ONE*(.45 if activity else .7 if result else .9 if garden else 1.0)*app.art.life_render_scale(actor);sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;add_child(sprite)
	if not activity:
		var reaction=ReactionOverlay.new();reaction.name="InteractionFeedback";reaction.owner_view=self;reaction.mouse_filter=Control.MOUSE_FILTER_IGNORE;reaction.z_index=10;add_child(reaction)
	if not activity and not result:
		character=LifeTarget.new();character.owner_view=self;character.position=foot_position()-Vector2(72,132);character.size=Vector2(144,154);character.mouse_filter=Control.MOUSE_FILTER_STOP;character.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;character.gui_input.connect(character_input);add_child(character)

func favorite_celebration() -> bool:
	var c: Dictionary = app.model.state.camp
	return c.life_clip == "celebrate" and app.model.camp_goals.reaction_food == app.model.s5.favorite_meals.get(c.selected_companion_id)

func update_reaction_pose() -> void:
	var c: Dictionary = app.model.state.camp
	sprite.position = foot_position() - Vector2(0, 48)
	sprite.rotation = 0.0
	if app.model.state.settings.reduced_motion or c.selected_companion_id not in app.model.camp_goals.PLAY_PILOT_ACTORS:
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
			"bell":
				sprite.rotation = (.22 if close else .13) * sin(time * 22) * (1.0 - smoothstep(.2, .65, time))
	elif c.life_clip == "pet_start":
		match c.selected_companion_id:
			"bigmouth":
				var lean := sin(PI * smoothstep(.15, .62, time))
				sprite.position += Vector2(5, 4) * lean
			"healer":
				sprite.rotation = -.10 * sin(PI * smoothstep(0.0, .63, time))
			"bell":
				sprite.rotation = .15 * sin(time * 19) * (1.0 - smoothstep(.14, .58, time))
	elif favorite_celebration() or c.life_clip == "play":
		var bounce := sin(PI * clampf(time / .55, 0.0, 1.0))
		match c.selected_companion_id:
			"bigmouth":
				sprite.position += Vector2(leaf_side * 7 if c.life_clip == "play" else 0.0, -9) * bounce
			"healer":
				sprite.position.y -= 4 * bounce
				sprite.rotation = -.15 * bounce
			"bell":
				sprite.rotation = .18 * sin(time * 20) * (1.0 - smoothstep(.12, .66, time))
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
	if app.model.state.camp.selected_companion_id not in app.model.camp_goals.PLAY_PILOT_ACTORS:
		return
	if kind != "leaf" and kind not in app.model.state.camp.companion_affection.toys:
		return
	stop_leaf_play()
	end_encounter()
	toy_kind = kind
	autonomous_time = 0.0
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
		if goals.show_affection("greet"):
			return
	if mode != "garden":
		return
	var neighbor: String = goals.ENCOUNTER_PARTNERS.get(c.selected_companion_id, "")
	if neighbor.is_empty() or neighbor not in app.model.state.profile.unlocked:
		end_encounter()
		return
	if encounter_sprite == null:
		encounter_delay -= dt
		if encounter_delay > 0:
			return
		encounter_delay = 55.0
		encounter_sprite = AnimatedSprite2D.new()
		encounter_sprite.sprite_frames = app.art.life_frames(neighbor)
		encounter_sprite.scale = Vector2.ONE * .77 * app.art.life_render_scale(neighbor)
		encounter_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(encounter_sprite)
		encounter_sprite.play("pet_end" if c.selected_companion_id == "bell" else "idle")
		if app.model.state.settings.reduced_motion:
			encounter_sprite.pause()
	encounter_clock += dt
	var arrival := smoothstep(0.0, .55, encounter_clock)
	var departure := smoothstep(1.5, 2.05, encounter_clock)
	if app.model.state.settings.reduced_motion:
		encounter_sprite.position = Vector2(403, 173)
	else:
		encounter_sprite.position = Vector2(444 - 41 * (arrival - departure), 173)
		encounter_sprite.modulate.a = minf(arrival, 1.0 - departure)
		encounter_sprite.rotation = -.12 * sin(PI * smoothstep(.55, 1.5, encounter_clock))
	if encounter_clock >= 2.05:
		end_encounter()
func supply_summary(result: Dictionary) -> String:
	if result.full:return "补给 +%d · 库存满，保留未发放档位" % result.reward
	var used: Array=app.model.state.camp.get("play_rewards",[])
	var goals: Array=Arcade.GOALS[result.kind]
	if result.reward>0:return "出征补给 +%d" % result.reward
	if goals.all(func(goal):return result.kind+"_"+str(goal) in used):return "出征补给 +0 · 两档均已获得"
	return "出征补给 +0 · 首次达到分数档位发放"

func arcade_result(result: Dictionary) -> void:
	var camp=app.model.state.camp
	var goals: Array=Arcade.GOALS[result.kind]
	app.panel(self,Rect2(2,2,476,396),Color("fff3db"))
	app.label(self,Arcade.NAMES[result.kind]+" · "+("挑战完成" if result.won else "本局结束"),Vector2(24,22),23)
	app.panel(self,Rect2(24,72,432,130),Color("e7edd5"))
	app.label(self,"%d 分" % result.score,Vector2(43,87),34)
	app.label(self,"最高 %d   ·   第 %d 关" % [camp.get("arcade_best",{}).get(result.kind,result.score),result.stage],Vector2(43,151),16)
	if result.best_combo>1:app.label(self,"最高连击 %d" % result.best_combo,Vector2(272,151),15)
	for i in range(goals.size()):
		var reached: bool=result.score>=goals[i]
		var x: float=24+i*220
		app.panel(self,Rect2(x,217,212,48),Color("e7edd5") if reached else Color("f4e8d1"))
		app.label(self,"%d 分  ·  %d 金币%s" % [goals[i],app.model.Progress.ARCADE_COINS[i+1]," ✓" if reached else ""],Vector2(x+14,228),15)
	app.label(self,"本局获得 %d 金币  ·  余额 %d" % [result.get("coins",0),app.model.state.profile.coins],Vector2(24,271),18)
	app.label(self,supply_summary(result),Vector2(24,305),14)
	add_button("再玩一局",Rect2(24,338,130,38),func():
		app.model.camp_goals.animate("idle")
		if app.model.camp_goals.start_activity(result.kind,app.model.state.settings.easy_play):
			app.resize_companion()
			app.commit("新一局开始",""))
	show_play_reply(result.actor, Vector2(168, 346))
	add_arcade_toolbar(self, 456, 338, 38)

func show_play_reply(actor: String, at: Vector2) -> void:
	var reply := {"bigmouth": "大嘴高兴地蹦了一下", "healer": "医师朝你轻轻点头", "bell": "团子摇铃回应"}.get(actor, "") as String
	if not reply.is_empty():
		app.label(self, reply, at, 14)

func exit_activity() -> void:
	var active: Dictionary=app.model.state.camp.activity
	if active.get("ended",false):app.model.camp_goals.finish_activity()
	var completed: bool=not app.model.state.camp.get("activity_result",{}).is_empty()
	var partner: String = app.model.state.camp.get("activity_result", {}).get("actor", "")
	var message: String="金币余额已保存" if Arcade.Slots.is_slot(active) else ("已返回，得分与奖励已保存" if completed else "已退出本局，未发放奖励")
	was_activity=false
	app.model.camp_goals.stop_activity()
	layout_key=""
	if app.arcade_return_to_main:
		app.arcade_return_to_main=false
		app.switch_mode("main")
	else:
		if completed and partner == app.model.state.camp.selected_companion_id:
			app.model.camp_goals.play_together()
		app.resize_companion()
		app.commit(message)
func claim_or_manage() -> void:
	var goals=app.model.camp_goals
	if goals.ready():
		var w=goals.wish().duplicate(true)
		if goals.claim() and app.commit("心愿收藏已收下","wish_complete"):app.s4_menu.story(w)
	else:app.s4_menu.camp_menu()
func farm() -> void:
	var c=app.model.state.camp
	if not c.crop:app.commit(app.model.camp_farm(c.crop_id),"sow");return
	var result=app.model.camp_farm(c.crop_id);app.commit(result,"harvest" if not c.crop else "click")
	if "已满" in result:
		var body=app.s4_menu.page("容量已满 · 成熟作物保留")
		app.s4_menu.info_card(body,"成熟作物仍在田里","心愿需求、材料各3份、补给3份分别记账。选择下面一种方式处理收成。",app.art.texture("crop_"+c.crop_id))
		var exchange=app.s4_menu.info_card(body,"兑换金币","只领取金币，本株不增加材料、补给或心愿进度。")
		app.s4_menu.choice(exchange,"收成兑换 · 金币 +%d" % app.model.Progress.HARVEST_COINS,func():
			app.close_modal()
			app.commit(app.model.camp_goals.farm(c.crop_id,false,true),"harvest"))
		var kitchen=app.s4_menu.info_card(body,"消耗库存材料","可做料理腾出材料空间，再回来收获。",app.art.texture("s5_cook_pot"))
		app.s4_menu.choice(kitchen,"去料理台",app.s4_menu.cooking)
		var gift=app.s4_menu.info_card(body,"赠送本株","不获得奖励；赠送后田地变为空田。")
		app.s4_menu.choice(gift,"明确赠送本株 · 不获得奖励",func():app.commit(app.model.camp_goals.farm(c.crop_id,true));app.close_modal())
func interact(kind: String) -> void:
	autonomous_time=0
	if kind in ["garden","main"]:app.switch_mode(kind);return
	if kind=="feed":app.s4_menu.food();return
	if kind=="play":app.s4_menu.play_menu();return
	if app.model.care(kind):
		if kind == "pet":
			commit_pet_response()
		else:
			app.commit("", "s5_pet_sleep")

func commit_pet_response() -> void:
	var bell: bool = app.model.state.camp.selected_companion_id == "bell"
	if app.commit("", "" if bell else "click") and bell:
		app.audio.sound("bell_chime", false)
func visitor_menu() -> void:
	var c=app.model.state.camp
	var v=app.model.lookup(app.model.rules.visitors,c.visitor)
	var body=app.s4_menu.page("小院访客")
	var card=app.s4_menu.info_card(body,v.name,"",app.art.texture("speech_bubble"))
	for kind in ["hello","gift","later"]:
		app.s4_menu.choice(card,{"hello":"打招呼","gift":"赠送 1 份库存材料","later":"下次再来"}[kind],func():
			if app.model.camp_goals.visitor_interact(kind):app.commit("","visitor_note");app.close_modal()
			else:app.notify("所需库存材料不足"))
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
		pressed=false;dragging=false;app.model.camp_goals.end_pet();app.s4_menu.call_deferred("pet_menu");accept_event();return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			stop_leaf_play()
			pressed=true;down=DisplayServer.mouse_get_position();window_down=app.companion_window.position;held_for=0;pet_started=false;hold_attempted=false;pointer_offset=Vector2.ZERO
		else:release_character()
func move_character(offset: Vector2) -> void:
	if not pressed:return
	if offset.length()>=6 and not dragging:
		dragging=true;app.model.camp_goals.end_pet();app.model.camp_goals.animate("held");app.update_passthrough()
	if dragging:
		app.companion_window.position=window_down+Vector2i(offset);app.clamp_window()
func release_character() -> void:
	if not pressed:return
	pressed=false
	if dragging:
		dragging=false;app.model.camp_goals.animate("land","idle");app.clamp_window();app.commit();app.update_passthrough();return
	if pet_started:app.model.camp_goals.end_pet();app.commit();return
	if not app.pending_food.is_empty():feed_selected(app.pending_food);return
	if not hold_attempted:interact("pet")
func feed_selected(id: String) -> void:
	if app.shop_open(): return
	autonomous_time=0
	var success=app.model.care("feed") if id=="snack" else app.model.camp_goals.feed_meal(id)
	if success:app.pending_food="";app.commit("","s5_pet_eat")
	elif app.model.state.camp.meals.get(id,1)<=0:app.notify("这份料理已经用完")
func _input(event: InputEvent) -> void:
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
			app.s4_menu.call_deferred("typing_menu" if mode=="typing" else "garden_menu")
			get_viewport().set_input_as_handled()
			return
		if event.ctrl_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var amount:=.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.1
			if activity_open():app.call_deferred("adjust_arcade_scale",amount)
			else:
				var scale_mode = "pet" if mode=="typing" else mode
				app.call_deferred("set_companion_scale",scale_mode,app.companion_scale(scale_mode)+amount)
			get_viewport().set_input_as_handled();return
	if app!=null and activity_open() and not app.modal_open and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D] and not app.model.state.camp.activity.is_empty() and not Arcade.Slots.is_slot(app.model.state.camp.activity) and not app.model.state.camp.activity.kind in Arcade.KINDS:
			var a=app.model.state.camp.activity;var direction=-1 if event.keycode in [KEY_LEFT,KEY_A] else 1
			app.model.camp_goals.activity_input(Vector2(a.pet_x+18*direction,180));get_viewport().set_input_as_handled();return
	if pressed and event is InputEventMouseMotion:
		pointer_offset+=event.screen_relative
		move_character(pointer_offset)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and pressed:release_character()
func _process(dt: float) -> void:
	if app==null or not app.small_mode():return
	if app.typing_mode():
		if is_instance_valid(typing_view) and app.typing_listening:
			var mouse := DisplayServer.mouse_get_position()
			var cursor := Vector2(mouse - app.companion_window.position) / window_factor()
			typing_view.advance(dt, cursor, app.model.state.settings.reduced_motion)
			var signals: PackedInt32Array = app.typing_input.poll()
			if not app.modal_open:
				typing_view.feed(signals)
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
	if not app.minimized_to_tray and app.model.state.mode=="pet" and not app.modal_open and not pressed and not is_instance_valid(play_leaf) and camp.activity.is_empty() and not camp.sleep:
		autonomous_time+=minf(dt,0.1)
		if autonomous_time>=75 and camp.life_clip=="idle":
			autonomous_time=0;autonomous_index=(autonomous_index+1)%2
			app.model.camp_goals.animate(["wake","drowsy"][autonomous_index],"idle")
	var has_activity=not app.model.state.camp.activity.is_empty()
	if was_activity and not has_activity and not camp.get("activity_result",{}).is_empty() and app.companion_window.visible and app.companion_window.mode!=Window.MODE_MINIMIZED:app.resize_companion()
	was_activity=has_activity
	if has_activity and not Arcade.Slots.is_slot(camp.activity) and not Arcade.is_modern(camp.activity):
		var a=camp.activity;var direction=float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A))
		if direction!=0:app.model.camp_goals.activity_input(Vector2(a.pet_x+direction*240*minf(dt,.1),180))
		if sprite!=null:sprite.position=Vector2(a.pet_x,170)
	if pressed:
		held_for+=dt;var mouse=DisplayServer.mouse_get_position();var movement=mouse.distance_to(down)
		if movement>=6:move_character(Vector2(mouse-down))
		if not dragging and held_for>=.28 and not hold_attempted and app.pending_food.is_empty():
			hold_attempted = true
			if app.model.care("pet"):
				camp.pet_held=true;pet_started=true;commit_pet_response()
	refresh()
func input_polygon() -> PackedVector2Array:
	var factor=window_factor()
	if app.typing_mode():
		var outline := PackedVector2Array([Vector2(75, 12), Vector2(242, 12), Vector2(284, 139), Vector2(284, 287), Vector2(4, 287), Vector2(4, 190)])
		for i in outline.size():
			outline[i] *= factor
		return outline
	if app.model.state.mode=="garden" or activity_open():
		var sz=Vector2(app.companion_window.size);return PackedVector2Array([Vector2.ZERO,Vector2(sz.x,0),sz,Vector2(0,sz.y)])
	var points=PackedVector2Array()
	if app.toast.visible and app.toast_back!=null:
		var r=app.toast_back.get_rect()
		for p in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:points.append(p*factor)
	# Windows clips drawing to this OS region. Keep it stable across all frames,
	# including the small autonomous walk, and include the whole input target.
	var foot=foot_position();var pet_rect=Rect2(foot-Vector2(72,132),Vector2(144,154))
	for p in [pet_rect.position,Vector2(pet_rect.end.x,pet_rect.position.y),pet_rect.end,Vector2(pet_rect.position.x,pet_rect.end.y)]:points.append(p*factor)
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
	if a.is_empty() or Arcade.Slots.is_slot(a) or Arcade.is_modern(a):return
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
	if a.get("feedback_for",0)>0:draw_string(app.ui_theme.default_font,Vector2(clampf(a.pet_x-48,14,190),130),a.feedback,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("507559"))
func arcade_brick(color: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new();style.bg_color=color;style.border_color=Color("795247");style.set_border_width_all(1);style.set_corner_radius_all(5);return style
