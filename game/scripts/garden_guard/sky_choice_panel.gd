extends RefCounted
# 400 × 610 窄舱仪表：铜边、定向刻度与不同轮廓的路线徽记。逻辑和显示共享同一命中框。
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Cards := preload("res://scripts/garden_guard/sky_cards.gd")
const Cockpit := preload("res://scripts/garden_guard/sky_cockpit_ui.gd")
const ACCENTS := {"fan": Color("ffc886"), "beam": Color("97ddff"), "guard": Color("9ce6ba"),
	"rocket": Color("ffc2b4"), "arc": Color("d1ee97"), "bank": Color("ddd5fc"),
	"leaf": Color("b8e8ae"), "pod": Color("ffd398"), "utility": Color("edd7bc")}
const IVORY := Color("fff4d9")
const INK := Color("493327")
const ACCENT_INK := {"fan":Color("86522e"),"beam":Color("315a69"),"guard":Color("426445"),
	"rocket":Color("8f4940"),"arc":Color("5a642d"),"bank":Color("615481"),"leaf":Color("46643b"),
	"pod":Color("8c5229"),"utility":Color("6f5237")}
var owner: Control
var face: Font
var skin: Cockpit
var styles: Dictionary = {}
var keycap: StyleBox
var goldcap: StyleBox
var focus := 0
var down := -1
var token: Array = []

func _init(canvas: Control, font: Font) -> void:
	owner = canvas
	face = font
	skin = Cockpit.new(canvas, font)
	var cap_norm := Kit.Journal.style("keycap")
	var cap_hot := Kit.Journal.style("keycap_recording")
	if cap_norm != null:
		var c := cap_norm.duplicate() as StyleBoxTexture
		c.set_content_margin_all(0)
		keycap = c
	else:
		keycap = Kit.paper(Color("f0d7ae"), Color("bb945f"), 5, 1)
	if cap_hot != null:
		var h := cap_hot.duplicate() as StyleBoxTexture
		h.set_content_margin_all(0)
		goldcap = h
	else:
		goldcap = Kit.paper(Color("6d4b36"), Color("a27349"), 5, 1)
	for category in ACCENTS:
		var tint: Color = ACCENTS[category]
		var edge: Color = ACCENT_INK[category]
		styles[category] = [Kit.paper(Color("fbedd1"), Color("cdaa7f"), 9, 1),
			Kit.paper(Color("f9ead0").lerp(tint,.25), edge, 9, 2, 2),
			Kit.paper(Color("efdab4").lerp(tint,.15), edge, 9, 2)]

func reset() -> void:
	focus = 0
	cancel()

func cancel() -> void:
	token.clear()
	down = -1

static func rect(index: int) -> Rect2:
	return Rect2(42, 177 + 84 * index, 316, 74)

func hover(at: Vector2, total: int) -> int:
	for i in total:
		if rect(i).has_point(at): return i
	return -1

func line(a: Vector2, b: Vector2, ink: Color, width := 1.4) -> void:
	owner.draw_line(a, b, ink, width, true)

func badge(origin: Vector2, category: String, tint: Color, evolved: bool) -> void:
	owner.draw_set_transform(origin)
	owner.draw_circle(Vector2.ZERO, 22, Color("41382e"), true, -1, true)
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
	elif category == "bank":
		var path := PackedVector2Array([Vector2(-8,11),Vector2(12,1),Vector2(-4,-11)])
		line(Vector2(13,-10),Vector2(13,11),Color(tint,.43),1.5)
		owner.draw_polyline(path,tint,2.8,true)
		owner.draw_circle(Vector2(12,1),3.0,IVORY,true,-1,true)
	elif category == "leaf":
		owner.draw_arc(Vector2(-3,0), 12, -1.42, 2.36, 18, tint, 2.4, true)
		var leaf := PackedVector2Array([Vector2(-8,-12),Vector2(5,-15),Vector2(7,-5),Vector2(-8,-12)])
		owner.draw_colored_polygon(leaf,tint)
		owner.draw_line(Vector2(-8,-11),Vector2(5,-13),IVORY,1.6,true)
	elif category == "pod":
		owner.draw_circle(Vector2.ZERO,4.8,IVORY,true,-1,true)
		for i in 6:
			var d := Vector2.from_angle(i * TAU / 6 + .3)
			line(d*8,d*15,tint,2.7)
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
	# 只在实际待选时盖住战场，普通飞行没有提示横条或选卡残留。
	owner.draw_rect(Cockpit.FIELD, Color(.16,.10,.07,.47))
	skin.shell(Cockpit.CHOICE)
	skin.propeller(Vector2(55,124),.68)
	var turn := cards.picks.size() + 1
	var title := "起飞前选装" if cards.briefing else "航途强化"
	skin.label(title, Rect2(73,105,233,38), 27 if large else 24, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	skin.label("%d / %d" % [turn, cards.thresholds.size()], Rect2(294,109,55,31), 17 if large else 15,
		Cockpit.QUIET, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var detail := "选好立即起飞，仅本关生效" if cards.briefing else "选好继续飞行，仅本关生效"
	if teaching: detail = "战斗已暂停，挑一项本关强化"
	skin.label(detail,Rect2(51,146,298,22), 17 if large else 15, Cockpit.QUIET)
	for i in cards.offer.size():
		var id: String = cards.offer[i]
		var spec: Array = Cards.CATALOG[id]
		var base := id.trim_suffix("_pair")
		var evolved := id != base
		var category := base if ACCENTS.has(base) else "utility"
		var tint: Color = ACCENTS[category]
		var r := rect(i)
		var y := r.position.y
		var chosen := focus == i
		owner.draw_style_box(styles[category][2 if down == i else (1 if chosen else 0)], r)
		if chosen:
			line(Vector2(47,y+18), Vector2(47,y+55), ACCENT_INK[category], 2)
		badge(Vector2(73, y + 37), category, tint, evolved)
		var name: String = spec[2] if evolved else spec[0]
		if evolved: name = "进阶 · " + name
		skin.label(name, Rect2(109,y+8,205,26), 21 if large else 19, ACCENT_INK[category], HORIZONTAL_ALIGNMENT_LEFT, true)
		var description: String = spec[1]
		var px := 17 if large else 15
		var split := 0
		while split < description.length() and face.get_string_size(description.substr(0, split + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= 233.0:
			split += 1
		if split > 0 and split < description.length():
			skin.label(description.substr(0,split), Rect2(109,y+34,235,17), px, INK)
			skin.label(description.substr(split), Rect2(109,y+51,235,17), px, INK)
		else:
			skin.label(description, Rect2(109,y+37,234,24), px, INK)
		var key := Rect2(321,y+9,25,24)
		owner.draw_style_box(goldcap if chosen else keycap, key)
		skin.label(str(i+1), key, 16, Color("9c4d20") if chosen else INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	skin.rule(434,46,354)
	skin.label("点击卡片，或按  1 / 2 / 3", Rect2(47,443,306,21), 17 if large else 15,
		INK,HORIZONTAL_ALIGNMENT_CENTER,true)
	skin.label("↑ ↓ 选择   ·   Enter 确认   ·   Esc 暂停", Rect2(47,469,306,19), 14 if large else 12,
		Cockpit.QUIET,HORIZONTAL_ALIGNMENT_CENTER)
