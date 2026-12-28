extends RefCounted
## 萝卜空战的机舱界面令牌。绘制框不参与战斗、发卡或写档。
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Art := preload("res://scripts/garden_guard/sky_art.gd")
const FIELD := Art.FIELD
const TOP := Rect2(7, 7, 386, 60)
const TELEMETRY := Rect2(9, 557, 382, 47)
const CONTEXT := Rect2(23, 47, 354, 18)
const SKIP := Rect2(320, 47, 61, 18)
const PULSE := Rect2(280, 562, 99, 24)
const RESUME := Rect2(94, 328, 212, 39)
const SELECT := Rect2(29, 95, 342, 471)
const RESUME_FLIGHT := Rect2(39, 183, 322, 312)
const PAUSED := Rect2(65, 211, 270, 171)
const REPORT := Rect2(29, 104, 342, 420)
const CHOICE := Rect2(24, 92, 352, 411)
const INTERMISSION := Rect2(32, 168, 336, 256)
const PARCHMENT := Color("f5e7ca")
const INK := Color("3f2e24")
const QUIET := Color("715546")
const BRASS := Color("d9af73")
const WARM_WHITE := Color("fff1d4")
const LT := Color("edd0a2")

var panel: Control
var face: Font
var bold: Font
var walnut := Kit.paper(Color("362922"), Color("9b744d"), 9, 1, 2)
var framing := Kit.paper(Color("54392c"), Color("bd915d"), 13, 2, 5)
var parchment := Kit.paper(PARCHMENT, Color("e9c48e"), 9, 1)
var linework := Kit.outline(Color("a57a55"), 7, 1)
var recessed := Kit.paper(Color("49362e"), Color("8c644b"), 6, 1)
var block := Kit.paper(Color("f0dbb6"), Color("c0986d"), 8, 1)
var skip_key := Kit.paper(Color("544035"), Color("aa8156"), 4, 1)
var filled := Kit.borderless(Color("f4c77f"), 2)
var heat := Kit.borderless(Color("e88956"), 2)
var tick := Kit.borderless(Color("6c5144"), 2)
var hull_on := Kit.paper(Color("bd7557"), Color("f5c79a"), 4, 1)
var hull_off := Kit.paper(Color("47362f"), Color("866755"), 4, 1)
var glass := Kit.paper(Color(0.14, 0.11, 0.10, 0.78), Color("d9af73", 0.85), 14, 2, 4)
var glass_well := Kit.paper(Color(0.24, 0.18, 0.16, 0.68), Color("9e7952", 0.65), 8, 1)
var paper_texture: StyleBoxTexture

func _init(owner: Control, font: Font) -> void:
	panel = owner
	face = font
	bold = Kit.font(font, .55)
	paper_texture = Kit.Journal.style("panel_paper")

func font_for(strong: bool) -> Font:
	return bold if strong else face

func label(value: String, rect: Rect2, size: int, tint: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, strong := false) -> void:
	var font := font_for(strong)
	while size > 11 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x:
		size -= 1
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := rect.position.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (rect.size.x - width) * .5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += rect.size.x - width
	var y := rect.get_center().y + (font.get_ascent(size) - font.get_descent(size)) * .5
	panel.draw_string(font, Vector2(x, y).round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)

func screw(at: Vector2, small := false) -> void:
	panel.draw_circle(at, 2.4 if small else 3.4, Color("8a6448"), true, -1, true)
	panel.draw_circle(at + Vector2(0, -.3), 1.7 if small else 2.5, BRASS, true, -1, true)
	panel.draw_line(at + Vector2(-1.2, .7), at + Vector2(1.2, -.7), Color("71513b"), 1, true)

func propeller(origin: Vector2, ratio := 1.0) -> void:
	panel.draw_set_transform(origin, 0, Vector2.ONE * ratio)
	panel.draw_circle(Vector2.ZERO, 11, Color("8b6445"), true, -1, true)
	panel.draw_arc(Vector2.ZERO, 10.5, 0, TAU, 24, BRASS, 1, true)
	for i in 3:
		var axis := Vector2.from_angle(i * TAU / 3.0 - .55)
		panel.draw_line(axis * 1.8, axis * 7.4, WARM_WHITE, 2.8, true)
	panel.draw_circle(Vector2.ZERO, 2.2, Color("f7e1b5"), true, -1, true)
	panel.draw_set_transform(Vector2.ZERO)

