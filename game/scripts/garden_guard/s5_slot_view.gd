extends Control
## Cabinet presentation. Outcomes are already committed when a reel or lamp starts moving.
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const ReelWinEffect = preload("res://scripts/garden_guard/s5_slot_win_effect.gd")
const SymbolDim = preload("res://scripts/garden_guard/shaders/slot_symbol_dim.gdshader")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const FruitWinEffect = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const SlotVoice = preload("res://scripts/garden_guard/s5_slot_voice.gd")
const RoundedPanelClip = preload("res://scripts/garden_guard/shaders/rounded_panel_clip.gdshader")
const CelebrationRim = preload("res://scripts/garden_guard/shaders/slot_celebration_rim.gdshader")
const FruitWindowFrame = preload("res://scripts/garden_guard/shaders/fruit_window_frame.gdshader")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const FruitDepth = preload("res://scripts/garden_guard/s5_fruit_depth.gd")
const ReelCabinet = preload("res://scripts/garden_guard/s5_reel_cabinet.gd")
const Codex = preload("res://scripts/garden_guard/s5_fruit_codex.gd")
const Ledger = preload("res://scripts/garden_guard/s5_fruit_ledger.gd")
const FruitShow = preload("res://scripts/garden_guard/s5_fruit_show.gd")

## 水果机美术资源包，切片按源图坐标拼入 4:3 画布。
const KIT_TEXTURE_PATHS := {
	"shell_top_bg": "res://assets/garden_guard/s5_fruit_kit/shell_top_bg.png",
	"shell_middle_bg": "res://assets/garden_guard/s5_fruit_kit/shell_middle_bg.png",
	"shell_console_bg": "res://assets/garden_guard/s5_fruit_kit/shell_console_bg.png",
	"shell_base_bg": "res://assets/garden_guard/s5_fruit_kit/shell_base_bg.png",
	"wallet": "res://assets/garden_guard/s5_fruit_kit/wallet.png",
	"wallet_glass": "res://assets/garden_guard/s5_fruit_kit/wallet_glass.png",
	"jackpot": "res://assets/garden_guard/s5_fruit_kit/jackpot.png",
	"jackpot_glass": "res://assets/garden_guard/s5_fruit_kit/jackpot_glass.png",
	"bet_faces_depth": "res://assets/garden_guard/s5_fruit_kit/bet_faces_depth.png",
	"button_faces": "res://assets/garden_guard/s5_fruit_kit/button_faces.png",
	"button_seats_depth": "res://assets/garden_guard/s5_fruit_kit/button_seats_depth.png",
	"dial_backing_depth": "res://assets/garden_guard/s5_fruit_kit/dial_backing_depth.png",
	"dial_faces_depth": "res://assets/garden_guard/s5_fruit_kit/dial_faces_depth.png",
	"led_segments_depth": "res://assets/garden_guard/s5_fruit_kit/led_segments_depth.png",
}
var kit_textures: Dictionary = {}

## 资源按需加载并缓存：同一张切片只读一次，不在绘制里反复创建。
func tex(id: String) -> Texture2D:
	if kit_textures.has(id):
		return kit_textures[id]
	var path: String = KIT_TEXTURE_PATHS.get(id, "")
	if path.is_empty():
		return null
	var texture := load(path) as Texture2D
	kit_textures[id] = texture
	return texture

## 整台机台的逻辑画布。窗口按这个比例等比缩放，机台本身不再自己改尺寸。
const CANVAS = Vector2i(760, 720)
const FRUIT_BODY := Vector2i(760, 570)
const FRUIT_HEADER := 20
const FRUIT_CANVAS := Vector2i(FRUIT_BODY.x, FRUIT_BODY.y + FRUIT_HEADER)
const SHELL_INSET = 3.0
const CABINET_RADIUS = 24

const INK = Color("382c25")
const CREAM = Color("fff0cf")
const GOLD = Color("f7c46b")
const MINT = Color("c9e8a7")
const WARNING_RIM = Color("efa77f")
const WARNING_FILL = Color("523329")
const GREEN = Color("233f36")
const BED = Color("152e29")

# ---------------------------------------------------------------- 水果机布局（资源包 1448×1086 → 760×570，等比 0.525）
## 直接按 layout.json ×0.525 落位：机台、遮阳棚、两侧农场和底座一次性完整露出，
## 不再需要底部草地补丁。所有动态内容画在资源包的孔位里。
const REF_SCALE := .525
const SHELL_BASE_Y := 925
const SIGN_RECT := Rect2(0, 0, 760.2, 91.9)
const WALLET_RECT := Rect2(112.9, 48.8, 269.9, 37.8)
const JACKPOT_RECT := Rect2(390.6, 48.8, 263.6, 37.8)
const BOARD_RECT := Rect2(103, 88, 556, 277)
const CENTER_RECT := Rect2(185, 128, 400, 200)
const CONSOLE_RECT := Rect2(58, 368, 568, 202)
const CONSOLE_STATUS_RECT := Rect2(109, 373, 542, 13)
const BET_ORIGIN := Vector2(105.0, 391.1)
const BET_STEP := 70.4
const BET_SIZE := Vector2(69.8, 88.2)
const BET_DIAL := Rect2(6.8, 4.7, 54.6, 17.3)
const BET_KEY := Rect2(0, 26.0, 69.8, 60.0)
const ACTION_Y := 501.4
const ACTION_H := 42.5
const START_ART := Rect2(548, 930, 361, 125)
const RULES_ART := Rect2(189, 955, 170, 81)
const CODEX_ART := Rect2(365, 955, 173, 81)
const LEDGER_ART := Rect2(969, 955, 223, 81)
const START_RECT := Rect2(START_ART.position * REF_SCALE, START_ART.size * REF_SCALE)
const RULES_RECT := Rect2(RULES_ART.position * REF_SCALE, RULES_ART.size * REF_SCALE)
const CODEX_RECT := Rect2(CODEX_ART.position * REF_SCALE, CODEX_ART.size * REF_SCALE)
const LEDGER_RECT := Rect2(LEDGER_ART.position * REF_SCALE, LEDGER_ART.size * REF_SCALE)
## 24 个灯格在源图里的孔位（顺时针，和 TRACK 同序）。
const CELL_RECTS := [
	Rect2(108.2, 91.9, 78.2, 42.0), Rect2(186.4, 91.9, 79.3, 42.0),
	Rect2(265.7, 91.9, 77.2, 42.0), Rect2(342.8, 91.9, 77.7, 42.0),
	Rect2(420.5, 91.9, 76.1, 42.0), Rect2(496.7, 91.9, 77.2, 42.0),
	Rect2(573.8, 91.9, 78.8, 42.0), Rect2(573.8, 133.9, 78.8, 38.3),
	Rect2(573.8, 172.2, 78.8, 37.8), Rect2(573.8, 210.0, 78.8, 37.8),
	Rect2(573.8, 247.8, 78.8, 38.3), Rect2(573.8, 286.1, 78.8, 36.8),
	Rect2(573.8, 322.9, 78.8, 40.4), Rect2(496.7, 322.9, 77.2, 40.4),
	Rect2(420.5, 322.9, 76.1, 40.4), Rect2(342.8, 322.9, 77.7, 40.4),
	Rect2(265.7, 322.9, 77.2, 40.4), Rect2(186.4, 322.9, 79.3, 40.4),
	Rect2(108.2, 322.9, 78.2, 40.4), Rect2(108.2, 286.1, 78.2, 36.8),
	Rect2(108.2, 247.8, 78.2, 38.3), Rect2(108.2, 210.0, 78.2, 37.8),
	Rect2(108.2, 172.2, 78.2, 37.8), Rect2(108.2, 133.9, 78.2, 38.3),
]
const CELL_SIZE := Vector2(78, 40)
const LAMP_BULB_INSET := Vector2(-9, 9)
const BET_RECTS := [
	Rect2(105.0, 391.1, 69.8, 88.2), Rect2(174.8, 391.1, 70.4, 88.2),
	Rect2(245.2, 391.1, 70.4, 88.2), Rect2(315.5, 391.1, 69.8, 88.2),
	Rect2(385.4, 391.1, 70.4, 88.2), Rect2(455.7, 391.1, 68.2, 88.2),
	Rect2(524.0, 391.1, 67.7, 88.2), Rect2(591.7, 391.1, 68.2, 88.2),
]
const PANEL_TINTS := [
	Color("ffecc4"), Color("ffe6b8"), Color("fff0cf"), Color("ffe2b2"),
	Color("fff1d2"), Color("ffe9c2"), Color("ffe4b6"), Color("ffedc9"),
]
const PORTRAIT_SCALE := [1.0, 1.14, 0.95, 1.0, 1.0, 1.02, 0.94, 0.92]

const REEL_SIZE = Vector2(ReelCabinet.REEL_TILE_SIZE.x, ReelCabinet.REEL_TILE_STEP.y)
const REEL_STEP = ReelCabinet.REEL_TILE_STEP
const REEL_TILE_SIZE = ReelCabinet.REEL_TILE_SIZE
const REEL_ICON_SIZE = ReelCabinet.REEL_ICON_SIZE
const REEL_ORIGIN = ReelCabinet.REEL_TILE_ORIGIN
const REEL_SHIFT = ReelCabinet.GLASS.position
const LAMP_ORIGIN = Vector2(25, 118)
const LAMP_STEP = Vector2(92, 41)
const LAMP_SIZE = Vector2(79, 36)
const LARGE_ICON_SIZE = 34.0
const SMALL_ICON_SIZE = 26.0
const LAMP_FRAMES = {
	-1: [Color("6af4d1"), Color("438f91"), Color("c8fff0")],
	4: [Color("e38055"), Color("bd5537"), Color("ffd58d")],
	2: [Color("74bdf5"), Color("6374dc"), Color("c4edff")],
	3: [Color("ffb953"), Color("f188db"), Color("a99cfb"), Color("82ebd5"), Color("fff3a0")],
}
const REEL_SPIN_TIME = 1.65
const SPIN_TIME = 4.20
# The V3 spin has two pickup tones, a short run-up, then a slower closing phrase.
const SPIN_PICKUP_BEATS = [.30, .55, .69, .82, .93, 1.03]
const CRUISE_START = 1.33
const CRUISE_END = 2.55
const SPIN_CLOSING_BEATS = [2.99, 3.15, 3.35, 3.60, 3.85, SPIN_TIME]
# Measured note starts in the V3 draw and spawn WAVs, in source seconds.
const DRAW_FLASH_ONSETS = [0.0, .388, .643, .898]
const TRAIN_DEPARTURE_FLASH_ONSETS = [0.0, .26]
const TRAIN_DEPARTURE_FLASH_TIME := .49
const AWARD_SPAWN_NOTE_INTERVAL = .068
const AWARD_SPAWN_NOTE_COUNT = 19
const STOP_BEAT = .20
const SPECIAL_TITLE_TIME = .92
const MIN_LAMP_STEPS = 120
const AWARD_CHASE_RATE = 1.25
const REEL_STOPS = [1.08, 1.36, 1.64]
const REEL_COLORS = [Color("f3cdac"), Color("d6e6ab"), Color("e8cfeb")]
const REPEAT_DELAY = .35
const REPEAT_INTERVAL = .075
## 扣款飘字落在中央显示屏上：够大、可读，又不压住灯圈与按钮。
const STAKE_BADGE_AREA = Rect2(262, 300, 242, 112)
const VOICE_TAIL = .08
const ORDINARY_CELEBRATION_TIME := 2.6
## V4.1：演出节奏只按**真实奖励格数**计算，不再按奖项等级整体倍速。
## 每格时间包含光效运行、命中与辨识时间；不包含普通跑灯、语音与最终收尾。
const AWARD_CELL_STEP := .60
## 开火车与超级大奖沿导轨行进，每节车厢多留一点位移时间。
const AWARD_PATH_STEP := .70
## 最后一格落地之后的统一收尾：完成保持 → 一次性特效自然消散。
const AWARD_HOLD := .60
const AWARD_DISSIPATE := .40
## 幸运送灯只保留跑灯追光，核心跑灯时长压到原来的 70%。
const LUCKY_LAMP_SCALE := .70
## 复合奖的段间过渡：父级只多留这一小段，不额外减速子奖项。
const AWARD_TRANSITION := .30
## 幸运彩金没有格位：光路走到中央屏 → 真金到账 → 收尾，合计约 3.0 s。
const JACKPOT_LIGHT := 2.20
const JACKPOT_TAIL := .80
## 结果保持的亮度基准：与演出结束时最后一格的光完全一致，切换时不跳变。
const RESULT_GLOW := .84
## 持续灯光的独立循环：呼吸、奇偶交替、边框流光都用这个时钟。
const HOLD_TICK := 1.0 / 24.0
const HOLD_BULB_PERIOD := 1.60
## 机身左右跑马灯柱的 13 对实体灯泡中心（精确对齐壳体左右灯轨）。
const MARQUEE_LEFT := [
	Vector2(84.0, 57.5), Vector2(82.0, 89.5), Vector2(79.5, 122.5), Vector2(78.5, 155.5),
	Vector2(78.5, 188.5), Vector2(80.0, 221.0), Vector2(79.5, 254.0), Vector2(78.5, 287.0),
	Vector2(77.5, 320.0), Vector2(76.5, 353.0), Vector2(76.5, 386.0), Vector2(76.5, 419.5),
	Vector2(77.0, 453.0),
]
const MARQUEE_RIGHT := [
	Vector2(672.5, 57.5), Vector2(673.2, 89.5), Vector2(674.0, 122.5), Vector2(675.0, 155.5),
	Vector2(676.0, 188.5), Vector2(677.0, 221.0), Vector2(678.2, 254.0), Vector2(679.5, 287.0),
	Vector2(681.0, 320.0), Vector2(682.2, 353.0), Vector2(683.0, 386.0), Vector2(683.5, 419.5),
	Vector2(683.5, 453.0),
]
const MARQUEE_CARNIVAL := [
	Color("ffe066"), Color("ff7854"), Color("78efb5"), Color("ff92d4"), Color("fff5be"),
]
## 24 格灯珠的点亮色，熄灭时只画灯孔。
const BEAD_COLORS := [Color("ff5f57"), Color("ffc447"), Color("7ad06a"),
	Color("5fc8ef"), Color("ff8fd0")]
## 灯箱内部的三种基本光色：跑灯、停灯、派奖各自一眼能分辨。
## 灯箱背光层开关：保留给性能 A/B 与低配降级，正常构建恒为 true。
const LAMP_LIGHT := true
const RUN_TINT := Color("5fe3b0")
const STOP_TINT := Color("f5b23c")
var app: Node
var owner_view: Control
var fruit: bool
var font_size_bonus: int
var canvas_size: Vector2
var counter: Label
var start_button: Button

var details_button: Button
var stake_hint: String
var fruit_win: FruitWinEffect
var fruit_awards := PackedInt32Array()
var fruit_grade := 0
var fruit_preview: Dictionary
var last_fruit_round: Dictionary
var fruit_phase: AudioStreamPlayer
var fruit_fanfare: AudioStreamPlayer
var fruit_voice: AudioStreamPlayer
var fruit_accent: AudioStreamPlayer
var last_accent_gift := 0
var reveal_accent_played := false
var direct_accent_played := false
var narrator := SlotVoice.new()
var voice_kind := ""
var voice_at := -1.0
var reveal_at := -1.0
var awards_at := -1.0
var voice_cues: Array = []
var next_voice_cue := 0
var direct_at := -1.0
var voice_duck := 0.0
var celebration_rim: ColorRect
var celebration_age := -1.0
var celebration_grade := 0
var draw_count := 0
var total_label: Label
var total_ink: ShaderMaterial
var portraits: Array[Texture2D] = []
var replay_portrait: Texture2D
var strips_tiles: Array = []
## 与 `strips_tiles` 一一对应的亚克力面：符号换色时只重绘这一层。
var reel_faces: Array = []
var reel_viewport: SubViewport
var reel_surface: TextureRect
var reel_effects: Control
var reel_glass: Control
var reel_lines: Array = []
var reel_win: Control
var reel_tease := 0
var reel_stop_times := PackedFloat32Array([1.08, 1.36, 1.64])
var reel_col_stop_at := PackedFloat32Array([-10.0, -10.0, -10.0])
var reel_tease_tick_at := -10.0
var reel_tease_step := 0
var reel_hold_active := false
var reel_hold_age := 0.0
var reel_hold_tick := 0.0
var reel_hold_lines: Array = []
var reel_hold_line_indices := PackedInt32Array()
var reel_hold_tier := 0
var reel_hold_mult := ""
var effects_key: Button
var shake_key: Button
var light_effects := false
var local_shake := true
var preview_grid: Array = []
var preview_lines: Array = []
var preview_paid := 0
var preview_enabled := false
var styles: Dictionary = {}
var motion := ""
var elapsed := 0.0
var duration := 0.0
var prior_grid: Array
var prior_lamp := -1
var lamp_beats := PackedFloat32Array()
var lamp_step := 0
var stops_played := 0
var gifts_shown := 0
var award_times: Array[Vector3] = []
## 开奖结果保持：演出结束后继续保留上一局的真实结果，直到下一局或有效改注。
## `hold.cells` 是灯位 → {tint, accent, amount}，`hold.plates` 是真实点亮的铭牌，
## 全部只从已提交的快照推导，不在每帧重算，也不参与任何结算。
var hold: Dictionary = {}
## 持续灯光的独立时钟。只驱动呼吸、奇偶交替与边框流光，不推进任何回合。
var hold_age := 0.0
var hold_tick := 0.0
## 有效改注后隐藏结果面板并停止动态效果，静态中奖框继续读取 hold。
var hold_hidden := false
var hidden_before_preview := false
var fruit_events: Array = []
var next_fruit_event := 0
var displayed_payout := 0
var last_coin_sound := -1.0
var held_index := -1
var held_button := MOUSE_BUTTON_NONE
## 当前帧的机身震动偏移：格内椭圆亮斑换完坐标后要还原到这个值。
var draw_shake := Vector2.ZERO
var hover_index := -1
var repeat_timer := 0.0
var lever_hit: Button
var last_signature: Array
var sounds := Sounds.new()
var director := FruitShow.new()
var lamp_panel_style := StyleBoxFlat.new()
var lamp_light_style := StyleBoxFlat.new()
var backdrop: Control
var lamp_fx: Control
var console_layer: Control
var console_shell: Control
var console_key: Array
var center_fx: Control
var codex: Control
var ledger: Control
var action_hover := ""
var action_press := ""
static var trimmed_portraits: Dictionary[Texture2D, Texture2D] = {}

