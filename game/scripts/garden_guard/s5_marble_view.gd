extends Control
const ResultPanel = preload("res://scripts/garden_guard/s5_arcade_result_panel.gd")
## Presentation for 连珠小径 (Direction C · 古园青苔石雕 + 定制 V2 石框).
## The activity owns every rule; this view only plays back numbered events and
## renders the mossy stone courtyard, chiseled trench, 3D spherical-rolling
## relic marbles, dual-layer occluded portals and top-down stone bunny totem.

const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleLevels = preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Track = Rules.Track

const ORB_SHADER := preload("res://scripts/garden_guard/shaders/s5_marble_orb.gdshader")
const TRACK_SHADER := preload("res://scripts/garden_guard/shaders/s5_marble_track.gdshader")
const TEX_BG_SPRING := preload("res://assets/garden_guard_s5_marble_v2/bg_spring.png")
const TEX_BG_MOSS := preload("res://assets/garden_guard_s5_marble_v2/bg_moss.png")
const TEX_BG_AUTUMN := preload("res://assets/garden_guard_s5_marble_v2/bg_autumn.png")
const TEX_BG_DUSK := preload("res://assets/garden_guard_s5_marble_v2/bg_dusk.png")
const TEX_TRACK_STONE := preload("res://assets/garden_guard_s5_marble_v2/track_stone_tex.png")
const TEX_TOTEM := preload("res://assets/garden_guard_s5_marble_v2/totem_bunny.png")
const TEX_PEDESTAL := preload("res://assets/garden_guard_s5_marble_v2/totem_pedestal.png")
const TEX_PORTAL_START := preload("res://assets/garden_guard_s5_marble_v2/portal_start_hood.png")
const TEX_PORTAL_END := preload("res://assets/garden_guard_s5_marble_v2/portal_end_hood.png")
const TEX_CABINET := preload("res://assets/garden_guard_s5_marble_v2/cabinet_v2.png")
const TRACK_HALF_W := 24.0

const FOOTER_Y := 352
const FIELD := Rect2(13, 56, 454, 283)
const INK := Color("f2e4c0")
const MUTED := Color("9eb09a")
const GOLD := Color("edd18a")
const GOLD_DIM := Color("c8ab66")

## High-contrast relic enamel orb palette (red/blue/green/yellow/purple/orange)
const COLORS := [
	Color("de3b2f"), # 朱砂印 Red
	Color("277ee2"), # 青金石 Blue
	Color("2ca455"), # 翡翠玉 Green
	Color("efa81a"), # 日耀金 Yellow
	Color("8c48d6"), # 紫琉璃 Purple
	Color("ec6b20"), # 赤琥珀 Orange
]
const PITCH := Rules.PITCH
const TARGET := Vector2(338, 25)
const FX := 72
const PARTICLES := 128
const COINS := 8

## Top-down stone bunny totem geometry (calibrated from 256x256 totem_bunny.png at 78px display)
const TOTEM_SIZE := 78.0
const PEDESTAL_SIZE := 66.0
const BEAD_SEAT := 25.4
const NEXT_SOCKET := 10.1
const EYE_FWD := 11.6
const EYE_SIDE := 6.0
const RECOIL_DIST := 5.2
const RECOIL_OUT := 0.05
const RECOIL_BACK := 0.15
const RELOAD_TIME := 0.16
const SWAP_TIME := 0.16

var activity: Dictionary
var font: Font
var reduced := false
var audio_ref: Node
var seen := 0
var quote := 0
var shown_coin := 0.0
var coin_anim := 1.0
var coin_from := 0
var coin_to := 0
var recoil_age := 99.0
var flash := 0.0
var swap_time := 0.0
var load_age := 1.0
var shake := 0.0
var danger_pulse := 0.0
var banner := ""
var banner_kind := ""
var banner_time := 0.0
var clock := 0.0
var combo_time := 0.0
var combo_value := 0
var combo_score := 0
var happy_time := 0.0
var blink_cd := 2.4
var vis: Dictionary = {}
var inserts: Dictionary = {}
var ins_time: Dictionary = {}
var shot_at := Vector2.INF
var shot_age := 0.0
var chain_count := 0
var squeezes: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var motes: Array[Dictionary] = []

## Layered 2D scene hierarchy (exact depth ordering)
var backdrop := Node2D.new()
var track_mesh := MeshInstance2D.new()
var live := Node2D.new()
var bead_layer := Node2D.new()
var bead_orbs := MultiMeshInstance2D.new()
var portal_hood_layer := Node2D.new()
var rig := Node2D.new()
var rig_orbs := MultiMeshInstance2D.new()
var front := Node2D.new()
var shot_orbs := MultiMeshInstance2D.new()
var fx_layer := Node2D.new()
var frame_layer := Node2D.new()
var hud_orb := MultiMeshInstance2D.new()

var orb_material: ShaderMaterial
var track_material: ShaderMaterial
var frame_hud_key := ""
var frame_top_fx := false
var hud_whisper := ""
var hud_whisper_loud := false
var frost_age := 0.0
var effects: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var effect_index := 0
var particle_index := 0
var coin_index := 0
var panels := {}

## 关卡结束层：公共结算组件（popup）+ 真实按钮。
var result_buttons: Array[Button] = []
var next_button: Button
var retry_button: Button
var exit_button: Button
var exit_cb: Callable = Callable()
var result_panel: Control
var result_key := ""
var app_ref: Node
var level_seen := -1
var combos_done := 0
var pop_total := 0
var stream_t := -1.0
var heartbeat_cd := 0.0

func configure(a: Dictionary, face: Font, reward: int) -> void:
	activity = a
	font = face
	seen = a.event_seq
	quote = reward
	shown_coin = reward
	coin_to = reward
	load_age = 1.0
	recoil_age = 99.0
	shot_at = Vector2.INF
	if is_inside_tree():
		sync_track_line()

func track() -> Dictionary:
	return Rules.track_data(activity)

func launcher() -> Vector2:
	return Rules.launcher(activity)

func wave_count() -> int:
	return maxi(1, MarbleLevels.waves_of(Rules.level_config(activity)).size())

static func _make_quad_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([
		Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5),
		Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5),
	])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
	])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _setup_orb_batch(mmi: MultiMeshInstance2D, quad: ArrayMesh, capacity: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	mmi.multimesh = mm
	mmi.material = orb_material

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size.x < 1.0 or size.y < 1.0:
		size = Vector2(480, 400)
	clip_contents = true

	orb_material = ShaderMaterial.new()
	orb_material.shader = ORB_SHADER
	track_material = ShaderMaterial.new()
	track_material.shader = TRACK_SHADER
	track_material.set_shader_parameter("stone_tex", TEX_TRACK_STONE)
	track_material.set_shader_parameter("u_half_w", TRACK_HALF_W)
	var quad := _make_quad_mesh()

	# 1. Painted ancient stone courtyard backdrop
	add_child(backdrop)
	backdrop.draw.connect(draw_backdrop)

	# 2. Single-pass GPU chiseled stone-and-antique-gold ribbon track (zero blur, zero curve stretching!)
	track_mesh.material = track_material
	add_child(track_mesh)

	# 3. Dynamic dark cavern pits + danger vortex
	add_child(live)
	live.draw.connect(draw_live)

	# 4. Bead contact shadows + magnetic pullback strands + ghost rings
	add_child(bead_layer)
	bead_layer.draw.connect(draw_beads_under)

	# 5. 3D spherical-rolling relic orbs (beads + ghosts in 1 GPU batch!)
	_setup_orb_batch(bead_orbs, quad, 128)
	add_child(bead_orbs)

	# 6. Dual-layer stone portal hoods ABOVE beads (real physical emergence/entry!)
	add_child(portal_hood_layer)
	portal_hood_layer.draw.connect(draw_portal_hoods)

	# 7. Top-down mossy stone Dango Bunny totem + circular pedestal
	add_child(rig)
	rig.draw.connect(draw_rig)

	# 8. Loaded & next 3D orbs nestled on bunny paws & antique-gold back socket
	_setup_orb_batch(rig_orbs, quad, 6)
	add_child(rig_orbs)

	# 9. Dew berry + victory stream + aiming line + flying shot tail + muzzle flash
	add_child(front)
	front.draw.connect(draw_front)

	# 10. Flying marble 3D orb
	_setup_orb_batch(shot_orbs, quad, 2)
	add_child(shot_orbs)

	# 11. Particles, shockwaves, dust/fireflies, combo banner, freeze rim, pause
	add_child(fx_layer)
	fx_layer.draw.connect(draw_fx_layer)

	# 12. Scheme A Obsidian-Jade carved stone cabinet + octagonal crest + watch-crown capsule + molten-gold channel + live 3D next-orb dial
	add_child(frame_layer)
	frame_layer.draw.connect(draw_frame_layer)
	_setup_orb_batch(hud_orb, quad, 2)
	hud_orb.z_index = 26
	add_child(hud_orb)

	for i in range(FX):
		effects.append({"kind": "", "age": 0.0, "life": 0.0, "at": Vector2.ZERO, "delay": 0.0,
			"color": 0, "value": 0, "tier": 0, "text": "", "from": Vector2.ZERO, "size": 0.0})
	for i in range(PARTICLES):
		particles.append({"kind": 0, "age": 0.0, "life": 0.0, "at": Vector2.ZERO,
			"velocity": Vector2.ZERO, "spin": 0.0, "size": 0.0, "tint": Color.WHITE,
			"delay": 0.0})
	for i in range(COINS):
		coins.append({"age": 0.0, "life": 0.0, "delay": 0.0, "from": Vector2.ZERO})
	_init_motes()
	build_result_buttons()
	sync_track_line()
	backdrop.queue_redraw()
	live.queue_redraw()
	bead_layer.queue_redraw()
	portal_hood_layer.queue_redraw()
	rig.queue_redraw()
	front.queue_redraw()
	fx_layer.queue_redraw()
	frame_layer.queue_redraw()

func _init_motes() -> void:
	motes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	for i in range(14):
		motes.append({
			"x": FIELD.position.x + rng.randf() * FIELD.size.x,
			"y": FIELD.position.y + rng.randf() * FIELD.size.y,
			"vx": rng.randf_range(-5.5, 5.5),
			"vy": rng.randf_range(-7.5, -2.5),
			"phase": rng.randf() * TAU,
			"r": rng.randf_range(1.1, 2.2),
		})

func build_result_buttons() -> void:
	next_button = result_button("下一关", Rect2(84, 272, 146, 36), func(): _advance(), true)
	retry_button = result_button("重试本关", Rect2(84, 272, 146, 36), func(): _retry(), true)
	exit_button = result_button("返回小院", Rect2(250, 272, 146, 36), func(): _exit(), false)

func result_button(text: String, rect: Rect2, action: Callable, primary: bool) -> Button:
	var node := Button.new()
	node.text = text
	node.position = rect.position
	node.size = rect.size
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", 14)
	ResultPanel.style_action(node, ResultPanel.THEMES["play_marble"], primary)
	node.pressed.connect(action)
	node.visible = false
	add_child(node)
	result_buttons.append(node)
	return node

func _advance() -> void:
	if Rules.next_level(activity):
		reset_level_view()
		audio("stage", 0)

func _retry() -> void:
	if Rules.retry_level(activity):
		reset_level_view()
		audio("stage", 0)

func _exit() -> void:
	if not activity.ended:
		Rules.finish(activity, bool(activity.get("level_done", false)))
	if exit_cb.is_valid():
		exit_cb.call()

func reset_level_view() -> void:
	vis.clear()
	inserts.clear()
	ins_time.clear()
	ghosts.clear()
	squeezes.clear()
	for effect in effects:
		effect.life = 0.0
	for particle in particles:
		particle.life = 0.0
	for coin in coins:
		coin.life = 0.0
	combo_time = 0.0
	combo_value = 0
	combo_score = 0
	banner = ""
	banner_time = 0.0
	chain_count = 0
	level_seen = -1
	shot_at = Vector2.INF
	shot_age = 0.0
	frame_hud_key = ""
	frame_top_fx = false
	sync_track_line()
	backdrop.queue_redraw()
	live.queue_redraw()
	bead_layer.queue_redraw()
	portal_hood_layer.queue_redraw()
	rig.queue_redraw()
	front.queue_redraw()
	fx_layer.queue_redraw()
	frame_layer.queue_redraw()

# ---------------------------------------------------------------- biome & materials

func biome_key() -> String:
	if activity.is_empty():
		return "spring"
	var cfg := Rules.level_config(activity)
	var tpl := String(cfg.get("template", ""))
	if tpl in ["bells", "orchard_bomb"]:
		return "autumn"
	var m := String(cfg.get("meadow", "spring"))
	if m == "dusk" or tpl in ["double_arc", "rewind", "festival"]:
		return "dusk"
	if m == "moss" or tpl in ["moss_loop", "spiral", "shell", "frost", "relay"]:
		return "moss"
	return "spring"

func biome_texture() -> Texture2D:
	match biome_key():
		"moss": return TEX_BG_MOSS
		"autumn": return TEX_BG_AUTUMN
		"dusk": return TEX_BG_DUSK
		_: return TEX_BG_SPRING

func tint(color: int) -> Color:
	if color >= 0 and color < COLORS.size():
		return COLORS[color]
	return COLORS[0]

func sync_track_line() -> void:
	if activity.is_empty():
		return
	var data := track()
	if not data.has("points"):
		return
	var pts: PackedVector2Array = data.points
	var tangs: PackedVector2Array = data.tangents
	var n_pts := pts.size()
	if n_pts < 2 or tangs.size() < n_pts:
		return
	var total_len: float = maxf(1.0, float(data.get("length", float(n_pts - 1) * Track.STEP)))

	# Build exact arc-length triangle-strip ribbon mesh with world-space cross normals in COLOR.rg
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	verts.resize(n_pts * 2)
	uvs.resize(n_pts * 2)
	cols.resize(n_pts * 2)
	for i in range(n_pts):
		var s := float(i) * Track.STEP
		var pt := pts[i]
		var n := tangs[i].orthogonal()
		var c := Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, clampf(s / total_len, 0.0, 1.0), 1.0)
		var base_idx := i * 2
		verts[base_idx] = pt - n * TRACK_HALF_W
		verts[base_idx + 1] = pt + n * TRACK_HALF_W
		uvs[base_idx] = Vector2(s, 0.0)
		uvs[base_idx + 1] = Vector2(s, 1.0)
		cols[base_idx] = c
		cols[base_idx + 1] = c

	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	track_mesh.mesh = mesh

	if track_material != null:
		track_material.set_shader_parameter("u_length", total_len)
		match biome_key():
			"moss":
				track_material.set_shader_parameter("u_curb_tint", Vector3(0.42, 0.54, 0.47))
				track_material.set_shader_parameter("u_moss_tint", Vector3(0.20, 0.48, 0.25))
				track_material.set_shader_parameter("u_floor_tint", Vector3(0.11, 0.18, 0.15))
			"autumn":
				track_material.set_shader_parameter("u_curb_tint", Vector3(0.60, 0.52, 0.39))
				track_material.set_shader_parameter("u_moss_tint", Vector3(0.50, 0.42, 0.16))
				track_material.set_shader_parameter("u_floor_tint", Vector3(0.18, 0.15, 0.11))
			"dusk":
				track_material.set_shader_parameter("u_curb_tint", Vector3(0.39, 0.46, 0.56))
				track_material.set_shader_parameter("u_moss_tint", Vector3(0.18, 0.40, 0.35))
				track_material.set_shader_parameter("u_floor_tint", Vector3(0.10, 0.14, 0.22))
			_:
				track_material.set_shader_parameter("u_curb_tint", Vector3(0.55, 0.61, 0.53))
				track_material.set_shader_parameter("u_moss_tint", Vector3(0.28, 0.48, 0.21))
				track_material.set_shader_parameter("u_floor_tint", Vector3(0.15, 0.20, 0.17))

