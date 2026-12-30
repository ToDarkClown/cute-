extends Node2D
## 花园弹珠台的表现层。物理、任务与计分全在 s5_pinball.gd 里跑，这里只读状态。
##
## 渲染：静态机台按「实际输出像素」烘焙（窗口 1.0~2.5 倍各用自己的分辨率），
## 动态层与全部文字直接画在画布上，由引擎按当前缩放光栅化，所以任何窗口尺寸下都是清晰的。
## 烘焙只在窗口缩放停止后重建一次，拖动过程中沿用旧纹理。

const Cabinet = preload("res://scripts/garden_guard/s5_pinball_cabinet.gd")
const Art = preload("res://scripts/garden_guard/s5_pinball_art.gd")
const Pinball = preload("res://scripts/garden_guard/s5_pinball.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Craft = preload("res://scripts/garden_guard/s8_craft_frame.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
const Layout = Pinball.Layout
const INK := Color("22150c")
const PAPER_INK := Color("4a3221")
const PAPER_SUB := Color("6b5038")
const PAPER_HINT := Color("8b7457")
const PAPER_PASS := Color("b39f84")
const PAPER_LEAF := Color("4f6b39")
const ENAMEL_LABEL := Color("fffdf2")
const ENAMEL_SHADOW := Color("16301f", .88)
const GOLD := Color("ffdf9d")
const BUMPER_IDS := [
	["scene/pinball/pin_bumper_apricot_0", "scene/pinball/pin_bumper_apricot_1"],
	["scene/pinball/pin_bumper_wisteria_0", "scene/pinball/pin_bumper_wisteria_1"],
	["scene/pinball/pin_bumper_marigold_0", "scene/pinball/pin_bumper_marigold_1"],
]
const MEDAL_IDS := [
	"scene/pinball/pin_medal_sow",
	"scene/pinball/pin_medal_water",
	"scene/pinball/pin_medal_bloom",
	"scene/pinball/pin_medal_harvest",
	"scene/pinball/pin_medal_windmill",
	"scene/pinball/pin_medal_bridge",
]
const PLUNGER_IDS := [
	"scene/pinball/pin_plunger_0",
	"scene/pinball/pin_plunger_1",
	"scene/pinball/pin_plunger_2",
	"scene/pinball/pin_plunger_3",
]
const LANE_ARROWS := [Vector2(359, 238), Vector2(359, 222), Vector2(359, 206)]
const FLOWER_NAMES := ["杏桃花", "紫藤花", "金盏花"]
const PETALS := [Color("c4705f"), Color("9d7fb4"), Color("d9a94e")]
const CROP_COLORS := [Color("d8794f"), Color("d8b195"), Color("b57bab")]
const MISSION_HINTS := ["点亮种灯", "击打水车", "选定花朵", "击落菜靶", "转满两圈", "从左侧上桥"]
const MISSION_LAMPS := [Color("ffd489"), Color("8fc6c0"), Color("f0a7bd"), Color("f0b06a"),
	Color("cbd493"), Color("e7c98a")]
const BAKE_SETTLE := .20

var table: Dictionary
var activity: Dictionary
var font: Font
var portrait_fn: Callable
var text_scale := 1.0
var effects: Array = []
var trails: Dictionary = {}
var reduced := false
var clock := 0.0
var steel: GradientTexture2D
var marble_mesh := PackedVector2Array()
var marble_uv := PackedVector2Array()
var shown_score := 0.0
var best := 0
var projected_coins := 0
var cabinet: Node2D
var overlay: Node2D
var overlay_key := ""
var bake_layer: SubViewport
var bake_ms := 0.0
var draw_cost_usec := 0
var baked_px := 0.0
var scale_wait := 0.0
var baking := false
var jolt := Vector2.ZERO
var callout_text := ""
var callout_sub := ""
var callout_tint := Color("ffdf9d")
var callout_age := 9.0
var callout_life := 1.0
var mult_pulse := 0.0
var prev_mult := 1

## 仪表与侧板上的文字只在数值变化时重画：平时是缓存好的画布，不参与每帧重绘。
class Overlay extends Node2D:
	var painter: Node = null

	func _draw() -> void:
		if painter != null:
			painter.paint_overlay(self)

func _ready() -> void:
	cabinet = Cabinet.new()
	cabinet.set("font", font)
	add_child(cabinet)
	overlay = Overlay.new()
	overlay.set("painter", self)
	add_child(overlay)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .18, .38, .58, .78, .93, 1.0])
	gradient.colors = PackedColorArray([Color("ffffff"), Color("eaf4ef"), Color("b9cbc7"),
		Color("7d918f"), Color("48595a"), Color("2c3a3c"), Color("6d807e")])
	steel = GradientTexture2D.new()
	steel.width = 64
	steel.height = 64
	steel.fill = GradientTexture2D.FILL_RADIAL
	steel.fill_from = Vector2(.33, .26)
	steel.fill_to = Vector2(.94, .86)
	steel.gradient = gradient
	for i in range(28):
		var axis := Vector2.from_angle(i * TAU / 28)
		marble_mesh.append(axis)
		marble_uv.append(Vector2(.5, .5) + axis * .5)
	bake_cabinet.call_deferred()

# ---------------------------------------------------------------- 设备分辨率烘焙

## 当前画布到实际屏幕的缩放：1.0 / 1.5 / 2.0 / 2.5 倍窗口下分别是 1 / 1.5 / 2 / 2.5。
func device_scale() -> float:
	var screen := get_viewport().get_screen_transform() * get_global_transform()
	var factor := maxf(screen.get_scale().x, screen.get_scale().y)
	if factor < .2:
		factor = maxf(1.0, float(get_window().size.x) / 480.0)
	return clampf(factor, .6, 4.0)

## 窗口缩放停止后重建一次静态纹理；拖动过程中沿用上一张，不每帧重建。
func _watch_scale(dt: float) -> void:
	var factor := device_scale()
	if baking:
		return
	if absf(factor - baked_px) <= .02 and bake_layer != null:
		scale_wait = 0.0
		return
	scale_wait += dt
	if scale_wait >= BAKE_SETTLE:
		scale_wait = 0.0
		bake_cabinet.call_deferred()

func bake_cabinet() -> void:
	if DisplayServer.get_name() == "headless" or baking:
		return
	var factor := device_scale()
	var size := Vector2i(roundi(480.0 * factor), roundi(400.0 * factor))
	if size.x < 200 or size.y < 160:
		return
	baking = true
	var started := Time.get_ticks_usec()
	var scale_px := float(size.x) / 480.0
	var bake := SubViewport.new()
	bake.size = size
	bake.transparent_bg = true
	bake.disable_3d = true
	bake.msaa_2d = Viewport.MSAA_DISABLED
	bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(bake)
	# 另起一份机柜画进视口，画面上的那份一直留着，避免烘焙期间闪空。
	var painter := Cabinet.new()
	painter.set("font", font)
	painter.scale = Vector2(scale_px, scale_px)
	bake.add_child(painter)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var sprite := Sprite2D.new()
	sprite.name = "CabinetBaked"
	sprite.texture = bake.get_texture()
	sprite.centered = false
	sprite.scale = Vector2.ONE / scale_px
	sprite.show_behind_parent = true
	add_child(sprite)
	# 视口留着（停止更新）：ViewportTexture 由它持有，纹理不能随节点一起释放。
	bake.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var previous := bake_layer
	var previous_sprite := cabinet
	bake_layer = bake
	cabinet = sprite
	baked_px = factor
	if previous_sprite != null and previous_sprite != sprite:
		previous_sprite.queue_free()
	if previous != null and previous != bake:
		previous.queue_free()
	baking = false
	# 只记机柜自己的绘制耗时：两个等帧不算在烘焙成本里。
	bake_ms = painter.draw_ms if painter.draw_ms > 0.0 else snappedf((Time.get_ticks_usec() - started) / 1000.0, .01)

# ---------------------------------------------------------------- 每帧状态

func refresh(a: Dictionary, dt: float, low_motion: bool) -> void:
	activity = a
	table = a.pinball
	reduced = low_motion
	if not a.paused:
		clock += dt
		if not reduced:
			var next_trails := {}
			for item in table.balls:
				var tail: Array = trails.get(item.id, [])
				var p := Vector2(item.x, item.y)
				if not tail.is_empty() and p.distance_squared_to(tail.back()) > 44 * 44:
					tail.clear()
				tail.append(p)
				if tail.size() > 6:
					tail.pop_front()
				next_trails[item.id] = tail
			trails = next_trails
		for e in effects:
			e.age += dt
		effects = effects.filter(func(e): return e.age < e.life)
		jolt = jolt.lerp(Vector2.ZERO, minf(1.0, dt * 22.0))
		callout_age += dt
		mult_pulse = maxf(0.0, mult_pulse - dt * 2.2)
		if int(a.multiplier) != prev_mult:
			if int(a.multiplier) > prev_mult:
				mult_pulse = 1.0
			prev_mult = int(a.multiplier)
	shown_score = a.score if reduced else move_toward(shown_score, a.score, dt * maxf(52.0, (a.score - shown_score) * 10))
	_watch_scale(dt)
	var key := "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%.2f|%s" % [a.lives, a.multiplier,
		table.mission, table.progress, table.completed, table.balls.size(), int(table.multiball),
		int(table.save_for > 0.0), int(table.get("locks", 0)), int(float(table.get("wizard_for", 0.0)) > 0.0),
		best, projected_coins, text_scale, str(a.get("actor", ""))]
	if key != overlay_key:
		overlay_key = key
		overlay.queue_redraw()
	queue_redraw()

func show_callout(title: String, sub: String, tint: Color, life: float = 1.15) -> void:
	callout_text = title
	callout_sub = sub
	callout_tint = tint
	callout_age = 0.0
	callout_life = life

