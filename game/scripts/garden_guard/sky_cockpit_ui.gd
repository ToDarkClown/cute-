extends RefCounted
## 萝卜空战的机舱界面令牌。绘制框不参与战斗、发卡或写档。
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Art := preload("res://scripts/garden_guard/sky_art.gd")
const Craft := preload("res://scripts/garden_guard/s8_craft_frame.gd")
const FIELD := Art.FIELD
const TOP := Rect2(7, 7, 386, 62)
const TELEMETRY := Rect2(9, 555, 382, 50)
const CONTEXT := Rect2(20, 41, 360, 19)
const SKIP := Rect2(322, 41, 61, 19)
const PULSE := Rect2(249, 557, 122, 46)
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
	panel.draw_circle(Vector2(0, 1.0), 11.4, Color(0.16, 0.08, 0.02, 0.35), true, -1, true)
	panel.draw_circle(Vector2.ZERO, 11.0, Craft.GOLD_DARK, true, -1, true)
	panel.draw_circle(Vector2.ZERO, 9.6, Color("8b5d2b"), true, -1, true)
	panel.draw_arc(Vector2.ZERO, 10.2, 0, TAU, 24, Craft.GOLD_LIGHT, 1.3, true)
	for i in 3:
		var axis := Vector2.from_angle(i * TAU / 3.0 - .55)
		panel.draw_line(axis * 1.8, axis * 7.4, WARM_WHITE, 2.8, true)
	panel.draw_circle(Vector2.ZERO, 2.5, Craft.GOLD_SHINE, true, -1, true)
	panel.draw_set_transform(Vector2.ZERO)

func shell(rect: Rect2) -> void:
	Craft.draw_teak_shell(panel, rect, 13.0, 4.0, false)
	panel.draw_style_box(parchment, rect.grow(-8))
	if paper_texture != null:
		panel.draw_style_box(paper_texture, rect.grow(-10))
	Craft.draw_round_stroke(panel, rect.grow(-10), 7.0, Color(Craft.GOLD_MID, 0.72), 1.1)
	Craft.draw_corners(panel, rect, "aviation", 18.0, 2.0)

func rule(y: float, left: float, right: float, muted := false) -> void:
	panel.draw_line(Vector2(left, y), Vector2(right, y), Color("9d7855") if muted else Color("c6a47d"), 1, true)