# ---------------------------------------------------------------- helpers

func _set_orb(mm: MultiMesh, idx: int, at: Vector2, size_px: float, color: int,
		roll: float = 0.0, tang_ang: float = 0.0, special: int = 0,
		alpha: float = 1.0, wild: bool = false, freeze_a: float = 0.0) -> void:
	if idx < 0 or idx >= mm.instance_count:
		return
	var c := tint(color)
	mm.set_instance_transform_2d(idx, Transform2D(0.0, Vector2(size_px, size_px), 0.0, at))
	mm.set_instance_color(idx, Color(c.r, c.g, c.b, alpha))
	var glyph_id := 6.0 if wild else float(clampi(color, 0, 5))
	var packed_sp := float(clampi(special, 0, 3)) + clampf(freeze_a, 0.0, 1.0) * 0.9
	mm.set_instance_custom_data(idx, Color(roll, tang_ang, glyph_id, packed_sp))

func panel(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, radius: int, depth: int = 0) -> void:
	var key := "%s|%s|%d|%d" % [fill.to_html(), border.to_html(), radius, depth]
	var style: StyleBoxFlat = panels.get(key)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(2)
		style.set_corner_radius_all(radius)
		if depth > 0:
			style.shadow_color = Color(0.04, 0.06, 0.05, 0.48)
			style.shadow_size = depth
			style.shadow_offset = Vector2(0, depth * 0.6)
		panels[key] = style
	canvas.draw_style_box(style, rect)

func ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(20):
		var angle := TAU * float(i) / 20.0
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	canvas.draw_colored_polygon(points, color)

# ---------------------------------------------------------------- backdrop & carved stone track detail

func draw_backdrop() -> void:
	var bg := biome_texture()
	if bg != null:
		backdrop.draw_texture_rect(bg, FIELD, false)
	else:
		backdrop.draw_rect(FIELD, Color("2e3c33"))

# ---------------------------------------------------------------- live portal pits & danger vortex

func draw_live() -> void:
	if activity.is_empty():
		return
	var data := track()
	var length: float = float(data.get("length", 0.0))
	if length < 40.0:
		return
	var marble: Dictionary = activity.get("marble", {}) if activity.has("marble") else {}
	var danger: float = clampf(float(marble.get("danger", 0.0)), 0.0, 1.0)
	var heat: float = maxf(smoothstep(0.55, 1.0, danger), clampf(danger_pulse / 1.4, 0.0, 1.0))
	var entry: float = clampf(float(marble.get("entry", 0.0)), 0.0, 1.0)

	# 1. Start grotto dark cavern pit (tucked cleanly inside the start stone arch hood)
	var start_pt := Track.point_at(data, 0.0)
	var start_t := Track.tangent_at(data, 0.0)
	var start_pit := start_pt - start_t * 6.0
	live.draw_circle(start_pit + Vector2(1.5, 2.2), 20.5, Color(0.02, 0.04, 0.03, 0.45), true, -1, true)
	live.draw_circle(start_pit, 16.5, Color("0c110e"), true, -1, true)
	if entry > 0.01:
		var shimmer: float = 0.55 + 0.45 * sin(clock * 8.5)
		live.draw_circle(start_pt, 16.0 + 5.0 * entry, Color(0.95, 0.88, 0.58, 0.12 * entry * shimmer), true, -1, true)
		live.draw_arc(start_pt, 18.5 + 3.0 * shimmer, 0.0, TAU, 22, Color(0.98, 0.90, 0.62, 0.24 * entry), 1.5, true)

	# 3. End rabbit-guardian shrine abyss + active danger suction vortex (underneath beads & end hood!)
	var end_pt := Track.point_at(data, length)
	var end_t := Track.tangent_at(data, length)
	var end_at := end_pt + end_t * 5.0
	var pit_r := 17.5 + heat * 3.2
	live.draw_circle(end_at + Vector2(1.6, 2.4), 23.0, Color(0.02, 0.04, 0.03, 0.50), true, -1, true)
	live.draw_circle(end_at, 19.5, Color("242f28"), true, -1, true)
	live.draw_circle(end_at, pit_r, Color("0a0d0b"), true, -1, true)
	if heat > 0.04:
		var pulse := 0.65 + 0.35 * sin(clock * 7.5)
		live.draw_circle(end_at, pit_r * 0.92, Color(0.88, 0.26, 0.10, heat * 0.35 * pulse), true, -1, true)
		live.draw_circle(end_at, pit_r * 0.52, Color(1.0, 0.64, 0.24, heat * 0.45 * pulse), true, -1, true)
		if not reduced:
			for k in range(2):
				var ph := fposmod(clock * 1.75 + float(k) * 0.5, 1.0)
				var vr := lerpf(24.0, 5.0, ph)
				var a0 := clock * 4.2 + float(k) * PI
				live.draw_arc(end_at, vr, a0, a0 + PI * 1.2, 18,
					Color(1.0, 0.56, 0.24, heat * sin(PI * ph) * 0.78), 2.1, true)
		# Progress warning arc circling the shrine
		live.draw_arc(end_at, 25.5, -PI * 0.9, -PI * 0.9 + TAU * danger, 28,
			Color(GOLD.lerp(Color("ff4e32"), heat), 0.72 * heat), 2.2, true)

# ---------------------------------------------------------------- beads & 3D orb batch

func bead_position(bead: Dictionary) -> Vector2:
	return Track.point_at(track(), float(bead.s))

func _shake_offset() -> Vector2:
	if reduced or shake <= 0.0:
		return Vector2.ZERO
	var amp := minf(4.0, shake * 17.0)
	return Vector2(sin(shake * 160.0) * amp, cos(shake * 195.0) * amp * 0.6)