## 下注台独立成一层：只有投入额、可用金币、悬停或按钮状态真的变了才重绘。
## 演出期间这一层一帧都不用重算，省下 8 个角色的数码窗与机械按键。
class ConsoleLayer extends Control:
	var view: Control

	func _draw() -> void:
		if view == null or view.app == null:
			return
		var round: Dictionary = view.fruit_round()
		view.draw_console(round, self)
		if not view.fruit_preview.is_empty():
			view.draw_preview_ribbon(self)

## 一格转轮符号：使用素材包的瓦片贴图，图标与高亮圈是它的子节点。
class ReelTile extends Panel:
	var symbol := -1

	func apply(next: int) -> void:
		if next == symbol:
			return
		symbol = next
		queue_redraw()

	func _draw() -> void:
		var texture := ReelCabinet.tile_texture(maxi(0, symbol))
		if texture != null:
			draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	fruit = activity().kind == Rules.FRUIT
	canvas_size = Vector2(FRUIT_BODY) if fruit else Vector2(CANVAS)
	if fruit:
		position.y = FRUIT_HEADER
	size = canvas_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	if fruit:
		stake_hint = "%d 起，每次 ±%d，上限 %s" % [
			Rules.FRUIT_BET_STEP, Rules.FRUIT_BET_STEP, app.model.Economy.format(Rules.FRUIT_BET_MAX)]
	font_size_bonus = 2 if app.model.state.settings.large_text else 0
	for actor in Rules.FRUIT_ACTORS if fruit else Rules.REEL_ACTORS:
		var portrait: Texture2D = app.art.portrait(actor)
		portraits.append(trim_portrait(portrait))
	if fruit:
		replay_portrait = trim_portrait(app.art.portrait(Rules.REPLAY_ACTOR))
		setup_fruit()
	else:
		setup_reels()
	# 静态背景（木壳、招牌、盘面、控制台底板）只画一次，之后整帧只贴它；
	# 每帧重绘的只有灯格、数字和按钮，这是保持 60 FPS 的关键。
	# 静态背景画在一个被木壳裁切的子层里：机身投影、光晕、装饰都不会漏到窗口边缘。
	backdrop = Control.new()
	backdrop.name = "CabinetBackdrop"
	backdrop.position = Vector2.ONE * SHELL_INSET
	backdrop.size = canvas_size - Vector2.ONE * SHELL_INSET * 2.0
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	backdrop.z_index = -2
	backdrop.clip_contents = true
	var paint := Control.new()
	paint.name = "ShellPaint"
	paint.position = -Vector2.ONE * SHELL_INSET
	paint.size = canvas_size
	paint.mouse_filter = MOUSE_FILTER_IGNORE
	paint.draw.connect(func(): paint_backdrop(paint))
	backdrop.add_child(paint)
	add_child(backdrop)
	if fruit:
		backdrop.position = Vector2.ZERO
		backdrop.size = canvas_size
		paint.position = Vector2.ZERO
		var mask := fruit_frame_material(true)
		mask.set_shader_parameter("backdrop_offset_y", float(FRUIT_HEADER))
		paint.material = mask
		owner_view.add_arcade_toolbar(self, canvas_size.x - 24, 12)
	else:
		# 摇杆机台保留透明外轮廓；立体回边由缓存背景绘制，不参与交互。
		backdrop.position = Vector2.ZERO
		backdrop.size = canvas_size
		paint.position = Vector2.ZERO
		owner_view.add_arcade_toolbar(self, ReelCabinet.TOOLBAR_RIGHT, ReelCabinet.TOOLBAR_TOP, ReelCabinet.TOOLBAR_SIZE)
		dress_reel_toolbar()
	get_window().focus_exited.connect(stop_repeat)
	# 顶部金币读数由数码管绘制；这个 Label 只作为数值镜像，供金币飞行定位与
	# 无障碍读取使用，所以位置对齐数字区但本身不显示。
	counter = app.label(self, "", ledger_origin(), 17)
	counter.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	counter.visible = false
	# 机台是一块固定尺寸的面板：把自身画布裁到木壳以内，
	# 任何演出特效（包括第三阶段的粒子）都不会漏到窗口边缘之外。
	if not fruit:
		clip_to_shell(self)
	preview_enabled = app.preview and OS.is_debug_build() and "--slot-effects-debug" in OS.get_cmdline_user_args()
	if fruit:
		fruit_win.setup(self)
		fruit_grade = FruitWinEffect.grade(activity())
		# 重新进入机台时，上一局的结果仍然保持点亮（和实体机台一样）。
		build_hold(activity())
		visibility_changed.connect(finish_hidden_fruit)
		get_window().visibility_changed.connect(finish_hidden_fruit)
	else:
		reel_win = ReelWinEffect.new()
		add_child(reel_win)
		reel_win.position = REEL_SHIFT
		reel_win.setup(self)
		reel_effects.draw.connect(draw_reel_effects_layer)
	refresh()

func reel_shell_mask(offset := Vector2.ZERO) -> ShaderMaterial:
	var mask := ShaderMaterial.new()
	mask.shader = RoundedPanelClip
	var rect := ReelCabinet.SHELL
	mask.set_shader_parameter("panel_rect", Vector4(
		rect.position.x - offset.x, rect.position.y - offset.y, rect.size.x, rect.size.y))
	mask.set_shader_parameter("corner_radius", ReelCabinet.SHELL_RADIUS)
	return mask

func dress_reel_toolbar() -> void:
	var row := get_node_or_null("ArcadeToolbar") as HBoxContainer
	if row == null:
		return
	var btn_size := ReelCabinet.TOOLBAR_SIZE
	var gap := ReelCabinet.TOOLBAR_GAP
	var count := row.get_child_count()
	row.add_theme_constant_override("separation", int(gap))
	row.position = Vector2(ReelCabinet.TOOLBAR_RIGHT - (btn_size * count + gap * maxf(0, count - 1)),
		ReelCabinet.TOOLBAR_TOP)
	for child in row.get_children():
		var button := child as Button
		if button == null:
			continue
		button.custom_minimum_size = Vector2(btn_size, btn_size)
		if button.name == "Exit":
			button.set_meta("icon_ink", Color(0, 0, 0, 0))
			for pair in [["normal", "exit_button_normal", Color.WHITE],
					["hover", "exit_button_normal", Color(1.08, 1.05, 1.02)],
					["pressed", "exit_button_pressed", Color.WHITE],
					["hover_pressed", "exit_button_pressed", Color.WHITE],
					["disabled", "exit_button_disabled", Color.WHITE]]:
				var texture := ReelCabinet.art(pair[1])
				if texture != null:
					var style := StyleBoxTexture.new()
					style.texture = texture
					style.modulate_color = pair[2]
					button.add_theme_stylebox_override(pair[0], style)
			button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		else:
			button.set_meta("icon_ink", Color("4e2d13"))
			for pair in [["normal", "normal"], ["hover", "hover"], ["pressed", "pressed"],
					["hover_pressed", "pressed"], ["disabled", "disabled"]]:
				var style := StyleBoxTexture.new()
				style.texture = ReelCabinet.brass_round_texture(pair[1])
				button.add_theme_stylebox_override(pair[0], style)
			button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

## 子画布也要跟随机身裁切：投影和装饰只允许落在机台以内，不能漏到窗口边缘。
func clip_to_shell(layer: Control) -> void:
	RenderingServer.canvas_item_set_custom_rect(layer.get_canvas_item(), true,
		Rect2(Vector2.ONE * SHELL_INSET, canvas_size - Vector2.ONE * SHELL_INSET * 2.0))
	RenderingServer.canvas_item_set_clip(layer.get_canvas_item(), true)

## 金币读数 Label 的锚点：落在金币数码窗的数字区中心。
## 摇杆机的金币窗是它自己的宽度，金币飞行跟着窗口走。
func ledger_origin() -> Vector2:
	if not fruit:
		return ReelCabinet.WALLET_DIGITS.get_center()
	return WALLET_RECT.position + Vector2(WALLET_RECT.size.x - 150, 26)

func key(title: String, rect: Rect2, action: Callable) -> Button:
	var button: Button = app.button(self, title, rect, action)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14 + font_size_bonus)
	button.flat = true
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		button.add_theme_stylebox_override(state, style)
	# 文字由机台自己画在按钮面上，按钮本身只负责命中与状态。
	button.add_theme_color_override("font_color", Color.TRANSPARENT)
	button.add_theme_color_override("font_hover_color", Color.TRANSPARENT)
	button.add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
	button.add_theme_color_override("font_disabled_color", Color.TRANSPARENT)
	button.mouse_entered.connect(set_action_hover.bind(title))
	button.mouse_exited.connect(set_action_hover.bind(""))
	button.button_down.connect(set_action_press.bind(title))
	button.button_up.connect(set_action_press.bind(""))
	return button

func set_action_hover(id: String) -> void:
	if action_hover != id:
		action_hover = id
		queue_redraw()
		if console_layer != null:
			console_layer.queue_redraw()

func set_action_press(id: String) -> void:
	if action_press != id:
		action_press = id
		queue_redraw()
		if console_layer != null:
			console_layer.queue_redraw()

func fruit_frame_material(backdrop_mask: bool) -> ShaderMaterial:
	var frame := ShaderMaterial.new()
	frame.shader = FruitWindowFrame
	frame.set_shader_parameter("canvas_size", Vector2(FRUIT_CANVAS))
	frame.set_shader_parameter("backdrop", backdrop_mask)
	return frame

func setup_fruit() -> void:
	# 灯格面板与内部透光各用一个可复用的 StyleBox：颜色每帧在变，
	# 但样式对象只有一个，不会因为演出时长而堆积资源。
	for pair in [[lamp_panel_style, 3], [lamp_light_style, 3]]:
		var style: StyleBoxFlat = pair[0]
		style.set_corner_radius_all(pair[1])
		style.set_border_width_all(1)
		style.anti_aliasing = true
	director.setup(self)
	fruit_phase = AudioStreamPlayer.new()
	fruit_phase.bus = app.audio.ARCADE_BUS
	add_child(fruit_phase)
	fruit_fanfare = AudioStreamPlayer.new()
	fruit_fanfare.bus = app.audio.ARCADE_BUS
	add_child(fruit_fanfare)
	fruit_voice = AudioStreamPlayer.new()
	fruit_voice.bus = app.audio.ARCADE_BUS
	add_child(fruit_voice)
	fruit_accent = AudioStreamPlayer.new()
	fruit_accent.bus = app.audio.ARCADE_BUS
	add_child(fruit_accent)
	var header := ColorRect.new()
	header.name = "FruitHeader"
	header.position.y = -FRUIT_HEADER
	header.size = Vector2(FRUIT_CANVAS.x, FRUIT_HEADER + .5)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.z_index = -3
	var header_material := fruit_frame_material(true)
	header_material.set_shader_parameter("extend_header", true)
	header_material.set_shader_parameter("header_source", tex("shell_top_bg"))
	header.material = header_material
	add_child(header)
	var window_frame := ColorRect.new()
	window_frame.name = "FruitWindowFrame"
	window_frame.position.y = -FRUIT_HEADER
	window_frame.size = Vector2(FRUIT_CANVAS)
	window_frame.mouse_filter = MOUSE_FILTER_IGNORE
	window_frame.z_index = 4
	window_frame.material = fruit_frame_material(false)
	add_child(window_frame)
	celebration_rim = ColorRect.new()
	celebration_rim.position = window_frame.position
	celebration_rim.size = window_frame.size
	celebration_rim.mouse_filter = MOUSE_FILTER_IGNORE
	celebration_rim.z_index = 5
	var rim_material := ShaderMaterial.new()
	rim_material.shader = CelebrationRim
	rim_material.set_shader_parameter("canvas_size", celebration_rim.size)
	celebration_rim.material = rim_material
	celebration_rim.hide()
	add_child(celebration_rim)
	fruit_win = FruitWinEffect.new()
	fruit_win.mouse_filter = MOUSE_FILTER_IGNORE
	fruit_win.z_index = 2
	add_child(fruit_win)
	# 第三阶段的挂载层：现在都是空的透明容器，动画直接往里加节点，
	# 不需要再改机台布局。层级：中央特效 → 外圈粒子 → 全屏流光。
	center_fx = make_fx_layer("CenterEffects", CENTER_RECT, 3)
	lamp_fx = make_fx_layer("LampEffects", BOARD_RECT, 4)
	# 下注台与操作键是一层独立画布：不随灯格每帧重绘，只在内容变化时更新。
	# 下注台也是一层被木壳裁切的画布：按键投影不会漏到窗口边缘之外。
	console_shell = Control.new()
	console_shell.name = "ConsoleShell"
	console_shell.position = Vector2.ONE * SHELL_INSET
	console_shell.size = canvas_size - Vector2.ONE * SHELL_INSET * 2.0
	console_shell.mouse_filter = MOUSE_FILTER_IGNORE
	console_shell.z_index = 1
	console_shell.clip_contents = true
	console_layer = ConsoleLayer.new()
	console_layer.name = "ConsoleLayer"
	console_layer.view = self
	console_layer.position = -Vector2.ONE * SHELL_INSET
	console_layer.size = canvas_size
	console_layer.mouse_filter = MOUSE_FILTER_IGNORE
	console_shell.add_child(console_layer)
	add_child(console_shell)
	clip_to_shell(console_layer)
	var bold := FontVariation.new()
	bold.base_font = app.ui_theme.default_font
	bold.variation_embolden = 1.15
	total_label = Label.new()
	total_label.position = SlotPanel.AMOUNT_RECT.position
	total_label.size = SlotPanel.AMOUNT_RECT.size
	total_label.pivot_offset = total_label.size * .5
	total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	total_label.mouse_filter = MOUSE_FILTER_IGNORE
	total_label.add_theme_font_override("font", bold)
	total_label.add_theme_color_override("font_color", FruitWinEffect.WarmWhite)
	total_label.add_theme_color_override("font_outline_color", Color("523329"))
	total_label.add_theme_constant_override("outline_size", 3)
	total_label.add_theme_color_override("font_shadow_color", Color("231813"))
	total_label.add_theme_constant_override("shadow_offset_y", 2)
	total_label.z_index = 1
	total_ink = FruitWinEffect.gold_ink(total_label.size.y)
	add_child(total_label)
	total_label.hide()
	start_button = key("开始", START_RECT, start)
	start_button.tooltip_text = "开始跑灯 · Enter"
	details_button = key("规则", RULES_RECT, show_details)
	key("图鉴", CODEX_RECT, open_codex)
	key("记录", LEDGER_RECT, open_ledger)
	for i in range(Rules.FRUIT_ACTORS.size()):
		var target := Control.new()
		var origin := BET_ORIGIN + Vector2(i * BET_STEP, 0)
		target.position = origin + BET_KEY.position
		target.size = BET_KEY.size
		target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		target.gui_input.connect(bet_input.bind(i))
		target.mouse_entered.connect(hover_bet.bind(i))
		target.mouse_exited.connect(hover_bet.bind(-1))
		add_child(target)

## 透明的演出挂载层。坐标与机台一致，子节点直接用机台坐标定位。
func make_fx_layer(layer_name: String, rect: Rect2, layer: int) -> Control:
	var node := Control.new()
	node.name = layer_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.z_index = layer
	add_child(node)
	return node

## 第三阶段的公开锚点：返回挂载层本身，子节点坐标相对机台左上角。
func lamp_effect_layer() -> Control:
	return lamp_fx

func center_effect_layer() -> Control:
	return center_fx

func setup_reels() -> void:
	# Port of the off-screen tile recycling and staggered stops in
	# CadanoX/Godot-Slot-Machine (MIT). See GODOT-SLOT-MACHINE-LICENSE.txt.
	# A separate render target keeps every moving pixel inside the aperture,
	# including custom drawing, child textures, shadows and winning-line effects.
	var aperture := ReelCabinet.GLASS
	reel_viewport = SubViewport.new()
	reel_viewport.transparent_bg = true
	reel_viewport.disable_3d = true
	reel_viewport.gui_disable_input = true
	reel_viewport.size = Vector2i((aperture.size * 2.0).round())
	reel_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(reel_viewport)
	var reel_canvas := Control.new()
	reel_canvas.scale = Vector2(2, 2)
	reel_viewport.add_child(reel_canvas)
	reel_surface = TextureRect.new()
	reel_surface.name = "ReelAperture"
	reel_surface.mouse_filter = MOUSE_FILTER_IGNORE
	reel_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reel_surface.position = aperture.position
	reel_surface.size = aperture.size
	reel_surface.texture = reel_viewport.get_texture()
	var composite := ShaderMaterial.new()
	composite.shader = preload("res://scripts/garden_guard/shaders/reel_aperture.gdshader")
	composite.set_shader_parameter("aperture_size", aperture.size)
	composite.set_shader_parameter("corner_radius", ReelCabinet.GLASS_CORNER_RADIUS)
	reel_surface.material = composite
	add_child(reel_surface)
	var highlight_tex := ReelCabinet.art("tile_highlight")
	var highlight_style: StyleBox
	if highlight_tex != null:
		var tex_style := StyleBoxTexture.new()
		tex_style.texture = highlight_tex
		highlight_style = tex_style
	else:
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color.TRANSPARENT
		glow.border_color = Color("ffe2ac")
		glow.set_border_width_all(2)
		glow.set_corner_radius_all(10)
		glow.anti_aliasing = true
		highlight_style = glow
	for col in range(3):
		var strip := Control.new()
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		reel_canvas.add_child(strip)
		var tiles: Array[Panel] = []
		var faces: Array[ReelTile] = []
		for row in range(4):
			var tile := ReelTile.new()
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.size = REEL_TILE_SIZE
			# 面板本身不填色：亚克力面是它下面的一个子层，会跟着符号一起滚动。
			tile.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			strip.add_child(tile)
			tiles.append(tile)
			var icon := TextureRect.new()
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.position = (REEL_TILE_SIZE - REEL_ICON_SIZE) * .5
			icon.size = REEL_ICON_SIZE
			icon.pivot_offset = icon.size * .5
			var dim := ShaderMaterial.new()
			dim.shader = SymbolDim
			icon.material = dim
			tile.add_child(icon)
			var rim := Panel.new()
			rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rim.size = tile.size
			rim.add_theme_stylebox_override("panel", highlight_style)
			tile.add_child(rim)
			faces.append(tile)
		strips_tiles.append(tiles)
		reel_faces.append(faces)
	reel_effects = Control.new()
	reel_effects.mouse_filter = MOUSE_FILTER_IGNORE
	reel_effects.position = REEL_SHIFT - aperture.position
	reel_canvas.add_child(reel_effects)
	# 符号窗的玻璃层：压在转轮之上、中奖特效之下，只在进入机台时画一次。
	reel_glass = Control.new()
	reel_glass.name = "ReelGlass"
	# 玻璃层用机台坐标绘制，所以它自己也铺满整块画布（只在窗口矩形内落笔）。
	reel_glass.position = Vector2.ZERO
	reel_glass.size = canvas_size
	reel_glass.mouse_filter = MOUSE_FILTER_IGNORE
	reel_glass.z_index = 1
	reel_glass.draw.connect(draw_reel_glass_layer)
	add_child(reel_glass)
	clip_to_shell(reel_glass)
	lever_hit = key("", ReelCabinet.LEVER, start)
	lever_hit.flat = true
	lever_hit.tooltip_text = "拉摇杆或按 Enter"
	lever_hit.button_down.connect(queue_redraw)
	lever_hit.button_up.connect(queue_redraw)
	lever_hit.mouse_entered.connect(queue_redraw)
	lever_hit.mouse_exited.connect(queue_redraw)
	start_button = key("摇杆", ReelCabinet.BIG, start)
	var wager := Control.new()
	wager.name = "ReelWager"
	wager.position = ReelCabinet.WAGER.position
	wager.size = ReelCabinet.WAGER.size
	wager.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	wager.tooltip_text = "左键 +%d · 右键 -%d · 长按连续调节 · 封顶 %s" % [Rules.schedule.reels.stake_step, Rules.schedule.reels.stake_step, app.model.Economy.format(int(Rules.schedule.reels.stake_max))]
	wager.gui_input.connect(bet_input.bind(0))
	wager.mouse_exited.connect(stop_repeat)
	add_child(wager)
	effects_key = key(tr("完整特效"), ReelCabinet.FUNC[0], toggle_effects)
	shake_key = key(tr("震动开"), ReelCabinet.FUNC[1], toggle_shake)
	details_button = key("派彩概率", ReelCabinet.TAG, show_details)
	for option in [effects_key, shake_key]:
		option.add_theme_font_size_override("font_size", 11 + font_size_bonus)
	effects_key.tooltip_text = tr("切换完整或轻量中奖特效")
	shake_key.tooltip_text = tr("切换机身局部震动")