func land_header(title: String, subtitle: String) -> void:
	# Row 1：左侧螺旋桨徽章 + 标题直接落于蜂蜜柚木框，右侧系统键由顶栏排布
	propeller(Vector2(24, 21), 0.90)
	label(title, Rect2(40, 8, 178, 25), 16, Craft.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	# Row 2：全宽暖航空深胡桃航线状态条（零墨绿）
	var bar := Rect2(11, 37, 378, 27)
	Craft.draw_enamel_well(panel, bar, 8.0, "cockpit")
	label(subtitle, Rect2(22, 38, 356, 25), 13, Craft.LABEL_WARM, HORIZONTAL_ALIGNMENT_LEFT, true)

func flight_header(stage: int, score: String, context: Dictionary, large: bool,
		combo: int = 0, projected_coins: int = 0, route_title: String = "") -> void:
	# Row 1 (y=8..33)：左侧航空螺旋桨徽章 + 萝卜空战 / 第N关，右侧留给 ? 与 4 枚系统键
	propeller(Vector2(24, 21), 0.88)
	var head_title := "萝卜空战 · 第 %d 关" % stage
	label(head_title, Rect2(40, 7, 196, 17), 13, Craft.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	var sub := route_title if not route_title.is_empty() else "田野巡航 · 航电座舱"
	label(sub, Rect2(40, 22, 196, 13), 10, Craft.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, false)
	# Row 2 (y=37..64)：有即时警示/引导时全宽暖胡桃提示条；平时双联嵌入式暖航空玻璃仪表（航线分+连击 / 预计金币）
	if not context.is_empty():
		var key: String = context.kind
		var color := Craft.NUM_GOLD
		if key in ["danger", "impact"]:
			color = Color("ffc29e")
		elif key == "event":
			color = Color("e2f2b4")
		elif key == "lesson":
			color = WARM_WHITE
		var can_skip: bool = context.get("skip", false)
		var strip := Rect2(11, 37, 378, 27)
		Craft.draw_enamel_well(panel, strip, 8.0, "cockpit", 0.35 if key in ["danger", "impact"] else 0.12)
		var box := CONTEXT
		if can_skip:
			box.size.x = SKIP.position.x - box.position.x - 8
		label(str(context.text), box, 14 if large else 12, color)
		if can_skip:
			panel.draw_style_box(skip_key, SKIP)
			label("跳过引导", SKIP, 11, WARM_WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var score_well := Rect2(11, 37, 235, 27)
	var coin_well := Rect2(252, 37, 137, 27)
	Craft.draw_enamel_well(panel, score_well, 8.0, "cockpit")
	label("航线分", Rect2(20, 38, 44, 25), 11, Craft.LABEL_WARM)
	label(score, Rect2(64, 38, 122, 25), 16 if large else 15, Craft.NUM_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	if combo >= 2:
		var c_str := "×%d" % mini(999, combo)
		var pill := Rect2(score_well.end.x - 48, 42, 42, 17)
		var c_top := Color("ff9a44") if combo >= 6 else Color("ffd666")
		var c_bot := Color("d9452b") if combo >= 6 else Color("dc8c1a")
		var c_ink := Color("fffdf6") if combo >= 6 else Color("422305")
		Craft.draw_grad_round(panel, pill, 6.0, c_top, c_bot, 4)
		label(c_str, pill, 11, c_ink, HORIZONTAL_ALIGNMENT_CENTER, true)
	Craft.draw_enamel_well(panel, coin_well, 8.0, "cockpit", 0.15 if projected_coins > 0 else 0.0)
	var cp := Vector2(coin_well.position.x + 14.0, coin_well.get_center().y)
	panel.draw_circle(cp, 6.5, Color("965e10"), true, -1, true)
	panel.draw_circle(cp, 5.4, Color("f6c343"), true, -1, true)
	panel.draw_circle(cp - Vector2(1.4, 1.5), 1.7, Color("fff8cf"), true, -1, true)
	label("+%d" % projected_coins, Rect2(coin_well.position.x + 24, 38, 58, 25), 13, Craft.NUM_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var bar_ratio := clampf(float(projected_coins) / 120.0, 0.08 if projected_coins > 0 else 0.0, 1.0)
	Craft.draw_gold_bar(panel, Rect2(coin_well.end.x - 52, 48, 44, 5.0), bar_ratio, bar_ratio >= 0.99, true)

func console() -> void:
	# 左侧暖航空深胡桃仪表仓（残机 + 主武器/勋章），右侧完整留给一体化实体脉冲推钮
	var left_bay := Rect2(11, 557, 232, 46)
	Craft.draw_enamel_well(panel, left_bay, 9.0, "cockpit")
	panel.draw_line(Vector2(105, 565), Vector2(105, 595), Color(Craft.GOLD_MID, 0.50), 1.1, true)

func lives_gauge(lives: int, max_lives: int, flash: bool, large: bool) -> void:
	label("残机 ×%d" % lives, Rect2(20, 560, 82, 16), 12 if large else 11, Color("ff9e82") if flash else LT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	var slots := maxi(3, mini(max_lives, lives))
	var spacing := 18.0 if slots <= 4 else 15.5
	for i in range(slots):
		var c := Vector2(30.0 + float(i) * spacing, 588.0)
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
	label("%s Lv%d" % [weapon_name, power], Rect2(115, 560, 126, 19), 14 if large else 13, accent, HORIZONTAL_ALIGNMENT_LEFT, true)
	if not secondary.is_empty():
		label(secondary, Rect2(115, 581, 126, 15), 11 if large else 10, LT)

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

## 脉冲推钮外围光环（五格能量槽已整合绘制进实体推钮内部，与 Demo 一致）。
func pulse(_units: float, actual: int, clock: float = 0.0, reduced: bool = false, button_shown: bool = true) -> void:
	if not button_shown:
		Craft.draw_enamel_well(panel, PULSE, 9.0, "cockpit")
		label("脉冲待命", PULSE, 12, Color(LT, .72), HORIZONTAL_ALIGNMENT_CENTER)
		return
	if actual >= 5:
		var glow_a := .72 if reduced else (.48 + .44 * (0.5 + 0.5 * sin(clock * 7.5)))
		Craft.draw_round_stroke(panel, PULSE.grow(2.2), 11.0, Color("ffe586", glow_a), 2.4)
		Craft.draw_round_stroke(panel, PULSE.grow(4.6), 13.0, Color("ffd25a", glow_a * 0.36), 1.8)

## 战场顶部全宽首领/精英编队血条：彻底解放底栏武器与护盾状态显示。
func arena_boss_bar(name: String, phase: int, count: int, ratio: float, thresholds: Array, opening: float, large: bool) -> void:
	var bar_bg := Rect2(FIELD.position.x + 10, FIELD.position.y + 8, FIELD.size.x - 20, 26)
	Craft.draw_enamel_well(panel, bar_bg, 8.0, "cockpit", 0.35)
	label(name, Rect2(bar_bg.position.x + 8, bar_bg.position.y + 1, 210, 14), 13 if large else 11, Craft.NUM_GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	label("阶段 %d/%d" % [phase, count], Rect2(bar_bg.end.x - 92, bar_bg.position.y + 1, 84, 14), 12 if large else 10, LT, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(bar_bg.position.x + 8, bar_bg.position.y + 16, bar_bg.size.x - 16, 7)
	panel.draw_style_box(tick, r)
	if ratio > .01:
		Craft.draw_grad_round(panel, Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), 3.0, Color("ffb36c"), Color("d9593b"), 4)
	for threshold in thresholds:
		var x := r.position.x + r.size.x * (1.0 - float(threshold))
		panel.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Craft.GOLD_SHINE, 1.4)
	if opening > 0:
		panel.draw_rect(Rect2(r.position - Vector2(0, 2), Vector2(r.size.x * opening, 1.5)), Craft.GOLD_LIGHT)

func arena_finale_bar(remaining: int, ratio: float, large: bool) -> void:
	var bar_bg := Rect2(FIELD.position.x + 10, FIELD.position.y + 8, FIELD.size.x - 20, 26)
	Craft.draw_enamel_well(panel, bar_bg, 8.0, "cockpit", 0.25)
	label("精英护航编队", Rect2(bar_bg.position.x + 8, bar_bg.position.y + 1, 180, 14), 13 if large else 11, Color("ffbe86"), HORIZONTAL_ALIGNMENT_LEFT, true)
	label("余 %d 架" % remaining, Rect2(bar_bg.end.x - 88, bar_bg.position.y + 1, 80, 14), 12 if large else 10, LT, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(bar_bg.position.x + 8, bar_bg.position.y + 16, bar_bg.size.x - 16, 7)
	panel.draw_style_box(tick, r)
	if ratio > .01:
		Craft.draw_grad_round(panel, Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), 3.0, Color("ffb36c"), Color("d9593b"), 4)

## 通关后 3 秒半透明结算浮层（底下的星空与地形保持滚动，倒计时结束自动进入下一关）。
func intermission_overlay(info: Dictionary, left: float, total: float, large: bool, reduced: bool = false) -> void:
	var box := INTERMISSION
	Craft.draw_enamel_well(panel, box, 13.0, "cockpit", 0.45)
	Craft.draw_corners(panel, box, "aviation", 18.0, 2.0, 0.45)
	var inner := box.grow(-10)
	Craft.draw_round_stroke(panel, inner, 8.0, Color(Craft.GOLD_LIGHT, 0.35), 1.0)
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