func draw_beads_under() -> void:
	if activity.is_empty():
		bead_orbs.multimesh.visible_instance_count = 0
		return
	var beads: Array = activity.marble.beads
	var data := track()
	var offset := _shake_offset()

	# 1. Magnetic pullback energy strands + lock-on rings across matching-color gaps
	var groups := Rules.group_bounds(beads)
	if groups.size() > 1 and not reduced:
		var charging: bool = float(activity.marble.get("mag_charge", 0.0)) > 0.0
		for g in range(1, groups.size()):
			var front_idx: int = groups[g - 1][1]
			var rear_idx: int = groups[g][0]
			if int(beads[front_idx].color) != int(beads[rear_idx].color):
				continue
			var s_front: float = float(vis.get(int(beads[front_idx].id), float(beads[front_idx].s)))
			var s_rear: float = float(vis.get(int(beads[rear_idx].id), float(beads[rear_idx].s)))
			var p_front := Track.point_at(data, s_front) + offset
			var p_rear := Track.point_at(data, s_rear) + offset
			var strand_col := tint(int(beads[rear_idx].color)).lightened(0.45)
			var pulse_ring: float = 0.72 + 0.28 * sin(clock * 24.0)
			for end_pt: Vector2 in [p_front, p_rear]:
				bead_layer.draw_arc(end_pt, 17.5 + (2.0 * pulse_ring if charging else 0.8), 0.0, TAU, 24,
					Color(strand_col, 0.88), 2.4, true)
				bead_layer.draw_arc(end_pt, 20.5, 0.0, TAU, 24, Color(1.0, 0.94, 0.68, 0.45 * pulse_ring), 1.4, true)
			var strand_a := PackedVector2Array()
			var strand_b := PackedVector2Array()
			var seg_steps := 10
			for k in range(seg_steps + 1):
				var u: float = float(k) / float(seg_steps)
				var s_at: float = lerpf(s_front, s_rear, u)
				var pt := Track.point_at(data, s_at) + offset
				var perp := Track.tangent_at(data, s_at).orthogonal()
				var env := sin(PI * u)
				var wave := sin(u * TAU * 1.5 - clock * 26.0) * (5.6 if charging else 4.0) * env
				strand_a.append(pt + perp * wave)
				strand_b.append(pt - perp * wave * 0.85)
			bead_layer.draw_polyline(strand_a, Color(strand_col, 0.88), 2.6, true)
			bead_layer.draw_polyline(strand_b, Color(1.0, 0.96, 0.76, 0.76), 1.7, true)
			for sp_i in range(3):
				var sp_u: float = fposmod(clock * 2.6 + float(sp_i) / 3.0, 1.0)
				var sp_pt := Track.point_at(data, lerpf(s_front, s_rear, sp_u)) + offset
				var sp_r: float = (2.8 if charging else 3.4) * sin(PI * sp_u)
				if sp_r > 0.4:
					bead_layer.draw_circle(sp_pt, sp_r + 1.4, Color(strand_col, 0.48), true, -1, true)
					bead_layer.draw_circle(sp_pt, sp_r, Color(1.0, 0.98, 0.86, 0.95), true, -1, true)

	# 2. Contact shadows + populate GPU 3D-rolling orb MultiMesh
	var frozen: float = float(activity.marble.get("freeze", 0.0))
	var freeze_a: float = clampf(frozen / 0.45, 0.0, 1.0) if frozen > 0.0 else 0.0
	var mm := bead_orbs.multimesh
	var count := 0
	for i in range(beads.size() - 1, -1, -1):
		var bead: Dictionary = beads[i]
		var id := int(bead.id)
		var shown: float = float(vis.get(id, float(bead.s)))
		var at := Track.point_at(data, shown) + offset
		var tang := Track.tangent_at(data, shown)
		var diameter := 30.2
		var compression := squeeze_at(at)
		if inserts.has(id) and not reduced:
			var travel: float = clampf(float(ins_time.get(id, 1.0)), 0.0, 1.0)
			at = (inserts[id] as Vector2).lerp(at, ease(travel, 0.4))
			diameter *= 1.0 + 0.075 * sin(PI * travel)
		elif compression > 0.0:
			diameter *= 1.0 - 0.075 * compression
		# Ground contact shadow in carved stone trench
		bead_layer.draw_circle(at + Vector2(1.8, 3.8), diameter * 0.46,
			Color(0.02, 0.04, 0.03, 0.42), true, -1, true)
		var special := int(bead.special)
		var roll := 0.0 if special != Rules.SPECIAL_NONE else shown / Rules.BEAD_RADIUS
		_set_orb(mm, count, at, diameter, int(bead.color), roll, tang.angle(), special, 1.0, false, freeze_a)
		count += 1

	# 3. Popping ghosts (swell briefly with golden burst rim before shards)
	for entry in ghosts:
		var age: float = float(entry.age) - float(entry.delay)
		if age < 0.0 or age >= float(entry.life):
			continue
		var k: float = clampf(age / maxf(0.01, float(entry.life)), 0.0, 1.0)
		var at: Vector2 = entry.at + offset
		var diameter: float = 30.2 * (1.0 + 0.14 * k)
		_set_orb(mm, count, at, diameter, int(entry.color), 0.0, 0.0, int(entry.special), 1.0 - 0.35 * k)
		count += 1
		bead_layer.draw_arc(at, diameter * 0.54, 0.0, TAU, 24, Color(1.0, 0.96, 0.76, 0.25 + 0.65 * k), 1.8 + 1.4 * k, true)
	mm.visible_instance_count = count

func squeeze_at(at: Vector2) -> float:
	var pinch := 0.0
	for squeeze in squeezes:
		var t: float = clampf(float(squeeze.age) / maxf(0.01, float(squeeze.life)), 0.0, 1.0)
		var distance: float = at.distance_to(squeeze.at)
		if distance > 30.0:
			continue
		pinch = maxf(pinch, (1.0 - distance / 30.0) * (1.0 - t))
	return pinch

# ---------------------------------------------------------------- dual-layer stone portal hoods (ABOVE beads!)

func draw_portal_hoods() -> void:
	if activity.is_empty():
		return
	var data := track()
	var length: float = float(data.get("length", 0.0))
	if length < 40.0:
		return
	var offset := _shake_offset()
	var start_pt := Track.point_at(data, 0.0) + offset
	var start_t := Track.tangent_at(data, 0.0)
	var start_at := start_pt - start_t * 3.8

	# Start mossy stone grotto hood (opens right +X in sprite space; piers clasp track curbs cleanly)
	portal_hood_layer.draw_set_transform(start_at, start_t.angle())
	portal_hood_layer.draw_texture_rect(TEX_PORTAL_START, Rect2(-29.0, -29.0, 58.0, 58.0), false)
	portal_hood_layer.draw_set_transform(Vector2.ZERO)

	# End carved stone rabbit-guardian shrine hood (opens left -X in sprite space)
	var end_pt := Track.point_at(data, length) + offset
	var end_t := Track.tangent_at(data, length)
	var danger: float = clampf(float(activity.marble.get("danger", 0.0)), 0.0, 1.0)
	var heat: float = maxf(smoothstep(0.55, 1.0, danger), clampf(danger_pulse / 1.4, 0.0, 1.0))
	var jaw_shift := 4.8 + heat * 2.4
	var end_at := end_pt + end_t * jaw_shift

	portal_hood_layer.draw_set_transform(end_at, end_t.angle())
	portal_hood_layer.draw_texture_rect(TEX_PORTAL_END, Rect2(-30.0, -30.0, 60.0, 60.0), false)
	# Glowing carved stone rabbit-guardian eyes aligned directly inside sculpted eye recesses
	var pulse := 0.68 + 0.32 * sin(clock * (11.0 if heat > 0.2 else 2.6))
	var eye_col := Color(0.76, 0.96, 0.70, 0.62).lerp(Color(1.0, 0.42, 0.16, 0.96), heat)
	for ey: float in [-4.5, 4.5]:
		var ep := Vector2(2.4, ey)
		if heat > 0.12:
			portal_hood_layer.draw_circle(ep, 4.8, Color(1.0, 0.36, 0.12, heat * pulse * 0.46), true, -1, true)
		portal_hood_layer.draw_circle(ep, 2.0 + heat * 0.45, eye_col * Color(1, 1, 1, pulse), true, -1, true)
		portal_hood_layer.draw_circle(ep + Vector2(-0.5, -0.4), 0.8, Color(1.0, 0.97, 0.85, 0.85), true, -1, true)
	portal_hood_layer.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- top-down mossy stone bunny totem launcher

func aim_angle() -> float:
	return float(activity.get("aim_angle", -PI * 0.5))

func aim_direction() -> Vector2:
	return Vector2.from_angle(aim_angle())

func recoil_offset() -> float:
	var t := recoil_age
	if t >= RECOIL_OUT + RECOIL_BACK:
		return 0.0
	if t < RECOIL_OUT:
		return RECOIL_DIST * ease(clampf(t / RECOIL_OUT, 0.0, 1.0), 0.45)
	var u := clampf((t - RECOIL_OUT) / RECOIL_BACK, 0.0, 1.0)
	return RECOIL_DIST * (1.0 - ease(u, 0.35)) - 1.3 * sin(PI * u) * (1.0 - u)

func load_ease(t: float) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + 2.4 * u * u * u + 1.4 * u * u

func draw_rig() -> void:
	if activity.is_empty() or not activity.has("marble"):
		rig_orbs.multimesh.visible_instance_count = 0
		return
	var base_pt := launcher()
	var direction := aim_direction()
	var pull := 0.0 if reduced else recoil_offset()
	var pivot := base_pt - direction * pull
	var danger: float = clampf(float(activity.marble.get("danger", 0.0)), 0.0, 1.0)
	var wild_now: bool = bool(activity.marble.get("wild_loaded", false))
	var is_danger := danger > 0.72
	var is_happy := happy_time > 0.0
	var is_blink := blink_cd < 0.0 and not is_danger and not is_happy

	# 1. Fixed circular carved mossy stone pedestal (never rotates -> consistent top-left lighting!)
	var ped_half := PEDESTAL_SIZE * 0.5
	rig.draw_texture_rect(TEX_PEDESTAL, Rect2(base_pt - Vector2(ped_half, ped_half), Vector2(PEDESTAL_SIZE, PEDESTAL_SIZE)), false)

	# Combo / wild golden arcane halo around stone pedestal
	if combo_value >= 2 or wild_now or is_happy:
		var glow_a := 0.32 + 0.14 * sin(clock * 6.0)
		rig.draw_arc(base_pt, 31.5, 0.0, TAU, 32, Color(GOLD, glow_a), 2.4, true)
		rig.draw_circle(base_pt, 29.0, Color(GOLD, glow_a * 0.25), true, -1, true)

	# 2. Rotating 360-degree pure top-down carved stone Dango Bunny totem (sprite faces -Y up)
	var breathe := 1.0 if reduced else 1.0 + sin(clock * 2.8) * 0.015
	var tot_half := TOTEM_SIZE * 0.5
	# Soft drop shadow cast onto stone pedestal
	rig.draw_circle(pivot + Vector2(1.8, 3.0), 23.5, Color(0.03, 0.05, 0.04, 0.42), true, -1, true)
	rig.draw_set_transform(pivot, direction.angle() + PI * 0.5, Vector2(breathe, 2.0 - breathe))
	rig.draw_texture_rect(TEX_TOTEM, Rect2(-tot_half, -tot_half, TOTEM_SIZE, TOTEM_SIZE), false)

	# Expressive live carved eyes inside the sculpted bunny eye sockets
	for side: float in [-1.0, 1.0]:
		var ep := Vector2(side * EYE_SIDE, -EYE_FWD)
		if is_happy:
			rig.draw_arc(ep + Vector2(0, 1.2), 2.6, PI + 0.35, TAU - 0.35, 10, Color("ffe584"), 1.8, true)
		elif is_blink:
			rig.draw_line(ep + Vector2(-2.4, 0.0), ep + Vector2(2.4, 0.0), Color("3c473b"), 1.6, true)
		else:
			var eye_col := Color("ff7c44") if is_danger else (Color("ffe792") if wild_now else Color("dcf7b2"))
			if is_danger or wild_now:
				rig.draw_circle(ep, 4.2, Color(eye_col, 0.36), true, -1, true)
			rig.draw_circle(ep, 2.35 if is_danger else 2.05, Color("202a22"), true, -1, true)
			rig.draw_circle(ep, 1.65 if is_danger else 1.45, eye_col, true, -1, true)
			rig.draw_circle(ep + Vector2(-0.5, -0.5), 0.65, Color(1.0, 1.0, 0.96, 0.92), true, -1, true)

	# Alert blue sweat drop on bunny temple when danger > 72%
	if is_danger and not reduced:
		var sy := sin(clock * 14.0) * 1.4
		rig.draw_circle(Vector2(15.5, -8.5 + sy), 2.3, Color("9ce8ff"), true, -1, true)
		rig.draw_circle(Vector2(15.1, -9.2 + sy), 0.8, Color(1, 1, 1, 0.85), true, -1, true)

	rig.draw_set_transform(Vector2.ZERO)

	# 3. Populate rig_orbs MultiMesh with next bead (in back gold socket) & active bead (in front U-cradle)
	var mm := rig_orbs.multimesh
	if activity.ended:
		mm.visible_instance_count = 0
		return
	var seat := pivot + direction * BEAD_SEAT
	var shelf := pivot - direction * NEXT_SOCKET
	var current := int(activity.color)
	var nxt := int(activity.next)
	var tang_ang := direction.angle()
	var count := 0

	if not reduced and swap_time > 0.0:
		var k: float = 1.0 - clampf(swap_time / SWAP_TIME, 0.0, 1.0)
		var travel := ease(k, 0.42)
		var lift := sin(PI * k)
		var side_vec := direction.orthogonal() * 14.5 * lift
		var p_next := seat.lerp(shelf, travel) - side_vec
		var p_cur := shelf.lerp(seat, travel) + side_vec
		_set_orb(mm, count, p_next, lerpf(28.5, 18.5, travel), nxt, k * 2.5, tang_ang)
		count += 1
		_set_orb(mm, count, p_cur, lerpf(18.5, 29.5, travel), current, k * 2.5, tang_ang, 0, 1.0, wild_now)
		count += 1
	else:
		# Next marble nestled snugly in the gold-rimmed stone back socket
		var appear := 1.0 if reduced else smoothstep(0.18, 0.62, load_age)
		if appear > 0.01:
			_set_orb(mm, count, shelf, 18.6 * (0.72 + 0.28 * appear), nxt, 0.0, tang_ang, 0, appear)
			count += 1
		# Active loaded marble cradled cleanly in the front stone U-notch
		if not reduced and load_age < 1.0:
			var travel := load_ease(load_age)
			var at := shelf.lerp(seat, travel)
			var swell := 1.0 + 0.06 * sin(PI * clampf(load_age, 0.0, 1.0))
			_set_orb(mm, count, at, lerpf(18.6, 29.5, clampf(load_age, 0.0, 1.0)) * swell,
				current, load_age * 2.0, tang_ang, 0, 1.0, wild_now)
			count += 1
		else:
			ellipse(rig, seat + Vector2(1.2, 3.2), 11.5, 5.2, Color(0.03, 0.05, 0.04, 0.36))
			_set_orb(mm, count, seat, 29.5, current, 0.0, tang_ang, 0, 1.0, wild_now)
			count += 1
	mm.visible_instance_count = count