func event(e: Dictionary) -> void:
	var life: float = {
		"score": .55, "bumper": .42, "water": .45, "splash": .30, "sling": .27, "crop": .35,
		"eject": .38, "mission": 1.2, "harvest": 2.1, "multiball": 1.7, "precision": .85,
		"chain_bonus": .9, "seed_lamp": .36, "unstick": .32, "bounce": .18, "flipper": .2,
		"jackpot": 1.6, "wizard": 2.2, "nudge": .25, "tilt": 1.2, "mystery": 1.1, "lane_shift": .22, "shield": .75
	}.get(e.kind, 0.0)
	if life > 0:
		effects.append({"kind": e.kind, "p": Vector2(e.x, e.y), "index": e.color,
			"value": e.value, "age": 0.0, "life": life})
		if effects.size() > 34:
			effects.pop_front()
	if not reduced:
		match e.kind:
			"bumper":
				var away := (Vector2(e.x, e.y) - Vector2(222, 170)).normalized()
				jolt += (away if away.length_squared() > 0.1 else Vector2.UP) * 2.8
			"sling":
				jolt += Vector2(2.2 if int(e.color) == 0 else -2.2, -1.6)
			"nudge":
				var nx: float = float(table.get("nudge_x", 0.0)) if not table.is_empty() else 0.0
				var ny: float = float(table.get("nudge_y", -1.0)) if not table.is_empty() else -1.0
				jolt += Vector2(nx * 4.2, ny * 4.2 - 1.5)
			"tilt":
				jolt += Vector2(4.6, -3.4)
			"jackpot", "wizard", "multiball":
				jolt += Vector2(0.0, -3.2)
		jolt = jolt.limit_length(5.5)
	match e.kind:
		"precision":
			show_callout("精准发球！", "SKILL SHOT", Color("b8f08a"), 1.0)
		"jackpot":
			var jp_title := "花芯超级大奖！" if int(e.color) == 2 else ("鼠洞大奖！" if int(e.color) == 1 else "桥梁大奖！")
			show_callout(jp_title, "+%d" % int(e.value), Color("ffe37a"), 1.35)
		"multiball":
			show_callout("丰收三球！", "上桥赢大奖", Color("ffcf68"), 1.45)
		"wizard":
			show_callout("满园大丰收！", "20秒双倍狂欢", Color("ffd9f2"), 1.85)
		"mission":
			var m_idx := clampi(int(e.value), 0, Pinball.MISSION_NAMES.size() - 1)
			show_callout(Pinball.MISSION_NAMES[m_idx] + " 完成！", "倍率提升", Color("d5f0a2"), 1.15)
		"mystery":
			if int(e.value) == 1:
				show_callout("鼠洞盲盒！", "锁球 1 / 2", Color("9be6d4"), 1.1)
		"tilt":
			if int(e.value) >= 3:
				show_callout("机台倾斜 TILT!", "本球挡板锁定", Color("ff7b6b"), 1.5)
			else:
				show_callout("小心晃台！", "再晃将倾斜", Color("ffb76b"), 0.95)
		"shield":
			show_callout("护球护盾！", "钢珠已送回", Color("8ef0c2"), 1.0)

func use_v2() -> bool:
	# Revive high-contrast Deep Forest-Emerald Velvet + Walnut & Brass + Chrome Steel Ball aesthetic.
	return not Cabinet.CLASSIC_VELVET and Journal.texture("scene/pinball/pin_cabinet_shell") != null

func _draw() -> void:
	if table.is_empty() or steel == null:
		return
	var started := Time.get_ticks_usec()
	# Top backglass dynamic numbers (score + warm gold pulse when climbing).
	score_window(self)
	if mult_pulse > 0.01 or float(table.get("wizard_for", 0.0)) > 0.0:
		var m_glow := maxf(mult_pulse, 0.5 + 0.5 * sin(clock * 8.0) if float(table.get("wizard_for", 0.0)) > 0.0 else 0.0)
		var mc := Color.from_hsv(fmod(clock * 0.6, 1.0), 0.55, 1.0, 0.18 * m_glow) if float(table.get("wizard_for", 0.0)) > 0.0 else Color(Craft.FEVER_GOLD, 0.22 * m_glow)
		Art.plate(self, Rect2(390, 58, 76, 86), 6, mc)
	# Apply tactile cabinet jolt to the playfield mechanics!
	var shake := Vector2.ZERO if reduced else jolt
	draw_set_transform(shake)
	# Layer 2.5: Backlit Floor Inserts (Multiplier Fan, Ball Save Shield, Mission/Jackpot Arrows, Live Combo).
	draw_floor_inserts()
	# Layer 3: All 4 ground seed lamps (SEEDS[1] sits cleanly beneath the slim wireform bridge!), crops, cave.
	for i in range(Layout.SEEDS.size()):
		seed_lamp(Layout.SEEDS[i], int(table.seeds) & (1 << i) != 0, table.mission == 0)
	for i in range(Layout.CROPS.size()):
		crop(i)
	cave()
	# Layer 4: Flowers, wheels, slings, flippers, bridge lights, plunger.
	for i in range(Layout.FLOWERS.size()):
		flower(i)
	wheel(Layout.WATER, table.water_angle, true)
	wheel(Layout.WIND, table.wind_angle, false)
	slings()
	for side in range(2):
		flipper(side)
	bridge_lights()
	plunger()
	for e in effects:
		draw_effect(e)
	# Layer 5: Ground balls.
	if table.balls.is_empty():
		marble(Layout.SHOOTER + Vector2(0, table.charge * 6), 1.0, false)
	for item in table.balls:
		if item.mode != "bridge":
			draw_ball(item)
	# Layer 6: Optional V2 bridge overlay when CLASSIC_VELVET is off.
	if use_v2():
		var bridge_over := Journal.texture("scene/pinball/pin_bridge_over")
		if bridge_over != null:
			draw_texture_rect(bridge_over, Rect2(109, 87, 206, 132), false)
	# Layer 7: Elevated bridge balls.
	for item in table.balls:
		if item.mode == "bridge":
			draw_ball(item)
	drain_lip()
	draw_set_transform(Vector2.ZERO)
	# Wizard Mode rainbow rail chasers + Tilt overlay + Mid-table callout banner.
	draw_wizard_and_tilt()
	draw_callout()
	if bool(activity.get("paused", false)) and not bool(activity.get("ended", false)):
		draw_pause()
	draw_cost_usec = Time.get_ticks_usec() - started

func draw_floor_inserts() -> void:
	var wiz := float(table.get("wizard_for", 0.0)) > 0.0
	var v2 := use_v2()
	var pulse := 0.72 if reduced else 0.55 + 0.45 * sin(clock * 6.0)
	# 1. Floor 2X-5X Multiplier Fan Lights
	var fan_center := Vector2(222, 260)
	for i in range(4):
		var mult_n := i + 2
		var ang := lerpf(-2.22, -0.92, float(i) / 3.0)
		var p := fan_center + Vector2.from_angle(ang) * 26.0
		var on := int(activity.multiplier) >= mult_n or wiz
		if v2:
			draw_circle(p, 7.0, Color("5a4026", 0.78), true, -1, true)
			draw_circle(p, 5.9, Color("31261a", 0.85), true, -1, true)
		if on:
			var col := Color.from_hsv(fmod(clock * 0.5 + float(i) * 0.18, 1.0), 0.65, 1.0) if wiz else Color("ffd46b")
			draw_circle(p, 9.0, Color(col, 0.24 * pulse), true, -1, true)
			draw_circle(p, 5.8, col, true, -1, true)
			Art.centered(self, font, p.x, p.y + 3.0, "%dX" % mult_n, 7, Color("2e1b08"))
		else:
			Art.centered(self, font, p.x, p.y + 3.0, "%dX" % mult_n, 7, Color("d4c4a2") if v2 else Color("56705d"))
	# 2. Live dynamic Combo badge right above the multiplier fan
	if int(activity.combo) >= 2:
		var c_alpha := clampf(float(table.combo_for) / 0.45, 0.0, 1.0)
		var c_str := "连击 ×%d" % int(activity.combo)
		var c_col := Color("ffe37a", c_alpha) if int(activity.combo) >= 4 else Color("fff4cf", c_alpha)
		var cw := Art.text_width(font, c_str, 10)
		draw_string_outline(font, Vector2(222.0 - cw * 0.5, 225.5), c_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color("2e1c0e", c_alpha * 0.9))
		draw_string(font, Vector2(222.0 - cw * 0.5, 225.5), c_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, c_col)
	# 3. Center BALL SAVE Emerald Sprout Shield Lamp
	var shield_p := Vector2(222, 294)
	if v2:
		draw_circle(shield_p, 9.2, Color("5a4026", 0.78), true, -1, true)
		draw_circle(shield_p, 7.9, Color("2d3b2b", 0.88), true, -1, true)
	var save_t := float(table.save_for)
	if save_t > 0.0 and not bool(table.get("tilted", false)):
		var urgent := save_t <= 2.5
		var blink := 1.0 if reduced else (0.30 + 0.70 * absf(sin(clock * 15.0)) if urgent else 0.78 + 0.22 * sin(clock * 4.0))
		var sc := Color("ffb95e") if urgent else Color("6ef2b4")
		draw_circle(shield_p, 12.2, Color(sc, 0.26 * blink), true, -1, true)
		draw_circle(shield_p, 7.4, Color(sc, 0.92 * blink), true, -1, true)
		draw_circle(shield_p, 4.0, Color("f4fff9", 0.85 * blink), true, -1, true)
		var sw := Art.text_width(font, "护球", 7)
		draw_string_outline(font, Vector2(shield_p.x - sw * 0.5, shield_p.y + 15.0), "护球", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 2, Color("2b1f12", 0.85 * blink))
		draw_string(font, Vector2(shield_p.x - sw * 0.5, shield_p.y + 15.0), "护球", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(sc, 0.95 * blink))
	else:
		Art.centered(self, font, shield_p.x, shield_p.y + 15.0, "护球", 7, Color("5a4936", 0.78) if v2 else Color("47614e", 0.65))
	# 4. Backlit Playfield Insert Arrows (Mission + Multiball Jackpot + Cave Lock)
	var arrow_specs := [
		[Vector2(130, 224), -1.78, table.mission == 5 or table.multiball, Color("ffe270") if table.multiball else Color("a8f088")],
		[Vector2(148, 174), -2.25, table.mission == 1, Color("7ee8dc")],
		[Vector2(222, 102), -1.57, table.mission == 3 or table.mission == 4, Color("ffc268")],
		[Vector2(274, 214), -0.42, table.multiball or int(table.get("locks", 0)) == 1, Color("ffb8e0") if table.multiball else Color("9cf0d0")],
	]
	for spec in arrow_specs:
		var ap: Vector2 = spec[0]
		var rot: float = spec[1]
		var lit_a: bool = spec[2] or wiz
		var col: Color = spec[3]
		if not lit_a:
			continue
		var dir := Vector2.from_angle(rot)
		var perp := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([ap + dir * 7.0, ap - dir * 4.5 + perp * 4.8, ap - dir * 4.5 - perp * 4.8])
		draw_circle(ap, 9.5, Color(col, 0.24 * pulse), true, -1, true)
		if v2:
			draw_polyline(Art.open(tri), Color("3c2814", 0.75), 2.2, true)
		draw_colored_polygon(tri, Color(col, 0.88 + 0.12 * pulse))
	# 5. Burrow Lock badge beneath CAVE
	var locks := int(table.get("locks", 0))
	if locks > 0 and not table.multiball:
		var ltxt := "锁球 %d/2" % locks
		var lw := Art.text_width(font, ltxt, 7)
		draw_string_outline(font, Vector2(Layout.CAVE.x - lw * 0.5, Layout.CAVE.y + 23.0), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 2, Color("2b1e10", 0.88))
		draw_string(font, Vector2(Layout.CAVE.x - lw * 0.5, Layout.CAVE.y + 23.0), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("a8f5d6"))
	elif table.multiball and bool(table.get("super_jp", false)):
		var sjw := Art.text_width(font, "花芯超级大奖!", 8)
		draw_string_outline(font, Vector2(222.0 - sjw * 0.5, 173.0), "花芯超级大奖!", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color("3c240c", 0.88))
		draw_string(font, Vector2(222.0 - sjw * 0.5, 173.0), "花芯超级大奖!", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("ffe37a", 0.82 + 0.18 * pulse))
	# 6. 3-Pip Tilt Heat Meter (bottom left edge of field)
	var heat := float(table.get("tilt_heat", 0.0))
	if heat > 0.05 or bool(table.get("tilted", false)):
		for k in range(3):
			var tp := Vector2(106.0 + float(k) * 8.0, 336.0)
			var hot := bool(table.get("tilted", false)) or heat >= float(k) + 0.45
			var tc := Color("ff5c4d") if (k == 2 or bool(table.get("tilted", false))) else Color("ffbe55")
			draw_circle(tp, 3.2, Color("2e2014", 0.72), true, -1, true)
			draw_circle(tp, 2.5, tc if hot else Color("4a3c2d"), true, -1, true)

