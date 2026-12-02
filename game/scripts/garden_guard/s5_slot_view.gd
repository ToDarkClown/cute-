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
const RewardText = preload("res://scripts/garden_guard/s5_reward_text.gd")
const RoundedPanelClip = preload("res://scripts/garden_guard/shaders/rounded_panel_clip.gdshader")
const CelebrationRim = preload("res://scripts/garden_guard/shaders/slot_celebration_rim.gdshader")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const Codex = preload("res://scripts/garden_guard/s5_fruit_codex.gd")
const Ledger = preload("res://scripts/garden_guard/s5_fruit_ledger.gd")
const FruitShow = preload("res://scripts/garden_guard/s5_fruit_show.gd")

## 整台机台的逻辑画布。窗口按这个比例等比缩放，机台本身不再自己改尺寸。
const CANVAS = Vector2i(760, 720)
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

# ---------------------------------------------------------------- 水果机布局
# 24 格仍然是 7×7 的外圈；每一格都是一只独立的灯箱。
const CELL_ORIGIN := Vector2(26, 178)
const CELL_STEP := Vector2(102, 50)
const CELL_SIZE := Vector2(96, 46)
const BOARD_RECT := Rect2(18, 170, 724, 362)
const CENTER_RECT := Rect2(128, 228, 510, 250)
const SIGN_RECT := Rect2(126, 18, 508, 70)
const WALLET_RECT := Rect2(26, 98, 340, 62)
const JACKPOT_RECT := Rect2(394, 98, 340, 62)
const CONSOLE_RECT := Rect2(18, 536, 724, 176)
const BET_ORIGIN := Vector2(22, 538)
const BET_STEP := 90.0
const BET_SIZE := Vector2(86, 108)
const BET_DIAL := Rect2(5, 22, 76, 26)
const BET_KEY := Rect2(4, 52, 78, 58)
const ACTION_Y := 652.0
const ACTION_H := 56.0
const START_RECT := Rect2(315, 650, 250, 58)
const RULES_RECT := Rect2(75, 652, 110, 52)
const CODEX_RECT := Rect2(195, 652, 110, 52)
const LEDGER_RECT := Rect2(575, 652, 110, 52)
## 印刷面板的底色：同一族奶油色，只做极轻微的冷暖差。
const PANEL_TINTS := [
	Color("f7e6c2"), Color("f4e3c6"), Color("f6ead0"), Color("f3e0bd"),
	Color("f8ead0"), Color("f3e6c8"), Color("f6e2c0"), Color("f5e8cc"),
]
## 八个角色的可见主体大小并不一致，逐项补偿后再统一放进灯箱。
const PORTRAIT_SCALE := [1.0, 1.14, 0.95, 1.0, 1.0, 1.02, 0.94, 0.92]
const LAMP_BULB_INSET := Vector2(-13, 12)

const REEL_SIZE = Vector2(124, 84)
const REEL_STEP = Vector2(132, REEL_SIZE.y)
const REEL_TILE_SIZE = REEL_SIZE - Vector2(0, 4)
const REEL_ICON_SIZE = Vector2(58, 58)
const REEL_ORIGIN = Vector2(26, 137)
const REEL_SHIFT := Vector2(40, 84)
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
const BULB_COLORS := [Color("ff625e"), Color("ffa759"), Color("ffe26b"),
	Color("7ee294"), Color("57cbe9"), Color("b38bfa")]
## 灯箱内部的三种基本光色：跑灯、停灯、派奖各自一眼能分辨。
## 灯箱背光层开关：保留给性能 A/B 与低配降级，正常构建恒为 true。
const LAMP_LIGHT := true
const RUN_TINT := Color("5fe3b0")
const STOP_TINT := Color("f5b23c")
var app: Node
var owner_view: Control
var fruit: bool
var font_size_bonus: int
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
var draw_flash_style: StyleBoxFlat
var portraits: Array[Texture2D] = []
var replay_portrait: Texture2D
var strips_tiles: Array = []
var reel_lines: Array = []
var reel_win: Control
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
## 有效改注后压制上一局结果：只影响表现，不改快照、不改存档。
var hold_hidden := false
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

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	size = Vector2(CANVAS)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fruit = activity().kind == Rules.FRUIT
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
	backdrop = Control.new()
	backdrop.name = "CabinetBackdrop"
	backdrop.size = Vector2(CANVAS)
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	backdrop.z_index = -2
	backdrop.draw.connect(func(): paint_backdrop(backdrop))
	add_child(backdrop)
	owner_view.add_arcade_toolbar(self, CANVAS.x - 24, 12)
	get_window().focus_exited.connect(stop_repeat)
	# 顶部金币读数由数码管绘制；这个 Label 只作为数值镜像，供金币飞行定位与
	# 无障碍读取使用，所以位置对齐数字区但本身不显示。
	counter = app.label(self, "", ledger_origin(), 17)
	counter.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	counter.visible = false
	# 机台是一块固定尺寸的面板：把自身画布裁到木壳以内，
	# 任何演出特效（包括第三阶段的粒子）都不会漏到窗口边缘之外。
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true,
		Rect2(Vector2.ONE * SHELL_INSET, Vector2(CANVAS) - Vector2.ONE * SHELL_INSET * 2.0))
	RenderingServer.canvas_item_set_clip(get_canvas_item(), true)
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
	refresh()

## 金币读数 Label 的锚点：落在金币数码窗的数字区中心。
func ledger_origin() -> Vector2:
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

func set_action_press(id: String) -> void:
	if action_press != id:
		action_press = id
		queue_redraw()

