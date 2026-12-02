extends RefCounted
## Static structural parts of the fruit cabinet. All coordinates are logical pixels.

const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const TRACK_WELL := Rect2(106, 90, 549, 275)
const DIAL_WELL := Rect2(186, 133, 389, 191)
const DIAL_FLOOR := Rect2(190, 137, 381, 183)
const CONSOLE_WELL := Rect2(102, 390, 560, 92)
const KEY_TILE := Vector2(136, 116)
const LED_GLYPHS := "0123456789,.+-"
const LED_TILE := Vector2(24, 32)
const FACE_REGIONS := {
	"a0": Rect2(641, 83, 162, 55), "a1": Rect2(430, 136, 173, 51),
	"a2": Rect2(847, 136, 173, 51), "a3": Rect2(369, 233, 148, 56),
	"a4": Rect2(934, 233, 150, 56), "a5": Rect2(423, 342, 169, 51),
	"a6": Rect2(863, 342, 174, 51), "a7": Rect2(639, 382, 173, 52),
	"result": Rect2(527, 174, 402, 181),
}

static func track_well(target: Control) -> void:
	Cabinet.fill_round(target, TRACK_WELL, 10, Color("183223"), Color("4d5732"))
	Cabinet.inset_face(target, TRACK_WELL.grow(-1.4), 8, Color("242919"), Color("253322"), .43, .20)
	# A second opening surrounds the green field. Its dark upper wall and
	# lit lower return are visible between the field and the mounted lamps.
	Cabinet.fill_round(target, DIAL_WELL, 8, Color("111a14"), Color("948049"))
	Cabinet.fill_round(target, DIAL_WELL.grow(-1.2), 7, Color("182e23"), Color("52634a"))
	Cabinet.fill_round(target, DIAL_WELL.grow(-2.4), 6, Color("0d2418"), Color("263d2b"))

static func dial_floor(target: Control, texture: Texture2D, anchors: PackedVector2Array, center: Vector2) -> void:
	if texture != null:
		target.draw_texture_rect(texture, DIAL_FLOOR, false)
	Cabinet.vgrad(target, Rect2(DIAL_FLOOR.position, Vector2(DIAL_FLOOR.size.x, 10)),
		Color(.025, .07, .045, .66), Color(.025, .07, .045, 0))
	Cabinet.hgrad(target, Rect2(DIAL_FLOOR.position, Vector2(7, DIAL_FLOOR.size.y)),
		Color(.035, .08, .05, .36), Color(.035, .08, .05, 0))
	Cabinet.line(target, Vector2(DIAL_FLOOR.position.x + 3, DIAL_FLOOR.end.y),
		Vector2(DIAL_FLOOR.end.x - 3, DIAL_FLOOR.end.y), Color("b7a770", .54))
	var track := anchors.duplicate()
	track.append(anchors[0])
	target.draw_polyline(track, Color("0e2016"), 4.0, true)
	target.draw_polyline(track, Color("827047"), 2.4, true)
	target.draw_polyline(track, Color("c5a066"), 0.85, true)
	for anchor in anchors:
		Cabinet.line(target, center, anchor, Color("132319"), 3.0)
		Cabinet.line(target, center, anchor, Color("9a8050"), 1.4)

static func lamp_mount(target: Control, rect: Rect2, glass: Rect2, bonus: bool, crown: bool) -> void:
	Cabinet.box(target, rect.grow(0.75), Color("111a13"), Color.TRANSPARENT, 6, 0)
	Cabinet.fill_round(target, rect, 5.5, Color("c89b5d"), Color("68411e"))
	Cabinet.fill_round(target, Rect2(rect.position + Vector2(1, 1), rect.size - Vector2(2.6, 3.6)),
		4.5, Color("ffe0a0"), Color("9b6431"))
	var top := Color("fff0cf")
	var bottom := Color("e8bf86")
	if bonus:
		top = Color("397d67")
		bottom = Color("1a5147")
	elif crown:
		top = Color("b96c3c")
		bottom = Color("854120")
	Cabinet.inset_face(target, glass, 3.5, top, bottom, .21, .42)
	Cabinet.line(target, glass.position + Vector2(6, 1.6),
		Vector2(glass.end.x - 8, glass.position.y + 1.6), Color("fff3d1", .38))
	Cabinet.line(target, Vector2(rect.position.x + 6, rect.end.y - 1.15),
		Vector2(rect.end.x - 5, rect.end.y - 1.15), Color("d69856", .52))