func draw_wizard_and_tilt() -> void:
	var wiz_t := float(table.get("wizard_for", 0.0))
	if wiz_t > 0.0:
		for i in range(18):
			var y := 64.0 + float(i) * 15.6
			var hue := fmod(clock * 0.9 + float(i) * 0.07, 1.0)
			var col := Color.from_hsv(hue, 0.72, 1.0, 0.85)
			for x: float in [90.0, 381.0]:
				draw_circle(Vector2(x, y), 2.3, col, true, -1, true)
		var wtxt := "满园大丰收 ×2 · %.0fs" % ceilf(wiz_t)
		var ww := Art.text_width(font, wtxt, 9)
		draw_string_outline(font, Vector2(222.0 - ww * 0.5, 66.0), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color("35210c", 0.9))
		draw_string(font, Vector2(222.0 - ww * 0.5, 66.0), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("ffe89e"))
	if bool(table.get("tilted", false)):
		draw_rect(Cabinet.FIELD, Color(0.62, 0.12, 0.08, 0.16))
		Craft.draw_stage_well(self, Cabinet.FIELD, 7.0, 0.0, 1.0, clock, reduced)
	elif wiz_t > 0.0 or table.multiball or int(activity.multiplier) >= 3:
		var fv := 1.0 if (wiz_t > 0.0 or table.multiball) else 0.55
		Craft.draw_stage_well(self, Cabinet.FIELD, 7.0, fv, 0.0, clock, reduced)

func draw_callout() -> void:
	if callout_text.is_empty() or callout_age >= callout_life:
		return
	var t := clampf(callout_age / maxf(0.01, callout_life), 0.0, 1.0)
	var alpha := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.70, 1.0, t))
	var sc := lerpf(0.84, 1.04, smoothstep(0.0, 0.18, t)) if not reduced else 1.0
	var center := Vector2(222.0, 162.0 - (6.0 * t if not reduced else 0.0))
	var w := maxf(114.0, Art.text_width(font, callout_text, 15) + 28.0) * sc
	var h := (38.0 if not callout_sub.is_empty() else 26.0) * sc
	var rect := Rect2(center - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	Art.plate(self, rect, 9, Color("432b18", 0.90 * alpha), Color(callout_tint, 0.92 * alpha), 2)
	Art.centered(self, font, center.x, rect.position.y + 18.0 * sc, callout_text, roundi(14.0 * sc), Color(callout_tint, alpha))
	if not callout_sub.is_empty():
		Art.centered(self, font, center.x, rect.position.y + 32.0 * sc, callout_sub, roundi(9.5 * sc), Color(Art.CREAM, alpha * 0.92))

func draw_pause() -> void:
	draw_rect(Rect2(92, 54, 294, 294), Color(0.14, 0.11, 0.07, 0.44))
	var card := Rect2(124, 152, 230, 92)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff8e9")
	style.border_color = Color("b59066")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	draw_style_box(style, card)
	Art.centered(self, font, 239.0, 184.0, "暂停", fs(20), Color("31422a"))
	Art.centered(self, font, 239.0, 207.0, "按 P 或点击暂停键继续", fs(10.5), Color("6d5b36"))
	var mission_name: String = Pinball.MISSION_NAMES[clampi(int(table.mission), 0, Pinball.MISSION_NAMES.size() - 1)]
	Art.centered(self, font, 239.0, 228.0, "当前任务 · %s · ×%d" % [mission_name, int(activity.multiplier)], fs(10.5), Color("5f7c3b"))

func lane_arrows() -> void:
	var off_tex := Journal.texture("scene/pinball/pin_lane_arrow_0")
	var on_tex := Journal.texture("scene/pinball/pin_lane_arrow_1")
	if off_tex == null and on_tex == null:
		return
	var thresholds := [0.25, 0.50, 0.75]
	for i in range(LANE_ARROWS.size()):
		var lit: bool = table.charge >= thresholds[i]
		var tex := on_tex if lit else off_tex
		if tex != null:
			var p: Vector2 = LANE_ARROWS[i]
			draw_texture_rect(tex, Rect2(p - Vector2(6, 5), Vector2(12, 10)), false)

func paint_overlay(canvas: CanvasItem) -> void:
	if table.is_empty():
		return
	backglass_text(canvas)
	mission_panel(canvas)
	progress_panel(canvas)

func fs(size: float) -> int:
	return maxi(6, roundi(size * text_scale))

# ---------------------------------------------------------------- 顶部仪表

func score_window(canvas: CanvasItem) -> void:
	var digits := "%d" % roundi(shown_score)
	var win := Cabinet.SCORE_WINDOW
	var size := 17 if digits.length() <= 5 else (15 if digits.length() <= 7 else 13)
	var baseline := win.position.y + 31.0
	if use_v2():
		Art.centered(canvas, font, win.get_center().x, baseline, digits, size, Craft.INK)
		if not reduced and shown_score < activity.score:
			Craft.draw_round_stroke(canvas, win.grow(-1.0), 7.0, Color(Craft.FEVER_GOLD, 0.65), 1.5)
		return
	var right := win.position.x + win.size.x - 10
	var width := Art.text_width(font, digits, size)
	canvas.draw_string(font, Vector2(right - width - 1, baseline + 1.4), digits,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("7a4f14", .85))
	canvas.draw_string(font, Vector2(right - width, baseline), digits,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("ffdf9d"))

func enamel_label(canvas: CanvasItem, value: String, p: Vector2, size: int, centered: bool = false, fallback_alpha: float = .70) -> void:
	var at := p
	if centered:
		at.x -= Art.text_width(font, value, size) * .5
	if use_v2():
		canvas.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Craft.INK_SOFT)
	else:
		canvas.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(Art.CREAM_DIM, fallback_alpha))