func setup_fruit() -> void:
	draw_flash_style = StyleBoxFlat.new()
	draw_flash_style.set_corner_radius_all(7)
	# 灯格面板与内部透光各用一个可复用的 StyleBox：颜色每帧在变，
	# 但样式对象只有一个，不会因为演出时长而堆积资源。
	for pair in [[lamp_panel_style, 3], [lamp_light_style, 3]]:
		var style: StyleBoxFlat = pair[0]
		style.set_corner_radius_all(pair[1])
		style.set_border_width_all(1)
		style.anti_aliasing = true
	director.setup(self)
	fruit_phase = AudioStreamPlayer.new()
	add_child(fruit_phase)
	fruit_fanfare = AudioStreamPlayer.new()
	add_child(fruit_fanfare)
	fruit_voice = AudioStreamPlayer.new()
	add_child(fruit_voice)
	celebration_rim = ColorRect.new()
	celebration_rim.position = Vector2.ONE * SHELL_INSET
	celebration_rim.size = Vector2(CANVAS) - Vector2.ONE * SHELL_INSET * 2.0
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
	console_layer = ConsoleLayer.new()
	console_layer.name = "ConsoleLayer"
	console_layer.view = self
	console_layer.size = Vector2(CANVAS)
	console_layer.mouse_filter = MOUSE_FILTER_IGNORE
	console_layer.z_index = 1
	add_child(console_layer)
	var bold := FontVariation.new()
	bold.base_font = app.ui_theme.default_font
	bold.variation_embolden = 1.15
	total_label = Label.new()
	total_label.position = SlotPanel.AMOUNT_RECT.position
	total_label.size = SlotPanel.AMOUNT_RECT.size
	total_label.pivot_offset = total_label.size * .5
	total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_label.mouse_filter = MOUSE_FILTER_IGNORE
	total_label.add_theme_font_override("font", bold)
	total_label.add_theme_color_override("font_color", FruitWinEffect.WarmWhite)
	total_label.add_theme_color_override("font_outline_color", Color("523329"))
	total_label.add_theme_constant_override("outline_size", 6)
	total_label.add_theme_color_override("font_shadow_color", Color("231813"))
	total_label.add_theme_constant_override("shadow_offset_y", 3)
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
	for col in range(3):
		var strip := Control.new()
		strip.position = REEL_ORIGIN + Vector2(col * REEL_STEP.x, 0) + REEL_SHIFT
		strip.size = Vector2(REEL_SIZE.x, REEL_SIZE.y * 3)
		strip.clip_contents = true
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(strip)
		var tiles: Array[Panel] = []
		for row in range(4):
			var tile := Panel.new()
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.size = REEL_TILE_SIZE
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
			rim.add_theme_stylebox_override("panel", cabinet_style(Color.TRANSPARENT, GOLD, 10))
			tile.add_child(rim)
		strips_tiles.append(tiles)
	lever_hit = key("", Rect2(Vector2(473, 130) + REEL_SHIFT, Vector2(178, 266)), start)
	lever_hit.flat = true
	lever_hit.tooltip_text = "拉摇杆或按 Enter"
	lever_hit.button_down.connect(queue_redraw)
	lever_hit.button_up.connect(queue_redraw)
	start_button = key("摇杆  ↵", Rect2(Vector2(473, 411) + REEL_SHIFT, Vector2(178, 42)), start)
	var wager := Control.new()
	wager.name = "ReelWager"
	wager.position = Vector2(24, 407) + REEL_SHIFT
	wager.size = Vector2(287, 47)
	wager.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	wager.tooltip_text = "左键加押 · 右键减押 · 支持长按"
	wager.gui_input.connect(bet_input.bind(0))
	wager.mouse_exited.connect(stop_repeat)
	add_child(wager)
	effects_key = key(tr("完整特效"), Rect2(Vector2(321, 412) + REEL_SHIFT, Vector2(74, 38)), toggle_effects)
	shake_key = key(tr("震动开"), Rect2(Vector2(399, 412) + REEL_SHIFT, Vector2(64, 38)), toggle_shake)
	details_button = key("派彩概率", Rect2(Vector2(541, 54) + REEL_SHIFT, Vector2(110, 34)), show_details)
	for option in [effects_key, shake_key]:
		option.add_theme_font_size_override("font_size", 12 + font_size_bonus)
	effects_key.tooltip_text = tr("切换完整或轻量中奖特效")
	shake_key.tooltip_text = tr("切换机身局部震动")

func toggle_effects() -> void:
	light_effects = not light_effects
	reel_win.reduced_fx = light_effects
	effects_key.text = tr("轻量特效") if light_effects else tr("完整特效")

func toggle_shake() -> void:
	local_shake = not local_shake
	reel_win.shake_enabled = local_shake
	shake_key.text = tr("震动开") if local_shake else tr("震动关")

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
	var due := Rules.bet_total(a.repeat_bets) if fruit else 0
	var accepted: bool = app.model.camp_goals.play_cabinet_round(a.id, a.round_revision)
	if accepted and (app.commit("", "") or fruit):
		if due > 0:
			# 扣款飘字落在中央显示屏上：看得清，又不压住灯圈与按钮。
			app.resource_badge(currency(), -due, false, STAKE_BADGE_AREA)
		if not fruit:
			reel_win.clear()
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
			duration = REEL_SPIN_TIME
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
	fruit_win.clear()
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
	motion = ""
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	if fruit:
		fruit_phase.stop()
		stop_fruit_voice()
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
			if not fruit_win.active and not fruit_preview.is_empty():
				fruit_preview.clear()
				fruit_grade = FruitWinEffect.grade(activity())
		# 结果保持从演出一结束就建立：之后无论庆祝有没有播完，灯都不会再熄。
		build_hold(fruit_round())
		if fruit_audio_enabled():
			# 音效跟着真实盈亏走：没赚到就只用中性到账声，不借庆祝旋律。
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
		if not reduced_motion:
			if lines.is_empty():
				cue("miss")
			else:
				reel_win.play(lines, int(a.paid), int(a.round_stake), light_effects, local_shake)
	last_signature.clear()

func can_skip_fruit() -> bool:
	return fruit_win.active or (motion == "spin" and elapsed >= SPIN_TIME)

func jackpot_victory(a: Dictionary) -> bool:
	return not SlotPanel.voice_kind(a).is_empty() and FruitWinEffect.round_net(a) > 0

## 大奖的胜利曲从结算开始完整播放，其余回合沿用到账音。
func fruit_settle_cue(a: Dictionary) -> AudioStream:
	var net := int(a.paid) - Rules.bet_total(a.staked)
	if int(a.paid) <= 0:
		return sounds.clip("miss")
	if net > 0:
		return sounds.clip("fruit_victory") if jackpot_victory(a) else Sounds.FRUIT_WIN
	return sounds.clip("payout_even" if net == 0 else "payout_short")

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
			}
			index += 1
	hold = {
		"cells": lights, "plates": plates, "summary": " + ".join(children),
		"kind": str(a.special), "stop": int(a.stop),
		"name": str(Rules.Fruit.config.awards.get(str(a.special), {}).get("name", "")),
		"paid": int(a.paid), "net": int(a.paid) - Rules.bet_total(a.staked),
		"balance": int(app.model.state.profile.coins), "grade": fruit_grade,
	}

## 结果保持是否可见：开奖已完成、没有在跑的演出、也没有被有效改注清掉。
func hold_live() -> bool:
	return fruit and not hold.is_empty() and not hold_hidden \
		and motion.is_empty() and not fruit_win.active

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

## 结果保持的灯珠：幸运送灯用奇偶分组交替；其余奖项只做很低的呼吸底光。
## 返回 0 表示这一格不额外点灯（真实奖励格与停灯格由 `locked` 负责）。
func hold_bulb_power(index: int) -> float:
	if not hold_live():
		return 0.0
	var wave: float = .5 + .5 * cos(hold_age * TAU / HOLD_BULB_PERIOD)
	if str(hold.get("kind", "")) == "lucky_lamp":
		var even: bool = index % 2 == 0
		return lerpf(.22, .92, wave if even else 1.0 - wave)
	var lights: Dictionary = hold.cells
	if not lights.has(index):
		return 0.0
	return .18 + .10 * wave

## 有效改注：立即清掉上一局的灯光与面板，回到正常待机。
## 只动表现层，快照、存档、历史与钱包都不变。
func reset_result() -> void:
	hold.clear()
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