func toggle_effects() -> void:
	light_effects = not light_effects
	reel_win.reduced_fx = light_effects
	effects_key.text = tr("轻量特效") if light_effects else tr("完整特效")
	queue_redraw()

func toggle_shake() -> void:
	local_shake = not local_shake
	reel_win.shake_enabled = local_shake
	shake_key.text = tr("震动开") if local_shake else tr("震动关")
	queue_redraw()

func skip_reel_win() -> void:
	reel_win.clear()
	displayed_payout = preview_paid if not preview_grid.is_empty() else int(activity().paid)
	last_signature.clear()
	refresh()

func activity() -> Dictionary:
	return app.model.state.camp.activity

func currency() -> String:
	return "金币"

func available_amount() -> int:
	return int(app.model.state.profile.coins)

func ready_to_act() -> bool:
	var a := activity()
	return not a.is_empty() and not a.paused and motion.is_empty() and (not fruit or not fruit_win.active) and not app.modal_open and not app.save_failure and not app.store.blocked

func bet_position(index: int) -> Vector2:
	return BET_ORIGIN + Vector2(index * BET_STEP, 0)

func stop_repeat() -> void:
	if held_index >= 0:
		held_index = -1
		held_button = MOUSE_BUTTON_NONE
		queue_redraw()

## 投入键的悬停只在水果机上做实体高亮；离开时同时结束长按连加。
func hover_bet(index: int) -> void:
	if index < 0:
		stop_repeat()
	if hover_index != index:
		hover_index = index
		queue_redraw()

func bet_input(event: InputEvent, index: int) -> void:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		if event.button_index == held_button:
			stop_repeat()
		return
	if held_index >= 0:
		return
	if change_wager(index, 1 if event.button_index == MOUSE_BUTTON_LEFT else -1):
		held_index = index
		held_button = event.button_index
		repeat_timer = REPEAT_DELAY
		queue_redraw()

func change_wager(index: int, amount: int) -> bool:
	return adjust_bet(index, amount) if fruit else adjust_stake(amount)

func adjust_stake(amount: int) -> bool:
	if not ready_to_act():
		return false
	var a := activity()
	var next := Rules.next_stake(int(a.stake), amount, false)
	if next == a.stake:
		return false
	a.stake = next
	if app.commit("", ""):
		cue("coin", .92 if amount < 0 else 1.0)
		clear_reel_hold()
		refresh()
	return true

func adjust_bet(index: int, amount: int) -> bool:
	if not ready_to_act() or not Rules.adjust_bet(activity(), available_amount(), index, amount):
		return false
	if app.commit("", ""):
		cue("coin" if amount > 0 else "tick", 1.0 if amount > 0 else .86)
		# 有效改注：上一局的结果立即让位给新的下注信息。
		reset_result()
		refresh()
	return true

func show_details() -> void:
	if not ready_to_act() or (not fruit and reel_win.active):
		return
	stop_repeat()
	app.s4_menu.fruit_prizes(activity())

## 图鉴与历史都是机台自己的只读覆盖层：不扣款、不改存档、不开新窗口。
func open_codex() -> void:
	if not fruit or not ready_to_act() and not can_skip_fruit():
		return
	if codex == null:
		codex = Codex.new()
		codex.z_index = 40
		add_child(codex)
		codex.setup(self)
	codex.open()

func open_ledger() -> void:
	if not fruit or not ready_to_act() and not can_skip_fruit():
		return
	if ledger == null:
		ledger = Ledger.new()
		ledger.z_index = 41
		add_child(ledger)
		ledger.setup(self)
	ledger.open()

func overlay_open() -> bool:
	return (codex != null and codex.visible) or (ledger != null and ledger.visible)