# ---------------------------------------------------------------- front (berry, stream, aim, shot tail, muzzle flash)

func draw_front() -> void:
	if activity.is_empty():
		shot_orbs.multimesh.visible_instance_count = 0
		return
	draw_berry(front)
	draw_clear_stream(front)
	draw_aim(front)
	draw_shot_and_tail(front)
	draw_muzzle_flash(front)

func draw_berry(canvas: CanvasItem) -> void:
	var berry: Dictionary = activity.marble.get("berry", {})
	if berry.is_empty():
		return
	var at := Vector2(float(berry.x), float(berry.y))
	var ttl := float(berry.ttl)
	var bob := 0.0 if reduced else sin(clock * 5.2) * 3.0
	var pos := at + Vector2(0, bob)
	var alpha := clampf(ttl / 0.8, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(clock * 8.0) if not reduced else 0.9
	canvas.draw_circle(pos, 18.5 + pulse * 4.0, Color(GOLD, 0.20 * alpha), true, -1, true)
	canvas.draw_arc(pos, 15.2, -PI * 0.5, -PI * 0.5 + TAU * clampf(ttl / 7.5, 0.0, 1.0), 24,
		Color(GOLD, 0.90 * alpha), 2.1, true)
	canvas.draw_circle(pos, 10.2, Color("c47d16", alpha), true, -1, true)
	canvas.draw_circle(pos + Vector2(-1.4, -2.0), 7.6, Color("ffe070", alpha), true, -1, true)
	canvas.draw_circle(pos + Vector2(-3.2, -3.8), 2.8, Color(1.0, 1.0, 0.94, 0.92 * alpha), true, -1, true)
	ellipse(canvas, pos + Vector2(-3.2, -10.5), 4.6, 2.2, Color("56a44e", alpha))
	ellipse(canvas, pos + Vector2(3.4, -10.5), 4.6, 2.2, Color("76c464", alpha))

func draw_clear_stream(canvas: CanvasItem) -> void:
	if stream_t < 0.0 or stream_t >= 1.0 or reduced:
		return
	var data := track()
	var length := float(data.length)
	var head_s := stream_t * length
	for i in range(10):
		var s := head_s - float(i) * 18.0
		if s < 0.0 or s > length:
			continue
		var p := Track.point_at(data, s)
		var k := 1.0 - float(i) / 10.0
		canvas.draw_circle(p, 5.2 + 8.0 * k, Color(0.54, 0.96, 0.74, 0.58 * k), true, -1, true)
		canvas.draw_circle(p, 2.6 + 3.6 * k, Color(1.0, 0.96, 0.78, 0.88 * k), true, -1, true)

func draw_aim(canvas: CanvasItem) -> void:
	if not activity.shot.is_empty() or activity.ended or activity.paused:
		return
	if activity.ready_for > 0.0 or activity.stage_wait > 0.0:
		return
	var data := track()
	var preview: Dictionary = Rules.preview(activity)
	var direction := aim_direction()
	var origin := launcher() + direction * (BEAD_SEAT + 12.0)
	var length: float = origin.distance_to(preview.point)
	var wild_now: bool = bool(activity.marble.get("wild_loaded", false))
	var shade := Color.from_hsv(fposmod(clock * 0.55, 1.0), 0.75, 1.0) if wild_now else tint(int(activity.color))
	var travelled := 8.0
	while travelled < length - 4.0:
		var fade: float = 1.0 - 0.48 * clampf(travelled / maxf(40.0, length), 0.0, 1.0)
		var at := origin + direction * travelled
		# Crisp dark halo + bright jewel dot: effortless readability over stone & trench!
		canvas.draw_circle(at, 3.2, Color(0.03, 0.05, 0.04, 0.44 * fade), true, -1, true)
		canvas.draw_circle(at, 1.9, Color(shade.lightened(0.45), 0.88 * fade), true, -1, true)
		travelled += 10.0
	if int(preview.index) >= 0:
		var bead: Dictionary = activity.marble.beads[int(preview.index)]
		var center := bead_position(bead)
		var tangent := Track.tangent_at(data, float(bead.s))
		var side: float = 1.0 if (preview.point - center).dot(tangent) > 0.0 else -1.0
		var slot := center + tangent * side * PITCH * 0.5
		canvas.draw_arc(slot, 12.2, 0.0, TAU, 22, Color(0.04, 0.06, 0.05, 0.40), 3.0, true)
		canvas.draw_arc(slot, 12.2, 0.0, TAU, 22, Color(shade.lightened(0.5), 0.72), 1.5, true)
		canvas.draw_circle(slot, 3.0, Color(shade.lightened(0.35), 0.45), true, -1, true)

func draw_shot_and_tail(canvas: CanvasItem) -> void:
	var mm := shot_orbs.multimesh
	if activity.shot.is_empty() or activity.paused:
		mm.visible_instance_count = 0
		return
	var shot: Dictionary = activity.shot
	var at := Vector2(shot.x, shot.y)
	var direction := Vector2(shot.vx, shot.vy).normalized()
	var wild_shot: bool = bool(shot.get("wild", false))
	var shade := Color.from_hsv(fposmod(clock * 0.6, 1.0), 0.75, 1.0) if wild_shot else tint(int(shot.color))
	var inside := minf(minf(at.x - FIELD.position.x, FIELD.end.x - at.x),
		minf(at.y - FIELD.position.y, FIELD.end.y - at.y))
	var fade := smoothstep(0.0, 16.0, inside)
	if fade <= 0.01:
		mm.visible_instance_count = 0
		return
	if not reduced:
		var fresh := clampf(shot_age / 0.035, 0.0, 1.0)
		var steps := 10
		for i in range(steps):
			var k := float(i) / float(steps - 1)
			var spot := at - direction * (14.0 + k * 32.0)
			var radius := 7.6 * (1.0 - k * 0.82)
			var alpha: float = (0.50 * pow(1.0 - k, 1.55) + 0.04) * fresh * fade
			canvas.draw_circle(spot, radius, Color(shade, alpha), true, -1, true)
			if i < steps - 3:
				canvas.draw_circle(spot, radius * 0.46, Color(shade.lightened(0.65), minf(1.0, alpha * 1.65)), true, -1, true)
		canvas.draw_line(at - direction * 8.0, at - direction * 25.0,
			Color(shade.lightened(0.75), 0.62 * fresh * fade), 2.4, true)
	# Contact shadow under flying orb
	canvas.draw_circle(at + Vector2(2.0, 4.2), 13.5, Color(0.03, 0.05, 0.04, 0.36 * fade), true, -1, true)
	_set_orb(mm, 0, at, 30.2, int(shot.color), shot_age * 20.0, direction.angle(), 0, fade, wild_shot)
	mm.visible_instance_count = 1

func draw_muzzle_flash(canvas: CanvasItem) -> void:
	if flash <= 0.0:
		return
	var direction := aim_direction()
	var pivot := launcher() - direction * (0.0 if reduced else recoil_offset())
	var at := pivot + direction * (BEAD_SEAT + 12.0)
	var k: float = clampf(flash / 0.09, 0.0, 1.0)
	canvas.draw_circle(at, 5.5 + 9.0 * (1.0 - k), Color(1.0, 0.92, 0.64, k * 0.58), true, -1, true)
	canvas.draw_circle(at, 2.8 + 4.2 * (1.0 - k), Color(1.0, 0.99, 0.90, k * 0.88), true, -1, true)
	for i in range(4):
		var angle := direction.angle() + (float(i) - 1.5) * 0.32
		var reach := 8.5 + 7.0 * (1.0 - k) + float(i % 2) * 3.0
		canvas.draw_line(at, at + Vector2.from_angle(angle) * reach,
			Color(1.0, 0.95, 0.74, k * 0.58), 1.6, true)

# ---------------------------------------------------------------- fx layer (ambient motes, particles, status, banners, pause)

func draw_fx_layer() -> void:
	if activity.is_empty():
		return
	draw_ambient_motes(fx_layer)
	draw_particles(fx_layer)
	for effect in effects:
		if effect.life > 0.0 and effect.kind != "fly":
			draw_effect(fx_layer, effect)
	draw_status(fx_layer)
	draw_banner(fx_layer)
	if bool(activity.get("paused", false)) and not bool(activity.get("ended", false)) and not bool(activity.get("level_done", false)):
		draw_pause(fx_layer)

func draw_ambient_motes(canvas: CanvasItem) -> void:
	if reduced:
		return
	var is_night := biome_key() == "dusk"
	for m in motes:
		var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(clock * 2.6 + float(m.phase)))
		var pos := Vector2(float(m.x), float(m.y))
		var r: float = float(m.r) * (1.15 if is_night else 0.85)
		if is_night:
			canvas.draw_circle(pos, r * 2.6, Color(1.0, 0.86, 0.42, tw * 0.16), true, -1, true)
			canvas.draw_circle(pos, r, Color(1.0, 0.93, 0.58, tw * 0.68), true, -1, true)
		else:
			canvas.draw_circle(pos, r, Color(0.96, 0.98, 0.82, tw * 0.28), true, -1, true)

func draw_status(canvas: CanvasItem) -> void:
	var m: Dictionary = activity.marble
	var danger: float = clampf(float(m.danger), 0.0, 1.0)
	# Subtle danger pulse vignette inside playfield border
	if danger > 0.74:
		var heat: float = smoothstep(0.74, 1.0, danger)
		var pulse: float = 0.55 + 0.45 * sin(clock * 7.5)
		canvas.draw_rect(FIELD.grow(-2.0), Color(1.0, 0.34, 0.18, heat * pulse * 0.52), false, 4.5)
	if combo_time > 0.0 and combo_value >= 2 and font != null:
		var t: float = 1.0 - combo_time / 0.95
		var alpha: float = 1.0 - smoothstep(0.6, 1.0, t)
		var pop: float = 1.0 + 0.22 * (1.0 - smoothstep(0.0, 0.18, t))
		var text := "COMBO ×%d" % combo_value
		var px := 17 if combo_value < 3 else 22 if combo_value == 3 else 27
		var gold: bool = combo_value >= 3
		canvas.draw_set_transform(Vector2(240, 100), 0.0, Vector2(pop, pop))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if gold:
			canvas.draw_circle(Vector2(0, -px * 0.3), 36.0 + 8.0 * pop, Color(GOLD, alpha * 0.16), true, -1, true)
			canvas.draw_circle(Vector2(0, -px * 0.3), 22.0 + 6.0 * pop, Color(1.0, 0.94, 0.68, alpha * 0.20), true, -1, true)
		canvas.draw_string_outline(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4,
			Color(0.14, 0.08, 0.02, alpha * 0.92))
		canvas.draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			Color(GOLD if not gold else Color("ffe48c"), alpha))
		if combo_value >= 3 and combo_score > 0:
			var sub := "连锁 +%d" % combo_score
			var sub_px := 13
			var sub_w := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px).x
			var sub_y := float(px) + 3.0
			canvas.draw_string_outline(font, Vector2(-sub_w * 0.5, sub_y), sub,
				HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, 4, Color(0.16, 0.10, 0.03, alpha * 0.85))
			canvas.draw_string(font, Vector2(-sub_w * 0.5, sub_y), sub,
				HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, Color("ffe8ae", alpha))
		canvas.draw_set_transform(Vector2.ZERO)
	draw_freeze(canvas)