## 全盘灯珠的彩色闪烁：2 级只做同色呼吸，3/4 级才上彩色跑动。
func celebration_bulb_strength() -> float:
	if celebration_age < 0.0:
		return 0.0
	var ambient: float = .80 if celebration_age >= celebration_length() else 1.0
	return celebration_strength() * (.45 + .14 * float(celebration_grade)) * ambient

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
	{"name": "左小篮球鸡 · 额外大三元", "stop": 2, "special": "large_triple", "bets": {}},
	{"name": "右小篮球鸡 · 额外小三元", "stop": 4, "special": "small_triple", "bets": {}},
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
	fruit_preview = Rules.new_game(Rules.FRUIT, seed_value)
	Rules.apply_fruit_result(fruit_preview, snapshot)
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
	if not preview_lines.is_empty() and not app.model.state.settings.reduced_motion:
		reel_win.play(preview_lines, preview_paid, int(Rules.schedule.stakes[0]), light_effects, local_shake)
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
	if fruit and (not motion.is_empty() or fruit_win.active or fruit_fanfare.playing or fruit_voice.playing):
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
			else:
				while stops_played < REEL_STOPS.size() and elapsed >= REEL_STOPS[stops_played]:
					cue("reel_stop", 1.0 + stops_played * .12)
					stops_played += 1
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
			if not fruit_preview.is_empty():
				# 图鉴预览是临时表现：演完就回到上一局真实结果，不留假结果在屏上。
				fruit_preview.clear()
				fruit_grade = FruitWinEffect.grade(a)
				clear_celebration()
				build_hold(a)
				last_signature.clear()
			else:
				begin_celebration(fruit_round())
				build_hold(fruit_round())
	if fruit:
		sync_console(fruit_round())
	refresh()
	advance_hold(dt)

## 持续灯光只用一个轻量时钟：24 Hz 重绘一次，不推进回合、不重发任何演出。
func advance_hold(dt: float) -> void:
	if not hold_live():
		hold_tick = 0.0
		return
	hold_age += dt
	hold_tick += dt
	if hold_tick < HOLD_TICK:
		return
	hold_tick = 0.0
	queue_redraw()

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
	var first_lamp := 0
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
			prepare_ordinary_chase(first_lamp)
		else:
			prepare_special_hits(entry.id, entry.path.size())
		first_lamp += entry.path.size()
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
func prepare_ordinary_chase(first_lamp: int) -> void:
	var clips: Array = Sounds.FRUIT_AWARDS[0]
	var spawn: float = clips[0].get_length() / AWARD_CHASE_RATE
	var travel: float = clips[1].get_length() / AWARD_CHASE_RATE
	var core: float = (spawn + travel) * LUCKY_LAMP_SCALE
	var takeoff: float = duration + core * spawn / maxf(.001, spawn + travel)
	var landing: float = duration + core
	fruit_events.append([duration, clips[0], AWARD_CHASE_RATE])
	fruit_events.append([takeoff, clips[1], AWARD_CHASE_RATE])
	award_times.append(Vector3(duration, takeoff, landing))
	fruit_events.append([landing, clips[2] if fruit_awards[first_lamp] > 0 else sounds.clip("dry_latch"), 1.0])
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
	if volume <= 0.0:
		if motion == "spin" and voice_at >= 0.0 and elapsed >= voice_at:
			stop_fruit_voice()
		fruit_phase.stop()
		fruit_fanfare.stop()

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
		reel_win.active if not fruit else false, app.model.state.settings.reduced_motion]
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
		start_button.text = "跳过庆祝" if skippable else "开始"
		start_button.tooltip_text = "跳过庆祝 · Enter / 空格" if skippable else "开始跑灯 · Enter"
		start_button.disabled = app.modal_open or (not skippable and (not allowed or due == 0 or due > available_amount()))
	else:
		reel_lines = preview_lines if not preview_grid.is_empty() else (
			Rules.winning_lines(a.grid) if motion.is_empty() and a.spun else [])

		start_button.text = tr("跳过庆祝  ↵") if reel_win.active else tr("摇杆  ↵")
		lever_hit.tooltip_text = tr("跳过庆祝 · Enter / 空格") if reel_win.active else tr("拉摇杆或按 Enter")
		start_button.disabled = not allowed or (not reel_win.active and available_amount() < a.stake)
		lever_hit.disabled = start_button.disabled
		update_reels(a.grid if preview_grid.is_empty() else preview_grid)
	queue_redraw()

func update_reels(grid: Array) -> void:
	var shake: Vector2 = reel_win.shake_offset()
	for col in range(3):
		var strip: Control = strips_tiles[col][0].get_parent()
		strip.position = REEL_ORIGIN + Vector2(col * REEL_STEP.x, 0) + REEL_SHIFT + shake
		var steps := 9 + 3 * col
		var travel := float(steps)
		if motion == "spin":
			var delay := .10 * col
			var time := clampf((elapsed - delay) / (REEL_STOPS[col] - delay), 0, 1)
			travel *= Tween.interpolate_value(0.0, 1.0, time, 1.0, Tween.TRANS_QUART, Tween.EASE_OUT)
		var whole := int(floor(travel))
		for i in range(4):
			var tile: Panel = strips_tiles[col][i]
			var row := i - 1
			tile.visible=motion=="spin" or row>=0
			var index := row - whole
			var final_row := index + steps
			var symbol := posmod(index + col * 7, portraits.size())
			if motion == "spin" and index >= 0 and index < 3:
				symbol = int(prior_grid[index * 3 + col])
			if final_row >= 0 and final_row < 3:
				symbol = int(grid[final_row * 3 + col])
			tile.position.y = (row + fposmod(travel, 1.0)) * REEL_SIZE.y
			var icon: TextureRect = tile.get_child(0)
			var rim: Panel = tile.get_child(1)
			var cell := row * 3 + col
			var highlight := 0.0
			var dim := 0.0
			var bounce := 1.0
			if row >= 0 and motion.is_empty():
				if reel_win.active:
					highlight = reel_win.rim_for(cell)
					dim = reel_win.dim_for(cell)
					bounce = reel_win.symbol_scale(cell)
				elif app.model.state.settings.reduced_motion and reel_lines.any(func(line): return cell in line):
					highlight = .55
			if icon.texture != portraits[symbol]:
				icon.texture = portraits[symbol]
				tile.add_theme_stylebox_override("panel", cabinet_style(REEL_COLORS[symbol], Color("a7895c"), 10))
			icon.scale = Vector2.ONE * bounce
			icon.material.set_shader_parameter("dim", dim)
			rim.visible = highlight > 0.0
			rim.modulate.a = highlight
			tile.self_modulate = Color.WHITE.lerp(Color("8b886c"), dim)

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
	return Rect2(CELL_ORIGIN + lamp_position(index) * CELL_STEP, CELL_SIZE)

func lamp_center(index: int) -> Vector2:
	return lamp_rect(index).get_center()

func lamp_bulb(index: int) -> Vector2:
	var rect := lamp_rect(index)
	return rect.position + Vector2(rect.size.x, 0) + LAMP_BULB_INSET

## 灯箱内的玻璃层：覆盖面板但避开金属外框。
func lamp_glass_rect(index: int) -> Rect2:
	return lamp_rect(index).grow(-3.0)

## 第三阶段挂粒子的区域：整格再往外放 6px，允许光溢出到相邻格之间。
func lamp_fx_rect(index: int) -> Rect2:
	return lamp_rect(index).grow(6.0)

