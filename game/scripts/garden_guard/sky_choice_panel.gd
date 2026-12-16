extends RefCounted
# 400 × 610 窄舱仪表：铜边、定向刻度与不同轮廓的路线徽记。逻辑和显示共享同一命中框。
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Cards := preload("res://scripts/garden_guard/sky_cards.gd")
const ACCENTS := {"fan": Color("ffc886"), "beam": Color("97ddff"), "guard": Color("9ce6ba"),
	"rocket": Color("ffc2b4"), "arc": Color("d1ee97"), "utility": Color("edd7bc")}
const IVORY := Color("fff4d9")
const BRASS := Color("f2c68a")
const INK := Color("162637")
var owner: Control
var face: Font
var rim := Kit.paper(Color("674432"), Color("392631"), 20, 2, 9)
var lining := Kit.paper(Color("172936"), Color("dbab70"), 16, 2)
var hairline := Kit.outline(Color("705846"), 12, 1)
var styles: Dictionary = {}
var keycap := Kit.paper(Color("11232e"), Color("779396"), 6, 1)
var goldcap := Kit.paper(Color("f7d299"), Color("ffe1af"), 6, 1)
var focus := 0
var down := -1
var token: Array = []

func _init(canvas: Control, font: Font) -> void:
	owner = canvas
	face = font
	for category in ACCENTS:
		var tint: Color = ACCENTS[category]
		styles[category] = [Kit.paper(Color("263c46"), Color(tint, .49), 11, 1, 2),
			Kit.paper(Color("203947").lerp(tint, .12), tint, 11, 2, 3),
			Kit.paper(Color("142834"), tint, 11, 2)]

func reset() -> void:
	focus = 0
	cancel()

func cancel() -> void:
	token.clear()
	down = -1

static func rect(index: int) -> Rect2:
	return Rect2(31, 153 + 101 * index, 338, 92)

func hover(at: Vector2, total: int) -> int:
	for i in total:
		if rect(i).has_point(at): return i
	return -1

func text(value: String, at: Vector2, px: int, tint: Color, middle := false) -> void:
	if middle:
		at.x -= face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * .5
	at.y += (face.get_ascent(px) - face.get_descent(px)) * .5
	owner.draw_string(face, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)

func line(a: Vector2, b: Vector2, ink: Color, width := 1.4) -> void:
	owner.draw_line(a, b, ink, width, true)

func badge(origin: Vector2, category: String, tint: Color, evolved: bool) -> void:
	owner.draw_set_transform(origin)
	owner.draw_circle(Vector2.ZERO, 22, Color("101f2c"), true, -1, true)
	owner.draw_arc(Vector2.ZERO, 21.5, 0, TAU, 40, Color(tint, .46), 1.2, true)
	for side in [-1, 1]:
		owner.draw_arc(Vector2.ZERO, 24, side * PI / 2.0 - .33, side * PI / 2.0 + .33, 10, tint, 2, true)
	if category == "fan":
		for side in [-1, 0, 1]:
			var tip := Vector2(side * 12, -12 + absi(side) * 4)
			line(Vector2(side * 3, 12), tip, tint, 2.4)
			var d := (tip - Vector2(side * 3, 12)).normalized()
			owner.draw_colored_polygon(PackedVector2Array([tip + d * 2, tip - d * 5 + d.orthogonal() * 3.6,
				tip - d * 5 - d.orthogonal() * 3.6]), IVORY)
	elif category == "beam":
		for x in [-6, 6] if evolved else [0]:
			line(Vector2(x, -13), Vector2(x, 14), Color(tint, .25), 8.0)
			line(Vector2(x, -14), Vector2(x, 14), IVORY, 2.3)
		var lens := PackedVector2Array([Vector2(0,-10), Vector2(12,0), Vector2(0,10), Vector2(-12,0), Vector2(0,-10)])
		owner.draw_colored_polygon(lens, Color(tint, .4))
		owner.draw_polyline(lens, tint, 2, true)
	elif category == "rocket":
		var streak := PackedVector2Array([Vector2(-13,12),Vector2(3,8),Vector2(12,-4),Vector2(8,-13)])
		owner.draw_polyline(streak, Color(tint,.38), 5, true)
		owner.draw_polyline(streak, tint, 2, true)
		owner.draw_colored_polygon(PackedVector2Array([Vector2(7,-15),Vector2(12,-5),Vector2(5,-6)]), IVORY)
		if evolved: line(Vector2(-10,8), Vector2(-7,-9), tint, 1.8)
	elif category == "arc":
		var path := PackedVector2Array([Vector2(-10,-9), Vector2(-1,2), Vector2(3,-8), Vector2(13,9)])
		owner.draw_polyline(path, tint, 2.8, true)
		for point in path: owner.draw_circle(point,2.8,IVORY,true,-1,true)
	elif category == "utility":
		owner.draw_arc(Vector2.ZERO,10,0,TAU,24,tint,2,true)
		for i in 6:
			var d := Vector2.from_angle(i * TAU / 6)
			line(d * 10, d * 15, tint, 2.8)
		owner.draw_circle(Vector2.ZERO,3.4,IVORY,true,-1,true)
	else:
		var shield := PackedVector2Array([Vector2(0,-14), Vector2(12,-9), Vector2(10,5), Vector2(0,14),
			Vector2(-10,5), Vector2(-12,-9), Vector2(0,-14)])
		owner.draw_colored_polygon(shield, Color(tint, .28))
		owner.draw_polyline(shield, tint, 2.1, true)
		line(Vector2(-5,-1), Vector2(5,-1), IVORY, 2.8)
		line(Vector2(0,-6), Vector2(0,4), IVORY, 2.8)
	owner.draw_set_transform(Vector2.ZERO)

