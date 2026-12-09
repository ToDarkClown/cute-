extends Node2D
## Ancient-forest ground fog: independent staggered streams, masked away from gameplay.
const BOARD := Vector2(960.0, 540.0)
const MASK := Vector2i(160, 90)
const SHADER := preload("res://scripts/garden_guard/shaders/s7_4_ancient_fog.gdshader")
const RIBBONS := [
	"res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_01.png",
	"res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_02.png",
	"res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_03.png",
]
# y, width, height, opacity. Each row is a stream of overlapping independent puffs.
const STREAMS := [Vector4(81, 365, 108, 0.54), Vector4(238, 368, 126, 0.69), Vector4(408, 374, 120, 0.64)]
const SPACING := [223.0, 213.0, 221.0]
const OFFSET := [62.0, 171.0, 110.0]
const SPEED := [28.0, 36.0, 31.0]
const FIRST_SLOT := -2
const LAST_SLOT := 6
const TINT := Color(0.84, 0.98, 0.94)
const STEP := 1.0 / 24.0
const MIST_DENSITY := 1.6
const WAVE_OPACITY := 0.50
const FADE_SECONDS := 0.9

var _textures: Array[Texture2D] = []
var _phase := 0.0
var _until_redraw := 0.0
var _reduced := false
var _dense := false
var _guard: ImageTexture
var _wave_progress := 0.0
var _wave_opacity := 1.0
var _fog: ShaderMaterial

func configure(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2], _fixtures: PackedVector2Array) -> void:
	if _textures.is_empty():
		for path: String in RIBBONS:
			if ResourceLoader.exists(path, "Texture2D"):
				var tex := load(path) as Texture2D
				if tex != null:
					_textures.append(tex)
	_guard = _bake_guard(roads, occupied, goals)
	_wave_progress = 0.0
	_wave_opacity = 1.0
	_fog = ShaderMaterial.new()
	_fog.shader = SHADER
	_fog.set_shader_parameter("clear_board", _guard)
	material = _fog
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_phase = 0.0
	_until_redraw = 0.0
	_reduced = false
	_dense = false
	queue_redraw()

static func _bake_guard(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2]) -> ImageTexture:
	var bytes := PackedByteArray()
	bytes.resize(MASK.x * MASK.y)
	for p in roads:
		_stamp(bytes, p, 29.0, 58.0)
	for p in occupied:
		_stamp(bytes, p, 27.0, 53.0)
	for p in goals:
		_stamp(bytes, p, 61.0, 91.0)
	return ImageTexture.create_from_image(Image.create_from_data(MASK.x, MASK.y, false, Image.FORMAT_L8, bytes))

static func _stamp(bytes: PackedByteArray, center: Vector2, inner: float, outer: float) -> void:
	var scale := BOARD / Vector2(MASK)
	var lo := Vector2i(((center - Vector2.ONE * outer) / scale).floor()).clamp(Vector2i.ZERO, MASK - Vector2i.ONE)
	var hi := Vector2i(((center + Vector2.ONE * outer) / scale).ceil()).clamp(Vector2i.ZERO, MASK - Vector2i.ONE)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var d := center.distance_to((Vector2(x, y) + Vector2.ONE * 0.5) * scale)
			if d < outer:
				var idx := y * MASK.x + x
				bytes[idx] = maxi(bytes[idx], roundi(255.0 * (1.0 - smoothstep(inner, outer, d))))

func advance(dt: float, awake: bool, reduced: bool, dense: bool, guarding_wave: bool = false) -> void:
	var change := _reduced != reduced or _dense != dense
	_reduced = reduced
	_dense = dense
	if change:
		queue_redraw()
	if not awake:
		return
	var step := clampf(dt, 0.0, 0.12)
	# Ease the existing ribbons as a group; don't respawn or interrupt their drift.
	var next := move_toward(_wave_progress, 1.0 if guarding_wave else 0.0, step / FADE_SECONDS)
	if next != _wave_progress:
		_wave_progress = next
		_wave_opacity = lerpf(1.0, WAVE_OPACITY, smoothstep(0.0, 1.0, _wave_progress))
		if _fog != null:
			_fog.set_shader_parameter("wave_opacity", _wave_opacity)
	if reduced:
		return
	_phase += step
	_until_redraw -= step
	if _until_redraw <= 0.0:
		_until_redraw = STEP
		queue_redraw()

func _draw() -> void:
	if _textures.is_empty():
		return
	var now := 0.0 if _reduced else _phase
	for row in range(STREAMS.size()):
		var style: Vector4 = STREAMS[row]
		for slot in range(FIRST_SLOT, LAST_SLOT + 1):
			var rect := _stream_rect(row, slot, now)
			if rect.end.x <= 0.0 or rect.position.x >= BOARD.x:
				continue
			var id := _stream_id(row, slot, now)
			var alpha := style.w * (0.93 + 0.07 * sin(float(id) * 1.49 + now * 0.31))
			alpha *= 0.66 if _reduced else (0.82 if _dense else 1.0)
			draw_texture_rect(_textures[posmod(id + row, _textures.size())], rect, false, Color(TINT, minf(1.0, alpha * MIST_DENSITY)))

static func _travel(row: int, t: float) -> float:
	return float(OFFSET[row]) + t * float(SPEED[row])

static func _stream_id(row: int, slot: int, t: float) -> int:
	# When phase wraps, both the slot and this quotient advance by one.
	# The same band retains its shape, atlas and position across the wrap.
	return floori(_travel(row, t) / float(SPACING[row])) - slot

static func _stream_rect(row: int, slot: int, t: float) -> Rect2:
	var style: Vector4 = STREAMS[row]
	var spacing: float = SPACING[row]
	var x := fposmod(_travel(row, t), spacing) + float(slot) * spacing
	var id := float(_stream_id(row, slot, t))
	var y := style.x + 18.0 * sin(id * 2.27 + float(row) * 1.13) + 7.0 * sin(t * 0.34 + id)
	var size := Vector2(style.y * (1.0 + 0.045 * sin(id * 1.94)), style.z * (1.0 + 0.14 * cos(id * 1.36)))
	return Rect2(Vector2(x, y) - size * 0.5, size)

func debug_center_gap(row: int, t: float) -> int:
	# Conservative visual core: the central 66% of each plume, before the game mask.
	var gaps := 0
	for x in range(246, 715, 8):
		var covered := false
		for slot in range(FIRST_SLOT, LAST_SLOT + 1):
			var r := _stream_rect(row, slot, t)
			if absf(float(x) - r.get_center().x) <= r.size.x * 0.33:
				covered = true
				break
		gaps += int(not covered)
	return gaps

func debug_snapshot() -> Dictionary:
	var count := 0
	var now := 0.0 if _reduced else _phase
	for row in range(STREAMS.size()):
		for slot in range(FIRST_SLOT, LAST_SLOT + 1):
			var rect := _stream_rect(row, slot, now)
			count += int(rect.end.x > 0.0 and rect.position.x < BOARD.x)
	return {"textures": _textures.size(), "accepted_patches": STREAMS.size(),
		"density": MIST_DENSITY, "wave_opacity": _wave_opacity, "active_patches": count if not _textures.is_empty() else 0, "reduced": _reduced, "dense": _dense}