## 有序路径：0..23 从左上顺时针。开火车与追光都使用这个顺序。
func track_order() -> Array:
	return range(Rules.TRACK.size())

func highlight() -> int:
	var a := fruit_round()
	if motion != "spin":
		# 有效改注之后上一局不再算数：停灯格与派奖格一起回到未点亮。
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

func award_route(a: Dictionary, flight: int) -> Vector2i:
	var train := Rules.is_continuous_award(a)
	var first: int = a.gifts[flight - 1] if train and flight > 0 else a.stop
	var count := Rules.TRACK.size()
	var steps := posmod(int(a.gifts[flight]) - first, count)
	if not a.special.is_empty() and not train and steps > count / 2.0:
		steps -= count
	elif a.special.is_empty() and steps < count / 2.0:
		steps += count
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
	if flight < 0 or app.model.state.settings.reduced_motion or Rules.is_continuous_award(a):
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
	if fruit:
		# 灯区内腔、盘面与控制台底板都不随演出变化，一起缓存。
		Cabinet.recess(target, BOARD_RECT, 14, Color("0e1f19"))
		SlotPanel.draw_ring(target)
		SlotPanel.draw_plates(target, {"spun": false}, false, app.ui_theme.default_font, font_size_bonus)
		# 每格的玻璃反光是静态的，放在背景层，省下每帧 24 次多边形。
		for index in range(Rules.TRACK.size()):
			Cabinet.glass(target, lamp_rect(index).grow(-3.6), 3, .75)
		paint_console_backdrop(target)
	else:
		paint_reel_backdrop(target)

## 摇杆机的木壳内部也是静态的，一起缓存。
func paint_reel_backdrop(target: Control) -> void:
	target.draw_set_transform(REEL_SHIFT)
	Cabinet.recess(target, Rect2(14, 46, 652, 452), 16, Color("10241e"))
	target.draw_set_transform(Vector2.ZERO)

## 外壳：木框、黄铜包边、招牌、两个独立数码窗。
## 两个机台共用，所以换游戏不会换掉整台机器的物理结构。
func draw_shell(target: Control) -> void:
	# 机台四周留 3px 透明：窗口的任何吸附或缩放都不会把木壳切掉一条边。
	var shell := Rect2(Vector2.ONE * SHELL_INSET, Vector2(CANVAS) - Vector2.ONE * SHELL_INSET * 2.0)
	Cabinet.wood_shell(target, shell, CABINET_RADIUS)
	Cabinet.brass_frame(target, shell.grow(-9), 18, .40, 2.0)
	for corner in [shell.position + Vector2(12, 12), Vector2(shell.end.x - 12, shell.position.y + 12),
			Vector2(shell.position.x + 12, shell.end.y - 12), Vector2(shell.end.x - 12, shell.end.y - 12)]:
		Cabinet.rivet(target, corner, 3.6)
	Cabinet.ambient(target, shell)
	var title: String = "田园 · 幸运水果机" if fruit else "田园 · 摇杆老虎机"
	Cabinet.signboard(target, SIGN_RECT, title, app.ui_theme.default_font, 30 + font_size_bonus)
	draw_led_frame(target, WALLET_RECT, "持有金币")
	draw_led_frame(target, JACKPOT_RECT, "幸运彩金" if fruit else "本轮派彩")
	if fruit and preview_enabled:
		# 预览样本名画在底部预览条上（每帧重绘），不占招牌与灯区的位置。
		pass

## 每帧重绘的读数：数码管数字与调试提示。
func draw_shell_readouts() -> void:
	draw_led_digits(WALLET_RECT, app.model.Economy.format(display_balance()), Cabinet.AMBER, 28 + font_size_bonus)
	if fruit:
		draw_led_digits(JACKPOT_RECT, jackpot_text(display_jackpot()), Color("ffcf72"), 28 + font_size_bonus)
	else:
		draw_led_digits(JACKPOT_RECT, app.model.Economy.format(int(activity().paid)), Color("ffcf72"), 28 + font_size_bonus)

func jackpot_text(amount: int) -> String:
	var digits_value := str(maxi(0, amount))
	while digits_value.length() < 4:
		digits_value = "0" + digits_value
	return digits_value

## 数字窗的静态部分：黄铜外框 + 深色玻璃 + 顶置说明。
func draw_led_frame(target: Control, rect: Rect2, caption: String) -> void:
	Cabinet.box(target, rect, Color("1b120a"), Color("0d0703"), 9, 2)
	Cabinet.plate(target, rect, 9, .55)
	var glass := Rect2(rect.position + Vector2(6, 18), Vector2(rect.size.x - 12, rect.size.y - 24))
	Cabinet.box(target, glass, Cabinet.GLASS_DARK, Color("050a07"), 6, 1)
	Cabinet.vgrad(target, Rect2(glass.position + Vector2(1, 1), Vector2(glass.size.x - 2, glass.size.y * .45)),
		Color(1.0, .86, .60, .09), Color(1.0, .86, .60, 0.0))
	target.draw_string(app.ui_theme.default_font, Vector2(rect.position.x + 12, rect.position.y + 13),
		caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("e8c88e"))
	if caption == "持有金币":
		target.draw_texture_rect(Kit.coin_icon(30),
			Rect2(glass.position + Vector2(5, glass.size.y * .5 - 11), Vector2(22, 22)), false, Color(1, 1, 1, .92))
	Cabinet.glass(target, glass, 6, .5)

## 数字窗的动态部分：七段数字。
func draw_led_digits(rect: Rect2, text: String, tint: Color, points: int) -> void:
	var glass := Rect2(rect.position + Vector2(6, 18), Vector2(rect.size.x - 12, rect.size.y - 24))
	var area := Rect2(glass.position + Vector2(10, 4), glass.size - Vector2(20, 8))
	if rect == WALLET_RECT:
		area.position.x += 24
		area.size.x -= 24
	Cabinet.digits(self, area, text, tint, .22)

## 二阶段对外接口：币与彩金的数字窗口，第三阶段的滚动数字直接改这两个区域。
func wallet_window() -> Rect2:
	return WALLET_RECT

func jackpot_window() -> Rect2:
	return JACKPOT_RECT