func backglass_text(canvas: CanvasItem) -> void:
	var v2 := use_v2()
	if not v2:
		var plate := Cabinet.NAME_PLATE
		canvas.draw_string(font, Vector2(plate.position.x + 12.0, plate.position.y + 25), "花园弹珠台",
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs(16), Color("31422a"))
		enamel_label(canvas, "得分", Cabinet.SCORE_WINDOW.position + Vector2(8, 15), fs(8), false, .70)
		return
	# 左侧标题直接刻在蜂蜜柚木顶框上，紧挨金色芽苗徽章
	canvas.draw_string(font, Vector2(48, 24), "花园弹珠台", HORIZONTAL_ALIGNMENT_LEFT, -1, fs(13), Craft.INK)
	canvas.draw_string(font, Vector2(48, 37), "G-07 · 机械花圃", HORIZONTAL_ALIGNMENT_LEFT, -1, fs(8.5), Craft.INK_SOFT)
	# 居中得分槽标题
	Art.centered(canvas, font, Cabinet.SCORE_WINDOW.get_center().x, Cabinet.SCORE_WINDOW.position.y + 13.0,
		"得分", fs(8.5), Craft.INK_SOFT)
	# 预计金币与档位进度槽（复现 Demo 顶部金币胶囊，配色用温暖奶油纸+焦糖金）
	var cw := Cabinet.COIN_WINDOW
	var coin_p := Vector2(cw.position.x + 13.0, cw.position.y + 15.0)
	canvas.draw_circle(coin_p, 6.2, Color("9a6314"), true, -1, true)
	canvas.draw_circle(coin_p, 5.2, Color("f6c343"), true, -1, true)
	canvas.draw_circle(coin_p - Vector2(1.4, 1.5), 1.6, Color("fff8cf"), true, -1, true)
	var coin_str := "+%s" % CoinFormat.format(projected_coins)
	canvas.draw_string(font, Vector2(cw.position.x + 23.0, cw.position.y + 19.0), coin_str,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs(11.5), Craft.NUM_CARAMEL)
	var tier_label := "满档" if int(activity.score) >= 600 else ("档2" if int(activity.score) >= 240 else "档1")
	var tw := Art.text_width(font, tier_label, fs(8))
	canvas.draw_string(font, Vector2(cw.end.x - tw - 6.0, cw.position.y + 18.0), tier_label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs(8), Craft.INK_SOFT)
	var ratio := 1.0 if int(activity.score) >= 600 else (clampf(float(int(activity.score) - 240) / 360.0, 0.0, 1.0) if int(activity.score) >= 240 else clampf(float(activity.score) / 240.0, 0.0, 1.0))
	Craft.draw_gold_bar(canvas, Rect2(cw.position.x + 8.0, cw.position.y + 26.0, cw.size.x - 16.0, 4.5), ratio, ratio >= 0.99, false)

# ---------------------------------------------------------------- 台面装置

func seed_lamp(p: Vector2, on: bool, objective: bool) -> void:
	var pop := 0.0
	for e in effects:
		if e.kind == "seed_lamp" and e.p.distance_squared_to(p) < 9.0:
			pop = maxf(pop, 1.0 - e.age / e.life)
	var tex_lamp: Texture2D = Journal.texture("scene/pinball/pin_seed_lamp_1" if on else "scene/pinball/pin_seed_lamp_0") if use_v2() else null
	if use_v2() and tex_lamp != null:
		if on:
			var glow := Journal.texture("scene/pinball/pin_seed_glow")
			if glow != null:
				var gside := 28.0 + pop * 4.0
				draw_texture_rect(glow, Rect2(p - Vector2(gside * .5, gside * .5), Vector2(gside, gside)), false)
		draw_texture_rect(tex_lamp, Rect2(p - Vector2(8, 8), Vector2(16, 16)), false)
	elif on:
		draw_circle(p, 10.4 + pop * 1.6, Color(Art.LAMP, .12 + pop * .10), true, -1, true)
		draw_circle(p, 5.8, Color("ffe0a0"), true, -1, true)
		draw_circle(p - Vector2(1.2, 1.7), 3.1, Color("fff8dd"), true, -1, true)
		# 灯芯：一对小叶子。
		draw_line(p + Vector2(0, 2.6), p + Vector2(0, .2), Color("6d7a34"), .9, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, .6), p + Vector2(-2.0, -.5),
			p + Vector2(-.2, -1.0)]), Color("8b9a44"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -.2), p + Vector2(1.8, -1.3),
			p + Vector2(.3, -1.7)]), Color("a8b45c"))
	else:
		draw_circle(p, 5.8, Color("2b3d2f"), true, -1, true)
		draw_circle(p - Vector2(1.2, 1.6), 2.6, Color("3d5340"), true, -1, true)
		draw_line(p + Vector2(0, 2.8), p + Vector2(0, -.6), Color("4a6142"), 1.0, true)
		draw_arc(p, 5.8, 3.4, 5.6, 12, Color(Art.CREAM, .14), .9, true)
	if objective and not on:
		objective_ring(p, 9.3)

func flower(i: int) -> void:
	var p: Vector2 = Layout.FLOWERS[i]
	var active: float = table.cd[i]
	var hit := active > .11
	if use_v2():
		var bumper_tex := Journal.texture(BUMPER_IDS[i][1 if hit else 0])
		if bumper_tex != null:
			var punch := smoothstep(.07, .21, active)
			var sc := 1.0 + 0.13 * punch if not reduced else 1.0
			var side := 34.0 * sc
			if punch > 0.05 and not reduced:
				draw_arc(p, side * 0.52 + (1.0 - punch) * 8.5, 0.0, TAU, 24, Color("ffe89e", punch * 0.78), 2.2, true)
			draw_texture_rect(bumper_tex, Rect2(p - Vector2(side * .5, side * .5), Vector2(side, side)), false)
			if table.mission == 2 and table.flower_goal == i:
				objective_ring(p, 18.4)
			return
	var tint: Color = PETALS[i]
	var punch := smoothstep(.07, .21, active)
	var outer := 12.4 + (2.6 * punch if not reduced else 0.0)
	var inner := 4.6
	if punch > 0.05 and not reduced:
		draw_arc(p, outer + 4.5 + (1.0 - punch) * 9.0, 0.0, TAU, 24, Color("ffe89e", punch * 0.72), 2.2, true)
	# 铜环与橡胶圈烘在机台上；这里只画会随撞击收紧的瓣裙。
	draw_circle(p + Vector2(.8, 1.4), outer + 1.0, Color(Art.INK, .24), true, -1, true)
	# 八片花瓣连成一圈：外缘是八段圆弧，一次成形，再补受光边。
	var skirt := PackedVector2Array()
	for petal in range(8):
		var axis := TAU * petal / 8.0 + PI / 8.0
		var half := .34
		for k in range(5):
			var t := float(k) / 4.0
			var d := lerpf(inner, outer, t)
			var w := half * pow(sin(PI * clampf(t * .92 + .04, 0.0, 1.0)), .55)
			skirt.append(p + Vector2.from_angle(axis - w) * d)
		for k in range(1, 3):
			skirt.append(p + Vector2.from_angle(axis - half * .30 + half * .60 * k / 3.0) * outer)
		for k in range(4, -1, -1):
			var t := float(k) / 4.0
			var d := lerpf(inner, outer, t)
			var w := half * pow(sin(PI * clampf(t * .92 + .04, 0.0, 1.0)), .55)
			skirt.append(p + Vector2.from_angle(axis + w) * d)
	Art.shape(self, skirt, tint.darkened(.06), false)
	draw_polyline(Art.open(skirt), Color(Art.INK, .32), .9, true)
	# 受光与暗部：整圈上一道，下一道，说明这圈花瓣是立体的。
	draw_arc(p, outer - 2.4, 3.42, 4.92, 22, tint.lightened(.36 + punch * .24), 1.5, true)
	draw_arc(p, outer - 2.4, .22, 1.82, 20, Color(Art.INK, .22), 1.4, true)
	# 花心：铜座 + 珐琅芯 + 花蕊，命中时点亮。
	draw_circle(p, 6.0, Color(Art.INK, .36), true, -1, true)
	draw_circle(p, 5.5, Art.BRASS_DARK, true, -1, true)
	draw_circle(p, 4.9, Art.BRASS, true, -1, true)
	var lit_core := active > .11
	draw_circle(p, 4.1, Color("fff3c4") if lit_core else tint.lightened(.45), true, -1, true)
	if lit_core:
		draw_circle(p, 8.8, Color(Art.LAMP, .22), true, -1, true)
		draw_circle(p - Vector2(.9, 1.1), 1.6, Color("fffef7"), true, -1, true)
	for n in range(5):
		draw_circle(p + Vector2.from_angle(n * TAU / 5.0 + .3) * 1.9, .62, Color("6b4526"), true, -1, true)
	if table.mission == 2 and table.flower_goal == i:
		objective_ring(p, 18.4)

func crop(i: int) -> void:
	var p: Vector2 = Layout.CROPS[i]
	var down: bool = int(table.crops) & (1 << i) != 0
	if use_v2():
		var radish_up := Journal.texture("scene/pinball/pin_radish_0")
		var radish_down := Journal.texture("scene/pinball/pin_radish_1")
		if radish_up != null:
			if down:
				var pop_down := false
				for e in effects:
					if e.kind == "crop" and e.index == i and e.age < .22:
						pop_down = true
				if radish_down != null:
					draw_texture_rect(radish_down, Rect2(p - Vector2(8, 16), Vector2(16, 24)), false,
						Color(1, 1, 1, 1.0 if pop_down else .72))
				return
			draw_texture_rect(radish_up, Rect2(p - Vector2(8, 16), Vector2(16, 24)), false)
			if table.mission == 3:
				objective_ring(p + Vector2(0,-3), 10.4)
			return
	var shift := 0.0
	if down:
		shift = 6.0
		for e in effects:
			if e.kind == "crop" and e.index == i:
				shift = 6 * smoothstep(0.0, .16, e.age)
	if shift >= 5.9:
		return
	var q := p + Vector2(0, shift)
	var fade := 1.0 - shift / 6.0 * .30
	var tint: Color = CROP_COLORS[i]
	# 靶子挂在钩上：一块投影、一枚铜环、一颗带叶的菜。
	draw_circle(q + Vector2(1.4, 3.4), 9.4, Color(Art.INK, .34 * fade), true, -1, true)
	draw_arc(q + Vector2(0, -7.0), 3.2, 0, TAU, 12, Color(Art.BRASS, .95), 1.3, true)
	draw_line(q + Vector2(0, -9.0), q + Vector2(0, -5.2), Color(Art.BRASS, .95), 1.3, true)
	# 菜身：外圈暗、内圈亮、左上高光。
	draw_circle(q, 9.0, tint.darkened(.42), true, -1, true)
	draw_circle(q - Vector2(.3, .5), 8.2, tint, true, -1, true)
	draw_circle(q - Vector2(2.6, 2.4), 4.2, tint.lightened(.30), true, -1, true)
	draw_arc(q, 8.2, 3.5, 5.4, 14, Color(Art.CREAM, .35), 1.1, true)
	# 叶球的分瓣：两道内弧，说明这是一颗包心菜。
	for n in range(2):
		var axis := Vector2.from_angle(n * PI + .9)
		draw_arc(q + axis * 2.6, 4.6, axis.angle() - .9, axis.angle() + .9, 8,
			Color(Art.INK, .22), 1.0, true)
	# 叶子：两片从顶部翻出来。
	for side in [-1.0, 1.0]:
		var leaf := Art.leaf_shape(q + Vector2(side * 1.6, -5.4),
			q + Vector2(side * 8.4, -11.4), 2.5, 6)
		Art.shape(self, leaf, Color("4f7a34") if side < 0 else Color("6b9748"), false)
		draw_polyline(Art.open(leaf), Color(Art.CREAM, .22), .8, true)
	if table.mission == 3 and not down:
		objective_ring(q + Vector2(0,-3), 10.4)