func cue(name: String, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() != "headless":
		app.audio.cabinet_sound(sounds.clip(name), pitch)

func start() -> void:
	if overlay_open():
		return
	if fruit and can_skip_fruit() and not app.modal_open:
		skip_fruit_win()
		return
	if not fruit and reel_win.active and not app.modal_open:
		skip_reel_win()
		return
	if not ready_to_act():
		return
	fruit_preview.clear()
	var a := activity()
	stop_repeat()
	prior_grid = a.grid.duplicate()
	prior_lamp = int(a.stop)
	var due := Rules.bet_total(a.repeat_bets) if fruit else int(a.stake)
	var accepted: bool = app.model.camp_goals.play_cabinet_round(a.id, a.round_revision)
	if accepted and (app.commit("", "") or fruit):
		if due > 0:
			# 扣款飘字落在中央显示屏上：看得清，又不压住灯圈与按钮。
			app.resource_badge(currency(), -due, false, STAKE_BADGE_AREA if fruit else ReelCabinet.GLASS)
		if not fruit:
			reel_win.clear()
			clear_reel_hold()
			preview_grid.clear()
			preview_lines.clear()
		elapsed = 0.0
		lamp_step = 0
		stops_played = 0
		gifts_shown = 0
		displayed_payout = 0
		last_coin_sound = -1.0
		motion = "spin"
		if fruit:
			begin_fruit_round(a)
		else:
			reel_col_stop_at = PackedFloat32Array([-10.0, -10.0, -10.0])
			reel_tease_tick_at = -10.0
			reel_tease_step = 0
			var reduced: bool = app.model.state.settings.reduced_motion
			reel_tease = 0 if reduced else reel_tease_level(a.grid)
			var extra := .56 if reel_tease == 2 else (.38 if reel_tease == 1 else 0.0)
			reel_stop_times = PackedFloat32Array([REEL_STOPS[0], REEL_STOPS[1], REEL_STOPS[2] + extra])
			duration = REEL_SPIN_TIME + extra
		if app.model.state.settings.reduced_motion:
			finish_motion()
		elif not fruit:
			cue("start")
		refresh()

	elif fruit and not app.model.last_error.is_empty():
		app.notify(app.model.last_error)

func fruit_round() -> Dictionary:
	return activity() if fruit_preview.is_empty() else fruit_preview

func begin_fruit_round(a: Dictionary) -> void:
	clear_celebration()
	clear_hold()
	director.clear()
	fruit_phase.stop()
	fruit_fanfare.stop()
	fruit_voice.stop()
	if fruit_accent != null:
		fruit_accent.stop()
	fruit_win.clear()
	last_accent_gift = 0
	reveal_accent_played = false
	direct_accent_played = false
	fruit_grade = FruitWinEffect.grade(a)
	fruit_awards = FruitWinEffect.awards(a)
	voice_kind = SlotPanel.voice_kind(a)
	voice_at = -1.0
	reveal_at = -1.0
	awards_at = -1.0
	voice_cues.clear()
	next_voice_cue = 0
	direct_at = -1.0
	if preview_enabled and fruit_preview.is_empty():
		last_fruit_round = a.duplicate(true)
	var count: int = Rules.TRACK.size()
	var offset := int(a.stop) - maxi(0, prior_lamp) - MIN_LAMP_STEPS
	lamp_beats = fruit_lamp_beats(MIN_LAMP_STEPS + posmod(offset, count))
	prepare_fruit_round(a)
	director.prepare(a)
	if fruit_audio_enabled() and jackpot_victory(a):
		sounds.clip("fruit_victory")
	if not app.model.state.settings.reduced_motion and fruit_audio_enabled():
		play_fruit_events()

func finish_motion() -> void:
	var a := fruit_round() if fruit else activity()
	var reveal_reel_payout := not fruit and motion == "spin" and preview_grid.is_empty()
	motion = ""
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	if fruit:
		fruit_phase.stop()
		stop_fruit_voice()
		if fruit_accent != null:
			fruit_accent.stop()
		var paid := int(a.paid)
		if reduced_motion:
			fruit_win.clear()
			displayed_payout = paid
			begin_celebration(a)
		elif not a.special.is_empty():
			fruit_win.begin_special(a, SlotPanel.close_time(SlotPanel.voice_kind(a)), fruit_grade)
			displayed_payout = paid
		else:
			fruit_win.begin(a)
			displayed_payout = 0
		# 结果保持从演出一结束就建立：之后无论庆祝有没有播完，灯都不会再熄。
		build_hold(fruit_round())
		if fruit_audio_enabled():
			# 派奖曲与净赚语音独立判断。
			fruit_fanfare.stream = fruit_settle_cue(a)
			fruit_fanfare.volume_db = linear_to_db(float(app.audio.volume))
			fruit_fanfare.play()
			if fruit_preview.is_empty() and FruitWinEffect.round_net(a) > 0:
				var greeting := narrator.stream("congratulations")
				if greeting != null:
					fruit_voice.stream = greeting
					fruit_voice.volume_db = linear_to_db(float(app.audio.volume))
					fruit_voice.play()
	else:
		var lines := Rules.winning_lines(a.grid)
		displayed_payout = int(a.paid)
		build_reel_hold(lines, displayed_payout)
		# The wallet has already settled. Reveal its gross credit as a full cabinet prize badge
		# anchored near the top wallet meter so it never overlaps the center C+B big-money card.
		if reveal_reel_payout and displayed_payout > 0:
			app.resource_badge(currency(), displayed_payout, false, Rect2(), true)
			if is_instance_valid(app.slot_prize_badge):
				app.slot_prize_badge.anchor_ratio = Vector2(.32, .24)
		if not reduced_motion:
			if lines.is_empty():
				cue("miss")
			else:
				reel_win.play(lines, int(a.paid), int(a.round_stake), light_effects, local_shake, a.grid)
	last_signature.clear()

func can_skip_fruit() -> bool:
	return fruit_win.active or (motion == "spin" and elapsed >= SPIN_TIME) or (motion.is_empty() and not fruit_preview.is_empty())

func jackpot_victory(a: Dictionary) -> bool:
	# 只看实际派彩，不扣除本局押注。直接发放的彩金也计入。
	return int(a.paid) > 0 and not SlotPanel.voice_kind(a).is_empty()

## 大奖的胜利曲从结算开始完整播放，其余回合沿用到账音。
func fruit_settle_cue(a: Dictionary) -> AudioStream:
	if jackpot_victory(a):
		return sounds.clip("fruit_victory")
	return Sounds.FRUIT_WIN if int(a.paid) > 0 else sounds.clip("miss")

## 跳过演出：停止尚未完成的一次性表演与音频，金额直接对齐真实钱包，
## 然后进入最终的开奖结果保持状态——跳过不等于丢弃开奖结果。
func skip_fruit_win() -> void:
	motion = ""
	clear_celebration()
	director.clear()
	fruit_win.clear()
	fruit_phase.stop()
	fruit_fanfare.stop()
	stop_fruit_voice()
	if fruit_accent != null:
		fruit_accent.stop()
	if not fruit_preview.is_empty():
		hold_hidden = hidden_before_preview
		fruit_preview.clear()
	displayed_payout = int(fruit_round().paid)
	fruit_grade = FruitWinEffect.grade(activity())
	build_hold(activity())
	last_signature.clear()
	refresh()

func finish_hidden_fruit() -> void:
	if is_inside_tree() and (not is_visible_in_tree() or not get_window().visible) and activity().get("kind") == Rules.FRUIT:
		skip_fruit_win()

# ---------------------------------------------------------------- 开奖结果保持
## 演出结束后，机台继续保留上一局的真实结果，直到玩家开始下一局或有效改注。
## 这一层只读已提交的快照：不重掷、不重结算、不重复播放任何语音或音效。
## 它也不是 `motion` 的延长——回合已经结束，`motion` 保持为空。

func clear_hold() -> void:
	hold.clear()
	hold_age = 0.0
	hold_tick = 0.0
	hold_hidden = false

## 从快照推导持续灯光：真实奖励格、真实主色、真实点亮的中央铭牌。
func build_hold(a: Dictionary) -> void:
	hold.clear()
	hold_age = 0.0
	hold_tick = 0.0
	if a.is_empty() or not bool(a.get("spun", false)) or int(a.get("stop", -1)) < 0:
		return
	if not a.has("fruit_result"):
		return
	var lights := {}
	var plates: Array = []
	var children: Array = []
	var index := 0
	var amounts: Array = a.get("gift_amounts", [])
	for entry in a.fruit_result.events:
		var id := str(entry.id)
		if int(entry.order) > 0:
			children.append(str(entry.name))
		if bool(entry.get("central", false)):
			plates.append(id)
		for cell in entry.path:
			lights[int(cell)] = {
				"tint": FruitShow.tint_of(id), "accent": FruitShow.accent_of(id),
				"amount": int(amounts[index]) if index < amounts.size() else 0,
				"order": index,
				"award": id,
			}
			index += 1
	hold = {
		"cells": lights, "plates": plates, "summary": " + ".join(children),
		"kind": str(a.special), "stop": int(a.stop),
		"name": str(Rules.Fruit.config.awards.get(str(a.special), {}).get("name", "")),
		"paid": int(a.paid), "net": int(a.paid) - Rules.bet_total(a.staked),
		"balance": int(app.model.state.profile.coins), "grade": fruit_grade,
	}

## 派奖走完后立即接上循环灯光，结算音乐和收尾效果可同时播放。
func hold_live() -> bool:
	return fruit and not hold.is_empty() and not hold_hidden \
		and motion.is_empty()

## 结果灯光是否应该出现在机台上（演出期间也成立：停灯格与奖励格一直亮）。
func result_visible(a: Dictionary) -> bool:
	return fruit and not hold_hidden and not a.is_empty() \
		and bool(a.get("spun", false)) and int(a.get("stop", -1)) >= 0

## 某一格的持续背光：稳定亮度 + 很慢的呼吸，只让灯「活着」，不重演一次性特效。
func hold_light(lamp: int) -> Dictionary:
	if not hold_live():
		return {}
	var lights: Dictionary = hold.cells
	if not lights.has(lamp):
		return {}
	var info: Dictionary = lights[lamp]
	var breath: float = .94 + .06 * sin(hold_age * 1.7 + float(lamp) * .54)
	return {"tint": info.tint, "accent": info.accent,
		"glow": RESULT_GLOW * breath, "done": true}

## 中奖格独立于彩灯。改注只停止演出，下一轮起跑才替换格位。
func marked_lamp(index: int) -> bool:
	if hold.is_empty() or not motion.is_empty():
		return false
	return hold.cells.has(index) or (index == int(hold.stop) and hold.cells.is_empty())

func hold_bulb_power(index: int) -> float:
	if not hold_live() or (hold.kind.is_empty() and not marked_lamp(index)):
		return 0.0
	if hold.kind.is_empty() and int(hold.paid) == 0:
		return 1.0
	if app.model.state.settings.reduced_motion:
		return .76
	var wave := .5 + .5 * cos(hold_age * TAU / HOLD_BULB_PERIOD)
	# 特殊奖的相邻灯珠反相，普通奖只闪中奖格。
	if not hold.kind.is_empty() and index % 2 == 1:
		wave = 1.0 - wave
	return smoothstep(.10, .90, wave)

func reset_result() -> void:
	if not fruit_preview.is_empty():
		fruit_preview.clear()
		fruit_grade = FruitWinEffect.grade(activity())
		build_hold(activity())
	director.clear()
	hold_age = 0.0
	hold_tick = 0.0
	hold_hidden = true
	displayed_payout = 0
	clear_celebration()
	last_signature.clear()

## 结算庆祝只认真实派彩与净收益：奖项等级再高，没赚到钱也不放庆祝。
## 庆祝强度按 `FruitWinEffect.grade()` 分级，和奖项自己的灯语彻底分开。
func begin_celebration(a: Dictionary) -> void:
	var grade: int = FruitWinEffect.grade(a)
	if grade <= 1 or int(a.paid) <= 0:
		return
	celebration_grade = grade
	celebration_age = 0.0
	celebration_rim.visible = grade >= 3
	update_celebration(0.0)

func clear_celebration() -> void:
	celebration_age = -1.0
	celebration_grade = 0
	celebration_rim.hide()
	queue_redraw()

func celebration_length() -> float:
	match celebration_grade:
		4: return 3.10
		3: return 2.60
		2: return 1.60
		_: return .90

func update_celebration(dt: float) -> void:
	var length := celebration_length()
	# 一次性庆祝结束后，大奖只留下低强度的持续流光；小奖直接收干净。
	var ambient: bool = celebration_rim.visible and hold_live()
	var rate := 30.0 if celebration_age < length else 1.0 / HOLD_TICK
	var last_frame := floori(celebration_age * rate)
	celebration_age += dt
	if celebration_age >= length and not ambient:
		clear_celebration()
		return
	if dt > 0.0 and floori(celebration_age * rate) == last_frame:
		return
	var reduced: bool = app.model.state.settings.reduced_motion
	var material := celebration_rim.material as ShaderMaterial
	var speed := .19 if celebration_age < length else .06
	material.set_shader_parameter("phase", 0.0 if reduced else fposmod(celebration_age * speed, 1.0))
	material.set_shader_parameter("strength", celebration_strength() * (.45 if reduced else 1.0))
	queue_redraw()

func celebration_strength() -> float:
	var length := celebration_length()
	# 持续保持阶段的边框流光：只是一层缓慢的低强度循环，不再是一次性庆祝。
	var ambient: float = .26 if (celebration_rim.visible and hold_live()) else 0.0
	if celebration_age >= length:
		return ambient
	var fade: float = 1.0 - smoothstep(length - .34, length, celebration_age) * (1.0 - ambient)
	if not celebration_rim.visible:
		fade = smoothstep(0.0, .42, length - celebration_age)
	return smoothstep(0.0, .18, celebration_age) * fade

## 开发环境固定样本：全部由正式规则拼出，只在本机预览，不碰真实回合与钱包。
const FRUIT_SAMPLES := [
	{"name": "零派彩", "stop": 8, "bets": {0: 100}},
	{"name": "投入1700 获得300", "stop": 8, "bets": {0: 1000, 3: 100, 1: 500, 2: 100}},
	{"name": "投入1700 获得500", "stop": 5, "bets": {0: 1000, 7: 100, 1: 500, 2: 100}},
	{"name": "收支持平", "stop": 8, "bets": {3: 500, 0: 1000}},
	{"name": "投入1700 获得3000", "stop": 8, "bets": {3: 1000, 0: 500, 1: 100, 2: 100}},
	{"name": "幸运送灯", "stop": 9, "bets": {}, "lamp": 1},
	{"name": "幸运送灯 ×120", "stop": 9, "bets": {}, "lamp": 3},
	{"name": "开火车 2 节 · 净亏损", "stop": 9, "special": "train", "cars": 2,
		"bets": {7: 100, 0: 1000, 1: 500, 2: 100}},
	{"name": "开火车 4 节", "stop": 9, "special": "train", "cars": 4, "bets": {}},
	{"name": "开火车 12 节 · 含零金币格", "stop": 9, "special": "train", "cars": 12, "bets": {}},
	{"name": "小三元", "stop": 9, "special": "small_triple", "bets": {}},
	{"name": "大三元", "stop": 9, "special": "large_triple", "bets": {}},
	{"name": "大满贯", "stop": 9, "special": "grand_slam", "bets": {}},
	{"name": "大满贯 · 高额投入", "stop": 9, "special": "grand_slam", "stake": 1000, "bets": {}},
	{"name": "开火车 24 节 · 最长", "stop": 9, "special": "train", "cars": 24, "bets": {}},
	{"name": "左侧鸡太美 · 额外大三元", "stop": 2, "special": "large_triple", "bets": {}},
	{"name": "右侧鸡太美 · 额外小三元", "stop": 4, "special": "small_triple", "bets": {}},
	{"name": "超级大奖 · 全圈派奖", "stop": 3, "special": "chicken_super", "bets": {0: 500, 2: 0, 7: 0}},
]

func sample_round(index: int) -> Dictionary:
	var spec: Dictionary = FRUIT_SAMPLES[index]
	var a := Rules.new_game(Rules.FRUIT, 1)
	a.round_revision = 1
	a.spun = true
	if spec.has("stake"):
		a.stake = int(spec.stake)
	# 样本下注默认全额铺满，个别样本再按真实档位覆盖。
	var bets: Array = Rules.Fruit.EMPTY_BETS.duplicate()
	bets.fill(int(spec.get("stake", Rules.FRUIT_BET_STEP)))
	for actor in spec.get("bets", {}):
		bets[int(actor)] = int(spec.bets[actor])
	var stop := int(spec.stop)
	var id := str(spec.get("special", "lucky_lamp" if spec.has("lamp") else ""))
	var path: Array = [int(spec.lamp)] if spec.has("lamp") else []
	if id == "train":
		path = Rules.Fruit.crossing(stop, int(spec.cars))
	var result := Rules.Fruit.preview(id, bets, 1, stop, path)
	Rules.apply_fruit_result(a, result)
	a["sample_name"] = str(spec.name)
	return a

func preview_fruit_win(sample: int) -> void:
	if not preview_enabled or not motion.is_empty() or fruit_win.active:
		return
	if sample < 0 or sample > FRUIT_SAMPLES.size():
		return
	if fruit_preview.is_empty():
		hidden_before_preview = hold_hidden
	if sample == FRUIT_SAMPLES.size():
		if last_fruit_round.is_empty():
			return
		fruit_preview = last_fruit_round.duplicate(true)
	else:
		fruit_preview = sample_round(sample)
	start_preview_motion()

func preview_award(id: String, bets: Array = Rules.Fruit.EMPTY_BETS, seed_value: int = 1) -> bool:
	if not fruit or not ready_to_act() or fruit_win.active:
		return false
	# 预览用一份「铺满最低注」的样本，让每个奖项都能看到真实金额与真实格位；
	# 这份下注只存在于预览快照里，不扣款、不入账、不写历史。
	var sample_bets := bets
	if Rules.bet_total(sample_bets) == 0:
		sample_bets = Rules.Fruit.EMPTY_BETS.duplicate()
		sample_bets.fill(Rules.FRUIT_BET_STEP)
	var snapshot := Rules.Fruit.preview(id, sample_bets, seed_value, -1, [],
		app.model.camp_goals.fruit_jackpot())
	if snapshot.is_empty() or snapshot.events.is_empty():
		return false
	if fruit_preview.is_empty():
		hidden_before_preview = hold_hidden
	fruit_preview = Rules.new_game(Rules.FRUIT, seed_value)
	Rules.apply_fruit_result(fruit_preview, snapshot)
	fruit_preview.sample_name = Rules.Fruit.config.awards[id].name
	start_preview_motion()
	return true

func start_preview_motion() -> void:
	prior_lamp = int(activity().stop)
	elapsed = 0.0
	lamp_step = 0
	displayed_payout = 0
	last_coin_sound = -1.0
	motion = "spin"
	begin_fruit_round(fruit_preview)
	refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and overlay_open():
		if codex != null:
			codex.close()
		if ledger != null:
			ledger.close()
		get_viewport().set_input_as_handled()
		return
	if overlay_open():
		return
	if not fruit and preview_enabled and motion.is_empty() and not app.modal_open and event.keycode >= KEY_F1 and event.keycode <= KEY_F9:
		preview_reel_win(event.keycode - KEY_F1, event.shift_pressed)
	elif fruit and preview_enabled and event.alt_pressed and event.keycode in [KEY_F1, KEY_F2, KEY_F3] and not app.modal_open:
		preview_fruit_win(15 + event.keycode - KEY_F1)
	elif fruit and preview_enabled and event.keycode >= KEY_F1 and event.keycode <= KEY_F8 and not app.modal_open:
		var sample: int = event.keycode - KEY_F1 + (8 if event.shift_pressed else 0)
		if sample < 15:
			preview_fruit_win(sample)
	elif fruit and preview_enabled and event.keycode == KEY_F9 and not app.modal_open:
		preview_fruit_win(FRUIT_SAMPLES.size())
	elif fruit and event.keycode == KEY_SPACE and can_skip_fruit() and not app.modal_open:
		skip_fruit_win()
	elif not fruit and event.keycode == KEY_SPACE and reel_win.active and not app.modal_open:
		skip_reel_win()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		start()
	else:
		return
	get_viewport().set_input_as_handled()

func preview_reel_win(count: int, alternate := false) -> void:
	if not preview_enabled or not motion.is_empty() or count < 0 or count > 8:
		return
	var samples := ["001001112", "000001112", "000001101", "001000100", "000001010",
		"000000001", "000000010", "000000000", "000000000"]
	var sample: String = "000000112" if count == 2 and alternate else samples[count]
	preview_grid = []
	for symbol in sample:
		preview_grid.append(int(symbol))
	preview_lines = Rules.winning_lines(preview_grid)
	if count == 7:
		# Seven lines cannot occur on this board. Preview the exact layer count only.
		preview_lines.pop_back()
	preview_paid = Rules.reel_payout(int(Rules.schedule.stakes[0]), count)
	reel_win.clear()
	build_reel_hold(preview_lines, preview_paid)
	if not preview_lines.is_empty() and not app.model.state.settings.reduced_motion:
		reel_win.play(preview_lines, preview_paid, int(Rules.schedule.stakes[0]), light_effects, local_shake, preview_grid)
	elif count == 0:
		cue("miss")
	last_signature.clear()
	refresh()

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty():
		return
	if fruit and celebration_age >= 0.0 and not a.paused:
		update_celebration(dt)
	if held_index >= 0:
		if not ready_to_act():
			stop_repeat()
		else:
			repeat_timer -= dt
			if repeat_timer <= 0.0:
				repeat_timer = REPEAT_INTERVAL
				if not change_wager(held_index, 1 if held_button == MOUSE_BUTTON_LEFT else -1):
					stop_repeat()
	if fruit and a.paused and not motion.is_empty():
		skip_fruit_win()
		return
	if fruit and (not motion.is_empty() or fruit_win.active or fruit_fanfare.playing or fruit_voice.playing or (fruit_accent != null and fruit_accent.playing)):
		update_fruit_audio()
	if not motion.is_empty() and not a.paused:
		elapsed += dt
		if not app.model.state.settings.reduced_motion:
			if fruit:
				while lamp_step < lamp_beats.size() and elapsed >= lamp_beats[lamp_step]:
					lamp_step += 1
				gifts_shown = revealed_gifts()
				if fruit_audio_enabled():
					play_fruit_events()
					play_fruit_voice()
					_tick_fruit_accents()
			else:
				while stops_played < reel_stop_times.size() and elapsed >= reel_stop_times[stops_played]:
					reel_col_stop_at[stops_played] = elapsed
					cue("reel_stop", 1.0 + float(stops_played) * .13)
					stops_played += 1
				if stops_played == 2 and reel_tease > 0:
					var tick_gap := .085 if reel_tease == 2 else .115
					if reel_tease_tick_at < 0.0 or elapsed - reel_tease_tick_at >= tick_gap:
						reel_tease_tick_at = elapsed
						cue("reel_tease_hot" if reel_tease == 2 else "reel_tease_tick",
							1.0 + minf(.55, float(reel_tease_step) * .065))
						reel_tease_step += 1
		if elapsed >= duration or app.model.state.settings.reduced_motion:
			finish_motion()
	elif not fruit and reel_win.active:
		if app.model.state.settings.reduced_motion or a.paused:
			skip_reel_win()
		else:
			reel_win.advance(dt)
			displayed_payout = reel_win.shown_amount() if reel_win.active else (
				preview_paid if not preview_grid.is_empty() else int(a.paid))
	elif fruit and fruit_win.active:
		if app.model.state.settings.reduced_motion or a.paused:
			skip_fruit_win()
			return
		fruit_win.advance(dt)
		if fruit_win.banked:
			# 多次派奖的钱在追光阶段就逐笔到账了，庆祝不再重数一遍。
			displayed_payout = int(fruit_round().paid)
		else:
			count_coins(fruit_win.arrived, fruit_win.time)
		if not fruit_win.active:
			begin_celebration(fruit_round())
	if fruit:
		sync_console(fruit_round())
	refresh()
	advance_hold(dt)

## 持续灯光只用一个轻量时钟：24 Hz 重绘一次，不推进回合、不重发任何演出。
func advance_hold(dt: float) -> void:
	if not fruit:
		if not reel_hold_live() or reel_hold_tier < 2 or app.model.state.settings.reduced_motion:
			reel_hold_tick = 0.0
			return
		reel_hold_age += dt
		reel_hold_tick += dt
		if reel_hold_tick < HOLD_TICK:
			return
		reel_hold_tick = 0.0
		if reel_glass != null:
			reel_glass.queue_redraw()
		if reel_effects != null:
			reel_effects.queue_redraw()
			reel_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()
		return
	if not hold_live() or app.model.state.settings.reduced_motion:
		hold_tick = 0.0
		return
	hold_age += dt
	hold_tick += dt
	if hold_tick < HOLD_TICK:
		return
	hold_tick = 0.0
	queue_redraw()

## 高阈值听牌判定（纯读已提交前两列，零改动随机结果）：
## 仅当前两列 6 格全同色（冲刺 6~8 线满盘，返回 2）或至少 1 竖线且潜在连线 >= 4（冲刺 4+ 线高倍，返回 1）才听牌。
static func reel_tease_level(grid: Array) -> int:
	if grid.size() < 9:
		return 0
	var c0_line: bool = grid[0] == grid[3] and grid[3] == grid[6]
	var c1_line: bool = grid[1] == grid[4] and grid[4] == grid[7]
	if c0_line and c1_line and grid[0] == grid[1]:
		return 2
	var potential := int(c0_line) + int(c1_line)
	if grid[0] == grid[1]:
		potential += 1
	if grid[3] == grid[4]:
		potential += 1
	if grid[6] == grid[7]:
		potential += 1
	if grid[0] == grid[4]:
		potential += 1
	if grid[6] == grid[4]:
		potential += 1
	return 1 if (c0_line or c1_line) and potential >= 4 else 0

func build_reel_hold(lines: Array, paid: int) -> void:
	clear_reel_hold()
	if lines.is_empty() or paid <= 0:
		return
	reel_hold_active = true
	reel_hold_lines = lines.duplicate(true)
	reel_hold_line_indices.clear()
	for line in lines:
		var idx := ReelWinEffect.line_index_of(line)
		if idx >= 0:
			reel_hold_line_indices.append(idx)
	reel_hold_tier = int(ReelWinEffect.Profile.for_lines(lines.size()).get("tier", 1))
	reel_hold_mult = ReelWinEffect.format_multiplier(lines.size())

func clear_reel_hold() -> void:
	reel_hold_active = false
	reel_hold_age = 0.0
	reel_hold_tick = 0.0
	reel_hold_lines.clear()
	reel_hold_line_indices.clear()
	reel_hold_tier = 0
	reel_hold_mult = ""

func reel_hold_live() -> bool:
	return not fruit and reel_hold_active and motion.is_empty() and (reel_win == null or not reel_win.active)

func reel_is_teasing() -> bool:
	return not fruit and motion == "spin" and stops_played == 2 and reel_tease > 0 and not app.model.state.settings.reduced_motion

static func fruit_lamp_beats(steps: int) -> PackedFloat32Array:
	const RUN_UP_STEPS = 6
	const BRAKE_STEPS = 8
	var times := PackedFloat32Array(SPIN_PICKUP_BEATS)
	var cruise_steps := steps - times.size() - RUN_UP_STEPS - BRAKE_STEPS - SPIN_CLOSING_BEATS.size()
	for i in range(1, RUN_UP_STEPS + 1):
		var progress := ease(float(i) / RUN_UP_STEPS, .62)
		times.append(lerpf(SPIN_PICKUP_BEATS[-1], CRUISE_START, progress))
	for i in range(1, cruise_steps + 1):
		times.append(lerpf(CRUISE_START, CRUISE_END, float(i) / cruise_steps))
	for i in range(1, BRAKE_STEPS + 1):
		var progress := float(i) / BRAKE_STEPS
		times.append(lerpf(CRUISE_END, 2.84, lerpf(progress, progress * progress, .65)))
	times.append_array(PackedFloat32Array(SPIN_CLOSING_BEATS))
	return times

func fruit_audio_enabled() -> bool:
	return DisplayServer.get_name() != "headless" and app.audio.volume > 0.0

func prepare_fruit_round(a: Dictionary) -> void:
	award_times.clear()
	fruit_events = [[0.0, Sounds.FRUIT_SPIN, 1.0]]
	next_fruit_event = 0
	var flash := draw_flash_time()
	var stop_cue := Sounds.FRUIT_DRAW if flash > 0.0 else sounds.clip("lamp_stop")
	fruit_events.append([SPIN_TIME, stop_cue, 1.0])
	duration = SPIN_TIME + maxf(STOP_BEAT, flash)
	if a.special.is_empty():
		return
	var events: Array = a.fruit_result.events
	reveal_at = duration
	voice_at = reveal_at + .09
	var first_voice := voice_at
	# 「幸运派奖」已永久静音：这里不会排队，也不会留下等待时间。
	if int(a.stop) in Rules.draw_cells():
		first_voice = queue_fruit_voice("bonus_trigger", first_voice)
	first_voice = queue_fruit_voice(voice_kind, first_voice)
	# 揭晓停留属于奖项演出本身：有语音就等语音播完，没有语音只留标题时间。
	# V4.1 不再按等级整体乘 2。
	var quiet := first_voice <= voice_at + .001
	awards_at = maxf(reveal_at + SPECIAL_TITLE_TIME, first_voice + (VOICE_TAIL if quiet else 0.0))
	if voice_kind == "train":
		awards_at += TRAIN_DEPARTURE_FLASH_TIME
	duration = awards_at
	for entry in events:
		if entry.compound:
			continue
		if int(entry.order) > 0:
			# 每段之间留一点呼吸：上一段的收尾光效在这里自然消散。
			duration = queue_fruit_voice(entry.id, duration + AWARD_TRANSITION)
		if entry.id == "jackpot":
			direct_at = duration + JACKPOT_LIGHT
			fruit_events.append([direct_at, Sounds.FRUIT_AWARDS[0][2], 1.0])
			duration = direct_at + JACKPOT_TAIL
		elif entry.id in ["train", Rules.CHICKEN_SUPER]:
			prepare_train(entry.path.size(), entry.id == "train")
		elif entry.id == "lucky_lamp":
			prepare_ordinary_chase()
		else:
			prepare_special_hits(entry.id, entry.path.size())
	if not award_times.is_empty():
		# 派奖完成的那一下「收尾音」：小奖短促、大奖带低音底。
		var done: float = award_times.back().z
		var big: bool = not events.is_empty() and int(events[0].level) >= 3
		fruit_events.append([done + .05, sounds.clip("award_done_big" if big else "award_done"), 1.0])

func queue_fruit_voice(id: String, at: float) -> float:
	var clip := narrator.stream(id) if fruit_audio_enabled() else null
	if clip == null:
		return at
	voice_cues.append([at, clip])
	return at + clip.get_length() + VOICE_TAIL

## 开火车 / 超级大奖：每节车厢 0.70 s 匀速行进。
## `train_landings()` 是灯位与整段音轨共用的唯一一份落点数据。
func prepare_train(count: int, train: bool) -> void:
	var segment_start := duration
	var landings := train_landings(count)
	for index in range(count):
		var landing := segment_start + landings[index]
		award_times.append(Vector3(duration, duration, landing))
		duration = landing
	fruit_events.append([segment_start, sounds.train_track(count, train, landings), 1.0])
	duration += AWARD_HOLD + AWARD_DISSIPATE

## 开火车每格的相对落点：只由格数决定，整段匀速。
## 音轨里的「啪」也按这一份落点写入，灯位与声音不会各自算一遍。
static func train_landings(count: int) -> PackedFloat32Array:
	var times := PackedFloat32Array()
	for index in range(count):
		times.append(AWARD_PATH_STEP * float(index + 1))
	return times

## 多格灯序奖：每格 0.60 s，最后一格落地后统一保留完成阶段与消散阶段。
## 格数直接从真实快照的路径长度取，不硬编码任何奖项的格数。
func prepare_special_hits(_id: String, count: int) -> void:
	for index in range(count):
		var landing := duration + AWARD_CELL_STEP
		award_times.append(Vector3(duration, duration, landing))
		fruit_events.append([landing, Sounds.FRUIT_AWARDS[mini(index, 1)][2], 1.0])
		duration = landing
	duration += AWARD_HOLD + AWARD_DISSIPATE

## 幸运送灯：只保留跑灯追光（横跨机台的连线光束已在 V4.1 删除）。
## 核心跑灯时长压到原来的 70%，起飞与行进按真实采样长度分配；
## 播放速率仍是 `AWARD_CHASE_RATE`，命中音仍是原速原调（不降调、不变速）。
func prepare_ordinary_chase() -> void:
	var clips: Array = Sounds.FRUIT_AWARDS[0]
	var spawn: float = clips[0].get_length() / AWARD_CHASE_RATE
	var travel: float = clips[1].get_length() / AWARD_CHASE_RATE
	var core: float = (spawn + travel) * LUCKY_LAMP_SCALE
	var takeoff: float = duration + core * spawn / maxf(.001, spawn + travel)
	var landing: float = duration + core
	fruit_events.append([duration, clips[0], AWARD_CHASE_RATE])
	fruit_events.append([takeoff, clips[1], AWARD_CHASE_RATE])
	award_times.append(Vector3(duration, takeoff, landing))
	fruit_events.append([landing, clips[2], 1.0])
	# 命中音 0.31 s，落在完成保持里播完，不再额外留一段消散。
	duration = landing + AWARD_HOLD

func update_fruit_audio() -> void:
	var volume := float(app.audio.volume)
	var duck := -4.0 if fruit_voice.playing else 0.0
	voice_duck = duck
	var gain := linear_to_db(maxf(volume, .0001))
	fruit_phase.volume_db = gain + duck
	fruit_fanfare.volume_db = gain
	fruit_voice.volume_db = gain
	if fruit_accent != null:
		fruit_accent.volume_db = gain + duck - 1.5
	if volume <= 0.0:
		if motion == "spin" and voice_at >= 0.0 and elapsed >= voice_at:
			stop_fruit_voice()
		fruit_phase.stop()
		fruit_fanfare.stop()
		if fruit_accent != null:
			fruit_accent.stop()

func play_fruit_accent(cue_name: String, pitch: float = 1.0) -> void:
	if not fruit_audio_enabled() or fruit_accent == null or app.model.state.settings.reduced_motion:
		return
	fruit_accent.stream = sounds.clip(cue_name)
	fruit_accent.pitch_scale = pitch
	fruit_accent.volume_db = linear_to_db(float(app.audio.volume)) + voice_duck - 1.5
	fruit_accent.play()

func _tick_fruit_accents() -> void:
	var a := fruit_round()
	if int(a.get("paid", 0)) <= 0:
		return
	if reveal_at >= 0.0 and not reveal_accent_played and elapsed >= reveal_at:
		reveal_accent_played = true
		if FruitWinEffect.max_award_level(a) >= 3:
			play_fruit_accent("hit_heavy", 1.0)
	if direct_at >= 0.0 and not direct_accent_played and elapsed >= direct_at:
		direct_accent_played = true
		play_fruit_accent("hit_heavy", 1.14)
	while last_accent_gift < gifts_shown:
		if fruit_award(last_accent_gift) > 0 and last_accent_gift < a.gifts.size():
			var lamp := int(a.gifts[last_accent_gift])
			var mult := int(Rules.TRACK[lamp][1]) if lamp >= 0 and lamp < Rules.TRACK.size() else 0
			if mult >= 30:
				play_fruit_accent("hit_heavy", 1.0 + minf(.24, float(last_accent_gift) * .03))
			else:
				play_fruit_accent("hit_climb", minf(1.65, 1.0 + float(last_accent_gift) * .065))
		last_accent_gift += 1

func play_fruit_events() -> void:
	var event: Array = []
	while next_fruit_event < fruit_events.size() and elapsed >= fruit_events[next_fruit_event][0]:
		event = fruit_events[next_fruit_event]
		next_fruit_event += 1
	if event.is_empty():
		return
	var stream: AudioStreamWAV = event[1]
	var rate: float = event[2]
	var offset: float = (elapsed - event[0]) * rate
	if offset < stream.get_length():
		fruit_phase.stream = stream
		fruit_phase.pitch_scale = rate
		# 播报期间把机台音效压低 4dB，让语音自己站出来，而不是整体拉高音量。
		fruit_phase.volume_db = linear_to_db(float(app.audio.volume)) + voice_duck
		fruit_phase.play(offset)

func play_fruit_voice() -> void:
	if not fruit_audio_enabled():
		return
	while next_voice_cue < voice_cues.size() and elapsed >= voice_cues[next_voice_cue][0]:
		var event: Array = voice_cues[next_voice_cue]
		next_voice_cue += 1
		var clip: AudioStream = event[1]
		var offset: float = elapsed - float(event[0])
		if offset >= clip.get_length():
			continue
		voice_duck = -4.0
		fruit_voice.stream = clip
		fruit_voice.pitch_scale = 1.0
		fruit_voice.volume_db = linear_to_db(float(app.audio.volume))
		fruit_voice.play(offset)

func stop_fruit_voice() -> void:
	next_voice_cue = voice_cues.size()
	voice_duck = 0.0
	fruit_voice.stop()

func count_coins(amount: int, clock: float) -> void:
	# The model has already credited the result. This counter controls presentation only.
	if CoinCount.should_tick(displayed_payout, amount, int(fruit_round().paid), clock - last_coin_sound):
		cue("coin_count", CoinCount.tick_pitch(amount, int(fruit_round().paid)))
		last_coin_sound = clock
	displayed_payout = amount

## 下注台的重绘闸门：只比较会改变画面的量，不比较演出时钟。
func sync_console(a: Dictionary) -> void:
	if console_layer == null:
		return
	var bets: Array = a.staked if motion == "spin" else a.repeat_bets
	var key := [Rules.bet_total(bets), bets.hash(), available_amount(), motion, hover_index,
		held_index, can_skip_fruit(), ready_to_act(), font_size_bonus, fruit_preview.hash(), int(a.spun)]
	if key == console_key:
		return
	console_key = key
	console_layer.queue_redraw()

func refresh() -> void:
	var a := activity()
	var allowed := ready_to_act()
	var signature := [available_amount(), a.stake, a.stop, a.paid, a.spun, a.repeat_bets.hash(), allowed, motion,
		[fruit_win.active, displayed_payout, fruit_preview.hash(), display_jackpot(), hover_index, held_index,
			hold.size(), hold_hidden] if fruit else [],
		[reel_win.active, preview_grid.hash(), preview_paid] if not fruit else [],
		app.model.state.settings.reduced_motion]
	if signature == last_signature and motion.is_empty() and (not fruit_win.active if fruit else not reel_win.active):
		return
	last_signature = signature
	counter.text = "金币  %s" % app.model.Economy.format(display_balance())
	details_button.disabled = not allowed or (not fruit and reel_win.active)
	var wallet_pop: float = fruit_win.wallet_pulse() if fruit else reel_win.wallet_pulse()
	counter.pivot_offset = counter.size * .5
	counter.scale = Vector2.ONE * (1.0 + .09 * wallet_pop)
	if fruit:
		var due := Rules.bet_total(a.repeat_bets)
		var skippable := can_skip_fruit()
		start_button.text = ("退出预览" if not fruit_preview.is_empty() else "跳过庆祝") if skippable else "开始"
		start_button.tooltip_text = start_button.text + " · Enter / 空格" if skippable else "开始跑灯 · Enter"
		start_button.disabled = app.modal_open or (not skippable and (not allowed or due == 0 or due > available_amount()))
	else:
		reel_lines = preview_lines if not preview_grid.is_empty() else (
			Rules.winning_lines(a.grid) if motion.is_empty() and a.spun else [])

		start_button.text = tr("跳过庆祝") if reel_win.active else (tr("转动中") if motion == "spin" else tr("摇杆"))
		lever_hit.tooltip_text = tr("跳过庆祝 · Enter / 空格") if reel_win.active else tr("拉摇杆或按 Enter")
		start_button.disabled = not allowed or (not reel_win.active and available_amount() < a.stake)
		lever_hit.disabled = start_button.disabled
		update_reels(a.grid if preview_grid.is_empty() else preview_grid)
		if reel_glass != null:
			reel_glass.queue_redraw()
	queue_redraw()

func update_reels(grid: Array) -> void:
	var shake: Vector2 = reel_win.shake_offset()
	var reduced: bool = app.model.state.settings.reduced_motion
	var hold_glow := reel_hold_live() and not reduced
	for col in range(3):
		var strip: Control = strips_tiles[col][0].get_parent()
		strip.position = REEL_ORIGIN + Vector2(col * REEL_STEP.x, 0) + REEL_SHIFT - ReelCabinet.GLASS.position + shake
		var extra_steps := (6 if reel_tease == 2 else 4) if col == 2 and reel_tease > 0 else 0
		var steps := 9 + 3 * col + extra_steps
		var travel := float(steps)
		var bounce_y := 0.0
		if motion == "spin":
			var delay := .10 * float(col)
			var stop_t := reel_stop_times[col]
			var t := clampf((elapsed - delay) / maxf(.05, stop_t - delay), 0.0, 1.0)
			if col == 2 and reel_tease > 0:
				travel *= 1.0 - pow(1.0 - t, 2.5)
			else:
				travel *= Tween.interpolate_value(0.0, 1.0, t, 1.0, Tween.TRANS_QUART, Tween.EASE_OUT)
			if not reduced and reel_col_stop_at[col] >= 0.0:
				var b_age := elapsed - reel_col_stop_at[col]
				if b_age >= 0.0 and b_age < .15:
					var bp := b_age / .15
					bounce_y = sin(bp * PI * 1.35) * 5.2 * (1.0 - bp)
		var whole := int(floor(travel))
		for i in range(4):
			var tile: Panel = strips_tiles[col][i]
			var row := i - 1
			tile.visible = motion == "spin" or row >= 0
			var index := row - whole
			var final_row := index + steps
			var symbol := posmod(index + col * 7, portraits.size())
			if motion == "spin" and index >= 0 and index < 3:
				symbol = int(prior_grid[index * 3 + col])
			if final_row >= 0 and final_row < 3:
				symbol = int(grid[final_row * 3 + col])
			tile.position.y = (row + fposmod(travel, 1.0)) * REEL_SIZE.y + bounce_y
			var icon: TextureRect = tile.get_child(0)
			var rim: Panel = tile.get_child(1)
			var face: ReelTile = reel_faces[col][i]
			var cell := row * 3 + col
			var highlight := 0.0
			var dim := 0.0
			var bounce := 1.0
			if row >= 0 and motion.is_empty():
				if reel_win.active:
					highlight = reel_win.rim_for(cell)
					dim = reel_win.dim_for(cell)
					bounce = reel_win.symbol_scale(cell)
				elif hold_glow:
					var in_win := reel_hold_lines.any(func(line): return cell in line)
					if in_win:
						highlight = .46 + .16 * sin(reel_hold_age * 3.0 + float(cell))
					else:
						dim = .22
				elif reduced and reel_lines.any(func(line): return cell in line):
					highlight = .55
			if icon.texture != portraits[symbol]:
				icon.texture = portraits[symbol]
				face.apply(symbol)
			icon.scale = Vector2.ONE * bounce
			icon.material.set_shader_parameter("dim", dim)
			rim.visible = highlight > 0.0
			rim.modulate.a = highlight
			tile.self_modulate = Color.WHITE.lerp(Color("8b886c"), dim)
			face.modulate = Color.WHITE.lerp(Color("9a9480"), dim * .85)
	reel_effects.queue_redraw()
	reel_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

## SubViewport 内部光效层：依次绘制第 3 列听牌光框、荣誉保持态微光连线、与中奖主特效。
func draw_reel_effects_layer() -> void:
	if reel_is_teasing():
		var col_x := REEL_ORIGIN.x + 2.0 * REEL_STEP.x
		var col_rect := Rect2(col_x, REEL_ORIGIN.y, REEL_TILE_SIZE.x, REEL_STEP.y * 2.0 + REEL_TILE_SIZE.y)
		var pulse := .55 + .45 * sin(elapsed * (24.0 if reel_tease == 2 else 15.0))
		var rim_col := Color("ff7638", .46 + .48 * pulse) if reel_tease == 2 else Color("ffd45c", .38 + .42 * pulse)
		reel_effects.draw_rect(col_rect.grow(1.5), rim_col, false, 4.8 if reel_tease == 2 else 3.2)
		var sweep_y := col_rect.position.y + fposmod(elapsed * 420.0, col_rect.size.y)
		var glow_band := Rect2(col_rect.position.x, clampf(sweep_y - 24.0, col_rect.position.y, col_rect.end.y - 12.0), col_rect.size.x, 36.0)
		reel_effects.draw_rect(glow_band, Color("ff9842" if reel_tease == 2 else "ffe682", .24))
	elif reel_hold_live() and not app.model.state.settings.reduced_motion:
		for i in range(reel_hold_lines.size()):
			var line: Array = reel_hold_lines[i]
			var pts := PackedVector2Array()
			for cell in line:
				pts.append(reel_win.point_for(int(cell)))
			var alpha := .30 + .12 * sin(reel_hold_age * 2.8 + float(i) * .7)
			reel_effects.draw_polyline(pts, Color("ffd452", alpha * .42), 6.5, true)
			reel_effects.draw_polyline(pts, Color("fff6c4", alpha * .92), 2.0, true)
		if reel_hold_tier >= 3:
			var glass_local := Rect2(ReelCabinet.GLASS.position - REEL_SHIFT, ReelCabinet.GLASS.size)
			var rim_a := .24 + .12 * sin(reel_hold_age * 3.2)
			reel_effects.draw_rect(glass_local.grow(-2.5), Color("ffda5c", rim_a), false, 3.2)
	reel_win.draw_reel_light(reel_effects)

# ---------------------------------------------------------------- 24 格锚点
# 第三阶段只需要这几个函数：格子矩形、格子中心、灯珠位置、玻璃层矩形、粒子层矩形。

func lamp_position(index: int) -> Vector2:
	if index < 7:
		return Vector2(index, 0)
	if index < 12:
		return Vector2(6, index - 6)
	if index < 19:
		return Vector2(18 - index, 6)
	return Vector2(0, 24 - index)

func lamp_rect(index: int) -> Rect2:
	return (CELL_RECTS[index % CELL_RECTS.size()] as Rect2).grow(-2.05)

func lamp_center(index: int) -> Vector2:
	return lamp_rect(index).get_center()

func lamp_bulb(index: int) -> Vector2:
	# 灯珠落在右上角，和参考格位切图里的灯位一致（约 88% 宽、22% 高）。
	var rect := lamp_rect(index)
	return rect.position + Vector2(rect.size.x * .885, rect.size.y * .24)

## 灯箱内的玻璃层：覆盖面板但避开金属外框。
func lamp_glass_rect(index: int) -> Rect2:
	return lamp_rect(index).grow_individual(-2.6, -2.3, -3.1, -3.6)

## 第三阶段挂粒子的区域：整格再往外放 6px，允许光溢出到相邻格之间。
func lamp_fx_rect(index: int) -> Rect2:
	return lamp_rect(index).grow(6.0)

## 有序路径：0..23 从左上顺时针。开火车与追光都使用这个顺序。
func track_order() -> Array:
	return range(Rules.TRACK.size())

func highlight() -> int:
	var a := fruit_round()
	if motion != "spin":
		# 改注后关闭跑灯头，静态中奖框独立保留。
		if hold_hidden:
			return -1
		if Rules.is_continuous_award(a) and not a.gifts.is_empty():
			return int(a.gifts[-1])
		return int(a.stop)
	if elapsed >= SPIN_TIME:
		var gifts := revealed_gifts()
		return int(a.gifts[gifts - 1]) if gifts > 0 else int(a.stop)
	var count := Rules.TRACK.size()
	return posmod(maxi(0, prior_lamp) + lamp_step, count)

func revealed_gifts() -> int:
	if motion.is_empty():
		return 0 if hold_hidden else fruit_round().gifts.size()
	var count := 0
	for timing in award_times:
		if elapsed < timing.z:
			break
		count += 1
	return count

func revealed_gift_lamps() -> Array:
	return fruit_round().gifts.slice(0, revealed_gifts())

## 某一格在表现层应显示的金额（已被钱包上限截断，只用于展示）。
func fruit_award(index: int) -> int:
	var amounts: PackedInt32Array = fruit_awards if motion == "spin" or fruit_win.active \
		else FruitWinEffect.awards(fruit_round())
	return amounts[index] if index >= 0 and index < amounts.size() else 0

## 已经揭晓并入账的真实派彩之和。多次派奖时它就是累计金额。
func fruit_shown_total() -> int:
	var a := fruit_round()
	var count: int = a.gifts.size() if motion.is_empty() else revealed_gifts()
	var total := Rules.chicken_base(a)
	if a.special == "jackpot" and (motion.is_empty() or (direct_at >= 0.0 and elapsed >= direct_at)):
		total += int(a.fruit_result.events[0].direct_paid)
	for i in range(mini(count, a.gifts.size())):
		total += fruit_award(i)
	return total

## 本轮已经到账、但还没演给玩家看的金额。展示余额把它扣掉，不提前剧透结果。
func fruit_pending() -> int:
	if not fruit or not fruit_preview.is_empty():
		return 0
	var a := activity()
	if a.is_empty() or not a.spun or a.paused:
		return 0
	var paid := int(a.paid)
	var shown := 0
	if motion == "spin":
		shown = fruit_shown_total() if not a.special.is_empty() and elapsed >= SPIN_TIME else 0
	elif fruit_win.active:
		shown = maxi(fruit_win.arrived, fruit_shown_total())
	else:
		shown = paid
	return maxi(0, paid - shown)

## 顶部余额是真实钱包减去「尚未演出」的派彩：只影响读数，不参与任何判定。
func display_balance() -> int:
	return maxi(0, available_amount() - fruit_pending())

func display_jackpot() -> int:
	var a := fruit_round()
	if motion == "spin" and a.has("fruit_result") and fruit_preview.is_empty():
		return int(a.fruit_result.pool_before)
	return app.model.camp_goals.fruit_jackpot()

func visible_award() -> Dictionary:
	var a := fruit_round()
	if not a.has("fruit_result") or a.fruit_result.events.is_empty():
		return {}
	if motion.is_empty():
		return a.fruit_result.events.back()
	var index := 0
	var current: Dictionary = a.fruit_result.events[0]
	for entry in a.fruit_result.events:
		if not entry.path.is_empty():
			if elapsed < award_times[index].x:
				break
			current = entry
			index += entry.path.size()
	return current

func draw_flash_time() -> float:
	var a := fruit_round()
	var draw_stop: bool = int(a.stop) in Rules.draw_cells() or a.special == "train"
	return Sounds.FRUIT_DRAW.get_length() if draw_stop else 0.0

func draw_flash_strength() -> float:
	var age := elapsed - SPIN_TIME
	if motion.is_empty() or age < 0.0 or draw_flash_time() <= 0.0:
		return -1.0
	if voice_kind == "train" and elapsed >= awards_at - TRAIN_DEPARTURE_FLASH_TIME and elapsed < awards_at:
		var departure_age := elapsed - (awards_at - TRAIN_DEPARTURE_FLASH_TIME)
		return flash_on_beats(departure_age, TRAIN_DEPARTURE_FLASH_ONSETS, .09, .21)
	if age < draw_flash_time():
		if age < DRAW_FLASH_ONSETS[1]:
			return 1.0 - smoothstep(.27, .344, age)
		return flash_on_beats(age, DRAW_FLASH_ONSETS, .145, .211)
	var flight := flight_index()
	if flight >= 0:
		var timing := award_times[flight]
		if elapsed < timing.y:
			var clip_time := (elapsed - timing.x) * AWARD_CHASE_RATE
			if clip_time >= AWARD_SPAWN_NOTE_COUNT * AWARD_SPAWN_NOTE_INTERVAL:
				return 0.0
			var note_age := fposmod(clip_time, AWARD_SPAWN_NOTE_INTERVAL)
			# Keep the rapid pulses softer than the four draw flashes.
			return .42 * (1.0 - smoothstep(.018, .053, note_age))
	return -1.0

static func flash_on_beats(age: float, onsets: Array, hold: float, fade_end: float) -> float:
	var strength := 0.0
	for onset in onsets:
		if age >= onset:
			strength = 1.0 - smoothstep(hold, fade_end, age - onset)
	return strength

func flight_index() -> int:
	if motion.is_empty():
		return -1
	var index := revealed_gifts()
	return index if index < award_times.size() and elapsed >= award_times[index].x else -1

## 返回连续派奖段内的序号。复合奖中火车的第一节也从原始派奖格出发。
func continuous_step(a: Dictionary, flight: int) -> int:
	if Rules.is_continuous_award(a):
		return flight
	if a.has("fruit_result"):
		for entry in a.fruit_result.events:
			if flight < entry.cells.size():
				return flight if entry.id in ["train", Rules.CHICKEN_SUPER] else -1
			flight -= entry.cells.size()
	return -1

func award_route(a: Dictionary, flight: int) -> Vector2i:
	var step := continuous_step(a, flight)
	var first: int = a.gifts[flight - 1] if step > 0 else a.stop
	var count := Rules.TRACK.size()
	var steps := posmod(int(a.gifts[flight]) - first, count)
	# 普通送灯一律选长弧，等距时顺时针。连续派奖严格按已提交的相邻格顺序走。
	if step < 0 and steps < count / 2.0:
		steps -= count
	return Vector2i(first, steps)

func award_distance(route: Vector2i, timing: Vector3, time: float) -> float:
	var progress := clampf(inverse_lerp(timing.y, timing.z, time), 0.0, 1.0)
	return Tween.interpolate_value(0.0, float(absi(route.y)), progress, 1.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)

func lamp_trail(index: int, head: int) -> float:
	if motion != "spin" or elapsed >= SPIN_TIME:
		return 0.0
	var behind := posmod(head - index, Rules.TRACK.size())
	if behind == 0 or behind > 8 or behind > lamp_step:
		return 0.0
	# 余辉衰减得比跑灯快得多：只有紧挨着的两三格还有余光，
	# 否则整圈灯一起亮，玩家就找不到当前灯头了。
	var passed := elapsed - lamp_beats[lamp_step - behind]
	return clampf(1.0 - passed / .34 - float(behind) / 7.0, 0.0, 1.0)

func award_chase(a: Dictionary) -> Vector2i:
	var flight := flight_index()
	if flight < 0 or app.model.state.settings.reduced_motion or continuous_step(a, flight) >= 0:
		return Vector2i(-1, 0)
	var timing := award_times[flight]
	if elapsed < timing.y:
		return Vector2i(-1, 0)
	var route := award_route(a, flight)
	var step := floori(award_distance(route, timing, elapsed)) * signi(route.y)
	return Vector2i(posmod(route.x + step, Rules.TRACK.size()), mini(4, absi(step)) * signi(step))

## 某一格最近一次命中距今多久。派彩格与停灯格共用同一条时间轴。
func fruit_lamp_hit_age(a: Dictionary, lamp: int) -> float:
	if app.model.state.settings.reduced_motion or (motion.is_empty() and not fruit_win.active):
		return -1.0
	var clock := elapsed + (fruit_win.time if fruit_win.active else 0.0)
	var gift: int = a.gifts.find(lamp)
	if gift >= 0 and gift < award_times.size() and clock >= award_times[gift].z:
		return clock - award_times[gift].z
	return clock - SPIN_TIME if lamp == a.stop else -1.0

# ---------------------------------------------------------------- 绘制

func cabinet_style(fill: Color, border: Color, radius: int, width: int = 2) -> StyleBoxFlat:
	var id := [fill, border, radius, width]
	if not styles.has(id):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		styles[id] = style
	return styles[id]

func box(rect: Rect2, fill: Color, border: Color, radius: int = 10, width: int = 2) -> void:
	draw_style_box(cabinet_style(fill, border, radius, width), rect)

## 竖向渐变带：一次多边形，两个颜色，用来做环境光和压暗。
func band(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

func ink(message: String, at: Vector2, points: int, shade: Color = CREAM, width: float = -1, centered: bool = false) -> void:
	ink_on(self, message, at, points, shade, width, centered)

## 同一个排版规则画到指定画布上：下注台是独立的一层，只有内容变化时才重绘。
func ink_on(target: Control, message: String, at: Vector2, points: int, shade: Color = CREAM,
		width: float = -1, centered: bool = false) -> void:
	target.draw_string(app.ui_theme.default_font, at, message,
		HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, width, points + font_size_bonus, shade)

func _draw() -> void:
	draw_count += 1
	if app == null or activity().is_empty():
		return
	if fruit:
		draw_shell_readouts()
		draw_fruit()
	else:
		draw_shell_readouts()
		draw_reels()

## 背景层的全部内容。只在进入机台时画一次。
func paint_backdrop(target: Control) -> void:
	if app == null or activity().is_empty():
		return
	draw_shell(target)

## 摇杆机的机身、符号窗、摇杆底座与控制台底板全部是静态的，一起缓存。
func paint_reel_backdrop(target: Control) -> void:
	ReelCabinet.shell(target, app.ui_theme.default_font, 28 + font_size_bonus)

## 外壳：两个机台共用材质语言，但各有自己的布局与挂件。
## 水果机保持原样；摇杆机走 `s5_reel_cabinet` 的独立结构。
func draw_shell(target: Control) -> void:
	if not fruit:
		paint_reel_backdrop(target)
		return
	# 四段静态壳体：上（遮阳棚+标题+数码窗框）、中（灯区+绿色奖盘）、控制台、底座。
	for strip in [["shell_top_bg", 0], ["shell_middle_bg", 175],
			["shell_console_bg", 695], ["shell_base_bg", SHELL_BASE_Y]]:
		var texture := tex(str(strip[0]))
		if texture != null:
			target.draw_texture_rect(texture,
				Rect2(Vector2(0, float(strip[1]) * REF_SCALE), texture.get_size() * REF_SCALE), false)
	draw_led_frame(target, WALLET_RECT, "持有金币")
	draw_led_frame(target, JACKPOT_RECT, "幸运彩金" if fruit else "本轮派彩")
	draw_side_lamps(target)
	FruitDepth.track_well(target)
	SlotPanel.paint_dial(self, target)
	for index in range(Rules.TRACK.size()):
		FruitDepth.lamp_mount(target, lamp_rect(index), lamp_glass_rect(index),
			int(Rules.TRACK[index][0]) == Rules.REPLAY, index == int(Rules.Fruit.config.center_chicken))
	paint_console_backdrop(target)

## 资源包的外壳上已经有整排暖黄灯，这里不再画程序灯柱。
func draw_side_lamps(_target: Control) -> void:
	pass

## 每帧重绘的读数：数码管数字与调试提示。
func draw_shell_readouts() -> void:
	if not fruit:
		var wp_reel: float = float(reel_win.wallet_pulse()) if reel_win != null else 0.0
		var pp_reel: float = float(reel_win.payout_pulse()) if reel_win != null else 0.0
		var shown_p := reel_shown_payout()
		ReelCabinet.draw_wallet_readout(self, app.model.Economy.format(display_balance()), wp_reel)
		ReelCabinet.draw_payout_readout(self, app.model.Economy.format(shown_p), pp_reel, shown_p > 0)
		return
	var wp := fruit_win.wallet_pulse() if fruit_win != null else 0.0
	if wp > .02:
		Cabinet.box(self, WALLET_RECT.grow(1.5), Color.TRANSPARENT, Color(Color("ffe680"), wp * .85), 14, 2.2)
	var wallet_tint := Color("ff7a3c").lerp(Color("fff2a6"), clampf(wp * .75, 0.0, 1.0))
	draw_led_digits(WALLET_RECT, app.model.Economy.format(display_balance()), wallet_tint, 28 + font_size_bonus)
	var jp_glow := 0.0
	if fruit_round().get("special", "") == "jackpot" and (motion == "spin" and elapsed >= awards_at or fruit_win.active):
		jp_glow = .55 + .45 * sin((elapsed + fruit_win.time) * 12.0)
		Cabinet.box(self, JACKPOT_RECT.grow(1.5), Color.TRANSPARENT, Color(Color("ffe680"), jp_glow * .78), 14, 2.0)
	draw_led_digits(JACKPOT_RECT, jackpot_text(display_jackpot()), Cabinet.AMBER.lerp(Color("fff2a6"), jp_glow * .6), 28 + font_size_bonus)

func jackpot_text(amount: int) -> String:
	var digits_value := str(maxi(0, amount))
	while digits_value.length() < 4:
		digits_value = "0" + digits_value
	return digits_value

## 数码显示牌：直接使用资源包的铭牌与空玻璃，数字用真实数据绘制。
func draw_led_frame(target: Control, rect: Rect2, caption: String) -> void:
	var art := "wallet" if caption == "持有金币" else "jackpot"
	var frame_tex := tex(art)
	if frame_tex != null:
		target.draw_texture_rect(frame_tex, rect, false)
	var glass_tex := tex(art + "_glass")
	if glass_tex != null:
		var glass := led_glass(rect)
		target.draw_texture_rect(glass_tex, glass, false)
		FruitDepth.glass_trim(target, glass)

func led_glass(rect: Rect2) -> Rect2:
	# wallet_glass 289×46、jackpot_glass 253×46，按 0.6 缩放后贴在玻璃孔位。
	var width := 151.7 if rect == WALLET_RECT else 132.8
	return Rect2(rect.position + Vector2(107.1, 6.8), Vector2(width, 24.2))

## 数字窗的动态部分：七段数字。
func draw_led_digits(rect: Rect2, text: String, tint: Color, _points: int) -> void:
	var glass := led_glass(rect)
	var area := glass.grow_individual(-7, -3.5, -7, -3.5)
	FruitDepth.readout(self, tex("led_segments_depth"), area, text, tint, .13)

## 二阶段对外接口：币与彩金的数字窗口，第三阶段的滚动数字直接改这两个区域。
func wallet_window() -> Rect2:
	return WALLET_RECT

func jackpot_window() -> Rect2:
	return JACKPOT_RECT

func draw_reel_glass_layer() -> void:
	ReelCabinet.draw_glass(reel_glass)
	ReelCabinet.draw_lamps_fx(reel_glass, reel_lamp_fx_specs())
	# 荣誉保持态（T2+）：画在黄铜前框之上，居中落在轮窗上边框处，不遮 3×3 棋盘也不被框体遮挡。
	if reel_hold_live() and reel_hold_tier >= 2 and not app.model.state.settings.reduced_motion:
		draw_reel_hold_crest(reel_glass, app.ui_theme.default_font)

func reel_lamp_fx_specs() -> Array:
	var specs: Array = []
	var count := ReelCabinet.LAMP_SRC_CENTERS.size()
	var reduced: bool = app != null and app.model.state.settings.reduced_motion
	for i in range(count):
		var side := 0 if i < 7 else 1
		var row := i % 7
		var power := .52
		var tint := Color("ffe594")
		if reduced:
			power = .62
		elif reel_is_teasing():
			var dist := absf(float(row) - 3.0)
			var wave := .5 + .5 * cos(dist * 1.15 + elapsed * (19.0 if reel_tease == 2 else 12.0))
			power = .28 + .72 * wave
			tint = Color("ff8b47") if reel_tease == 2 else Color("ffdd6b")
		elif motion == "spin":
			var phase := floori(elapsed * 9.0)
			power = .86 if ((row + phase) % 2) == 0 else .14
		elif reel_win != null and reel_win.active:
			var dir := 1.0 if side == 0 else -1.0
			var rw_time: float = float(reel_win.time)
			var rw_tier: int = int(reel_win.tier)
			var rw_burst: float = float(reel_win.burst)
			if rw_tier == 1:
				# 1 线小奖：柔和暖金轻闪 1 下，不跑马追灯，绝不抢大奖风头。
				power = .22 + .46 * sin(PI * clampf(rw_time / .46, 0.0, 1.0))
			elif rw_tier == 2:
				var w2 := .5 + .5 * cos(float(row) * .85 - rw_time * 10.5 * dir)
				power = .32 + .72 * w2
			elif rw_tier >= 4 and rw_time >= rw_burst:
				var w4 := .5 + .5 * cos(float(row) * .78 - rw_time * 15.5 * dir)
				power = .44 + .62 * w4
				tint = MARQUEE_CARNIVAL[(row + floori(rw_time * 11.0) + side * 2) % MARQUEE_CARNIVAL.size()]
			else:
				var w3 := .5 + .5 * cos(float(row) * .82 - rw_time * 13.5 * dir)
				power = .38 + .64 * w3
		elif reel_hold_live() and reel_hold_tier >= 3:
			var wh := .5 + .5 * cos(float(row) * .70 - reel_hold_age * 3.0)
			power = .32 + .44 * wh
		specs.append({"power": power, "tint": tint})
	return specs

func reel_lever_pull() -> float:
	if lever_hit != null and lever_hit.is_pressed():
		return 1.0
	if motion == "spin":
		if elapsed < 0.14:
			return 1.0
		if elapsed < 0.36:
			return 1.0 - smoothstep(0.14, 0.36, elapsed)
	return 0.0

# ---------------------------------------------------------------- 摇杆老虎机
## 3×3 转轮机台：机壳、符号窗、摇杆底座与说明面板都在背景层；
## 每帧只重画会变的东西——摇杆、读数、战报与按键状态。
func draw_reels() -> void:
	var a := activity()
	var preview := not preview_grid.is_empty()
	var font: Font = app.ui_theme.default_font
	var lever_ch: float = float(reel_win.lever_charge) if reel_win != null and reel_win.active else (
		clampf((elapsed - reel_stop_times[1]) / maxf(.1, reel_stop_times[2] - reel_stop_times[1]) * .65, 0.0, .65) if reel_is_teasing() else 0.0)
	var lever_rec: float = float(reel_win.lever_recoil()) if reel_win != null and reel_win.active else 0.0
	var clock: float = float(reel_win.time) if reel_win != null and reel_win.active else (elapsed if motion == "spin" else reel_hold_age)
	# 摇杆：支点锁在底座插口内，拉下时仅杆身透视缩短、球头不变形；充能与发炮时联动发光反冲。
	ReelCabinet.lever(self, reel_lever_pull(), 1.0 if lever_hit.is_hovered() else 0.0, lever_ch, lever_rec, clock, font)
	# 下注条：静态底图与「投入」标签在背景层，这里只重绘七段投入额。
	var short_stake: bool = motion.is_empty() and not preview and available_amount() < a.stake
	ReelCabinet.draw_stake_readout(self, app.model.Economy.format(int(a.stake)), short_stake)
	var hint := "就绪"
	var has_result: bool = motion.is_empty() and (a.spun or preview)
	if reel_is_teasing():
		hint = "🔥 冲刺满盘连线！" if reel_tease == 2 else "⚡ 高倍多线听牌蓄力！"
	elif motion == "spin":
		hint = "转轮转动中…"
	elif short_stake:
		hint = "金币不足"
	elif preview:
		hint = "特效预览"
	var settled: bool = has_result and not reel_win.active
	if settled:
		draw_reel_receipt(font, reel_shown_payout(), short_stake)
	elif not reel_win.active:
		draw_rail(font, hint, short_stake or reel_is_teasing())
	# 左下角 8 张迷你线卡动态点亮（庆祝期逐条点亮，荣誉保持期保持常亮）。
	var lit_cards: PackedInt32Array = reel_win.lit_line_indices if reel_win != null and reel_win.active else (
		reel_hold_line_indices if reel_hold_live() else PackedInt32Array())
	ReelCabinet.draw_lit_paylines(self, font, lit_cards, clock)
	draw_reel_sign(font, "达成 %d 条连线" % reel_lines.size() if has_result else "调整下注", settled or (reel_win != null and reel_win.active))
	draw_reel_keys()

func draw_reel_hold_crest(target: Control, font: Font) -> void:
	var cx := ReelCabinet.WINDOW.get_center().x
	var py := ReelCabinet.WINDOW.position.y + 4.0
	var pill_w := 242.0 if reel_hold_tier >= 5 else (210.0 if reel_hold_tier >= 3 else 178.0)
	var pill := Rect2(cx - pill_w * .5, py - 13.0, pill_w, 26.0)
	var top_col := Color("d9371a") if reel_hold_tier >= 5 else (Color("c96f18") if reel_hold_tier >= 3 else Color("2c7a58"))
	var bot_col := Color("781c0a") if reel_hold_tier >= 3 else Color("174834")
	Cabinet.fill_round(target, pill, 13.0, top_col, bot_col)
	Cabinet.box(target, pill, Color.TRANSPARENT, Color("ffe385"), 13, 2)
	var label := "👑 满盘神迹 · %s 👑" % reel_hold_mult if reel_hold_tier >= 5 else (
		"★ 超级暴击 · %s ★" % reel_hold_mult if reel_hold_tier >= 4 else (
		"★ 多线暴击 · %s ★" % reel_hold_mult if reel_hold_tier >= 3 else
		"⚡ 双线赚翻 · %s ⚡" % reel_hold_mult))
	ReelCabinet.text(target, font, label, pill, 12 + font_size_bonus, Color("fff9d8"))

func reel_shown_payout() -> int:
	if not motion.is_empty():
		return 0
	if reel_win.active:
		return reel_win.shown_amount()
	return preview_paid if not preview_grid.is_empty() else int(activity().paid)

static func reel_result_parts(paid: int) -> PackedStringArray:
	if paid <= 0:
		return PackedStringArray(["本轮未获奖励"])
	return PackedStringArray(["获得", FruitWinEffect.coin_text(paid, false), "金币"])

static func reel_result_text(paid: int) -> String:
	return " ".join(reel_result_parts(paid))

## 停轮且领奖演出已退场。保留原黄铜轨道，中央票窗只放已显示的毛派彩，
## 侧签和单位不参与金额的缩放；未获奖励没有冒充中奖的亮灯。
func draw_reel_receipt(font: Font, paid: int, short_stake: bool) -> void:
	var rail := ReelCabinet.RAIL_INNER
	var words := reel_result_parts(paid)
	var receipt_ink := Color("ffb19a") if short_stake else Color("fff6dc")
	var area := rail.grow_individual(2, 0, 2, 0)
	Cabinet.fill_round(self, area, 5, Color("113837"), Color("092422"))
	if paid <= 0:
		ReelCabinet.text(self, font, words[0], rail, 16 + font_size_bonus,
			receipt_ink if short_stake else Color("d1ded0"))
		for side in [-1, 1]:
			var p := rail.get_center() + Vector2(side * 80, 0)
			draw_line(p, p + Vector2(side * 42, 0), Color("83987a"), 1.0, true)
			draw_circle(p, 2, Color("d5bb7d"), true, -1, true)
		return
	var stub := Rect2(rail.position, Vector2(64, rail.size.y))
	var unit := Rect2(rail.end - stub.size, stub.size)
	var amount := rail.grow_individual(-67, 0, -67, 0)
	var mult_badge := ReelWinEffect.format_multiplier(reel_lines.size())
	if not mult_badge.is_empty():
		var tier_b := int(ReelWinEffect.Profile.for_lines(reel_lines.size()).get("tier", 1))
		var b_top := Color("f25732") if tier_b >= 4 else (Color("e09826") if tier_b >= 2 else Color("346e57"))
		var b_bot := Color("9e1c0a") if tier_b >= 4 else (Color("9c5a12") if tier_b >= 2 else Color("174139"))
		Cabinet.fill_round(self, stub.grow(-1), 4, b_top, b_bot)
		Cabinet.box(self, stub.grow(-1), Color.TRANSPARENT, Color("ffe594", .75), 4, 1)
		ReelCabinet.text(self, font, mult_badge, stub, 14 + font_size_bonus, Color("fff9df"))
	else:
		Cabinet.fill_round(self, stub.grow(-1), 4, Color("346e57"), Color("174139"))
		ReelCabinet.text(self, font, words[0], stub, 15 + font_size_bonus, Color("fff1ce"))
	for seam in [stub.end.x, unit.position.x]:
		draw_dashed_line(Vector2(seam, rail.position.y + 2), Vector2(seam, rail.end.y - 2),
			Color("d6b477"), 1.0, 2.6)
	ReelCabinet.text(self, font, words[2], unit, 14 + font_size_bonus, Color("e6d7ae"))
	var digits := "+" + words[1]
	var points := Cabinet.fit_points(font, digits, amount, 22 + font_size_bonus, 10, 5, 1.0)
	ReelCabinet.text(self, font, digits, amount, points, Color("ffe894") if not short_stake else receipt_ink)

func draw_rail(font: Font, result: String, short_stake: bool) -> void:
	var rail := ReelCabinet.RAIL_INNER
	var tone := Color("ffb19a") if short_stake else ReelCabinet.CREAM_TEXT
	var pts := Cabinet.fit_points(font, result, rail, 16 + font_size_bonus, 11, 6.0, 1.0)
	ReelCabinet.text(self, font, result, rail, pts, tone)

func draw_reel_sign(font: Font, caption: String, settled: bool) -> void:
	var plate := ReelCabinet.SIGN2.grow_individual(-12.0, -10.0, -12.0, -48.0)
	var top := plate.position.y + (0.0 if settled else 4.0)
	ReelCabinet.carved(self, font, caption, Rect2(plate.position.x, top, plate.size.x, 26.0), 14 + font_size_bonus)
	if settled:
		# 按左侧连线图的编号排灯；不从派彩金额反推获奖线。
		var stride: float = plate.size.x / (Rules.LINES.size() + 1.0)
		for i in Rules.LINES.size():
			var p := Vector2(plate.position.x + stride * (i + 1), top + 30.5)
			draw_circle(p + Vector2.DOWN, 3.4, Color("ffdc97"), true, -1, true)
			draw_circle(p, 3.4, Color("633617"), true, -1, true)
			var lit_dot: bool = (reel_win.is_line_lit(i) if reel_win != null and reel_win.active else (Rules.LINES[i] in reel_lines))
			if lit_dot:
				draw_circle(p, 2.5, Color("62f8b4"), true, -1, true)
				draw_circle(p + Vector2.UP, 1.2, Color("fffdc9"), true, -1, true)
	var foot := plate.position.y + (36.0 if settled else 32.0)
	ReelCabinet.carved(self, font, "左键加押 · 右键减押",
		Rect2(plate.position.x, foot, plate.size.x, 20.0), 10 + font_size_bonus,
		ReelCabinet.WOOD_HINT)

func draw_reel_keys() -> void:
	var font: Font = app.ui_theme.default_font
	ReelCabinet.dome_button(self, ReelCabinet.BIG, start_button.text, font, not start_button.disabled,
		1.0 if start_button.is_hovered() else 0.0, start_button.is_pressed(), font_size_bonus)
	ReelCabinet.tag(self, ReelCabinet.TAG, details_button.text, font, not details_button.disabled,
		details_button.is_hovered(), details_button.is_pressed(), font_size_bonus)
	ReelCabinet.small_key(self, ReelCabinet.FUNC[0], effects_key.text, font, true,
		1.0 if effects_key.is_hovered() else 0.0, effects_key.is_pressed(), font_size_bonus)
	ReelCabinet.small_key(self, ReelCabinet.FUNC[1], shake_key.text, font, true,
		1.0 if shake_key.is_hovered() else 0.0, shake_key.is_pressed(), font_size_bonus)

func draw_action_face(rect: Rect2, label: String, button: Button, face: Color, edge: Color) -> void:
	var hover := action_hover == button.text or action_hover == label
	var lift := 1.0 if action_press == label or (button != null and button.is_pressed()) else 0.0
	var top := Cabinet.keycap(self, rect, 8, face, edge, lift, button == null or not button.disabled, 1.0 if hover else 0.0)
	Cabinet.engrave(self, app.ui_theme.default_font, label, top, 15 + font_size_bonus,
		Color("fff4d8") if button == null or not button.disabled else Color("b9b0a0"))

# ---------------------------------------------------------------- 水果机
func draw_fruit() -> void:
	var a := fruit_round()
	var highlighted := highlight()
	var shown_lamps := revealed_gift_lamps()
	var flash := draw_flash_strength()
	var chase := award_chase(a)
	var bets := a.staked as Array if motion == "spin" else a.repeat_bets as Array
	var shake := Vector2.ZERO
	var reduced: bool = app.model.state.settings.reduced_motion
	if not reduced:
		var strike := elapsed + (fruit_win.time if fruit_win.active else 0.0) - SPIN_TIME
		if a.gifts.is_empty() and fruit_grade >= 3 and (motion == "spin" or fruit_win.active):
			shake.x += sin(strike * 95.0) * 3.0 * FruitWinEffect.envelope(strike, .14)
		shake += director.hit_shake() + fruit_win.shake_offset()
	draw_shake = shake
	draw_set_transform(shake)
	draw_marquee_bulbs(a, reduced)
	for i in range(Rules.TRACK.size()):
		draw_lamp(a, i, highlighted, shown_lamps, flash, chase, bets)
	# 路线只通过灯格依次亮起表现。
	director.draw_overlay(self)
	if not reduced:
		fruit_win.draw_sunburst(self)
	draw_set_transform(Vector2.ZERO)
	SlotPanel.draw_plates(self, a, false)
	SlotPanel.draw_screen(self, a)
	if hold_live() and not reduced:
		draw_held_plate_lights()

## 方案 A 两侧跑马灯柱联动：把壳体左右 13 对实体灯泡点活，
## T1 小奖仅柔和暖金齐闪一下致意，不跑马追灯；连灯暖金波浪追跑；Lv.2~3 暖金爆闪；Lv.4 彩虹金狂欢。
func draw_marquee_bulbs(a: Dictionary, reduced: bool) -> void:
	if reduced:
		return
	var mode := 0 # 0: off, 1: award hits, 2: climax gold, 3: climax carnival, 4: hold warm breath, 5: T1 soft wink
	var clock := 0.0
	var fade := 1.0
	if fruit_win.active and fruit_win.level >= 2:
		mode = 3 if fruit_win.level >= 4 else 2
		clock = fruit_win.time
		fade = fruit_win.finish_fade()
	elif fruit_win.active and fruit_win.level == 1 and fruit_win.time < .46:
		mode = 5
		clock = fruit_win.time
	elif motion == "spin" and not a.special.is_empty() and elapsed >= reveal_at and int(a.paid) > 0:
		mode = 1
		clock = elapsed - reveal_at
	elif hold_live() and fruit_grade >= 3 and int(a.paid) > 0:
		mode = 4
		clock = hold_age
	if mode == 0:
		return
	var columns := [MARQUEE_LEFT, MARQUEE_RIGHT]
	for side in range(2):
		var col: Array = columns[side]
		var dir := 1.0 if side == 0 else -1.0
		for i in range(col.size()):
			var pt: Vector2 = col[i]
			var power := 0.0
			var tint := Color("ffe27a")
			if mode == 5:
				# 小奖：仅柔和暖金轻闪 1 次（上限 0.42），给一点“机台亮了”的悦感但绝不喧宾夺主。
				power = .42 * sin(PI * clampf(clock / .46, 0.0, 1.0))
			elif mode == 1:
				var wave := .5 + .5 * cos(float(i) * .85 - clock * 10.5 * dir)
				power = .25 + .75 * wave * wave
				tint = director.current_tint().lightened(.35)
			elif mode == 2:
				var wave := .5 + .5 * cos(float(i) * .78 - clock * 11.5 * dir)
				power = (.35 + .95 * wave * wave) * fade
			elif mode == 3:
				var wave := .5 + .5 * cos(float(i) * .72 - clock * 14.5 * dir)
				power = (.45 + 1.0 * wave * wave) * fade
				tint = MARQUEE_CARNIVAL[(i + floori(clock * 10.0) + side * 2) % MARQUEE_CARNIVAL.size()]
			else:
				var wave := .5 + .5 * cos(float(i) * .65 - clock * 2.6 * dir)
				power = .16 + .32 * wave
			if power <= .04:
				continue
			Cabinet.disc(self, pt, 13.0 + 5.0 * minf(1.0, power), Color(tint, .22 * minf(1.2, power)))
			Cabinet.disc(self, pt, 7.2, Color(tint.lightened(.35), .55 * minf(1.0, power)))
			Cabinet.disc(self, pt, 3.8, Color(1.0, .99, .92, .85 * minf(1.0, power)))

func draw_held_plate_lights() -> void:
	for index in range(hold.plates.size()):
		var id: String = hold.plates[index]
		if not SlotPanel.PLATE_RECTS.has(id):
			continue
		var plate: Rect2 = SlotPanel.PLATE_RECTS[id]
		var pulse := .5 + .5 * cos(TAU * hold_age / HOLD_BULB_PERIOD - index * .6)
		var tint := FruitShow.accent_of(id)
		for side in [-1, 1]:
			var at := plate.get_center() + Vector2(side * (plate.size.x * .5 - 3.0), 0)
			var power := pulse if side < 0 else 1.0 - pulse
			Cabinet.disc(self, at, 8.0, Color(tint, .20 * power))
			Cabinet.disc(self, at, 2.4, Color(tint, .80 * power))


## 格内的椭圆亮斑：把圆按格子的高宽比压扁，光就不会糊到相邻格上。
func cell_ellipse(center: Vector2, radius: float, tint: Color) -> void:
	var squash := clampf(CELL_SIZE.y / maxf(1.0, radius * 2.0), .28, 1.0)
	Cabinet.ellipse(self, center, radius, squash, tint)

## 一格灯箱：金属外框 → 内凹槽 → 印刷面板 → 角色 → 倍率 → 灯珠 → 玻璃。
## 状态只改变灯珠、边框光和内部光晕，面板底色保持稳定。
func draw_lamp(a: Dictionary, index: int, highlighted: int, shown_lamps: Array, flash: float,
		chase: Vector2i, bets: Array) -> void:
	var tile: Array = Rules.TRACK[index]
	var rect := lamp_rect(index)
	var replay: bool = int(tile[0]) == Rules.REPLAY
	var actor: int = -1 if replay else int(tile[0])
	var bet: int = 0 if actor < 0 else int(bets[actor])
	var flashing: bool = index == a.stop and flash >= 0.0
	var head: bool = index == highlighted and not flashing
	var prize: bool = index in shown_lamps
	# 停灯格一直亮到下一局或有效改注：演出期间与结果保持阶段都不熄。
	var parked: bool = index == a.stop and not flashing and result_visible(a) \
		and (motion != "spin" or elapsed >= SPIN_TIME)
	var running: bool = head and motion == "spin" and elapsed < SPIN_TIME
	var locked := prize or parked or (head and motion != "spin")
	var bonus_cell := replay
	var center_chicken := index == int(Rules.Fruit.config.center_chicken)
	var large: bool = index in Rules.Fruit.config.large
	var lamp_age := fruit_lamp_hit_age(a, index)
	var impact_grade := maxi(fruit_grade, 2) if not a.gifts.is_empty() else fruit_grade
	var zero_award := prize and fruit_award(a.gifts.find(index)) == 0
	var continuous := Rules.is_continuous_award(a)
	if zero_award:
		impact_grade = 0
	var zoom := FruitWinEffect.hit_scale(lamp_age, impact_grade)
	var hit_flash := FruitWinEffect.envelope(lamp_age, FruitWinEffect.HIT_TIME) if impact_grade > 0 else 0.0
	var power: float = fruit_win.lamp_power(index)
	var direction := -1 if chase.y < 0 else 1
	var behind := posmod((chase.x - index) * direction, Rules.TRACK.size())
	var chase_light := 1.0 - .18 * behind if chase.x >= 0 and behind <= absi(chase.y) else 0.0
	var trail := lamp_trail(index, highlighted)
	var glow: float = maxf(maxf(power, hit_flash), maxf(chase_light, trail))
	var marked := marked_lamp(index) or (motion == "spin" and prize)
	var dim := 0.0
	if not head and not locked and not flashing and (
			(motion == "spin" and elapsed >= SPIN_TIME and not a.gifts.is_empty()) or fruit_win.active and fruit_grade >= 2):
		dim = .30 * (1.0 - glow)
		if fruit_win.active:
			dim *= fruit_win.finish_fade()
	if not hold.is_empty() and not marked:
		dim = .32
	# 每格的金属框和亚克力底板固定在机壳原位；动态光和符号只画在格内。
	var inner := lamp_glass_rect(index)
	if dim > 0.0:
		var shade := Color(.26, .18, .11, dim * .98)
		Cabinet.fill_round(self, inner, 5.0, shade, shade)
	# 2. 灯箱内部的透光：跑灯青绿、停灯暖金、派奖用奖项配色。
	var award_light: Dictionary = director.cell_light(index) if motion == "spin" else hold_light(index)
	var light_tint := RUN_TINT
	var light_power := 0.0
	if flashing:
		light_tint = Color("ffd873")
		light_power = flash
	elif running:
		light_power = 1.0
	elif not award_light.is_empty():
		light_tint = award_light.tint
		light_power = clampf(float(award_light.glow), 0.0, 1.0)
	elif parked:
		light_tint = Color("8ff0d8") if bonus_cell else STOP_TINT
		light_power = 1.0
	elif trail > .03:
		light_tint = RUN_TINT
		light_power = .26 * pow(clampf(trail, 0.0, 1.0), 2.4)
	if marked:
		light_tint = Color("ffbe37") if award_light.is_empty() else award_light.tint
		light_power = 1.0
	elif zero_award:
		light_power *= .30
	if LAMP_LIGHT and marked:
		# 常亮的灯箱独立于灯珠相位。底光画在角色和倍率下方，避免洗白图案。
		Cabinet.fill_round(self, rect, 6.0, Color("fffac1", .55), Color("ffc332", .42))
		if bonus_cell:
			Cabinet.fill_round(self, inner, 5.0, Color("27a990"), Color("127469"))
		else:
			Cabinet.fill_round(self, inner, 5.0, Color("fffffb"), Color("fff390"))
	elif LAMP_LIGHT and light_power > .01:
		Cabinet.fill_round(self, inner, 6.0, Color(light_tint, .26 * light_power),
			Color(light_tint.darkened(.10), .12 * light_power))
		Cabinet.fill_round(self, Rect2(inner.position + Vector2(1, 1), Vector2(inner.size.x - 2, inner.size.y * .42)),
			5.0, Color(light_tint.lightened(.70), .34 * light_power), Color(light_tint.lightened(.30), 0.0))
		if flashing:
			Cabinet.fill_round(self, inner, 6.0, Color("fff1a5", .48 * flash), Color("ffc24e", .28 * flash))
		elif running:
			Cabinet.box(self, inner, Color.TRANSPARENT, Color(1, 1, .92, .80), 5, 1.4)
	# 派奖格和普通格共用灯箱结构，各自的内容都落在玻璃安全区。
	if not bonus_cell:
		var portrait := portraits[actor]
		var target_height := (26.0 if index in Rules.Fruit.config.small else 32.0)
		target_height *= PORTRAIT_SCALE[clampi(actor, 0, PORTRAIT_SCALE.size() - 1)]
		var extent := minf(portrait_extent(portrait, target_height) * zoom, inner.size.x * .49)
		var shade := Color.WHITE.darkened(dim)
		var at := inner.position + Vector2(inner.size.x * .32, inner.size.y * .52)
		if light_power > .05 and not marked:
			# 背光亚克力：角色后面垫一圈柔和的暗晕，图案边缘在亮面板上仍然清楚。
			Cabinet.ellipse(self, at, extent * .62, .68, Color(0.12, .10, .06, .22 * light_power))
		draw_texture_rect(portrait, fitted_portrait(portrait, at, extent), false, shade)
		draw_multiplier_tag(inner, int(tile[1]), bet > 0 or marked, dim, center_chicken and not marked)
		if center_chicken:
			# 中央鸡太美是超级大奖的入口：一顶极简的铜冠，只做标记。
			var crown := inner.position + Vector2(29, 4)
			draw_colored_polygon(PackedVector2Array([
				crown + Vector2(-8, 0), crown + Vector2(-6, -5), crown + Vector2(-2, -2),
				crown + Vector2(0, -7), crown + Vector2(2, -2), crown + Vector2(6, -5),
				crown + Vector2(8, 0)]), Color("ffd98a", .9))
	else:
		var jewel := inner.position + Vector2(19, inner.size.y * .54)
		draw_colored_polygon(PackedVector2Array([jewel + Vector2(0, -9), jewel + Vector2(7, 0),
			jewel + Vector2(0, 9), jewel + Vector2(-7, 0)]), Color("93e9ca"))
		draw_colored_polygon(PackedVector2Array([jewel + Vector2(0, -6), jewel + Vector2(4, 0),
			jewel + Vector2(0, 6), jewel + Vector2(-4, 0)]), Color("d3ffed"))
		ink("派奖", inner.position + Vector2(29, inner.size.y * .5 + 5),
			11, Color("e0fff1"), inner.size.x - 39, true)
	if marked:
		Cabinet.box(self, inner.grow(1), Color.TRANSPARENT, Color("ffcb29"), 6, 1)
		Cabinet.box(self, inner, Color.TRANSPARENT, Color("ffffda"), 5, 1)
	# 6. 灯珠：右上角，独立灯座 + 灯罩 + 光晕。
	var hold_power := hold_bulb_power(index)
	var bulb_power := hold_power
	if motion == "spin":
		bulb_power = maxf(maxf(power, hit_flash), maxf(chase_light, trail * .34))
		if flashing:
			bulb_power = flash
		elif head or parked or prize:
			bulb_power = 1.0
	var bulb_tint: Color = BEAD_COLORS[index % BEAD_COLORS.size()]
	if bonus_cell:
		bulb_tint = Cabinet.MINT
	if light_power > .2:
		bulb_tint = light_tint.lerp(bulb_tint, .45)
	var socket := lamp_bulb(index)
	if bulb_power <= .04:
		Cabinet.disc(self, socket + Vector2.DOWN * .65, 5.2, Color("ffe2a7"))
		Cabinet.disc(self, socket, 5.0, Color("916034"))
		Cabinet.disc(self, socket, 4.1, Color("301d15"))
		Cabinet.disc(self, socket + Vector2.DOWN * .7, 3.2, Color("573626"))
	else:
		Cabinet.bulb(self, socket, 4.8, bulb_power, bulb_tint.darkened(.7 * (1.0 - minf(1.0, bulb_power))))
	if marked and hold_power > 0.0 and not app.model.state.settings.reduced_motion:
		draw_held_lamp_effect(index, hold_power, bulb_tint)
	if not marked and motion == "spin" and (running or locked or chase_light > .02 or trail > .02):
		var rim := maxf(maxf(1.0 if running else 0.0, .82 if locked else 0.0), maxf(chase_light, trail))
		Cabinet.box(self, rect.grow(1), Color.TRANSPARENT, Color(Cabinet.BRASS_GLOW, .75 * rim), 7, 2)
		Cabinet.box(self, rect.grow(3), Color.TRANSPARENT, Color(Cabinet.AMBER, .16 * rim), 9, 1)
	if hit_flash > 0.0 and impact_grade >= 1:
		var spread := lerpf(1.5, 5.5, 1.0 - hit_flash) if impact_grade == 1 else lerpf(2.0, 8.0, 1.0 - hit_flash)
		var shock := rect.grow(spread)
		var shock_alpha := hit_flash * (.58 if impact_grade == 1 else .75)
		Cabinet.box(self, shock, Color.TRANSPARENT, Color(FruitWinEffect.Gold, shock_alpha), 7, 1.6 if impact_grade == 1 else 2.0)

func draw_held_lamp_effect(index: int, power: float, tint: Color) -> void:
	var glow := smoothstep(.48, 1.0, power)
	if glow <= .0:
		return
	var bulb := lamp_bulb(index)
	var light: Dictionary = hold.cells.get(index, {})
	match str(light.get("award", hold.kind)):
		"nine_lotus", "flower_shower":
			var angle := hold_age * 1.6 + index
			for petal in range(6):
				var at := bulb + Vector2.from_angle(angle + petal * TAU / 6.0) * (5.5 + 2.8 * glow)
				Cabinet.disc(self, at, 1.7, Color(tint.lightened(.35), .78 * glow))
		_:
			Cabinet.disc(self, bulb, 9.0, Color(tint, .23 * glow))

## 倍率像印刷在玻璃面板上的信息：右下角、小字号、带一点刻痕。
func draw_multiplier_tag(inner: Rect2, value: int, backed: bool, dim: float, light_text: bool = false) -> void:
	var text := "×%d" % value
	var font: Font = app.ui_theme.default_font
	var right := inner.end.x - 5
	var width := right - (inner.position.x + inner.size.x * .52)
	var points := Cabinet.fit_points(font, text, Rect2(0, 0, width, 18),
		(10 if value >= 100 else 12) + font_size_bonus, 8, 1.0, 1.0)
	var left := right - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var baseline := inner.end.y - 5
	var tag_color := Color("5b3a16")
	if light_text:
		tag_color = Color("fff2d8")
	elif not backed:
		tag_color = Color("46280c")
	draw_string(font, Vector2(left, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points,
		tag_color.lerp(Color(0.55, .50, .42), dim))


# ---------------------------------------------------------------- 底部控制台
## 控制台的底板、按键孔位、黄铜压条都在资源包的 shell_console 里，这里不再重画。
func paint_console_backdrop(target: Control) -> void:
	FruitDepth.console_well(target)
	for index in range(BET_RECTS.size()):
		FruitDepth.bet_module(target, bet_module_rect(index))
	var seats := tex("button_seats_depth")
	for source: Rect2 in [RULES_ART, CODEX_ART, LEDGER_ART, START_ART]:
		var rect := Rect2(source.position * REF_SCALE, source.size * REF_SCALE)
		source.position.y -= SHELL_BASE_Y
		FruitDepth.action_mount(target, seats, rect, source)

func bet_module_rect(index: int) -> Rect2:
	return (BET_RECTS[index] as Rect2).grow_individual(-2.6, -.5, -2.6, -.9)

## 下注台一整层：状态行 + 八个下注位 + 底部操作键。
func draw_console(a: Dictionary, target: Control) -> void:
	var bets: Array = a.staked if motion == "spin" else a.repeat_bets
	var due := Rules.bet_total(bets)
	var available := available_amount()
	var live := ready_to_act()
	if fruit_preview.is_empty():
		draw_console_status(target, a, due, available, live)
	for i in range(Rules.FRUIT_ACTORS.size()):
		draw_bet_console(target, i, int(bets[i]), due, available, live)
	draw_action_row(target, due, available, live)

## 控制台顶部一行状态：待投入、差额、满额提示。只有一行，不堆说明。
func draw_console_status(target: Control, a: Dictionary, due: int, available: int, live: bool) -> void:
	var text := "下注合计  %s" % app.model.Economy.format(due)
	var tone: Color = Cabinet.BRASS_LIGHT
	if motion == "spin":
		text = "本轮投入  %s 金币" % app.model.Economy.format(Rules.bet_total(a.staked))
	elif due == 0:
		text = "选择下方角色下注 · 左键加押 · 右键减押"
		tone = Color("d8c9a2")
	elif due > available:
		text = "金币不足，还差 %s · 右键减少下注" % app.model.Economy.format(due - available)
		tone = Color("f0a07a")
	elif a.spun:
		text = "下注合计  %s · 按开始再跑一轮" % app.model.Economy.format(due)
	if not live and motion.is_empty():
		tone = tone.darkened(.18)
	draw_status_line(target, text, tone)

func draw_status_line(target: Control, text: String, tone: Color) -> void:
	var rect := CONSOLE_STATUS_RECT
	var font: Font = app.ui_theme.default_font
	var points := 10 + font_size_bonus
	var baseline := rect.get_center().y + (font.get_ascent(points) - font.get_descent(points)) * .5
	target.draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, points, tone)

func draw_bet_console(target: Control, index: int, bet: int, _due: int, _available: int, live: bool) -> void:
	var rect := bet_module_rect(index)
	var on := bet > 0
	var hovered := hover_index == index and live
	var held := held_index == index
	var face := Rect2(rect.position + Vector2(3, 26), rect.size - Vector2(6, 35))
	var base := Rect2(face.position + Vector2(.55, 3.4), face.size + Vector2(.3, .5))
	Cabinet.fill_round(target, base, 5, Color("89603c") if on else Color("513627"), Color("291d15"))
	Cabinet.line(target, Vector2(base.position.x + 6, base.end.y - .9),
		Vector2(base.end.x - 6, base.end.y - .9), Color("bc8f56", .65))
	if held:
		face.position.y += 2.0
	var shade := Color.WHITE
	if not live:
		shade = Color(.92, .9, .86)
	elif held:
		shade = Color(.87, .83, .77)
	elif hovered:
		shade = Color(1.06, 1.05, 1.02)
	FruitDepth.bet_face(target, tex("bet_faces_depth"), index, face, on, shade)
	var glass_rect := FruitDepth.bet_glass(rect)
	FruitDepth.readout(target, tex("led_segments_depth"), glass_rect.grow(-3), str(bet),
		Color("ffb347") if on else Color("ae663b"), .12)
	var icon_rect := Rect2(face.position + Vector2(5, 3.5), Vector2(face.size.x - 10, 31))
	portrait_into(target, portraits[index], icon_rect, Color(1, 1, 1) if live else Color(.93, .91, .86))
	var label: String = Rules.fruit_label(index, app.art)
	var label_area := Rect2(face.position + Vector2(3, 34.5), Vector2(face.size.x - 6, 12))
	var font: Font = app.ui_theme.default_font
	var points := Cabinet.fit_points(font, label, label_area, 10 + font_size_bonus, 8, 1)
	var baseline := label_area.get_center().y + (font.get_ascent(points) - font.get_descent(points)) * .5
	var origin := Vector2(label_area.position.x, baseline)
	target.draw_string(font, origin + Vector2(0, .8), label, HORIZONTAL_ALIGNMENT_CENTER,
		label_area.size.x, points, Color("fff3ce", .44) if on else Color("1c0f08", .9))
	target.draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER,
		label_area.size.x, points, Color("482a12") if on else Color("fff2d2"))

## 把立绘按「可见高度」放进给定框里，保持横宽角色的比例。
func portrait_into(target: Control, portrait: Texture2D, box: Rect2, shade: Color) -> void:
	if portrait == null:
		return
	var size := portrait.get_size()
	var scale := minf(box.size.x / maxf(1.0, size.x), box.size.y / maxf(1.0, size.y))
	var fitted := size * scale
	target.draw_texture_rect(portrait, Rect2(box.get_center() - fitted * .5, fitted), false, shade)

## 底部操作键：开始最大最显眼，其余三个是同一族的次级键。
func draw_action_row(target: Control, due: int, available: int, live: bool) -> void:
	var enabled := live and due > 0 and due <= available and motion.is_empty() and not fruit_win.active
	if can_skip_fruit():
		enabled = true
	draw_art_button(target, RULES_ART, "规则", details_button != null and not details_button.disabled)
	draw_art_button(target, CODEX_ART, "图鉴", live or can_skip_fruit())
	draw_art_button(target, LEDGER_ART, "记录", live or can_skip_fruit())
	draw_art_button(target, START_ART, "开始", enabled)
	if can_skip_fruit():
		# 跳过庆祝时在按钮上沿加一条小提示，贴图上的「开始」保持不动。
		var tag := Rect2(START_RECT.position.x + 52, START_RECT.position.y + 4, 86, 12)
		Cabinet.fill_round(target, tag, 6.0, Color(0.18, .06, .02, .72), Color(0.18, .06, .02, .72))
		target.draw_string(app.ui_theme.default_font, Vector2(tag.position.x, tag.position.y + 9.5),
			"点一下退出预览" if not fruit_preview.is_empty() else "点一下跳过庆祝", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 8, Color("ffe6b2"))

## 按下时让亚克力面向底座下沉，底座和原生点击矩形固定。
func draw_art_button(target: Control, source: Rect2, id: String, enabled: bool) -> void:
	var texture := tex("button_faces")
	if texture == null:
		return
	var shade := Color.WHITE if enabled else Color(.78, .76, .72)
	var rect := Rect2(source.position * REF_SCALE, source.size * REF_SCALE)
	if enabled and action_press == id:
		shade = Color(.87, .82, .76)
		rect.position.y += 1.45
	elif enabled and action_hover == id:
		shade = Color(1.07, 1.06, 1.03)
	source.position.y -= SHELL_BASE_Y
	target.draw_texture_rect_region(texture, rect, source, shade)

## 预览条压在控制台状态行上：这一行本来就是「本轮投入」，预览时让位给提示。
func draw_preview_ribbon(target: Control) -> void:
	var label := "效果预览 · 不扣金币也不计记录 · 空格退出"
	if not fruit_preview.is_empty():
		label = "效果预览 · %s · 不扣金币 · 空格退出" % str(fruit_preview.get("sample_name", "上次真实回合"))
	draw_status_line(target, label, Cabinet.MINT)

# ---------------------------------------------------------------- 兼容旧接口
func lamp_position_of(index: int) -> Vector2:
	return lamp_position(index)

func draw_lamp_frame(rect: Rect2, palette: Array, lit: bool) -> void:
	Cabinet.box(self, rect, Color.TRANSPARENT, palette[0], 6, 3.5 if lit else 2.7)

static func trim_portrait(portrait: Texture2D) -> Texture2D:
	if trimmed_portraits.has(portrait):
		return trimmed_portraits[portrait]
	var sheet := portrait
	var frame := Rect2i(Vector2i.ZERO, Vector2i(portrait.get_size()))
	if portrait is AtlasTexture:
		sheet = portrait.atlas
		frame = Rect2i(portrait.region)
	var image := sheet.get_image()
	if image == null or image.is_empty() or not frame.has_area():
		trimmed_portraits[portrait] = portrait
		return portrait
	var visible := image.get_region(frame).get_used_rect()
	if not visible.has_area():
		trimmed_portraits[portrait] = portrait
		return portrait
	# Use the visible part of the original texture without changing the source resource.
	var trimmed := AtlasTexture.new()
	trimmed.atlas = sheet
	trimmed.region = Rect2(visible.position + frame.position, visible.size)
	trimmed.filter_clip = true
	trimmed_portraits[portrait] = trimmed
	return trimmed

## 按「可见高度」换算绘制尺寸：不同角色的画布比例不一样，只按最长边缩放
## 会让横宽的角色显得明显偏小，所以统一高度、让宽度自适应。
static func portrait_extent(portrait: Texture2D, target_height: float) -> float:
	var size := portrait.get_size()
	return target_height * maxf(size.x, size.y) / maxf(1.0, size.y)

static func fitted_portrait(portrait: Texture2D, center: Vector2, extent: float) -> Rect2:
	var size := portrait.get_size()
	var fitted := size * (extent / maxf(size.x, size.y))
	return Rect2(center - fitted * .5, fitted)

## 单次派彩的角色飞入：从真实停下的灯格升到中央显示器。
func draw_fruit_reveal(lamp: int, age: float, settled: bool) -> void:
	var tile: Array = Rules.TRACK[lamp]
	var portrait := replay_portrait if int(tile[0]) == Rules.REPLAY else portraits[int(tile[0])]
	var destination := Vector2(SlotPanel.PANEL.get_center().x, SlotPanel.PANEL.position.y - 34)
	if fruit_grade <= 1:
		draw_texture_rect(portrait, fitted_portrait(portrait, destination, 34.0), false)
		return
	var progress := 1.0 if settled else smoothstep(FruitWinEffect.REVEAL_START,
		FruitWinEffect.REVEAL_START + FruitWinEffect.REVEAL_TIME, age)
	var center := lamp_center(lamp).lerp(destination, progress)
	center.y -= sin(PI * progress) * 44.0
	var size_start := SMALL_ICON_SIZE if lamp in Rules.Fruit.config.small else LARGE_ICON_SIZE
	# 肖像高度封顶：给标题和主数字留出各自的行，不互相压。
	var size_end: float = minf(FruitWinEffect.LEVELS[fruit_grade].portrait, 52.0)
	var extent := lerpf(size_start, size_end, progress) + 5.0 * FruitWinEffect.envelope(age - .46, .16)
	if age >= FruitWinEffect.REVEAL_START:
		draw_fruit_halo(destination, age - .45)
		draw_texture_rect(portrait, fitted_portrait(portrait, center, extent), false)

func draw_fruit_halo(center: Vector2, age: float) -> void:
	var flash := FruitWinEffect.envelope(age, .36)
	if flash <= 0.0:
		return
	Cabinet.disc(self, center, 30.0, Color(GOLD, flash * .13))
	for i in range(8):
		var direction := Vector2.from_angle(float(i) * TAU / 8.0)
		draw_line(center + direction * 27, center + direction * (35 + i % 3 * 3),
			Color(GOLD, flash * .67), 1.7, true)