# ---------------------------------------------------------------- 摇杆老虎机（保留原布局）
func draw_reels() -> void:
	draw_set_transform(REEL_SHIFT)
	Cabinet.recess(self, Rect2(14, 46, 652, 452), 16, Color("10241e"))
	var a := activity()
	var preview := not preview_grid.is_empty()
	var heading := ("特效预览 · %d 线" % reel_lines.size()) if preview else tr("横、竖、斜共 8 条线路")
	ink(heading, Vector2(34, 78), 13, MINT)
	box(Rect2(17, 106, 430, 289), BED, Color("9c8050"), 14)
	var lever_base := Vector2(561, 340)
	var pressed := lever_hit.is_pressed() or motion == "spin" and elapsed < .2
	var knob := Vector2(561, 171).lerp(Vector2(610, 292), 1.0 if pressed else 0.0)
	box(Rect2(473, 106, 178, 289), BED, Color("9c8050"), 14)
	draw_circle(lever_base, 41, Color("735843"), true, -1, true)
	draw_circle(lever_base, 29, Color("2e2825"), true, -1, true)
	draw_line(lever_base, knob, Color("a87948"), 17, true)
	draw_line(lever_base + Vector2(-3, 0), knob + Vector2(-3, 0), GOLD, 5, true)
	draw_circle(knob, 26, Color("864737"), true, -1, true)
	draw_circle(knob - Vector2(2, 4), 21, Color("d98262"), true, -1, true)
	draw_circle(knob - Vector2(9, 12), 6, Color("ffd59a"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	box(Rect2(24, 407, 287, 47), Color("745025"), GOLD, 12)
	ink("投入  %d %s" % [a.stake, currency()], Vector2(25, 427), 17, Kit.COIN_LIGHT, 285, true)
	ink("左键加押 · 右键减押", Vector2(25, 445), 12, MINT, 285, true)
	var result := ""
	var detail := ""
	var hint := "按有效连线数派彩"
	var won := false
	if motion == "spin":
		result = "转轮转动中…"
	elif a.spun or preview:
		var paid := preview_paid if preview else int(a.paid)
		var round_stake := (int(Rules.schedule.stakes[0]) if preview else int(a.round_stake))
		var net := paid - round_stake
		# 收益决定语气：只有真正赚到才用金色，中奖但净亏仍然是亏损。
		won = net > 0
		result = RewardText.net_title(net, currency())
		detail = RewardText.net_detail(paid, round_stake, available_amount(), currency())
		hint = "连成 %d 线" % reel_lines.size() if not reel_lines.is_empty() else "本轮未连线"
		if preview:
			hint = tr("调试样本   ·   %s") % hint
	var short_of_coins: bool = motion.is_empty() and not preview and available_amount() < a.stake
	if short_of_coins:
		hint = "%s不足" % currency() if not a.spun else hint
	box(Rect2(223, 58, 428, 29), WARNING_FILL if short_of_coins else Color("594322") if won else BED,
		WARNING_RIM if short_of_coins else GOLD if won else Color("52735b"), 6)
	ink(hint, Vector2(231, 78), 14, CREAM if short_of_coins or won else MINT, 306, true)
	if not result.is_empty():
		box(Rect2(24, 455, 630, 84), Color("594322") if won else BED, GOLD if won else Color("52735b"))
		if not reel_win.active:
			ink(result, Vector2(28, 483), 24 if won else 19, Kit.COIN_LIGHT, 622, true)
			if not detail.is_empty():
				ink(detail, Vector2(28, 507), 13, Kit.COIN_LIGHT, 622, true)
	# 摇杆机自己的按键文字画在按钮面上（按钮只负责命中）。
	draw_reel_keys()

func draw_reel_keys() -> void:
	var offset := REEL_SHIFT
	draw_action_face(Rect2(Vector2(473, 411) + offset, Vector2(178, 42)), tr("摇杆  ↵"),
		start_button, Color("c05c3c"), Color("f7c46b"))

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
	var strike := elapsed + (fruit_win.time if fruit_win.active else 0.0) - SPIN_TIME
	if a.gifts.is_empty() and fruit_grade >= 3 and (motion == "spin" or fruit_win.active):
		shake.x = sin(strike * 95.0) * 2.6 * FruitWinEffect.envelope(strike, .115)
	draw_shake = shake
	draw_set_transform(shake)
	for i in range(Rules.TRACK.size()):
		draw_lamp(a, i, highlighted, shown_lamps, flash, chase, bets)
	if Rules.is_continuous_award(a):
		draw_train_couplings(a, shown_lamps)
	elif not a.special.is_empty() and chase.x >= 0:
		draw_special_chase_light(a)
	# 第三阶段：22 种奖项的灯语叠加在灯格之上、中央盘之下，
	# 所以光束永远不会盖住中央金额，也不会漏到木壳外面。
	director.draw_overlay(self)
	SlotPanel.draw_plates(self, a, true)
	SlotPanel.draw_screen(self, a)
	draw_set_transform(Vector2.ZERO)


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
	var dim := 0.0
	if not head and not locked and not flashing and (
			(motion == "spin" and elapsed >= SPIN_TIME and not a.gifts.is_empty()) or fruit_win.active and fruit_grade >= 2):
		dim = .30 * (1.0 - glow)
		if fruit_win.active:
			dim *= fruit_win.finish_fade()
	if zoom != 1.0:
		rect = Rect2(rect.get_center() - rect.size * zoom * .5, rect.size * zoom)
	# 1. 金属外框：一圈铜条压在暗边上，读作一块独立模块。
	Cabinet.box(self, rect, Color("3d2814"), Color("0a0503"), 6, 2)
	# 2. 内凹槽：压进金属里的一圈暗缝。
	Cabinet.box(self, rect.grow(-2.4), Color("0b0603"), Color("170d05"), 4, 1)
	# 3. 印刷面板：派奖格是深珐琅，普通格是奶油玻璃；面板色只由格位属性决定。
	# 八种角色各有一档极接近的印刷底色，整排看起来才像真的印上去的面板。
	var surface: Color = PANEL_TINTS[clampi(actor, 0, PANEL_TINTS.size() - 1)] if actor >= 0 else Cabinet.CREAM
	var surface_low := Cabinet.CREAM_SHADE
	if bonus_cell:
		surface = Cabinet.ENAMEL_LIGHT
		surface_low = Cabinet.ENAMEL_DEEP
	elif center_chicken:
		surface = Cabinet.RED_ENAMEL_LIGHT
		surface_low = Cabinet.RED_ENAMEL
	elif large:
		surface = Cabinet.CREAM_WARM
	if bet > 0 and not bonus_cell:
		surface = surface.lerp(Color("fff8e2"), .40)
	# 灯箱内部的透光：跑灯青绿、余辉低强度、停灯暖金、派奖用奖项配色。
	# 这一层只染玻璃内部，不重画整格，也不改角色图案与倍率文字。
	# 演出期间读导演的灯语；演出结束后由结果保持层接手，亮度基准完全一致。
	var award_light: Dictionary = director.cell_light(index) if motion == "spin" else hold_light(index)
	var light_tint := RUN_TINT
	var light_power := 0.0
	if running:
		light_power = 1.0
	elif not award_light.is_empty():
		light_tint = award_light.tint
		light_power = clampf(float(award_light.glow), 0.0, 1.0)
	elif parked:
		# 普通停灯是暖金；停在派奖格、等待揭晓时用青金色，和普通派彩区分开。
		light_tint = Color("8ff0d8") if bonus_cell else STOP_TINT
		light_power = 1.0
	elif trail > .03:
		light_tint = RUN_TINT
		# 余辉只留一点点内部透光，主要靠灯珠与边框收尾。
		light_power = .26 * pow(clampf(trail, 0.0, 1.0), 2.4)
	if zero_award:
		light_power *= .30
	if light_power > .01:
		surface = surface.lerp(light_tint, .40 * light_power)
		surface_low = surface_low.lerp(light_tint.darkened(.35), .32 * light_power)
	if glow > .02 and not zero_award:
		surface = surface.lightened(.08 * glow)
		surface_low = surface_low.lightened(.06 * glow)
	surface = surface.darkened(dim * .82)
	surface_low = surface_low.darkened(dim * .82)
	var inner := rect.grow(-3.6)
	lamp_panel_style.bg_color = surface_low.lerp(surface, .35)
	lamp_panel_style.border_color = Color("8a6338")
	draw_style_box(lamp_panel_style, inner)
	# 背光灯箱：整格内部透光 + 顶部受光 + 中心亮斑 + 内沿亮线。
	if LAMP_LIGHT and light_power > .01:
		lamp_light_style.bg_color = Color(light_tint, .62 * light_power)
		lamp_light_style.border_color = Color(light_tint.lightened(.30), .95 * light_power)
		draw_style_box(lamp_light_style, inner)
		band(Rect2(inner.position + Vector2(1, 1), Vector2(inner.size.x - 2, inner.size.y * .46)),
			Color(light_tint.lightened(.70), .46 * light_power), Color(light_tint.lightened(.30), 0.0))
		# 中心亮斑压成椭圆：光只留在这一格的灯箱里，绝不糊到相邻格上。
		cell_ellipse(inner.get_center() + Vector2(2, 0), inner.size.x * .46,
			Color(light_tint.lightened(.55), .26 * light_power))
		if running:
			# 灯头：内部再压一层白热核心与一圈内亮边，和余辉彻底拉开。
			Cabinet.disc(self, Vector2(inner.get_center().x, inner.position.y + inner.size.y * .34),
				inner.size.x * .20, Color(1.0, 1.0, .94, .20))
			Cabinet.box(self, inner, Color.TRANSPARENT, Color(1.0, 1.0, .92, .82), 3, 1.6)
	# 4. 灯芯的暖光从灯珠方向渗进面板：给「点亮」再加一层方向感。
	if glow > 0.02 and not zero_award:
		# 光只渗进本格：半径按格子算，绝不越过相邻格或机台边缘。
		cell_ellipse(inner.get_center() + Vector2(10, -4), inner.size.x * .58,
			Color(Cabinet.AMBER_HOT, .12 * glow))
	# 5. 内容：角色 + 倍率，或派奖图案。
	if bonus_cell:
		draw_bonus_face(inner, locked, head or chase_light > .02)
	else:
		var portrait := replay_portrait if replay else portraits[actor]
		var target_height := (26.0 if index in Rules.Fruit.config.small else 34.0)
		target_height *= PORTRAIT_SCALE[clampi(actor, 0, PORTRAIT_SCALE.size() - 1)]
		var extent := portrait_extent(portrait, target_height)
		var shade := Color.WHITE.darkened(dim)
		var at := inner.position + Vector2(28, inner.size.y * .5 - 1)
		draw_texture_rect(portrait, fitted_portrait(portrait, at, extent), false, shade)
		draw_multiplier_tag(inner, int(tile[1]), bet > 0, dim)
		if center_chicken:
			# 中央篮球鸡是超级大奖的入口：一顶极简的铜冠，只做标记。
			var crown := inner.position + Vector2(29, 4)
			draw_colored_polygon(PackedVector2Array([
				crown + Vector2(-8, 0), crown + Vector2(-6, -5), crown + Vector2(-2, -2),
				crown + Vector2(0, -7), crown + Vector2(2, -2), crown + Vector2(6, -5),
				crown + Vector2(8, 0)]), Color("ffd98a", .9))
	# 6. 灯珠：右上角，独立灯座 + 灯罩 + 光晕。
	var bulb_power: float = maxf(maxf(power, hit_flash), maxf(chase_light, trail * .34))
	if head or parked:
		bulb_power = maxf(bulb_power, 1.0)
	elif locked:
		bulb_power = maxf(bulb_power, .85)
	# 结果保持：幸运送灯命中后，外圈 24 颗灯珠按奇偶分组交替。
	# 这只是机台的结果灯光，不代表其他格子也获得了奖励。
	bulb_power = maxf(bulb_power, hold_bulb_power(index))
	var bulb_tint: Color = Cabinet.MINT if bonus_cell else Cabinet.AMBER
	if light_power > .2:
		bulb_tint = light_tint.lerp(Color.WHITE, .25)
	Cabinet.bulb(self, lamp_bulb(index), 5.0, bulb_power, bulb_tint)
	# 7. 外框光：跑灯/停灯/派奖都用同一圈光，只在亮度上区分。
	if running or locked or chase_light > .02 or trail > .02:
		var rim := maxf(maxf(1.0 if running else 0.0, .82 if locked else 0.0), maxf(chase_light, trail))
		Cabinet.box(self, rect.grow(1), Color.TRANSPARENT, Color(Cabinet.BRASS_GLOW, .75 * rim), 7, 2)
		Cabinet.box(self, rect.grow(3), Color.TRANSPARENT, Color(Cabinet.AMBER, .16 * rim), 9, 1)
	if hit_flash > 0.0 and impact_grade >= 2:
		var ring := rect.grow(lerpf(2.0, 8.0, 1.0 - hit_flash))
		Cabinet.box(self, ring, Color.TRANSPARENT, Color(FruitWinEffect.Gold, hit_flash * .75), 7, 2)
	if celebration_age >= 0.0:
		draw_celebration_bulb(lamp_bulb(index), index, Cabinet.AMBER)

## 派奖格：深珐琅底 + 菱形 + 「派奖」，不显示倍率。
func draw_bonus_face(inner: Rect2, locked: bool, active: bool) -> void:
	var tone: Color = Cabinet.MINT if active or locked else Color("7fbfa5")
	var center := Vector2(inner.position.x + 22, inner.get_center().y)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -12), center + Vector2(9, 0), center + Vector2(0, 12), center + Vector2(-9, 0)]),
		Color(tone, .26))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -7), center + Vector2(5, 0), center + Vector2(0, 7), center + Vector2(-5, 0)]),
		Color(tone, .88))
	draw_string(app.ui_theme.default_font, Vector2(inner.position.x + 40, inner.get_center().y + 6),
		"派奖", HORIZONTAL_ALIGNMENT_CENTER, 46, 14 + font_size_bonus, Color("d8f6e4"))