func wheel(p: Vector2, angle: float, water: bool) -> void:
	if use_v2():
		var wheel_tex := Journal.texture("scene/pinball/pin_waterwheel" if water else "scene/pinball/pin_windmill")
		if wheel_tex != null:
			var side := 30.0 if water else 36.0
			var half := side * .5
			draw_set_transform(p, angle)
			draw_texture_rect(wheel_tex, Rect2(-half, -half, side, side), false)
			draw_set_transform(Vector2.ZERO)
			if water and table.water_speed > 1.0:
				for i in range(3):
					var n := Vector2.from_angle(angle + i * TAU / 3.0) * 16.6
					draw_circle(p + n + Vector2(0, 3), 1.2, Color("cbe7d6", .45), true, -1, true)
			if table.mission == (1 if water else 4):
				objective_ring(p, (12.6 if water else 12.0) + 5.6)
			return
	var radius := 12.6 if water else 12.0
	var blades := 8 if water else 4
	for i in range(blades):
		draw_set_transform(p, angle + i * TAU / blades)
		if water:
			# 水车：木桨 + 铜箍，桨叶朝向水流。
			draw_line(Vector2(2, 0), Vector2(radius - 1.2, 0), Color("7a5530"), 2.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(radius - 5.6, -2.8), Vector2(radius - .4, -2.8),
				Vector2(radius - .4, 2.8), Vector2(radius - 5.6, 2.8)]), Color("c3a374"))
			draw_line(Vector2(radius - 5.2, -2.4), Vector2(radius - 5.2, 2.4), Color(Art.BRASS, .9), 1.0, true)
			draw_line(Vector2(radius - 5.2, -1.4), Vector2(radius - .8, -1.4), Color(Art.CREAM, .22), .9, true)
		else:
			# 风车：木框 + 帆布，叶片略窄，转起来不糊。
			var frame := PackedVector2Array([Vector2(1.8, -1.4), Vector2(radius + 5.2, -3.0),
				Vector2(radius + 5.2, 2.8), Vector2(1.8, 2.0)])
			draw_colored_polygon(frame, Color("efe0bd"))
			draw_polyline(Art.open(frame), Color("6f4d2b"), 1.0, true)
			draw_line(Vector2(2.6, -.6), Vector2(radius + 4.2, -1.4), Color(Art.CREAM, .60), 1.1, true)
			draw_line(Vector2(3.4, 1.2), Vector2(radius + 2.0, .6), Color("d3bb8e"), 1.0, true)
			draw_line(Vector2(2.2, -1.2), Vector2(2.2, 1.9), Color("6f4d2b"), 1.1, true)
	draw_set_transform(Vector2.ZERO)
	# 轮轴：铜帽 + 一字螺口。
	draw_circle(p + Vector2(.8, 1.4), 4.4, Color(Art.INK, .40), true, -1, true)
	draw_circle(p, 3.9, Art.BRASS_DARK, true, -1, true)
	draw_circle(p, 3.2, Art.BRASS, true, -1, true)
	draw_circle(p - Vector2(.6, .8), 1.5, Color(Art.BRASS_LIGHT, .9), true, -1, true)
	draw_line(p + Vector2(-1.8, .5), p + Vector2(1.8, -.5), Color("3f2c11"), .9, true)
	if water and table.water_speed > 1.0:
		for i in range(3):
			var n := Vector2.from_angle(angle + i * TAU / 3.0) * (radius + 4)
			draw_circle(p + n + Vector2(0, 3), 1.2, Color("cbe7d6", .40), true, -1, true)
	if table.mission == (1 if water else 4):
		objective_ring(p, radius + 5.6)

func cave() -> void:
	var p := Layout.CAVE
	var holding: bool = table.cd[7] > 2.02
	if not holding:
		for item in table.balls:
			if item.mode == "cave":
				holding = true
				break
	if use_v2():
		var burrow := Journal.texture("scene/pinball/pin_burrow_1" if holding else "scene/pinball/pin_burrow_0")
		if burrow != null:
			draw_texture_rect(burrow, Rect2(p - Vector2(16, 16), Vector2(32, 28)), false)
			if table.cd[7] > 2.02:
				var energy := smoothstep(0.0, .76, 2.80 - float(table.cd[7]))
				draw_arc(p, 11.2, 0, TAU * energy + .1, 24, Color("ffc46d"), 1.6, true)
			return
	var energy := smoothstep(0.0, .76, 2.80 - float(table.cd[7]))
	if table.cd[7] > 2.02:
		var alpha := .35 + .3 * energy
		draw_circle(p, 8.6, Color(Art.LAMP, alpha * .35), true, -1, true)
		draw_arc(p, 8.6, 0, TAU * energy + .1, 24, Color("ffc46d"), 1.8, true)
	# 洞口的铜唇。
	draw_arc(p, 10.4, 3.3, 6.1, 18, Color("d9b071"), 1.1, true)
	draw_arc(p, 11.4, 3.3, 6.1, 18, Color(Art.BRASS_DARK, .70), .9, true)

func slings() -> void:
	if use_v2():
		var sling_l0 := Journal.texture("scene/pinball/pin_sling_left_0")
		if sling_l0 != null:
			var hit_l: bool = table.cd[3] > .08
			var hit_r: bool = table.cd[4] > .08
			var tex_l := Journal.texture("scene/pinball/pin_sling_left_1") if hit_l else sling_l0
			var tex_r := Journal.texture("scene/pinball/pin_sling_right_1" if hit_r else "scene/pinball/pin_sling_right_0")
			if tex_l != null:
				draw_texture_rect(tex_l, Rect2(110, 218, 48, 58), false)
			if tex_r != null:
				draw_texture_rect(tex_r, Rect2(287, 221, 48, 58), false)
			return
	for side in range(2):
		if table.cd[3 + side] <= .10:
			continue
		var path: Array = Layout.SLINGS[side]
		var glow := smoothstep(.10, .02, float(table.cd[3 + side]))
		var a: Vector2 = path[0]
		var b: Vector2 = path[1]
		var apex: Vector2 = path[2]
		var n := (b - a).normalized().orthogonal()
		if n.dot(apex - a) > 0:
			n = -n
		draw_line(a - n * 1.2, b - n * 1.2, Color(Art.LAMP, .55 * glow), 4.2, true)
		draw_line(a - n * 1.2, b - n * 1.2, Color("fffdf2", .75 * glow), 1.5, true)

## 挡板：一整件机械，橡胶包边 + 木质板身 + 铜轴。
func flipper(side: int) -> void:
	var p: Vector2 = Layout.PIVOTS[side]
	if use_v2():
		var flipper_tex := Journal.texture("scene/pinball/pin_flipper")
		if flipper_tex != null:
			var angle: float = table.angles[side]
			if side == 0:
				draw_set_transform(p, angle, Vector2.ONE)
			else:
				draw_set_transform(p, -angle, Vector2(-1.0, 1.0))
			draw_texture_rect(flipper_tex, Rect2(-10.0, -12.0, 72.0, 24.0), false)
			draw_set_transform(Vector2.ZERO)
			return
	var tip := Layout.tip(side, table.angles[side])
	var dir := (tip - p).normalized()
	var length := p.distance_to(tip)
	var body := _bat(p, tip, 6.2, 5.2)
	# 影子贴着台面，整体右下偏移。
	var shadow := PackedVector2Array()
	for vertex in body:
		shadow.append(vertex + Vector2(2.2, 3.4))
	draw_colored_polygon(shadow, Color(Art.INK, .30))
	# 橡胶：整根的外轮廓就是真正的接触面。
	Art.shape(self, body, Art.RUBBER, false)
	# 上沿受光：沿轮廓靠上的一侧描一条，橡胶的圆边才看得出来。
	var top_edge := PackedVector2Array()
	for i in range(9):
		var t := i / 8.0
		top_edge.append(p + dir * (length * t) + Vector2(-dir.y, dir.x) * lerpf(5.4, 4.4, t))
	draw_polyline(top_edge, Color(Art.RUBBER_LIGHT, .90), 1.6, true)
	var low_edge := PackedVector2Array()
	for i in range(9):
		var t := i / 8.0
		low_edge.append(p + dir * (length * t) - Vector2(-dir.y, dir.x) * lerpf(5.4, 4.4, t))
	draw_polyline(low_edge, Color(Art.INK, .45), 1.2, true)
	# 木芯：比橡胶窄一档，两端收圆，压在上面。
	var inner := _bat(p, tip, 4.3, 3.4)
	Art.shape(self, inner, Color("7b4f2b"), false)
	draw_polyline(Art.open(inner), Color(Art.INK, .45), .9, true)
	var lit := PackedVector2Array()
	for i in range(9):
		var t := i / 8.0
		lit.append(p + dir * (length * t) + Vector2(-dir.y, dir.x) * lerpf(3.4, 2.8, t))
	draw_polyline(lit, Color("b98450"), 1.5, true)
	# 木芯的上沿再补一条亮边：让挡板看起来是打磨过的木料。
	var sheen := PackedVector2Array()
	for i in range(9):
		var t := i / 8.0
		sheen.append(p + dir * (length * t) + Vector2(-dir.y, dir.x) * lerpf(3.9, 3.1, t))
	draw_polyline(sheen, Color("d8b184", .50), .9, true)
	# 板尖铜帽。
	draw_circle(tip, 2.5, Color(Art.INK, .35), true, -1, true)
	draw_circle(tip - dir * .4, 2.1, Art.BRASS, true, -1, true)
	draw_circle(tip - dir * .8, 1.0, Color(Art.BRASS_LIGHT, .75), true, -1, true)
	var shade := PackedVector2Array()
	for i in range(9):
		var t := i / 8.0
		shade.append(p + dir * (length * t) - Vector2(-dir.y, dir.x) * lerpf(3.4, 2.8, t))
	draw_polyline(shade, Color("4d2f16", .55), 1.1, true)
	# 轴座：铜衬套 + 一字螺口。
	draw_circle(p + Vector2(1.4, 2.2), 8.0, Color(Art.INK, .34), true, -1, true)
	draw_circle(p, 7.0, Art.BRASS_DARK, true, -1, true)
	draw_circle(p, 6.0, Art.BRASS, true, -1, true)
	draw_arc(p, 6.0, 3.4, 5.5, 14, Color(Art.BRASS_LIGHT, .85), 1.0, true)
	draw_circle(p, 3.8, Color("5f441e"), true, -1, true)
	draw_circle(p - Vector2(.7, .9), 2.0, Color(Art.BRASS_LIGHT, .55), true, -1, true)
	draw_line(p + Vector2(-2.4, .7), p + Vector2(2.4, -.7), Color("20140a"), 1.0, true)