static func console_well(target: Control) -> void:
	Cabinet.inset_face(target, Rect2(104, 371, 551, 17), 5,
		Color("1a2d21"), Color("263d29"), .35, .19)
	Cabinet.inset_face(target, CONSOLE_WELL, 7, Color("1e3323"), Color("34462b"), .37, .39)
	var ledge := Rect2(97, 482, 572, 5)
	Cabinet.fill_round(target, ledge, 2, Color("968557", .55), Color("191d14", .58))

static func bet_module(target: Control, rect: Rect2) -> void:
	Cabinet.box(target, rect.grow(1), Color("101911"), Color.TRANSPARENT, 7, 0)
	Cabinet.fill_round(target, rect, 6, Color("cfac72"), Color("644322"))
	Cabinet.fill_round(target, rect.grow_individual(-1.4, -1.3, -2.4, -2.7),
		5, Color("795731"), Color("32251a"))
	Cabinet.inset_face(target, bet_glass(rect), 4, Color("28160e"), Color("361d0d"), .46, .28)
	var slot := Rect2(rect.position + Vector2(2, 25), rect.size - Vector2(4, 29))
	Cabinet.fill_round(target, slot, 4, Color("231c13"), Color("453621"))

static func bet_glass(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(4, 3.2), Vector2(rect.size.x - 8, 18.2))

static func bet_face(target: Control, texture: Texture2D, index: int, face_rect: Rect2,
		on: bool, shade: Color) -> void:
	if texture != null:
		var source := Rect2(Vector2(KEY_TILE.x if on else 0, index * KEY_TILE.y), KEY_TILE)
		target.draw_texture_rect_region(texture, face_rect, source, shade)

static func readout(target: Control, texture: Texture2D, area: Rect2, text: String,
		tint: Color, spacing: float) -> void:
	if texture == null or text.is_empty():
		return
	var width := Cabinet.measure(text, area.size.y, spacing)
	var fit := minf(1.0, area.size.x / maxf(1.0, width))
	var height := area.size.y * fit
	var x := area.end.x - width * fit
	var y := area.get_center().y - height * .5
	for glyph in text:
		var advance := Cabinet.glyph_width(glyph, height)
		var index := LED_GLYPHS.find(glyph)
		if index >= 0 and advance > 0:
			target.draw_texture_rect_region(texture, Rect2(x, y, advance, height),
				Rect2(LED_TILE.x * index, 0, LED_TILE.x, LED_TILE.y), tint)
		x += advance + height * spacing

static func glass_trim(target: Control, rect: Rect2) -> void:
	Cabinet.box(target, rect, Color.TRANSPARENT, Color("331911"), 5, 1)
	Cabinet.line(target, rect.position + Vector2(6, 1.25),
		Vector2(rect.end.x - 6, rect.position.y + 1.25), Color("fff0c2", .23))
	Cabinet.line(target, Vector2(rect.position.x + 5, rect.end.y - 1.1),
		Vector2(rect.end.x - 5, rect.end.y - 1.1), Color("e7a667", .29))
	target.draw_polygon(PackedVector2Array([rect.position + Vector2(5, 2), rect.position + Vector2(18, 2),
		rect.position + Vector2(10, 8), rect.position + Vector2(3, 8)]),
		PackedColorArray([Color(1, .86, .65, .13), Color(1, .86, .65, .045),
			Color(1, .86, .65, 0), Color(1, .86, .65, 0)]))

static func action_mount(target: Control, silhouette: Texture2D, rect: Rect2, source: Rect2) -> void:
	if silhouette == null:
		return
	target.draw_texture_rect_region(silhouette, Rect2(rect.position + Vector2(.8, 2.4), rect.size),
		source, Color("371910", .60))
	target.draw_texture_rect_region(silhouette, Rect2(rect.position + Vector2(.55, 1.5), rect.size),
		source, Color("85512c"))
	target.draw_texture_rect_region(silhouette, rect, source, Color("4c2919"))

static func face_mount(target: Control, texture: Texture2D, id: String, rect: Rect2, depth: float) -> void:
	if texture == null:
		return
	var source: Rect2 = FACE_REGIONS[id]
	target.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(1.3, depth + 1.4), rect.size),
		source, Color("102319", .64))
	target.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(.7, depth), rect.size),
		source, Color("58331c"))

static func face(target: Control, texture: Texture2D, id: String, rect: Rect2, tint: Color) -> void:
	if texture != null:
		target.draw_texture_rect_region(texture, rect, FACE_REGIONS[id], tint)