## 倍率像印刷在玻璃面板上的信息：右下角、小字号、带一点刻痕。
func draw_multiplier_tag(inner: Rect2, value: int, backed: bool, dim: float) -> void:
	var text := "×%d" % value
	var points := 11 + font_size_bonus
	var left := inner.position.x + 52
	var width := inner.end.x - 3 - left
	var baseline := inner.end.y - 5
	draw_string(app.ui_theme.default_font, Vector2(left, baseline), text,
		HORIZONTAL_ALIGNMENT_RIGHT, width, points,
		(Color("4a3218") if not backed else Color("33200c")).lerp(Color("6f5f4a"), dim))

func draw_celebration_bulb(bulb: Vector2, index: int, original: Color) -> void:
	var age := celebration_age
	var reduced: bool = app.model.state.settings.reduced_motion
	# 一次性庆祝用快节奏；持续保持阶段把跑动放慢，避免长期频闪。
	var speed: float = 3.1 if age < celebration_length() else .45
	var phase := float(index) + (0.0 if reduced else age * speed)
	var hue := floori(phase) % BULB_COLORS.size()
	var color: Color = BULB_COLORS[hue].lerp(BULB_COLORS[(hue + 1) % BULB_COLORS.size()], fposmod(phase, 1.0))
	if celebration_grade <= 1:
		color = original.lerp(GOLD, .35)
	var beat: float = .8 if age < celebration_length() else .28
	var pulse := .6 if reduced else .81 + .19 * cos(TAU * (age * beat - float(index) / 24.0))
	var strength := celebration_bulb_strength() * pulse
	Cabinet.disc(self, bulb, 9.0, Color(color, strength * .16))
	Cabinet.disc(self, bulb, 6.4, Color(color, strength * .30))
	Cabinet.disc(self, bulb, 4.6, original.lerp(color, strength))