## 挡板轮廓：两端带半圆的锥形胶囊。
func _bat(p: Vector2, tip: Vector2, base_radius: float, tip_radius: float) -> PackedVector2Array:
	var dir := (tip - p).normalized()
	var normal := Vector2(-dir.y, dir.x)
	var out := PackedVector2Array()
	var steps := 8
	for i in range(steps + 1):
		var t := float(i) / steps
		out.append(p + dir * (p.distance_to(tip) * t) + normal * lerpf(base_radius, tip_radius, t))
	for i in range(7):
		var a := -PI * .5 + PI * i / 6.0
		out.append(tip + normal * cos(a) * tip_radius + dir * sin(a) * tip_radius)
	for i in range(steps, -1, -1):
		var t := float(i) / steps
		out.append(p + dir * (p.distance_to(tip) * t) - normal * lerpf(base_radius, tip_radius, t))
	for i in range(7):
		var a := PI * .5 + PI * i / 6.0
		out.append(p + normal * cos(a) * base_radius + dir * sin(a) * base_radius)
	return out

func bridge_lights() -> void:
	var has_ball := false
	var head := 0.0
	for item in table.balls:
		if item.mode == "bridge":
			has_ball = true
			head = item.t / .82
	for i in range(12):
		var t := i / 11.0
		var p := Layout.bridge_point(t)
		var active := has_ball and head + .12 >= t and head - .25 <= t
		var special: bool = table.multiball and (reduced or posmod(int(clock * 14) - i, 15) < 4)
		if active:
			draw_circle(p, 3.2, Color(Art.LAMP, .30), true, -1, true)
			draw_circle(p, 1.8, Color("fffbe9"), true, -1, true)
		else:
			var lit: bool = special or table.mission == 5
			draw_circle(p, 1.5, Color(Art.LAMP, .85) if lit else Color("42341e"), true, -1, true)
			if lit:
				draw_circle(p, 2.8, Color(Art.LAMP, .16), true, -1, true)
	if table.mission == 5:
		objective_ring(Layout.BRIDGE_MOUTH, 10.6)

func plunger() -> void:
	var charge: float = table.charge
	var idx := clampi(roundi(charge * 3.0), 0, 3)
	if use_v2():
		var plunger_tex := Journal.texture(PLUNGER_IDS[idx])
		if plunger_tex != null:
			draw_texture_rect(plunger_tex, Rect2(350, 322, 18, 28), false)
			var py := 308.0 - 56.0 * charge
			draw_rect(Rect2(363.0, py - 1.2, 8.2, 2.4), Color(Art.INK, .55))
			draw_rect(Rect2(363.2, py - 1.0, 7.8, 2.0), Color("ffe0a4"))
			draw_rect(Rect2(363.2, py - 1.0, 7.8, .7), Color("fff6dd"))
			return
	var head := Layout.SHOOTER + Vector2(0, 7 + charge * 8)
	var seat := 346.0
	# 弹簧：俯视看是一圈圈叠起来的钢丝，压得越狠越紧。
	var top := head.y + 1.2
	var span := maxf(1.6, seat - top)
	draw_line(Vector2(head.x, head.y + 2), Vector2(head.x, seat), Color("2c3431"), 2.6, true)
	draw_line(Vector2(head.x - .8, head.y + 3), Vector2(head.x - .8, seat), Color(Art.STEEL_LIGHT, .35), .8, true)
	for i in range(4):
		var y := top + span * (i + .5) / 4.0
		var half := 7.6 - charge * .9
		draw_set_transform(Vector2(head.x, y), 0.0, Vector2(1.0, .30))
		draw_arc(Vector2.ZERO, half, 0, TAU, 16, Color("1f2724"), 3.4, true)
		draw_arc(Vector2.ZERO, half - .5, 3.2, 6.1, 14, Color(Art.STEEL, .95), 1.6, true)
		draw_arc(Vector2.ZERO, half - 1.6, 3.6, 5.8, 12, Color(Art.STEEL_LIGHT, .55), .8, true)
		draw_set_transform(Vector2.ZERO)
	# 推杆头：从上看是一枚铜旋钮。
	var knob := head
	draw_circle(knob + Vector2(1.0, 1.6), 7.0, Color(Art.INK, .40), true, -1, true)
	draw_circle(knob, 6.6, Art.BRASS_DARK, true, -1, true)
	draw_circle(knob, 5.7, Art.BRASS, true, -1, true)
	draw_arc(knob, 5.7, 3.4, 5.6, 18, Color(Art.BRASS_LIGHT, .85), 1.0, true)
	draw_circle(knob, 3.0, Color("6a4c20"), true, -1, true)
	draw_circle(knob - Vector2(.7, .9), 1.6, Color(Art.BRASS_LIGHT, .55), true, -1, true)
	for i in range(10):
		var n := Vector2.from_angle(i * TAU / 10.0)
		draw_line(knob + n * 3.5, knob + n * 5.3, Color(Art.INK, .28), .8, true)
	# 指针：在槽壁右侧的窄窗里读数。
	var y := 308.0 - 56.0 * charge
	# 指针：一小段黄铜横尺压在刻度窗上，不伸进钢珠跑道。
	draw_rect(Rect2(363.0, y - 1.2, 8.2, 2.4), Color(Art.INK, .55))
	draw_rect(Rect2(363.2, y - 1.0, 7.8, 2.0), Color("ffe0a4"))
	draw_rect(Rect2(363.2, y - 1.0, 7.8, .7), Color("fff6dd"))

func draw_ball(item: Dictionary) -> void:
	var p := Vector2(item.x, item.y)
	var tail: Array = trails.get(item.id, [])
	var wiz := float(table.get("wizard_for", 0.0)) > 0.0
	if Vector2(item.vx, item.vy).length_squared() > 210 * 210 or item.mode in ["bridge", "launch"] or wiz:
		var trail_col := Color.from_hsv(fmod(clock * 0.8 + float(item.id) * 0.2, 1.0), 0.65, 1.0) if wiz else (GOLD if table.multiball else Color("d6f5f0"))
		for i in range(tail.size() - 1):
			var opacity := (i + 1.0) / tail.size() * (.38 if (table.multiball or wiz) else .28)
			draw_line(tail[i], tail[i + 1], Color(trail_col, opacity),
				1.2 + i * .72, true)
	var scale_factor := 1.0 - .74 * smoothstep(.02, .32, float(item.t)) if item.mode == "cave" else 1.0
	marble(p, scale_factor, item.mode == "bridge")

func marble(p: Vector2, size_factor: float, raised: bool) -> void:
	var r := Layout.RADIUS * size_factor
	var offset := Vector2(3.0, 8.4) if raised else Vector2(1.6, 2.8)
	if use_v2():
		var ball_tex := Journal.texture("scene/pinball/pin_ball")
		if ball_tex != null:
			var shadow_tex := Journal.texture("scene/pinball/pin_ball_shadow")
			if shadow_tex != null:
				var sw := 14.0 * size_factor * (1.08 if raised else 1.0)
				var sh := 10.0 * size_factor * (1.08 if raised else 1.0)
				draw_texture_rect(shadow_tex, Rect2(p + offset * size_factor - Vector2(sw * .5, sh * .5), Vector2(sw, sh)), false)
			if table.multiball:
				draw_circle(p, r + 2.2, Color("#ffce6273"), true, -1, true)
			var side := 12.0 * size_factor
			draw_texture_rect(ball_tex, Rect2(p - Vector2(side * .5, side * .5), Vector2(side, side)), false)
			# Crisp rim + specular highlight so the rolling steel ball pops cleanly on bright pastel grass!
			draw_arc(p, r + 0.3, 0.0, TAU, 18, Color("3c2d1f", 0.48), 1.0, true)
			draw_circle(p + Vector2(-r * 0.32, -r * 0.34), maxf(0.8, r * 0.22), Color(1.0, 1.0, 0.96, 0.78), true, -1, true)
			return
	draw_circle(p + offset * size_factor, r * (1.08 if raised else 1.0), Color("#1d2421b0"), true, -1, true)
	if table.multiball:
		draw_circle(p, r + 2.2, Color("#ffce6273"), true, -1, true)
	# 冷钢：暗边 + 镜面渐变 + 一圈环境光。
	draw_circle(p, r + .8, Color("232e2c"), true, -1, true)
	draw_circle(p, r, Color("7f908b"), true, -1, true)
	var creek := 1.0 - smoothstep(14.0, 70.0, p.distance_to(Layout.WATER))
	var light := Color("fff2d7").lerp(Color("c8f2ff"), creek)
	if raised:
		light = Color("fff8dd")
	draw_set_transform(p, 0.0, Vector2.ONE * r)
	draw_polygon(marble_mesh, PackedColorArray([light]), marble_uv, steel)
	draw_set_transform(Vector2.ZERO)
	# 高光：一点硬、一点环境反射。
	draw_arc(p, r - .6, 3.4, 4.9, 10, Color("fffdef", .95), .85, true)
	draw_circle(p + Vector2(-r * .34, -r * .38), r * .25, Color("ffffff", .80), true, -1, true)
	draw_arc(p, r - 1.4, 1.9, 2.9, 8, Color("dff1ee", .35), .6, true)