func draw_freeze(canvas: CanvasItem) -> void:
	var freeze: float = float(activity.marble.freeze)
	if freeze <= 0.0:
		return
	var alpha: float = clampf(freeze / 0.5, 0.0, 1.0)
	canvas.draw_rect(FIELD, Color(0.56, 0.88, 1.0, alpha * 0.11))
	canvas.draw_rect(FIELD.grow(-2.0), Color(0.76, 0.95, 1.0, alpha * 0.62), false, 3.2)
	# Crisp crystalline frost star accents at playfield corners
	var corners := [
		Vector2(FIELD.position.x + 14.0, FIELD.position.y + 14.0),
		Vector2(FIELD.end.x - 14.0, FIELD.position.y + 14.0),
		Vector2(FIELD.position.x + 14.0, FIELD.end.y - 14.0),
		Vector2(FIELD.end.x - 14.0, FIELD.end.y - 14.0),
	]
	for c_pt: Vector2 in corners:
		for k in range(3):
			var a := float(k) * PI / 3.0 + clock * 0.4
			var dir := Vector2.from_angle(a)
			canvas.draw_line(c_pt - dir * 7.5, c_pt + dir * 7.5, Color(0.84, 0.97, 1.0, alpha * 0.72), 1.6, true)

func draw_banner(canvas: CanvasItem) -> void:
	if banner_time <= 0.0 or banner.is_empty() or font == null:
		return
	var alpha: float = clampf(banner_time / 0.22, 0.0, 1.0)
	var px := 18
	var bg_col := Color(0.11, 0.16, 0.13, 0.88 * alpha)
	var rim_col := Color(GOLD_DIM, 0.92 * alpha)
	match banner_kind:
		"clear":
			bg_col = Color(0.16, 0.22, 0.14, 0.90 * alpha)
			rim_col = Color(GOLD, 0.96 * alpha)
		"warn":
			bg_col = Color(0.28, 0.11, 0.09, 0.90 * alpha)
			rim_col = Color("ef6c48", 0.95 * alpha)
		"freeze":
			bg_col = Color(0.10, 0.20, 0.26, 0.90 * alpha)
			rim_col = Color("86e2ff", 0.95 * alpha)
		"retro":
			bg_col = Color(0.18, 0.12, 0.26, 0.90 * alpha)
			rim_col = Color("c59cff", 0.95 * alpha)
	var width := font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var hint := str(Rules.level_config(activity).get("hint", "")) if banner_kind == "level" else ""
	var hint_w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if not hint.is_empty() else 0.0
	var box_w := maxf(220.0, maxf(width, hint_w) + 56.0)
	var box_h := 50.0 if not hint.is_empty() else 38.0
	var rect := Rect2(240.0 - box_w * 0.5, 92.0, box_w, box_h)
	panel(canvas, rect, bg_col, rim_col, 12, 3)
	# Subtle corner diamond studs on banner
	for sx: float in [rect.position.x + 12.0, rect.end.x - 12.0]:
		var cy := rect.position.y + rect.size.y * 0.5
		canvas.draw_circle(Vector2(sx, cy), 2.8, rim_col, true, -1, true)
	var at := Vector2(240.0 - width * 0.5, rect.position.y + (24.0 if not hint.is_empty() else 25.0))
	canvas.draw_string_outline(font, at, banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0.06, 0.09, 0.07, alpha * 0.9))
	canvas.draw_string(font, at, banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("fff7df", alpha))
	if not hint.is_empty():
		var hint_at := Vector2(240.0 - hint_w * 0.5, rect.position.y + 42.0)
		canvas.draw_string(font, hint_at, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c8d4b4", alpha))

func draw_pause(canvas: CanvasItem) -> void:
	canvas.draw_rect(FIELD, Color(0.06, 0.09, 0.07, 0.52))
	var card := Rect2(120, 152, 240, 92)
	panel(canvas, card, Color("1d2621"), GOLD_DIM, 12, 4)
	if font == null:
		return
	var title := "暂停"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	canvas.draw_string(font, Vector2(240.0 - tw * 0.5, 184.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	var sub := "按 P 或点击暂停键继续"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	canvas.draw_string(font, Vector2(240.0 - sw * 0.5, 207.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
	var info := "第 %d 关 · 第 %d/%d 波" % [int(activity.get("level", 1)), clampi(int(activity.get("stage", 1)), 1, wave_count()), wave_count()]
	var iw := font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	canvas.draw_string(font, Vector2(240.0 - iw * 0.5, 228.0), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)

# ---------------------------------------------------------------- Scheme A Obsidian-Jade stone cabinet & museum HUD

static func _oct_points(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.45)
	return PackedVector2Array([
		Vector2(rect.position.x + c, rect.position.y),
		Vector2(rect.end.x - c, rect.position.y),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.5),
		Vector2(rect.end.x - c, rect.end.y),
		Vector2(rect.position.x + c, rect.end.y),
		Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5),
	])

static func _pill_points(rect: Rect2, radius: float, segs: int = 8) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5 - 0.05)
	if r <= 0.1:
		return PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		])
	var pts := PackedVector2Array()
	var centers := [
		rect.position + Vector2(r, r),
		Vector2(rect.end.x - r, rect.position.y + r),
		rect.end - Vector2(r, r),
		Vector2(rect.position.x + r, rect.end.y - r),
	]
	for k in 4:
		for i in range(segs + 1):
			var a := PI + (float(k) + float(i) / float(segs)) * PI * 0.5
			var pt: Vector2 = centers[k] + Vector2.from_angle(a) * r
			if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(pt) > 0.0025:
				pts.append(pt)
	if pts.size() > 2 and pts[pts.size() - 1].distance_squared_to(pts[0]) <= 0.0025:
		pts.remove_at(pts.size() - 1)
	return pts

static func _draw_pill_fill(canvas: CanvasItem, rect: Rect2, radius: float, top_col: Color, bot_col: Color) -> void:
	var pts := _pill_points(rect, radius)
	var cols := PackedColorArray()
	var h := maxf(1.0, rect.size.y)
	for pt in pts:
		cols.append(top_col.lerp(bot_col, clampf((pt.y - rect.position.y) / h, 0.0, 1.0)))
	canvas.draw_polygon(pts, cols)

static func _draw_pill_stroke(canvas: CanvasItem, rect: Rect2, radius: float, col: Color, width: float = 1.1) -> void:
	var pts := _pill_points(rect, radius)
	pts.append(pts[0])
	canvas.draw_polyline(pts, col, width, true)