## The route includes the draw cell as the starting point, including a full lap back to it.
func draw_train_couplings(a: Dictionary, shown_lamps: Array) -> void:
	if motion == "spin" and elapsed < awards_at:
		return
	var first := lamp_center(a.stop)
	for lamp in shown_lamps:
		var second := lamp_center(lamp)
		var direction := (second - first).normalized()
		var trim := maxf(0.0, absf(direction.dot(CELL_SIZE)) * .5 - 2.0)
		var from := first + direction * trim
		var to := second - direction * trim
		# 车钩：暗底 + 薄荷色导轨 + 一条白色高光，读起来是一节真正的车厢连接。
		draw_line(from, to, Color("22150a"), 11.0, true)
		draw_line(from, to, Color("6fb79d"), 5.0, true)
		draw_line(from, to, Color("d8fff0", .70), 1.6, true)
		var hook := first.lerp(second, .5)
		draw_rect(Rect2(hook - Vector2(4, 2.4), Vector2(8, 4.8)), Color("2a1a0c"), true)
		draw_rect(Rect2(hook - Vector2(3, 1.6), Vector2(6, 3.2)), Color("ffe0a2"), true)
		first = second
	var flight := flight_index()
	if flight < 0:
		return
	var target := lamp_center(a.gifts[flight])
	var direction := (target - first).normalized()
	var trim := maxf(0.0, absf(direction.dot(CELL_SIZE)) * .5 - 2.0)
	var source := first + direction * trim
	var timing := award_times[flight]
	var progress := clampf(inverse_lerp(timing.x, timing.z, elapsed), 0.0, 1.0)
	var head := source.lerp(target - direction * trim, progress)
	draw_line(source, head, Color("2a1a0c"), 9.0, true)
	draw_line(source, head, Color("9ae5c5"), 4.0, true)
	Cabinet.disc(self, head, 7.0, Color("9ae5c5", .30))
	Cabinet.disc(self, head, 3.2, Color("f2fff8"))

func draw_special_chase_light(a: Dictionary) -> void:
	var flight := flight_index()
	var route := award_route(a, flight)
	var timing := award_times[flight]
	var travel := award_distance(route, timing, elapsed)
	var first := route.x + floori(travel) * signi(route.y)
	var count := Rules.TRACK.size()
	var source := lamp_center(posmod(first, count))
	var target := lamp_center(posmod(first + signi(route.y), count))
	var bulb := source.lerp(target, fposmod(travel, 1.0)) + Vector2(0, -CELL_SIZE.y * .5 + 6)
	Cabinet.disc(self, bulb, 11.0, Color("ffcf6e", .22))
	Cabinet.disc(self, bulb, 5.0, FruitWinEffect.WarmWhite)

# ---------------------------------------------------------------- 底部控制台
## 控制台的静态底板：压铸面板、受光线、拉丝与状态条凹槽。
func paint_console_backdrop(target: Control) -> void:
	Cabinet.box(target, CONSOLE_RECT, Color("241708"), Color("0e0803"), 12, 2)
	Cabinet.plate(target, CONSOLE_RECT.grow(-3), 10, .35)
	Cabinet.vgrad(target, Rect2(CONSOLE_RECT.position + Vector2(6, 4), Vector2(CONSOLE_RECT.size.x - 12, 18)),
		Color(1.0, .90, .70, .10), Color(1.0, .90, .70, 0.0))
	# 拉丝：一排极淡的横线，读作一次成型的金属控制台。
	for row in range(4, 174, 14):
		Cabinet.line(target, Vector2(CONSOLE_RECT.position.x + 6, CONSOLE_RECT.position.y + row),
			Vector2(CONSOLE_RECT.end.x - 6, CONSOLE_RECT.position.y + row), Color(1.0, .86, .62, .018), 1.0)
	# 顶部一条窄铭牌，专门放本局状态；下注台从它下面开始，互不压字。
	Cabinet.box(target, Rect2(CONSOLE_RECT.position + Vector2(8, 2), Vector2(CONSOLE_RECT.size.x - 16, 15)),
		Color("1a1008"), Color("0b0602"), 5, 1)
	paint_bet_backdrop(target)

## 一个角色的下注台：独立数码窗 + 嵌在凹槽里的机械按键。
func paint_bet_backdrop(target: Control) -> void:
	for index in range(Rules.FRUIT_ACTORS.size()):
		var origin := bet_position(index)
		var bay := Rect2(origin + Vector2(0, 18), Vector2(BET_SIZE.x, BET_SIZE.y - 18))
		Cabinet.box(target, bay, Color("1c1209"), Color("3a2814"), 8, 1)
		Cabinet.vgrad(target, Rect2(bay.position + Vector2(3, 1), Vector2(bay.size.x - 6, 8)),
			Color(0, 0, 0, .40), Color(0, 0, 0, 0.0))
		var dial := Rect2(origin + BET_DIAL.position, BET_DIAL.size)
		Cabinet.box(target, dial, Color("160e07"), Color("080402"), 5, 1)
		Cabinet.box(target, dial.grow(-1.4), Color("2a1c10"), Color("0a0502"), 4, 1)
		var glass := dial.grow(-2.6)
		Cabinet.box(target, glass, Cabinet.GLASS_DARK, Color("040806"), 3, 1)
		Cabinet.vgrad(target, Rect2(glass.position + Vector2(1, 1), Vector2(glass.size.x - 2, 4)),
			Color(1, .86, .6, .08), Color(1, .86, .6, 0))

## 下注台一整层。画到传入的画布上：`console_layer` 只在内容真的变了时重绘，
## 演出期间每一帧就不用再算 8 个角色的按键、数码窗与铭牌。
func draw_console(a: Dictionary, target: Control) -> void:
	var bets: Array = a.staked if motion == "spin" else a.repeat_bets
	var due := Rules.bet_total(bets)
	var available := available_amount()
	var live := ready_to_act()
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
		tone = Cabinet.BRASS_LIGHT
	elif due == 0:
		text = "选择下方角色下注 · 左键加押 · 右键减押"
		tone = Color("c8b48c")
	elif due > available:
		text = "金币不足，还差 %s · 右键减少下注" % app.model.Economy.format(due - available)
		tone = Color("f0a07a")
	elif a.spun:
		text = "下注合计  %s · 按开始再跑一轮" % app.model.Economy.format(due)
	if not live and motion.is_empty():
		tone = tone.darkened(.18)
	ink_on(target, text, Vector2(CONSOLE_RECT.position.x + 16, CONSOLE_RECT.position.y + 11), 9, tone)