func drain_lip() -> void:
	# 球落进回收槽时，从下沿一点点吃掉它，而不是突然消失。
	var mouth := Rect2(198, 329, 48, 21)
	var sink := 0.0
	for item in table.balls:
		if item.mode != "free":
			continue
		if absf(item.x - 222.0) > 27.0 or item.y < 332.0:
			continue
		sink = maxf(sink, smoothstep(332.0, 350.0, float(item.y)))
	if sink <= .01:
		return
	# 三层圆角，越靠下越实：读起来像球沉进槽里。
	for i in range(3):
		var grow := -i * 2.2
		Art.plate(self, mouth.grow(grow), 6 - i, Color("0b0806", sink * (.42 + i * .28)))

func objective_ring(p: Vector2, radius: float) -> void:
	# Keep the center and moving ball clear. Dark edging survives the light wood.
	var pulse := .72 if reduced else .5 + .5 * sin(clock * 3.5)
	for i in 4:
		var start := i * PI * .5 + .14
		var end := start + PI * .5 - .28
		draw_arc(p,radius,start,end,12,Color("97511e",.83),2.7,true)
		draw_arc(p,radius,start,end,12,Color("ffdb52",.76 + .24 * pulse),1.7,true)
		draw_arc(p,radius + 1.6,start,end,12,Color("fff6ac",.27 + .43 * pulse),1.3,true)
	draw_circle(p - Vector2(0,radius),1.7,Color("fffbd6"),true,-1,true)

func draw_effect(e: Dictionary) -> void:
	var t: float = e.age / e.life
	var p: Vector2 = e.p
	if e.kind == "score":
		var fade := 1.0 - smoothstep(.46, 1.0, t)
		var q := _float_spot(p) + Vector2(0, 0.0 if reduced else -t * 16)
		var text := "+%d" % e.value
		label(text, q + Vector2(0, 1.4), 11, Color(Art.INK, fade * .65))
		label(text, q + Vector2(-.5, -.5), 11, Color(Art.INK, fade * .35))
		label(text, q, 11, Color(GOLD, fade))
		return
	if e.kind in ["mission", "harvest", "multiball", "jackpot", "wizard"]:
		for i in range(17):
			var y := 71.0 + i * 15.8
			var distance := absf(t * 1.3 - i / 17.0)
			var alpha := .95 * (1.0 - smoothstep(0, .23, distance))
			if alpha > .05 and (not reduced or i % 3 == 0):
				var ch_col := Color.from_hsv(fmod(clock + float(i) * 0.08, 1.0), 0.65, 1.0, alpha) if e.kind == "wizard" else Color(GOLD, alpha)
				for x: float in [12.0, 470.0]:
					draw_circle(Vector2(x, y), 2.2, ch_col, true, -1, true)
		if e.kind in ["jackpot", "wizard", "multiball"] and not reduced:
			draw_arc(p, 10.0 + 38.0 * t, 0.0, TAU, 24, Color(GOLD, (1.0 - t) * 0.85), 2.4, true)
		return
	if reduced:
		return
	if e.kind == "bumper":
		draw_arc(p, 15.0 + 18.0 * t, 0.0, TAU, 24, Color("fff0b3", (1.0 - t) * 0.85), 2.2, true)
	if e.kind in ["bounce", "flipper", "nudge", "lane_shift"]:
		draw_arc(p, 4 + 6 * t, 0.3, 4.5, 12, Color(GOLD, (1.0 - t) * .6), 1.2, true)
		return
	var tint: Color = PETALS[e.index] if e.kind == "bumper" else Color("bdeade") if e.kind in ["water", "splash"] else GOLD
	var count := 6 if e.kind in ["bumper", "water", "splash", "eject"] else 4
	for i in range(count):
		var n := Vector2.from_angle(i * TAU / count + .67)
		var q := p + n * (12.0 + 16.0 * t) + Vector2(0, 6 * t * t)
		draw_line(q, q + n * (4 * (1 - t)), Color(tint, 1 - t), 2.1, true)

## 得分浮字不许压住种灯、花朵、弹珠与回收口：就近找一个空位。
func _float_spot(p: Vector2) -> Vector2:
	var busy: Array = []
	busy.append_array(Layout.SEEDS)
	busy.append_array(Layout.FLOWERS)
	busy.append(Layout.CAVE)
	busy.append(Layout.WIND)
	busy.append(Layout.WATER)
	for item in table.balls:
		busy.append(Vector2(item.x, item.y))
	var candidates := [Vector2(0, -16), Vector2(0, -26), Vector2(-20, -14), Vector2(20, -14),
		Vector2(-22, -26), Vector2(22, -26), Vector2(0, -38)]
	for offset in candidates:
		var spot: Vector2 = p + offset
		var clear := true
		for other in busy:
			if spot.distance_to(other) < 17.0:
				clear = false
				break
		if clear:
			return spot
	return p + Vector2(0, -38)

# ---------------------------------------------------------------- 侧面板

func mission_panel(canvas: CanvasItem) -> void:
	var x := Cabinet.LEFT_PANEL.position.x
	var w := Cabinet.LEFT_PANEL.size.x
	var center := x + w * .5
	var mission: int = table.mission
	var v2 := use_v2()
	# 顶部当前任务灯模块（对齐 Demo 左侧任务灯布局，暖奶油羊皮纸配金灯）
	Art.centered(canvas, font, center, 71.0, "任务灯", fs(9.5), Craft.INK_SOFT if v2 else Color(Art.CREAM, .88))
	var medal_tex := Journal.texture(MEDAL_IDS[clampi(mission, 0, MEDAL_IDS.size() - 1)]) if v2 else null
	if medal_tex != null:
		canvas.draw_texture_rect(medal_tex, Rect2(center - 16.0, 76.0, 32.0, 32.0), false)
	else:
		var icon_p := Vector2(center, 94.0)
		canvas.draw_circle(icon_p, 15.0, Art.BRASS_DARK, true, -1, true)
		canvas.draw_circle(icon_p, 13.5, Color("f6e4be"), true, -1, true)
		mission_icon(canvas, mission, icon_p, MISSION_LAMPS[mission])
	Art.centered(canvas, font, center, 122.0, Pinball.MISSION_NAMES[mission], fs(12), Craft.INK if v2 else Color(Art.CREAM, .95))
	var hint: String = FLOWER_NAMES[table.flower_goal] if mission == 2 else MISSION_HINTS[mission]
	if not hint.is_empty():
		Art.centered(canvas, font, center, 135.0, hint, fs(8.5), Craft.INK_MUTED if v2 else Color(Art.CREAM, .68))
	var target: int = Pinball.MISSION_TARGETS[mission]
	var done: int = mini(int(table.progress), target)
	var gap := 12.0
	var start := center - gap * (target - 1) * .5
	for i in range(target):
		var p := Vector2(start + i * gap, 149.0)
		var on := i < done
		canvas.draw_circle(p, 4.3, Color("b48647"), true, -1, true)
		if on:
			canvas.draw_circle(p, 6.2, Color("f6bd3c", 0.28), true, -1, true)
			canvas.draw_circle(p, 3.2, Color("f5b938"), true, -1, true)
			canvas.draw_circle(p - Vector2(0.8, 0.9), 1.1, Color("fffbe6"), true, -1, true)
		else:
			canvas.draw_circle(p, 3.2, Color("e8d7b6"), true, -1, true)
	# 下半区：6 项垂直发光任务灯阶（与 Demo 左侧任务阶梯一致）
	for i in range(Pinball.MISSION_NAMES.size()):
		var y := 173.0 + float(i) * 26.5
		var current := i == mission
		var passed := i < mission
		var row_r := Rect2(x + 5.0, y, w - 10.0, 21.0)
		if current:
			Craft.draw_grad_round(canvas, row_r, 6.0, Color("ffefc2"), Color("f6d586"), 4)
			Craft.draw_round_stroke(canvas, row_r, 6.0, Color("c98f32"), 1.1, 4)
		var dot_p := Vector2(row_r.position.x + 8.5, row_r.get_center().y)
		if current:
			canvas.draw_circle(dot_p, 5.2, Color("f6b832", 0.32), true, -1, true)
			canvas.draw_circle(dot_p, 3.1, Color("e59418"), true, -1, true)
			canvas.draw_circle(dot_p - Vector2(0.7, 0.8), 1.0, Color("fff9d6"), true, -1, true)
		elif passed:
			canvas.draw_circle(dot_p, 3.0, Craft.SAGE_GOOD, true, -1, true)
			canvas.draw_circle(dot_p - Vector2(0.6, 0.7), 0.9, Color("e6f8d8"), true, -1, true)
		else:
			canvas.draw_circle(dot_p, 2.7, Color("ccb693"), true, -1, true)
		var ink := Craft.INK if current else (Craft.SAGE_GOOD if passed else Craft.INK_MUTED)
		text_on(canvas, Pinball.MISSION_NAMES[i], Vector2(row_r.position.x + 16.0, row_r.get_center().y + 3.8), fs(9.5), ink)