func draw_frame_layer() -> void:
	# Scheme A hand-chiseled obsidian-moss stone cabinet & Art-Nouveau antique-gold filigree
	frame_layer.draw_texture_rect(TEX_CABINET, Rect2(Vector2.ZERO, Vector2(480, 400)), false)

	# Top-left engraved antique-gold title diamond stud
	var dia_c := Vector2(23.5, 17.5)
	var dia_pts := PackedVector2Array([
		dia_c + Vector2(0, -3.3), dia_c + Vector2(3.3, 0),
		dia_c + Vector2(0, 3.3), dia_c + Vector2(-3.3, 0),
	])
	frame_layer.draw_circle(dia_c, 5.2, Color(0.84, 0.72, 0.45, 0.24), true, -1, true)
	frame_layer.draw_colored_polygon(dia_pts, Color("d6b974"))

	# Top-right flush Watch-Crown system control capsule behind ArcadeToolbar (x=366..467, y=13..39)
	var crown_rect := Rect2(366.0, 13.0, 101.0, 26.0)
	_draw_pill_fill(frame_layer, crown_rect, 13.0, Color(0.06, 0.10, 0.08, 0.90), Color(0.04, 0.07, 0.05, 0.96))
	_draw_pill_stroke(frame_layer, crown_rect, 13.0, Color(0.83, 0.72, 0.46, 0.44), 1.05)
	for i in range(1, 4):
		var dx := 367.0 + float(i) * 25.0 - 0.5
		frame_layer.draw_line(Vector2(dx, 17.0), Vector2(dx, 35.0), Color(0.83, 0.72, 0.46, 0.24), 1.0, true)

	# Bottom-left unified Black-Jade Dual Control Relic Dock behind MarbleSwap & Fire (x=15..183, y=349..385)
	var dock_rect := Rect2(15.0, 349.0, 168.0, 36.0)
	_draw_pill_fill(frame_layer, dock_rect, 18.0, Color(0.04, 0.07, 0.05, 0.86), Color(0.03, 0.05, 0.04, 0.94))
	_draw_pill_stroke(frame_layer, dock_rect, 18.0, Color(0.84, 0.73, 0.47, 0.48), 1.05)

	var orb_mm := hud_orb.multimesh
	if not activity.is_empty():
		var m: Dictionary = activity.get("marble", {})
		var danger: float = clampf(float(m.get("danger", 0.0)), 0.0, 1.0)
		var freeze_t: float = float(m.get("freeze", 0.0))
		var wild_now: bool = bool(m.get("wild_loaded", false))
		var is_danger := danger > 0.74 and not bool(activity.get("ended", false))
		var is_freeze := freeze_t > 0.0
		var lit_count := 4 if (wild_now or combo_value >= 4) else (mini(4, combo_value) if combo_value >= 2 else 0)
		var pulse := 0.72 + 0.28 * sin(clock * (7.2 if is_danger else 4.0)) if not reduced else 0.9

		# 1. Restrained reactive inner stage bezel shimmer
		if is_danger:
			var heat := smoothstep(0.74, 1.0, danger)
			frame_layer.draw_rect(FIELD.grow(1.5), Color(0.94, 0.34, 0.22, heat * pulse * 0.68), false, 2.2)
		elif is_freeze:
			var fa := clampf(freeze_t / 0.5, 0.0, 1.0)
			frame_layer.draw_rect(FIELD.grow(1.5), Color(0.54, 0.90, 1.0, fa * 0.56), false, 2.0)
		elif wild_now or combo_value >= 3:
			frame_layer.draw_rect(FIELD.grow(1.5), Color(GOLD, pulse * 0.56), false, 2.0)

		# 2. 8 Reactive Side-Rail Cabochon Jewel Lamps matching cabinet_v2.png bezel centers (bottom-to-top)
		var ys := [262.5, 217.5, 172.5, 127.5]
		for sx: float in [6.5, 473.5]:
			for idx in range(4):
				var pt := Vector2(sx, ys[idx])
				var lit := is_danger or is_freeze or idx < lit_count
				if lit:
					var glow_col := Color("f2563c") if is_danger else (Color("7ce4ff") if is_freeze else Color("ecc25a"))
					var core_col := Color("ffe2d8") if is_danger else (Color("f0fcff") if is_freeze else Color("fff8d6"))
					frame_layer.draw_circle(pt, 5.4, Color(glow_col, 0.36 * pulse), true, -1, true)
					frame_layer.draw_circle(pt, 2.6, glow_col, true, -1, true)
					frame_layer.draw_circle(pt + Vector2(-0.7, -0.7), 1.0, core_col, true, -1, true)

		# 3. Top-Center Stepped Octagonal Carved-Jade Relic Crest (Rect2(160, 9, 134, 36))
		var total := wave_count()
		var wave := clampi(int(activity.get("stage", 1)), 1, total)
		var done: bool = bool(activity.get("level_done", false))
		var left: int = (m.get("beads", []) as Array).size() + int(m.get("pending", 0))
		var total_b: int = maxi(1, int(m.get("total_wave_beads", maxi(1, left))))
		var clear_ratio: float = 1.0 if done else clampf(1.0 - float(left) / float(total_b), 0.0, 1.0)
		var pct := int(roundf(clear_ratio * 100.0))

		var crest := Rect2(160.0, 9.0, 134.0, 35.0)
		var oct := _oct_points(crest, 10.0)
		var crest_top := Color("4e1812", 0.95) if is_danger else (Color("142c36", 0.95) if is_freeze else Color("1c2c23", 0.95))
		var crest_bot := Color("2c0d0a", 0.98) if is_danger else (Color("0d1c24", 0.98) if is_freeze else Color("0f1914", 0.98))
		var crest_rim := Color("eb6d4e", 0.90) if is_danger else (Color("7be0ff", 0.85) if is_freeze else Color("dabe7c", 0.76))
		var oct_cols := PackedColorArray()
		for pt in oct:
			oct_cols.append(crest_top.lerp(crest_bot, clampf((pt.y - crest.position.y) / crest.size.y, 0.0, 1.0)))
		frame_layer.draw_polygon(oct, oct_cols)
		var oct_line := oct.duplicate()
		oct_line.append(oct[0])
		frame_layer.draw_polyline(oct_line, crest_rim, 1.15, true)

		# Rotated Diamond Wave Gems + "余 X 珠" readout centered cleanly inside the octagonal crest
		var crest_label := "石口危急" if is_danger else ("已通关" if done else ("余 %d 珠" % left))
		var label_w := font.get_string_size(crest_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if font != null else 46.0
		var gems_w := float(total) * 9.0
		var row_w := gems_w + 6.0 + label_w
		var gx0 := crest.position.x + (crest.size.x - row_w) * 0.5 + 3.5
		var gy := crest.position.y + 13.5
		for i in range(total):
			var gc := Vector2(gx0 + float(i) * 9.0, gy)
			var is_done := done or i < wave - 1
			var is_now := not done and i == wave - 1
			var d_r := 3.4 if is_now else 3.0
			var d_pts := PackedVector2Array([
				gc + Vector2(0, -d_r), gc + Vector2(d_r, 0),
				gc + Vector2(0, d_r), gc + Vector2(-d_r, 0),
			])
			if is_now:
				frame_layer.draw_circle(gc, 5.2, Color(GOLD, 0.30 * pulse), true, -1, true)
			var g_fill := Color("48b872") if is_done else (Color("e5b850") if is_now else Color("1c2d24"))
			var g_rim := Color("f7e5ab") if is_now else Color(0.81, 0.72, 0.52, 0.55)
			frame_layer.draw_colored_polygon(d_pts, g_fill)
			var dl := d_pts.duplicate()
			dl.append(d_pts[0])
			frame_layer.draw_polyline(dl, g_rim, 0.9, true)
		if font != null:
			var tx := gx0 + gems_w + 2.5
			var txt_col := Color("ffb094") if is_danger else Color("f2e2b6")
			frame_layer.draw_string(font, Vector2(tx, crest.position.y + 18.0), crest_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, txt_col)

		# Hairline Molten-Gold Progress Filament inside the bottom of the octagonal crest
		var fil_rect := Rect2(crest.position.x + 19.0, crest.position.y + 26.5, 96.0, 2.6)
		frame_layer.draw_rect(fil_rect, Color(0.85, 0.75, 0.49, 0.18))
		var fil_w := maxf(3.0, fil_rect.size.x * clear_ratio)
		var fil_col := Color("f06244") if is_danger else (Color("82e4ff") if is_freeze else Color("dfbf74"))
		frame_layer.draw_rect(Rect2(fil_rect.position, Vector2(fil_w, fil_rect.size.y)), fil_col)

		# 4. Bottom Center-Right Engraved Stone Molten-Gold Progress Channel (x=193..442, y=351..384)
		if font != null:
			var whisper := hud_whisper
			var w_loud := hud_whisper_loud or is_danger
			if is_danger and not hud_whisper_loud:
				whisper = "优先击破前排或使用冰封珠"
			elif combo_value >= 2 and combo_time > 0.0 and not hud_whisper_loud:
				whisper = "✦ 连锁 ×%d · 金光共振" % combo_value
			var w_col := Color("ffa688") if (is_danger or hud_whisper_loud) else (Color("f0d484") if (combo_value >= 2 and combo_time > 0.0) else Color("a8b8a2"))
			var pct_str := "%d%%" % pct
			var pct_w := font.get_string_size(pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			frame_layer.draw_string(font, Vector2(442.0 - pct_w, 366.0), pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("d6be82"))
			var max_w := 442.0 - pct_w - 193.0 - 8.0
			frame_layer.draw_string(font, Vector2(193.0, 366.0), whisper, HORIZONTAL_ALIGNMENT_LEFT, max_w, 11, w_col)

		var ch_rect := Rect2(193.0, 374.0, 249.0, 4.4)
		_draw_pill_fill(frame_layer, ch_rect, 2.2, Color(0.03, 0.05, 0.04, 0.90), Color(0.05, 0.08, 0.06, 0.92))
		_draw_pill_stroke(frame_layer, ch_rect, 2.2, Color(0.84, 0.73, 0.47, 0.30), 0.85)
		var fill_w := clampf(ch_rect.size.x * clear_ratio, 6.0, ch_rect.size.x)
		var ch_fill := Rect2(ch_rect.position, Vector2(fill_w, ch_rect.size.y))
		var bar_l := Color("d6452c") if is_danger else (Color("3ea6d8") if is_freeze else Color("9f803c"))
		var bar_r := Color("ff8e6b") if is_danger else (Color("b2f2ff") if is_freeze else Color("f2dc96"))
		_draw_pill_fill(frame_layer, ch_fill, 2.2, bar_r, bar_l)
		var tip_pt := Vector2(ch_fill.end.x, ch_rect.position.y + ch_rect.size.y * 0.5)
		var tip_glow := Color("ff5c3c") if is_danger else (Color("86e4ff") if is_freeze else Color("e8c468"))
		var tip_core := Color("ffb49c") if is_danger else (Color("e8fbff") if is_freeze else Color("fff4c8"))
		frame_layer.draw_circle(tip_pt, 6.4, Color(tip_glow, 0.38 * pulse), true, -1, true)
		frame_layer.draw_circle(tip_pt, 3.1, tip_core, true, -1, true)

		# 5. Live 3D GPU-rendered Next Orb nestled inside the left circular socket of MarbleSwap!
		var show_orb := not bool(activity.get("ended", false)) and not done
		if show_orb and orb_mm != null:
			var next_col := int(activity.get("next", 0))
			var spin_k := 1.0 - clampf(swap_time / SWAP_TIME, 0.0, 1.0)
			var spin_roll := (spin_k * TAU) if swap_time > 0.0 else 0.0
			var swell := (1.0 - 0.14 * sin(PI * spin_k)) if swap_time > 0.0 else 1.0
			_set_orb(orb_mm, 0, Vector2(32.5, 367.0), 21.0 * swell, next_col, spin_roll, 0.0, 0, 1.0, false)
			orb_mm.visible_instance_count = 1
		elif orb_mm != null:
			orb_mm.visible_instance_count = 0
	elif orb_mm != null:
		orb_mm.visible_instance_count = 0

	draw_coins(frame_layer)
	for effect in effects:
		if effect.life > 0.0 and effect.kind == "fly":
			draw_effect(frame_layer, effect)

# ---------------------------------------------------------------- effects & events

func take_effect(kind: String, at: Vector2, color: int, life: float, value: int = 0) -> Dictionary:
	var effect := effects[effect_index]
	effect_index = (effect_index + 1) % effects.size()
	effect.kind = kind
	effect.at = at
	effect.color = color
	effect.life = life
	effect.age = 0.0
	effect.delay = 0.0
	effect.value = value
	effect.tier = 0
	effect.text = ""
	effect.from = at
	effect.size = 0.0
	return effect

func spawn_particles(at: Vector2, color: Color, count: int, kind: int, spread: float = 1.0,
		delay: float = 0.0) -> void:
	var amount := mini(3, count) if reduced else count
	for i in range(amount):
		var particle := particles[particle_index % PARTICLES]
		particle_index = (particle_index + 1) % PARTICLES
		var angle := TAU * float(i) / float(maxi(1, amount)) + at.x * 0.05
		particle.kind = kind
		particle.at = at
		particle.velocity = Vector2.from_angle(angle) * (78.0 + float(i % 5) * 42.0) * spread + Vector2(0, -26)
		particle.age = 0.0
		particle.delay = delay
		particle.life = 0.24 + float(i % 4) * 0.07 + delay
		particle.tint = color
		particle.size = 2.6 + float(i % 3) * 1.1
		particle.spin = (float(i % 2) * 2.0 - 1.0) * 7.0

func burst(at: Vector2, color: int, tier: int, gold: bool = false, delay: float = 0.0) -> void:
	var shade := tint(color) if not gold else GOLD
	spawn_particles(at, shade, 8 + tier * 3, 0, 1.7, delay)
	spawn_particles(at, shade.lightened(0.55), 4 + tier * 2, 1, 1.8, delay)
	var pop := take_effect("pop_fx", at, color, 0.22 + delay, tier)
	pop.delay = delay
	pop.tier = tier

func ghost(at: Vector2, color: int, special: int, delay: float = 0.0) -> void:
	ghosts.append({"at": at, "color": color, "special": special, "age": 0.0,
		"life": 0.10, "delay": delay})

func receive(event: Dictionary) -> void:
	var at := Vector2(event.x, event.y)
	match event.kind:
		"shoot":
			recoil_age = 0.0
			flash = 0.09
			load_age = 0.0
			shot_age = 0.0
			spawn_particles(at, tint(int(event.color)).lightened(0.45), 4, 1, 0.65)
			audio("shoot", 0)
		"swap":
			swap_time = SWAP_TIME
			audio("swap", 0)
		"attach":
			var index: int = int(event.value)
			var beads: Array = activity.marble.beads
			if index >= 0 and index < beads.size():
				var id := int(beads[index].id)
				inserts[id] = at
				if shot_at.is_finite() and shot_at.distance_to(at) < 44.0:
					inserts[id] = shot_at
				ins_time[id] = 0.0
			var ring := take_effect("ring", at, int(event.color), 0.22, 1)
			ring.tier = 1
			ring.size = 1.0
			spawn_particles(at, tint(int(event.color)).lightened(0.38), 3, 1, 0.7)
			shake = maxf(shake, 0.05)
			audio("attach", index)
		"pop":
			var count: int = int(event.value)
			pop_total += count
			happy_time = maxf(happy_time, 0.75)
			var tier: int = 1 if count < 5 else 2 if count < 8 else 3
			var balls: Array = event.balls
			for i in range(balls.size()):
				var ball: Dictionary = balls[i]
				var point := Vector2(ball.x, ball.y)
				var stagger := minf(0.06, float(i) * 0.012) if not reduced else 0.0
				ghost(point, int(ball.color), int(ball.get("special", 0)), stagger)
				burst(point, int(ball.color), tier, false, stagger + 0.075)
			var center := take_effect("ring", at, int(event.color), 0.26 + tier * 0.04, tier)
			center.tier = tier
			shake = maxf(shake, 0.10 + 0.05 * tier)
			audio("pop", count)
		"mag_pull":
			audio("mag_pull", int(event.value))
		"gap_shot":
			banner = "穿隙狙击！+%d" % int(event.value)
			banner_kind = "clear"
			banner_time = 0.95
			happy_time = maxf(happy_time, 1.0)
			spawn_particles(at, GOLD, 12, 2, 1.4)
			audio("gap_shot", int(event.value))
		"berry_spawn":
			spawn_particles(at, GOLD, 6, 2, 0.8)
		"berry_hit":
			happy_time = maxf(happy_time, 0.9)
			spawn_particles(at, GOLD, 14, 2, 1.5)
			var bring := take_effect("ring", at, 3, 0.34, 2)
			bring.tier = 2
			audio("berry_hit", int(event.value))
		"rainbow_ready":
			banner = "晨露彩虹珠就绪！"
			banner_kind = "clear"
			banner_time = 1.05
			happy_time = maxf(happy_time, 1.1)
			spawn_particles(at, Color("ffdf82"), 14, 2, 1.3)
			audio("rainbow_ready", 0)
		"chain":
			combo_value = int(event.value)
			combo_time = 0.95
			combo_score = int(activity.get("combo_score", 0))
			happy_time = maxf(happy_time, 1.1)
			var wave := take_effect("wave", at, combo_value, 0.30, combo_value)
			wave.tier = mini(4, combo_value)
			shake = maxf(shake, 0.10 + 0.08 * float(mini(4, combo_value)))
			if combo_value >= 3:
				var ring := take_effect("ring", at, 3, 0.46, combo_value)
				ring.tier = 4
				ring.delay = 0.04
			if combo_value >= 4:
				for i in range(3):
					spawn_particles(at + Vector2.from_angle(float(i) * 2.1) * 12.0, GOLD, 5, 2, 1.5)
				var hot := take_effect("ring", at, 3, 0.5, combo_value)
				hot.tier = 5
			audio("chain", combo_value)
			if combo_value >= 4:
				audio("grand", combo_value)
		"merge":
			var contact := take_effect("ring", at, int(event.color), 0.24, int(event.value))
			contact.tier = 2 if int(event.value) >= 2 else 1
			contact.size = 0.9 if int(event.value) >= 2 else 0.6
			squeezes.append({"at": at, "age": 0.0, "life": 0.16})
			spawn_particles(at, Color("ffe7a8") if int(event.value) >= 2 else Color("efe3c4"), 6 if int(event.value) >= 2 else 2, 1, 0.9)
			if int(event.value) >= 2:
				shake = maxf(shake, 0.12)
			audio("merge", int(event.value))
		"bomb":
			var blast := take_effect("blast_fx", at, 0, 0.32, 4)
			blast.tier = 4
			spawn_particles(at, Color("ffd27a"), 18, 2, 1.65)
			shake = maxf(shake, 0.34)
			audio("bomb", 0)
		"freeze":
			frost_age = 0.0
			banner = "冰封 · 珠链暂停"
			banner_kind = "freeze"
			banner_time = 1.2
			audio("freeze", 0)
		"retro":
			banner = "回溯 · 珠链倒退"
			banner_kind = "retro"
			banner_time = 1.2
			audio("retro", 0)
		"warn":
			banner = "危险 · 珠链接近石口"
			banner_kind = "warn"
			banner_time = 1.4
			danger_pulse = 1.2
			audio("warn", 0)
		"level":
			var cfg := Rules.level_config(activity)
			banner = "第 %d 关 · %s" % [int(event.value), str(cfg.get("name", ""))]
			banner_kind = "level"
			banner_time = 1.6
			audio("stage", 0)
		"level_clear":
			banner = "第 %d 关通关！" % int(event.value)
			banner_kind = "clear"
			banner_time = 1.2
			happy_time = 1.6
			stream_t = 0.0
			shake = maxf(shake, 0.24)
			audio("clear", 0)
		"clear":
			banner = "第 %d 波清空！" % int(event.value)
			banner_kind = "clear"
			banner_time = 1.15
			happy_time = 1.3
			stream_t = 0.0
			shake = maxf(shake, 0.20)
			for i in range(4):
				var ring := take_effect("ring", at, i % 2, 0.5 + i * 0.08, 3)
				ring.tier = 3
				ring.delay = i * 0.05
			audio("clear", 0)
		"stage":
			banner = "第 %d 波" % int(event.value)
			banner_kind = "stage"
			banner_time = 1.0
			audio("stage", 0)
		"finish":
			banner = ""
			banner_kind = ""
			banner_time = 0.0
			audio("finish", 0)
		"miss":
			spawn_particles(at, Color("c4d0b6"), 3, 1, 0.5)
			audio("miss", 0)
		"hurt":
			shake = maxf(shake, 0.5)
			danger_pulse = 1.4
			audio("hurt", 0)
		"score":
			var pts := int(event.value)
			if pts > 0:
				var spot := Vector2(clampf(at.x, 44, 436), clampf(at.y - 20.0, 88, 306))
				var score_fx := take_effect("text", spot, int(event.color), 0.72, pts)
				score_fx.text = "%+d" % pts
				score_fx.tier = 1 if pts >= 60 else 0

func audio(cue: String, amount: int) -> void:
	if audio_ref != null:
		audio_ref.cue(cue, amount)

func spawn_fly(amount: int) -> void:
	var effect := take_effect("fly", Vector2(240, 128), 0, 1.05, amount)
	effect.text = "+%d" % amount
	effect.tier = 3
	effect.from = Vector2(240, 128)

func draw_effect(canvas: CanvasItem, effect: Dictionary) -> void:
	var elapsed: float = effect.age - effect.delay
	if effect.age < effect.delay:
		return
	var t: float = clampf(elapsed / maxf(0.01, effect.life - effect.delay), 0.0, 1.0)
	var at: Vector2 = effect.at
	var shade := tint(effect.color)
	match effect.kind:
		"pop_fx":
			var r := 10.0 + ease(t, 0.3) * 16.0
			var a := (1.0 - t)
			canvas.draw_circle(at, r * 0.65, Color(shade.lightened(0.55), a * 0.32), true, -1, true)
			canvas.draw_arc(at, r, 0.0, TAU, 22, Color(shade.lightened(0.45), a * 0.85), 2.2 * a + 0.6, true)
			for k in range(6):
				var ang := float(k) * TAU / 6.0 + t * 0.4
				var d := Vector2.from_angle(ang)
				canvas.draw_line(at + d * (r * 0.65), at + d * (r * 1.18), Color(1.0, 0.96, 0.82, a * 0.78), 1.5, true)
		"blast_fx":
			var r := 16.0 + ease(t, 0.25) * 64.0
			var a := 1.0 - t
			canvas.draw_circle(at, r * 0.75, Color(1.0, 0.76, 0.28, a * 0.34), true, -1, true)
			canvas.draw_circle(at, r * 0.42, Color(1.0, 0.95, 0.72, a * 0.52), true, -1, true)
			canvas.draw_arc(at, r, 0.0, TAU, 32, Color(1.0, 0.84, 0.38, a * 0.92), 3.4 * a + 0.8, true)
			canvas.draw_arc(at, r * 0.68, 0.0, TAU, 26, Color(1.0, 0.52, 0.22, a * 0.72), 2.2 * a, true)
		"ring":
			var radius: float = (8.0 + ease(t, 0.35) * (18.0 + 8.0 * float(effect.tier))) * (0.7 + 0.3 * float(effect.size))
			canvas.draw_arc(at, radius, 0.0, TAU, 26, Color(shade.lightened(0.25), (1.0 - t) * 0.85), 2.4 - 1.2 * t, true)
		"wave":
			var radius: float = 12.0 + ease(t, 0.3) * (54.0 + 10.0 * float(effect.tier))
			canvas.draw_circle(at, radius, Color(shade, (1.0 - t) * 0.16), true, -1, true)
			canvas.draw_arc(at, radius, 0.0, TAU, 30, Color(shade.lightened(0.45), (1.0 - t) * 0.62), 2.0, true)
			if effect.tier >= 3:
				canvas.draw_arc(at, radius * 0.62, 0.0, TAU, 26, Color(GOLD, (1.0 - t) * 0.58), 1.7, true)
		"fly":
			if font == null:
				return
			var fly_alpha: float = 1.0 - smoothstep(0.78, 1.0, t)
			if fly_alpha <= 0.01:
				return
			var fly_from: Vector2 = effect.from
			var fly_to := TARGET + Vector2(0, 6)
			var fly_control := Vector2(fly_from.x, minf(fly_from.y, fly_to.y) - 46.0)
			var fly_at: Vector2 = fly_from.lerp(fly_control, t).lerp(fly_control.lerp(fly_to, t), t)
			var fly_px := 16
			var fly_text: String = effect.text
			var fly_width := font.get_string_size(fly_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px).x
			canvas.draw_string_outline(font, fly_at - Vector2(fly_width * 0.5, 0), fly_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px, 4, Color(0.14, 0.09, 0.03, fly_alpha * 0.88))
			canvas.draw_string(font, fly_at - Vector2(fly_width * 0.5, 0), fly_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px, Color(1.0, 0.88, 0.54, fly_alpha))
		"text":
			if font == null:
				return
			var alpha: float = 1.0 - smoothstep(0.5, 1.0, t)
			if alpha <= 0.01:
				return
			var pos := at - Vector2(0, t * 26.0)
			var px := 13 if effect.tier == 0 else 16
			var colour: Color = Color("fff6db") if effect.tier == 0 else Color("ffe078")
			var width := font.get_string_size(effect.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			canvas.draw_string_outline(font, pos - Vector2(width * 0.5, 0), effect.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0.08, 0.11, 0.09, alpha * 0.92))
			canvas.draw_string(font, pos - Vector2(width * 0.5, 0), effect.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(colour, alpha))

func draw_particles(canvas: CanvasItem) -> void:
	for particle in particles:
		if particle.life <= 0.0:
			continue
		var t: float = particle.age - particle.delay
		if t < 0.0:
			continue
		var span: float = maxf(0.01, particle.life - particle.delay)
		var k: float = clampf(t / span, 0.0, 1.0)
		var at: Vector2 = particle.at if reduced else particle.at + particle.velocity * t + Vector2(0, 260.0 * t * t)
		if not FIELD.grow(10.0).has_point(at):
			continue
		var alpha: float = 1.0 - k * k
		var shade := Color(particle.tint, alpha)
		match particle.kind:
			0:
				var radius: float = particle.size * (1.0 - k * 0.3)
				var angle: float = particle.spin * t + particle.velocity.angle()
				var side := Vector2.from_angle(angle + 1.1) * radius
				var tip := at + Vector2.from_angle(angle) * radius * 1.9
				canvas.draw_colored_polygon(PackedVector2Array([tip, at + side, at - side]), Color(particle.tint.darkened(0.05), alpha))
				canvas.draw_colored_polygon(PackedVector2Array([at.lerp(tip, 0.5), at + side * 0.45, at - side * 0.45]),
					Color(particle.tint.lightened(0.55), alpha * 0.8))
			1:
				var tail: Vector2 = particle.velocity * 0.02
				canvas.draw_line(at, at - tail, shade, maxf(1.0, particle.size * 0.8), true)
				canvas.draw_circle(at, maxf(0.7, particle.size * 0.5), Color(particle.tint.lightened(0.6), alpha), true, -1, true)
			_:
				var r: float = particle.size * (1.2 - k * 0.5)
				for i in range(2):
					var axis := Vector2.from_angle(float(i) * PI * 0.5)
					canvas.draw_line(at - axis * r * 2.0, at + axis * r * 2.0, shade, 1.3, true)
				canvas.draw_circle(at, maxf(0.8, r * 0.5), Color(1, 0.98, 0.9, alpha), true, -1, true)

func draw_coins(canvas: CanvasItem) -> void:
	for coin in coins:
		if coin.life <= 0.0:
			continue
		var t: float = coin.age - coin.delay
		if t < 0.0:
			continue
		var k: float = clampf(t / maxf(0.01, coin.life - coin.delay), 0.0, 1.0)
		var eased := ease(k, 0.55)
		var control := Vector2((float(coin.from.x) + TARGET.x) * 0.5, minf(float(coin.from.y), TARGET.y) - 52.0)
		var from: Vector2 = coin.from
		var at: Vector2 = from.lerp(control, eased).lerp(control.lerp(TARGET, eased), eased)
		draw_coin(canvas, at, 7.0 - 1.5 * k, 1.0 - smoothstep(0.85, 1.0, k))

func draw_coin(canvas: CanvasItem, at: Vector2, radius: float, alpha: float) -> void:
	canvas.draw_circle(at + Vector2(0, radius * 0.14), radius, Color(0.55, 0.34, 0.10, alpha), true, -1, true)
	canvas.draw_circle(at, radius * 0.94, Color(0.86, 0.65, 0.24, alpha), true, -1, true)
	canvas.draw_circle(at - Vector2(0, radius * 0.1), radius * 0.78, Color(GOLD, alpha), true, -1, true)
	canvas.draw_arc(at - Vector2(0, radius * 0.12), radius * 0.56, PI * 1.0, PI * 1.9, 10, Color(1.0, 0.95, 0.72, alpha * 0.9), maxf(1.0, radius * 0.16), true)

# ---------------------------------------------------------------- level result popup

func _sync_result_panel(a: Dictionary, show_result: bool, done: bool) -> void:
	if result_panel != null and is_instance_valid(result_panel):
		result_panel.visible = show_result
	if not show_result or app_ref == null:
		result_key = ""
		return
	var key := "%d/%s/%d" % [int(a.get("id", 0)), done, int(a.get("level", 1))]
	if key == result_key:
		return
	result_key = key
	if is_instance_valid(result_panel):
		result_panel.queue_free()
	result_panel = ResultPanel.new()
	result_panel.name = "MarbleResultPopup"
	add_child(result_panel)
	for node in result_buttons:
		if is_instance_valid(node):
			move_child(result_panel, node.get_index())
			break
	if app_ref != null and app_ref.has_method("dismiss_resource_floats"):
		app_ref.dismiss_resource_floats()
	result_panel.setup(app_ref, popup_payload(a, done))

func popup_payload(a: Dictionary, done: bool) -> Dictionary:
	var level := int(a.get("level", 1))
	var quote_now := int(round(shown_coin))
	return {
		"kind": "play_marble",
		"mode": "popup",
		"rect": Rect2(56, 58, 368, 258),
		"title": "第 %d 关" % level,
		"status": "珠链已清空" if done else "珠链到达石口",
		"chip": {"label": "通关", "tone": "clear"} if done else {"label": "失守", "tone": "failed"},
		"coins": maxi(0, quote_now),
		"coins_paid": false,
		"coin_from": 0,
		"balance": -1,
		"coin_note": "离开小游戏时结算 · 尚未入账",
		"stats": [["总得分", "%d 分" % int(a.get("score", 0))],
			["最高连击", "×%d" % int(a.get("best_combo", 0))],
			["消除珠子", "%d 颗" % pop_total]],
	}

# ---------------------------------------------------------------- frame loop

func frame(a: Dictionary, dt: float, quiet_motion: bool, reward: int, audio: Node) -> void:
	activity = a
	reduced = quiet_motion
	audio_ref = audio
	var step: float = 0.0 if a.paused else dt
	clock += step
	var d_now: float = clampf(float(a.marble.get("danger", 0.0)), 0.0, 1.0) if a.has("marble") else 0.0
	if orb_material != null:
		orb_material.set_shader_parameter("u_time", clock)
	if track_material != null:
		track_material.set_shader_parameter("u_time", clock)
		track_material.set_shader_parameter("u_danger", maxf(d_now, clampf(danger_pulse / 1.4, 0.0, 1.0)))
		track_material.set_shader_parameter("u_reduced", 1.0 if reduced else 0.0)

	var level_now := int(a.get("level", 1))
	if level_now != level_seen:
		if level_seen >= 0:
			vis.clear()
			inserts.clear()
			ins_time.clear()
			chain_count = 0
			shot_at = Vector2.INF
		level_seen = level_now
		frame_hud_key = ""
		sync_track_line()
		backdrop.queue_redraw()
		live.queue_redraw()
		portal_hood_layer.queue_redraw()
		frame_layer.queue_redraw()

	var done: bool = bool(a.get("level_done", false))
	var failed: bool = bool(a.ended) and not bool(a.get("won", false))
	var done_ready: bool = done and float(a.get("level_done_for", 0.0)) <= 0.0
	var fail_ready: bool = failed and float(a.get("end_for", 0.0)) <= 0.0
	var show_result := not a.is_empty() and (done_ready or fail_ready)
	next_button.visible = show_result and done
	retry_button.visible = show_result and failed
	exit_button.visible = show_result
	_sync_result_panel(a, show_result, done)

	if stream_t >= 0.0:
		stream_t += step * 1.45
		if stream_t >= 1.0:
			stream_t = -1.0

	var d_ratio: float = float(a.marble.get("danger", 0.0)) if a.has("marble") else 0.0
	if d_ratio >= 0.82 and not a.paused and not a.ended and not done:
		heartbeat_cd -= step
		if heartbeat_cd <= 0.0:
			heartbeat_cd = lerpf(0.75, 0.42, clampf((d_ratio - 0.82) / 0.18, 0.0, 1.0))
			audio("heartbeat", int((d_ratio - 0.82) * 50.0))
	else:
		heartbeat_cd = 0.0

	if not a.paused:
		for event in a.events:
			if event.seq > seen:
				seen = event.seq
				receive(event)

	for effect in effects:
		if effect.life <= 0.0:
			continue
		effect.age += step
		if effect.age >= effect.life:
			effect.life = 0.0
	for particle in particles:
		if particle.life > 0.0:
			particle.age += step
			if particle.age >= particle.life:
				particle.life = 0.0
	for coin in coins:
		if coin.life > 0.0:
			coin.age += step
			if coin.age >= coin.life:
				coin.life = 0.0
	if not reduced and step > 0.0:
		for m in motes:
			m.x = float(m.x) + float(m.vx) * step
			m.y = float(m.y) + float(m.vy) * step
			if float(m.y) < FIELD.position.y:
				m.y = FIELD.end.y
			if float(m.x) < FIELD.position.x:
				m.x = FIELD.end.x
			elif float(m.x) > FIELD.end.x:
				m.x = FIELD.position.x

	recoil_age += step
	flash = maxf(0.0, flash - step)
	swap_time = maxf(0.0, swap_time - step)
	happy_time = maxf(0.0, happy_time - step)
	blink_cd -= step
	if blink_cd < -0.14:
		blink_cd = 2.6 + fmod(clock * 1.73, 2.4)
	var was_loading := load_age
	load_age = minf(1.0, load_age + step / RELOAD_TIME)
	if was_loading < 1.0 and load_age >= 1.0 and not a.ended:
		audio("load", 0)
	shake = maxf(0.0, shake - step)
	danger_pulse = maxf(0.0, danger_pulse - step)
	banner_time = maxf(0.0, banner_time - step)
	if float(a.marble.get("freeze", 0.0)) > 0.0:
		frost_age += step
	else:
		frost_age = 0.0
	var combo_before := combo_time
	combo_time = maxf(0.0, combo_time - step)
	if combo_before > 0.0 and combo_time <= 0.0 and int(a.get("combo_score", 0)) > 0 and not reduced:
		spawn_fly(int(a.get("combo_score", 0)))
	combo_score = int(a.get("combo_score", 0))

	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].age = float(ghosts[i].age) + step
		if float(ghosts[i].age) - float(ghosts[i].delay) >= float(ghosts[i].life):
			ghosts.remove_at(i)
	for i in range(squeezes.size() - 1, -1, -1):
		squeezes[i].age = float(squeezes[i].age) + step
		if float(squeezes[i].age) >= float(squeezes[i].life):
			squeezes.remove_at(i)

	if a.shot.is_empty():
		shot_age = 0.0
	else:
		var shot: Dictionary = a.shot
		shot_at = Vector2(shot.x, shot.y)
		shot_age += step

	var live_beads: Array = a.marble.beads
	if live_beads.size() > chain_count and not reduced and float(a.marble.get("entry", 0.0)) > 0.0:
		var mouth := Track.point_at(track(), 0.0)
		spawn_particles(mouth, Color("b8c9a2"), 2, 1, 0.35)
	chain_count = live_beads.size()

	if reward != quote:
		var gained := reward - quote
		coin_from = quote
		coin_to = reward
		quote = reward
		coin_anim = 0.0
		if gained > 0:
			spend_coins(gained)
	coin_anim = minf(1.0, coin_anim + step / 0.5)
	shown_coin = float(reward) if reduced else lerpf(float(coin_from), float(coin_to), smoothstep(0.25, 1.0, coin_anim))

	var beads: Array = a.marble.beads
	var next: Dictionary = {}
	var chain_speed: float = float(a.marble.get("move_speed", a.marble.speed))
	var rate: float = 26.0 + smoothstep(40.0, 210.0, chain_speed) * 220.0
	if int(a.marble.get("mag_gap", -1)) >= 0 or float(a.marble.get("kb_left", 0.0)) > 0.0 or float(a.marble.get("retro", 0.0)) > 0.0:
		rate = maxf(rate, 54.0)
	var ease_factor: float = 1.0 if reduced else 1.0 - exp(-rate * dt)
	for bead in beads:
		var id := int(bead.id)
		var logical := float(bead.s)
		if inserts.has(id):
			var travel: float = clampf(float(ins_time.get(id, 0.0)) + dt / 0.11, 0.0, 1.0)
			ins_time[id] = travel
			next[id] = logical
			if travel >= 1.0:
				inserts.erase(id)
				ins_time.erase(id)
			continue
		var current: float = float(vis.get(id, logical))
		var eased: float = lerpf(current, logical, ease_factor)
		next[id] = logical if absf(eased - logical) < 0.05 else eased
	vis = next
	if inserts.size() > vis.size():
		for id in inserts.keys():
			if not vis.has(id):
				inserts.erase(id)
				ins_time.erase(id)

	live.queue_redraw()
	bead_layer.queue_redraw()
	portal_hood_layer.queue_redraw()
	rig.queue_redraw()
	front.queue_redraw()
	fx_layer.queue_redraw()

	var left_now := beads.size() + int(a.marble.get("pending", 0))
	var hud_key := "%d/%d/%d/%d/%s/%d/%s/%s/%s/%s" % [int(a.get("stage", 1)), wave_count(), left_now,
		int(a.get("next", 0)), done, combo_value,
		bool(a.marble.get("wild_loaded", false)), float(a.marble.get("freeze", 0.0)) > 0.0,
		hud_whisper, hud_whisper_loud]
	var bezel_anim := d_now > 0.72 or swap_time > 0.0 or bool(a.marble.get("wild_loaded", false)) or combo_value >= 2 or float(a.marble.get("freeze", 0.0)) > 0.0
	var top_fx_alive := bezel_anim or coins.any(func(c): return float(c.life) > 0.0) or effects.any(func(e): return float(e.life) > 0.0 and e.kind == "fly")
	if hud_key != frame_hud_key or top_fx_alive or frame_top_fx:
		frame_hud_key = hud_key
		frame_top_fx = top_fx_alive
		frame_layer.queue_redraw()

func spend_coins(amount: int) -> void:
	var origin := Vector2(300, 330)
	var count := mini(COINS, 2 + amount)
	for i in range(count):
		var coin := coins[coin_index % COINS]
		coin_index += 1
		coin.age = 0.0
		coin.delay = float(i) * 0.05
		coin.life = 0.5 + float(coin.delay)
		coin.from = origin
	if audio_ref != null:
		audio_ref.cue("coin", amount)