func shell(rect: Rect2) -> void:
	panel.draw_style_box(framing, rect)
	panel.draw_style_box(parchment, rect.grow(-7))
	if paper_texture != null:
		panel.draw_style_box(paper_texture, rect.grow(-9))
	panel.draw_style_box(linework, rect.grow(-10))
	for x in [rect.position.x + 13, rect.end.x - 13]:
		for y in [rect.position.y + 13, rect.end.y - 13]:
			screw(Vector2(x, y), true)

func rule(y: float, left: float, right: float, muted := false) -> void:
	panel.draw_line(Vector2(left, y), Vector2(right, y), Color("9d7855") if muted else Color("c6a47d"), 1, true)

func land_header(title: String, subtitle: String) -> void:
	panel.draw_style_box(walnut, TOP)
	propeller(Vector2(28, 26))
	label(title, Rect2(45, 11, 171, 28), 21, WARM_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	label(subtitle, Rect2(23, 43, 190, 18), 13, LT)

func flight_header(stage: int, score: String, context: Dictionary, large: bool) -> void:
	panel.draw_style_box(walnut, TOP)
	propeller(Vector2(28, 26), .85)
	label("第 %d 关" % stage, Rect2(44, 11, 79, 28), 17, WARM_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	panel.draw_line(Vector2(123, 19), Vector2(123, 34), Color("8d674b"), 1, true)
	label(score + " 分", Rect2(131, 11, 84, 28), 16 if large else 15, LT, HORIZONTAL_ALIGNMENT_LEFT, true)
	rule(44, 22, 210, true)
	if context.is_empty():
		return
	var key: String = context.kind
	var color := Color("f2c78b")
	if key in ["danger", "impact"]:
		color = Color("ffc6a0")
	elif key == "event":
		color = Color("d9e4a8")
	elif key == "lesson":
		color = WARM_WHITE
	var can_skip: bool = context.get("skip", false)
	var box := CONTEXT
	if can_skip:
		box.size.x = SKIP.position.x - box.position.x - 9
	label(str(context.text), box, 16 if large else 14, color)
	if can_skip:
		panel.draw_style_box(skip_key, SKIP)
		label("跳过引导", SKIP, 12 if large else 11, WARM_WHITE, HORIZONTAL_ALIGNMENT_CENTER)

func console() -> void:
	panel.draw_style_box(walnut, TELEMETRY)
	panel.draw_line(Vector2(119, 565), Vector2(119, 595), Color("8f674c"), 1, true)
	panel.draw_line(Vector2(269, 565), Vector2(269, 595), Color("8f674c"), 1, true)
	screw(Vector2(15, 580), true)
	screw(Vector2(385, 580), true)

func lives_gauge(lives: int, max_lives: int, flash: bool, large: bool) -> void:
	label("残机 ×%d" % lives, Rect2(25, 560, 88, 17), 13 if large else 12, Color("ff9e82") if flash else LT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	var slots := maxi(3, mini(max_lives, lives))
	var spacing := 18.0 if slots <= 4 else 16.5
	for i in range(slots):
		var c := Vector2(34.0 + float(i) * spacing, 588.0)
		var alive := i < lives
		var wing_col := Color("f2b06b") if alive else Color("5c483d")
		var core_col := Color("fff1d0") if alive else Color("43342c")
		var ship_poly := PackedVector2Array([
			c + Vector2(0, -6.5), c + Vector2(2.2, -2.0), c + Vector2(6.5, 1.5),
			c + Vector2(5.5, 3.5), c + Vector2(1.8, 2.2), c + Vector2(2.6, 5.5),
			c + Vector2(0, 4.2), c + Vector2(-2.6, 5.5), c + Vector2(-1.8, 2.2),
			c + Vector2(-5.5, 3.5), c + Vector2(-6.5, 1.5), c + Vector2(-2.2, -2.0),
		])
		panel.draw_colored_polygon(ship_poly, wing_col)
		if alive:
			panel.draw_line(c + Vector2(0, -5.0), c + Vector2(0, 3.0), core_col, 1.5, true)
		elif i == lives and flash:
			panel.draw_arc(c, 6.5, 0, TAU, 16, Color("ffa477"), 1.6, true)

func flight_loadout(weapon_name: String, power: int, secondary: String, accent: Color, large: bool) -> void:
	label("%s Lv%d" % [weapon_name, power], Rect2(130, 561, 129, 19), 15 if large else 13, accent, HORIZONTAL_ALIGNMENT_LEFT, true)
	if not secondary.is_empty():
		label(secondary, Rect2(130, 581, 129, 15), 12 if large else 11, LT)

func finale_bar(remaining: int, ratio: float, large: bool) -> void:
	label("精英编队", Rect2(131, 560, 82, 17), 14 if large else 12, Color("ffbe86"), HORIZONTAL_ALIGNMENT_LEFT, true)
	label("剩 %d 架" % remaining, Rect2(214, 560, 44, 17), 13 if large else 11, LT, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(132, 582, 122, 9)
	panel.draw_style_box(tick, r)
	if ratio > .01:
		panel.draw_style_box(heat, Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)))

func boss(name: String, phase: int, count: int, ratio: float, thresholds: Array, opening: float, large: bool) -> void:
	label(name, Rect2(131, 560, 90, 17), 15 if large else 13, WARM_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	label("%d/%d" % [phase, count], Rect2(222, 560, 35, 17), 14 if large else 12, LT, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(132, 582, 122, 9)
	panel.draw_style_box(tick, r)
	if ratio > .01:
		panel.draw_style_box(heat, Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)))
	for threshold in thresholds:
		var x := r.position.x + r.size.x * (1.0 - float(threshold))
		panel.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), WARM_WHITE, 1)
	if opening > 0:
		panel.draw_rect(Rect2(r.position - Vector2(0, 2), Vector2(r.size.x * opening, 1)), BRASS)