func mission_icon(canvas: CanvasItem, kind: int, p: Vector2, tint: Color) -> void:
	match kind:
		0:  # 播种：三粒种子落进土里
			for i in range(3):
				var q := p + Vector2(-6 + i * 6, -3 + absf(i - 1) * 2.0)
				canvas.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -3.2), q + Vector2(2.5, 0),
					q + Vector2(0, 2.9), q + Vector2(-2.5, 0)]), tint.darkened(.10))
			canvas.draw_line(p + Vector2(-9, 7), p + Vector2(9, 7), Color(Art.CREAM, .45), 1.2, true)
		1:  # 灌溉：水滴 + 水波
			canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -9), p + Vector2(5.8, 1),
				p + Vector2(0, 7.6), p + Vector2(-5.8, 1)]), tint)
			canvas.draw_circle(p + Vector2(-1.5, 1.4), 1.7, Color("ffffff", .45), true, -1, true)
			for i in range(2):
				canvas.draw_arc(p + Vector2(0, 9), 5.6 + i * 2.8, 3.4, 6.0, 8, Color(Art.CREAM, .35), 1.0, true)
		2:  # 开花：五瓣
			for i in range(5):
				var n := Vector2.from_angle(i * TAU / 5.0 - PI / 2.0)
				canvas.draw_circle(p + n * 5.0, 3.6, tint, true, -1, true)
				canvas.draw_circle(p + n * 5.0 - Vector2(.7, .9), 2.0, tint.lightened(.30), true, -1, true)
			canvas.draw_circle(p, 3.2, Color("f2d27f"), true, -1, true)
		3:  # 丰收：篮子
			canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-7.6, -1), p + Vector2(7.6, -1),
				p + Vector2(4.8, 7.6), p + Vector2(-4.8, 7.6)]), tint.darkened(.15))
			canvas.draw_line(p + Vector2(-6.6, 1.4), p + Vector2(6.6, 1.4), Color(Art.WALNUT_DARK, .55), 1.0, true)
			for i in range(3):
				canvas.draw_circle(p + Vector2(-4 + i * 4, -3.2), 2.4, Color("d98a5a") if i != 1 else Color("b9c87e"),
					true, -1, true)
			canvas.draw_arc(p + Vector2(0, -1), 6.0, PI + .3, TAU - .3, 10, Color(Art.CREAM, .50), 1.2, true)
		4:  # 风车：四叶
			canvas.draw_line(p + Vector2(0, 8), p + Vector2(0, -2), Color(Art.CREAM, .55), 1.4, true)
			for i in range(4):
				var n := Vector2.from_angle(i * TAU / 4.0 + PI / 4.0)
				canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -1), p + n * 8.8,
					p + n * 8.8 + Vector2(-n.y, n.x) * 2.8]), tint)
			canvas.draw_circle(p + Vector2(0, -1), 1.9, Art.BRASS_LIGHT, true, -1, true)
		_:  # 轨道：拱桥
			canvas.draw_arc(p + Vector2(0, 2), 8.6, PI, TAU, 16, tint, 1.8, true)
			canvas.draw_line(p + Vector2(-8.6, 2), p + Vector2(-8.6, 6), Color(Art.CREAM, .45), 1.3, true)
			canvas.draw_line(p + Vector2(8.6, 2), p + Vector2(8.6, 6), Color(Art.CREAM, .45), 1.3, true)
			for i in range(3):
				var dx := -4.4 + i * 4.4
				canvas.draw_circle(p + Vector2(dx, 2 - sqrt(maxf(0.0, 74.0 - dx * dx))), 1.1,
					Color("fff6cf"), true, -1, true)

func progress_panel(canvas: CanvasItem) -> void:
	var x := Cabinet.RIGHT_PANEL.position.x
	var w := Cabinet.RIGHT_PANEL.size.x
	var center := x + w * .5
	# 1. 上半区：花灯倍率 5 枚圆形发光灯泡集群（对齐 Demo 2-2-1 排布）
	Art.centered(canvas, font, center, 71.0, "花灯倍率", fs(9.5), Craft.INK_SOFT)
	var bulb_spots := [
		Vector2(center - 15.0, 89.0), Vector2(center + 15.0, 89.0),
		Vector2(center - 15.0, 113.0), Vector2(center + 15.0, 113.0),
		Vector2(center, 134.0),
	]
	for i in range(5):
		var mult_n := i + 1
		var bp: Vector2 = bulb_spots[i]
		var lit := int(activity.multiplier) >= mult_n or float(table.get("wizard_for", 0.0)) > 0.0
		if lit:
			canvas.draw_circle(bp, 13.0, Color("f6c343", 0.28), true, -1, true)
			canvas.draw_circle(bp, 10.5, Color("b8771a"), true, -1, true)
			canvas.draw_circle(bp, 9.2, Color("ffcf5c"), true, -1, true)
			canvas.draw_circle(bp - Vector2(2.4, 2.6), 3.4, Color("fff8d4", 0.72), true, -1, true)
			Art.centered(canvas, font, bp.x, bp.y + 3.5, "×%d" % mult_n, fs(9.5), Color("4a2806"))
		else:
			canvas.draw_circle(bp, 10.0, Color("c4a679"), true, -1, true)
			canvas.draw_circle(bp, 8.8, Color("ead9b9"), true, -1, true)
			Art.centered(canvas, font, bp.x, bp.y + 3.5, "×%d" % mult_n, fs(9), Color("8c7254"))
	# 2. 中间区：钢珠位陈列槽 + 完成/场上简报
	Art.centered(canvas, font, center, 166.0, "钢珠位", fs(9.5), Craft.INK_SOFT)
	var lives: int = int(activity.lives)
	var slots := maxi(3, mini(5, lives))
	var ball_gap := 15.0 if slots <= 3 else 12.2
	var bx0 := center - ball_gap * float(slots - 1) * 0.5
	for i in range(slots):
		var bp := Vector2(bx0 + float(i) * ball_gap, 185.0)
		canvas.draw_circle(bp, 6.2, Color("bfa070"), true, -1, true)
		canvas.draw_circle(bp, 5.2, Color("dfcaa4"), true, -1, true)
		if i < lives:
			Art.steel_ball(canvas, bp, 4.4)
	Art.centered(canvas, font, center, 206.0, "完成 %d · 场上 %d球" % [int(table.completed), table.balls.size()],
		fs(8.2), Craft.INK_SOFT)
	Art.centered(canvas, font, center, 218.0, "最高 %d" % best, fs(8), Craft.INK_MUTED)
	# 3. 下半区：状态护球盾牌胶囊（护球中 / 丰收多球 / 待命中）
	var pill := Rect2(x + 7.0, 232.0, w - 14.0, 26.0)
	var badge := "护球待命"
	var fill_t := Color("ede0c4")
	var fill_b := Color("e2cfa9")
	var edge_c := Color("bea073")
	var dot_c := Color("b49b76")
	var txt_c := Craft.INK_MUTED
	if table.multiball:
		badge = "丰收多球"
		fill_t = Color("fff3c4")
		fill_b = Color("f6d57a")
		edge_c = Color("c98a22")
		dot_c = Color("e08d16")
		txt_c = Color("5e3406")
	elif table.save_for > 0.0:
		badge = "护球中"
		fill_t = Color("e8f5da")
		fill_b = Color("d3e8be")
		edge_c = Color("649c4b")
		dot_c = Color("51943a")
		txt_c = Color("2d541f")
	elif table.crops == 7:
		badge = "菜靶全倒"
		fill_t = Color("fce8cf")
		fill_b = Color("f2cfa5")
		edge_c = Color("c47d3b")
		dot_c = Color("c96c29")
		txt_c = Color("5c3210")
	Craft.draw_grad_round(canvas, pill, 8.0, fill_t, fill_b, 5)
	Craft.draw_round_stroke(canvas, pill, 8.0, edge_c, 1.2, 5)
	var sp := Vector2(pill.position.x + 11.0, pill.get_center().y)
	canvas.draw_circle(sp, 3.2, dot_c, true, -1, true)
	if table.save_for > 0.0 or table.multiball:
		canvas.draw_circle(sp, 5.4, Color(dot_c, 0.25), true, -1, true)
	text_on(canvas, badge, Vector2(pill.position.x + 18.0, pill.get_center().y + 3.6), fs(9.5), txt_c)
	# 4. 底部伙伴助威相框（温暖奶油金框）
	var actor := str(activity.get("actor", ""))
	if portrait_fn.is_valid() and not actor.is_empty():
		var portrait: Texture2D = portrait_fn.call(actor)
		if portrait != null:
			var pr := Rect2(center - 22.0, 276.0, 44.0, 44.0)
			Craft.draw_ivory_well(canvas, pr, 10.0, Craft.GOLD_MID)
			canvas.draw_texture_rect(portrait, Rect2(pr.position + Vector2(5.0, 5.0), Vector2(34.0, 34.0)), false)
			var cheer_frame := Journal.texture("scene/pinball/pin_cheer_frame")
			if cheer_frame != null:
				canvas.draw_texture_rect(cheer_frame, pr, false)
			Art.centered(canvas, font, center, 335.0, "伙伴助威", fs(8), Craft.INK_MUTED)

func label(value: String, p: Vector2, size: int, tint: Color) -> void:
	draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)

func text_on(canvas: CanvasItem, value: String, p: Vector2, size: int, tint: Color) -> void:
	canvas.draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