func draw(cards: Cards, large: bool, teaching: bool) -> void:
	owner.draw_rect(Rect2(0, 70, 400, 478), Color(.04,.07,.10,.60))
	owner.draw_style_box(rim, Rect2(13, 77, 374, 448))
	owner.draw_style_box(lining, Rect2(17, 80, 366, 440))
	owner.draw_style_box(hairline, Rect2(22, 85, 356, 430))
	for x in [31,369]:
		for y in [95,505]:
			var p := Vector2(x,y)
			owner.draw_circle(p, 3, Color("af8052"), true, -1, true)
			line(p + Vector2(-1,1), p + Vector2(1,-1), Color("563824"), 1)
	for side in [-1,1]:
		for i in 3:
			var a := Vector2(200 + side * 114, 100 + i * 5)
			line(a, a + Vector2(side * (30 - 7 * i), 0), BRASS, 2.3)
	var turn := cards.picks.size() + 1
	var heading := "起飞前选装" if cards.briefing else "选择本关强化"
	text(("%s   %d / %d" % [heading, turn, cards.thresholds.size()]), Vector2(200,106), 22 if large else 20, IVORY, true)
	text("选一项，本关有效。选择时战斗暂停。" if teaching else ("选好就起飞   ·   仅本关有效" if cards.briefing else "暂停待选   ·   仅本关有效"),
		Vector2(200,134), 16 if large else 14, Color("addacb"), true)
	for i in cards.offer.size():
		var id: String = cards.offer[i]
		var spec: Array = Cards.CATALOG[id]
		var base := id.trim_suffix("_pair")
		var evolved := id != base
		var category := base if ACCENTS.has(base) else "utility"
		var tint: Color = ACCENTS[category]
		var r := rect(i)
		var y := r.position.y
		var selected := focus == i
		owner.draw_style_box(styles[category][2 if down == i else 1 if selected else 0], r)
		if selected:
			line(Vector2(35,y+27), Vector2(35,y+65), tint, 3)
		badge(Vector2(66, y + 46), category, tint, evolved)
		var name: String = spec[2] if evolved else spec[0]
		if evolved: name = "↑ " + name
		text(name, Vector2(100,y+29), 21 if large else 19, tint)
		var description: String = spec[1]
		var px := 18 if large else 16
		var split := 0
		while split < description.length() and face.get_string_size(description.substr(0, split + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x < 249.0:
			split += 1
		if split > 0 and split < description.length():
			text(description.substr(0,split), Vector2(100,y+57), px, IVORY)
			text(description.substr(split), Vector2(100,y+78), px, IVORY)
		else:
			text(description, Vector2(100,y+65), px, IVORY)
		owner.draw_style_box(goldcap if selected else keycap, Rect2(332, y + 14, 24, 26))
		text(str(i+1), Vector2(344,y+26), 16, INK if selected else IVORY, true)
	text("点击卡片  ·  数字键 1～3", Vector2(200,470), 16 if large else 14, BRASS, true)
	text("↑ ↓ 选择     Enter 确认     Esc 暂停", Vector2(200,495), 15 if large else 13, Color("a8c3c6"), true)