## 过关结算时脉冲按钮不在场，不能再画发光框，只留一行安静的占位字。
func pulse(units: float, actual: int, clock: float = 0.0, reduced: bool = false, button_shown: bool = true) -> void:
	if not button_shown:
		label("脉冲待命", PULSE, 12, Color(LT, .6), HORIZONTAL_ALIGNMENT_CENTER)
	elif actual >= 5:
		var glow_a := .55 if reduced else (.45 + .35 * sin(clock * 7.5))
		panel.draw_rect(PULSE.grow(2.0), Color("ffe382", glow_a), false, 2.0)
	for i in 5:
		var r := Rect2(282 + i * 13, 592, 10, 5)
		panel.draw_style_box(tick, r)
		var end := clampf(units - float(i), 0, 1)
		if end > .02:
			panel.draw_style_box(filled, Rect2(r.position, Vector2(r.size.x * end, r.size.y)))
	label("%d/5" % actual, Rect2(346, 586, 19, 16), 12, WARM_WHITE, HORIZONTAL_ALIGNMENT_RIGHT)

## 战场顶部全宽首领/精英编队血条：彻底解放底栏武器与护盾状态显示。
func arena_boss_bar(name: String, phase: int, count: int, ratio: float, thresholds: Array, opening: float, large: bool) -> void:
	var bar_bg := Rect2(FIELD.position.x + 10, FIELD.position.y + 8, FIELD.size.x - 20, 26)
	panel.draw_style_box(glass_well, bar_bg)
	label(name, Rect2(bar_bg.position.x + 8, bar_bg.position.y + 1, 210, 14), 13 if large else 11, WARM_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	label("阶段 %d/%d" % [phase, count], Rect2(bar_bg.end.x - 92, bar_bg.position.y + 1, 84, 14), 12 if large else 10, LT, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(bar_bg.position.x + 8, bar_bg.position.y + 16, bar_bg.size.x - 16, 7)
	panel.draw_style_box(tick, r)
	if ratio > .01:
		panel.draw_style_box(heat, Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)))
	for threshold in thresholds:
		var x := r.position.x + r.size.x * (1.0 - float(threshold))
		panel.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), WARM_WHITE, 1.4)
	if opening > 0:
		panel.draw_rect(Rect2(r.position - Vector2(0, 2), Vector2(r.size.x * opening, 1.5)), BRASS)

func arena_finale_bar(remaining: int, ratio: float, large: bool) -> void:
	var bar_bg := Rect2(FIELD.position.x + 10, FIELD.position.y + 8, FIELD.size.x - 20, 26)
	panel.draw_style_box(glass_well, bar_bg)
	label("精英护航编队", Rect2(bar_bg.position.x + 8, bar_bg.position.y + 1, 180, 14), 13 if large else 11, Color("ffbe86"), HORIZONTAL_ALIGNMENT_LEFT, true)
	label("余 %d 架" % remaining, Rect2(bar_bg.end.x - 88, bar_bg.position.y + 1, 80, 14), 12 if large else 10, LT, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(bar_bg.position.x + 8, bar_bg.position.y + 16, bar_bg.size.x - 16, 7)
	panel.draw_style_box(tick, r)
	if ratio > .01:
		panel.draw_style_box(heat, Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)))