## 一个角色的下注台：独立数码窗 + 嵌在凹槽里的机械按键。
func draw_bet_console(target: Control, index: int, bet: int, due: int, available: int, live: bool) -> void:
	var origin := bet_position(index)
	var held := held_index == index
	var hovered := hover_index == index and live
	var on := bet > 0
	var full: bool = bet >= Rules.FRUIT_BET_MAX
	var short: bool = due > available and live
	# 凹槽与数码窗外框在背景层，这里只画会变的内容。
	var dial := Rect2(origin + BET_DIAL.position, BET_DIAL.size)
	var glass := dial.grow(-2.6)
	# 已下注的数字窗整块点亮：这是「这一注算数」最直接的信号。
	if on:
		Cabinet.box(target, glass.grow(-.6), Color(0.40, .25, .06, .62), Color(0.85, .64, .32, .55), 3, 1)
		Cabinet.vgrad(target, Rect2(glass.position + Vector2(2, 1), Vector2(glass.size.x - 4, 4)),
			Color(1.0, .86, .58, .22), Color(1.0, .86, .58, 0.0))
	var text := str(bet)
	var tone: Color = Color("ffd28c") if on else Color("6d5940")
	if short and on:
		tone = Color("ff8a63")
	# 满注时右端要留给「满」小牌，数字区先让出它的宽度，最后一位不会被盖住。
	var digits_area := Rect2(glass.position + Vector2(3, 1), glass.size - Vector2(6, 2))
	if full:
		digits_area.size.x -= 15.0
	Cabinet.digits(target, digits_area, text, tone, .14)
	if full:
		var chip := Rect2(dial.end.x - 17, dial.position.y + 2, 14, 11)
		Cabinet.box(target, chip, Color("2a1a08"), Color("c9924a"), 3, 1)
		target.draw_string(app.ui_theme.default_font, Vector2(chip.position.x, chip.position.y + 9),
			"满", HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 8, Color("ffd58d"))
	# 按键
	var rect := Rect2(origin + BET_KEY.position, BET_KEY.size)
	var face := Color("9a6626") if on else Color("32261a")
	if not live:
		face = face.darkened(.22)
	var edge := Color("f5d186") if on else Color("4e3d26")
	var top := Cabinet.keycap(target, rect, 7, face, edge, 1.0 if held else 0.0, live, 1.0 if hovered else 0.0)
	if on:
		Cabinet.vgrad(target, Rect2(top.position + Vector2(2, 1), Vector2(top.size.x - 4, top.size.y * .46)),
			Color(1.0, .86, .58, .26), Color(1.0, .86, .58, 0.0))
		Cabinet.brass_frame(target, top.grow(-1), 6, .50, 1.2)
	var shade := Color.WHITE if live else Color(.68, .66, .60)
	if live and not on:
		# 未下注的角色整体压暗一档，和已下注的暖金状态拉开距离。
		shade = Color(.72, .70, .64)
	var head_extent := portrait_extent(portraits[index],
		30.0 * PORTRAIT_SCALE[clampi(index, 0, PORTRAIT_SCALE.size() - 1)])
	target.draw_texture_rect(portraits[index], fitted_portrait(portraits[index],
		top.position + Vector2(top.size.x * .5, 23), head_extent), false, shade)
	var label: String = Rules.FRUIT_LABELS[index]
	var label_size := 9 + font_size_bonus if label.length() >= 5 else 11 + font_size_bonus
	target.draw_string(app.ui_theme.default_font, Vector2(top.position.x, top.end.y - 6), label,
		HORIZONTAL_ALIGNMENT_CENTER, top.size.x, label_size,
		(Color("fdf0d0") if live else Color("aa9f8a")))

## 底部操作键：开始最大最显眼，其余三个是同一族的次级键。
func draw_action_row(target: Control, due: int, available: int, live: bool) -> void:
	var enabled := live and due > 0 and due <= available and motion.is_empty() and not fruit_win.active
	if can_skip_fruit():
		enabled = true
	draw_action_button(target, RULES_RECT, "规则", "规则与结果", details_button, Color("4a3a24"), Color("8d7346"),
		details_button != null and not details_button.disabled)
	draw_action_button(target, CODEX_RECT, "图鉴", "图鉴", null, Color("4a3a24"), Color("8d7346"), live or can_skip_fruit())
	draw_action_button(target, LEDGER_RECT, "记录", "记录", null, Color("4a3a24"), Color("8d7346"), live or can_skip_fruit())
	var label := "跳过庆祝" if can_skip_fruit() else "开 始"
	draw_start_button(target, label, enabled)

func draw_action_button(target: Control, rect: Rect2, label: String, id: String, button: Button,
		face: Color, edge: Color, enabled: bool) -> void:
	var hover := action_hover == label
	var lift := 1.0 if action_press == label else 0.0
	var top := Cabinet.keycap(target, rect, 8, face, edge, lift, enabled, 1.0 if hover else 0.0)
	Cabinet.engrave(target, app.ui_theme.default_font, label, top, 15 + font_size_bonus,
		Color("f7e3bd") if enabled else Color("b7a992"))

func draw_start_button(target: Control, label: String, enabled: bool) -> void:
	var hover := action_hover == "开始"
	var lift := 1.0 if action_press == "开始" or (start_button != null and start_button.is_pressed()) else 0.0
	# 底座：一块凸起的铸件，按钮坐在上面。
	Cabinet.box(target, Rect2(START_RECT.position + Vector2(-4, 4), START_RECT.size + Vector2(8, 4)),
		Color("1a1006"), Color("0a0502"), 12, 1)
	var face := Color("c8562f") if enabled else Color("6b5a44")
	var edge := Color("f5cf7f") if enabled else Color("9c8b70")
	var top := Cabinet.keycap(target, START_RECT, 10, face, edge, lift, enabled, 1.0 if hover else 0.0)
	if enabled:
		Cabinet.vgrad(target, Rect2(top.position + Vector2(4, 1), Vector2(top.size.x - 8, top.size.y * .44)),
			Color(1.0, .80, .48, .30), Color(1.0, .80, .48, 0.0))
		Cabinet.brass_frame(target, top.grow(-1), 9, .55, 1.4)
	Cabinet.engrave(target, app.ui_theme.default_font, label, top, 22 + font_size_bonus,
		Color("fff4d6") if enabled else Color("d8c9b0"))

## 预览条压在控制台状态行上：这一行本来就是「本轮投入」，预览时让位给提示。
func draw_preview_ribbon(target: Control) -> void:
	var label := "演出预览 · 不扣款 · 不影响彩金与历史 · 空格退出"
	if not fruit_preview.is_empty():
		label = "演出预览 · %s · 不扣款 · 空格退出" % str(fruit_preview.get("sample_name", "上次真实回合"))
	var rect := Rect2(CONSOLE_RECT.position.x + 8, 538, CONSOLE_RECT.size.x - 16, 14)
	Cabinet.box(target, rect, Color(0.06, .10, .07, .94), Color(Cabinet.MINT, .55), 5, 1)
	ink_on(target, label, rect.position + Vector2(0, 10), 9, Cabinet.MINT, rect.size.x, true)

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