## 通关后 3 秒半透明结算浮层（底下的星空与地形保持滚动，倒计时结束自动进入下一关）。
func intermission_overlay(info: Dictionary, left: float, total: float, large: bool, reduced: bool = false) -> void:
	var box := INTERMISSION
	panel.draw_style_box(glass, box)
	var inner := box.grow(-10)
	panel.draw_rect(inner, Color("d9af73", 0.35), false, 1.0)
	var stage := int(info.get("stage", 1))
	var route := str(info.get("route", "巡航航线"))
	var shift := 2 if large else 0
	var elapsed := clampf(total - left, 0.0, total)
	var roll := 1.0 if reduced else clampf(elapsed / .72, 0.0, 1.0)
	roll = 1.0 - pow(1.0 - roll, 3.0)
	var rank := str(info.get("rank", "A"))
	var rank_col := Color("ffe168") if rank == "S" else (Color("9cf2c8") if rank == "A" else Color("d8c4a0"))
	var stamp_center := Vector2(box.end.x - 34, box.position.y + 34)
	panel.draw_circle(stamp_center, 18, Color(rank_col, .20), true, -1, true)
	panel.draw_arc(stamp_center, 18, 0, TAU, 24, Color(rank_col, .85), 2.0, true)
	label(rank, Rect2(stamp_center.x - 18, stamp_center.y - 16, 36, 32), 20 + shift, rank_col, HORIZONTAL_ALIGNMENT_CENTER, true)
	label("第 %d 关 航线肃清" % stage, Rect2(box.position.x + 18, box.position.y + 18, box.size.x - 66, 34),
		24 + shift, Color("ffe89e"), HORIZONTAL_ALIGNMENT_CENTER, true)
	label(route, Rect2(box.position.x + 18, box.position.y + 52, box.size.x - 36, 20),
		13 + shift, LT, HORIZONTAL_ALIGNMENT_CENTER)
	var well := Rect2(box.position.x + 22, box.position.y + 82, box.size.x - 44, 66)
	panel.draw_style_box(glass_well, well)
	panel.draw_line(Vector2(well.get_center().x, well.position.y + 8),
		Vector2(well.get_center().x, well.end.y - 8), Color("9e7952", .55), 1, true)
	var half_w := well.size.x * .5
	var shown_score: String = str(info.get("score_text", "0"))
	var shown_coins: String = str(info.get("coins_text", "0"))
	if roll < 1.0 and info.has("score_raw") and info.has("coins_raw"):
		shown_score = str(roundi(float(info.score_raw) * roll))
		shown_coins = str(roundi(float(info.coins_raw) * roll))
	label("本关得分", Rect2(well.position.x, well.position.y + 6, half_w, 18), 12 + shift, LT, HORIZONTAL_ALIGNMENT_CENTER)
	label(shown_score, Rect2(well.position.x, well.position.y + 26, half_w, 32),
		22 + shift, WARM_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	label("获得金币", Rect2(well.position.x + half_w, well.position.y + 6, half_w, 18), 12 + shift, Color("f6d28a"), HORIZONTAL_ALIGNMENT_CENTER)
	label("+" + shown_coins, Rect2(well.position.x + half_w, well.position.y + 26, half_w, 32),
		22 + shift, Color("ffe184"), HORIZONTAL_ALIGNMENT_CENTER, true)
	var detail_line := str(info.get("stats_line", ""))
	if not detail_line.is_empty():
		label(detail_line, Rect2(box.position.x + 20, box.position.y + 156, box.size.x - 40, 20),
			12 + shift, Color("d8efcf"), HORIZONTAL_ALIGNMENT_CENTER)
	var carry_line := str(info.get("carry_line", ""))
	label(carry_line, Rect2(box.position.x + 20, box.position.y + 180, box.size.x - 40, 22),
		13 + shift, Color("a8f2ff"), HORIZONTAL_ALIGNMENT_CENTER, true)
	var bar := Rect2(box.position.x + 32, box.position.y + 214, box.size.x - 64, 7)
	panel.draw_style_box(tick, bar)
	var frac := clampf(1.0 - left / maxf(0.1, total), 0.0, 1.0)
	if frac > .01:
		panel.draw_style_box(filled, Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)))
	label("%d 秒后自动进入第 %d 关" % [maxi(1, ceili(left)), stage + 1],
		Rect2(box.position.x + 20, box.position.y + 226, box.size.x - 40, 20),
		12 + shift, LT, HORIZONTAL_ALIGNMENT_CENTER)
