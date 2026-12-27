extends RefCounted
## 田园摇杆老虎机（3×3 转轮）的专属机台美术。
##
## 表现层由 `s5_reel_kit` 资源包的 36 张透明 PNG 贴图组装，按 1120×1060 基准坐标
## 等比映射至 760×720 逻辑画布。外壳、遮阳棚、标题牌、花枝、数码窗框、轮窗内腔与
## 黄铜前框、摇杆三段机械件、控制台面板、三态按钮与符号底板均直接取自素材包。
## 这里只画东西：不读钱包、不结算、不认识奖项规则。

const C = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

# ---------------------------------------------------------------- 美术素材
const KIT_TEXTURE_PATHS := {
	"cabinet_shell": "res://assets/garden_guard/s5_reel_kit/cabinet_shell.png",
	"scalloped_canopy": "res://assets/garden_guard/s5_reel_kit/scalloped_canopy.png",
	"marquee": "res://assets/garden_guard/s5_reel_kit/marquee.png",
	"floral_sprig_left": "res://assets/garden_guard/s5_reel_kit/floral_sprig_left.png",
	"floral_sprig_right": "res://assets/garden_guard/s5_reel_kit/floral_sprig_right.png",
	"subtitle_plate": "res://assets/garden_guard/s5_reel_kit/subtitle_plate.png",
	"wallet_meter": "res://assets/garden_guard/s5_reel_kit/wallet_meter.png",
	"payout_meter": "res://assets/garden_guard/s5_reel_kit/payout_meter.png",
	"reel_well": "res://assets/garden_guard/s5_reel_kit/reel_well.png",
	"reel_bezel": "res://assets/garden_guard/s5_reel_kit/reel_bezel.png",
	"reel_glass_reflection": "res://assets/garden_guard/s5_reel_kit/reel_glass_reflection.png",
	"lamp_on": "res://assets/garden_guard/s5_reel_kit/lamp_on.png",
	"lamp_off": "res://assets/garden_guard/s5_reel_kit/lamp_off.png",
	"lever_plate": "res://assets/garden_guard/s5_reel_kit/lever_plate.png",
	"lever_base": "res://assets/garden_guard/s5_reel_kit/lever_base.png",
	"lever_shaft": "res://assets/garden_guard/s5_reel_kit/lever_shaft.png",
	"lever_ball": "res://assets/garden_guard/s5_reel_kit/lever_ball.png",
	"console_fascia": "res://assets/garden_guard/s5_reel_kit/console_fascia.png",
	"stake_plate": "res://assets/garden_guard/s5_reel_kit/stake_plate.png",
	"result_plate": "res://assets/garden_guard/s5_reel_kit/result_plate.png",
	"payline_plate": "res://assets/garden_guard/s5_reel_kit/payline_plate.png",
	"notice_wood": "res://assets/garden_guard/s5_reel_kit/notice_wood.png",
	"footer_blooms": "res://assets/garden_guard/s5_reel_kit/footer_blooms.png",
	"pull_button_normal": "res://assets/garden_guard/s5_reel_kit/pull_button_normal.png",
	"pull_button_pressed": "res://assets/garden_guard/s5_reel_kit/pull_button_pressed.png",
	"pull_button_disabled": "res://assets/garden_guard/s5_reel_kit/pull_button_disabled.png",
	"utility_button_normal": "res://assets/garden_guard/s5_reel_kit/utility_button_normal.png",
	"utility_button_pressed": "res://assets/garden_guard/s5_reel_kit/utility_button_pressed.png",
	"utility_button_disabled": "res://assets/garden_guard/s5_reel_kit/utility_button_disabled.png",
	"exit_button_normal": "res://assets/garden_guard/s5_reel_kit/exit_button_normal.png",
	"exit_button_pressed": "res://assets/garden_guard/s5_reel_kit/exit_button_pressed.png",
	"exit_button_disabled": "res://assets/garden_guard/s5_reel_kit/exit_button_disabled.png",
	"tile_cream": "res://assets/garden_guard/s5_reel_kit/tile_cream.png",
	"tile_mint": "res://assets/garden_guard/s5_reel_kit/tile_mint.png",
	"tile_lilac": "res://assets/garden_guard/s5_reel_kit/tile_lilac.png",
	"tile_highlight": "res://assets/garden_guard/s5_reel_kit/tile_highlight.png",
}
const TILE_IDS := ["tile_cream", "tile_mint", "tile_lilac"]
static var _art: Dictionary = {}

## 同一张切片只加载一次，绘制里不再反复创建纹理。
static func art(id: String) -> Texture2D:
	if _art.has(id):
		return _art[id]
	var path: String = KIT_TEXTURE_PATHS.get(id, "")
	if path.is_empty():
		return null
	var texture := load(path) as Texture2D
	_art[id] = texture
	return texture

static func tile_texture(symbol: int) -> Texture2D:
	return art(TILE_IDS[posmod(symbol, TILE_IDS.size())])

# ---------------------------------------------------------------- 坐标映射（1120×1060 → 760×720）
const SRC_W := 1120.0
const SRC_H := 1060.0
const S := 760.0 / SRC_W
const OY := (720.0 - SRC_H * S) * 0.5

static func pt(x: float, y: float) -> Vector2:
	return Vector2(x * S, y * S + OY)

static func area(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * S, y * S + OY, w * S, h * S)

# ---------------------------------------------------------------- 布局常量（760×720 逻辑像素）
## 整机有效机身轮廓（供庆祝特效裁切，不超出外壳黄铜圆角）。
const SHELL := Rect2(14.0, 9.0, 733.0, 699.0)
const SHELL_RADIUS := 36.0
const CANVAS_RECT := Rect2(0.0, OY, SRC_W * S, SRC_H * S)

const CANOPY := Rect2(59.0 * S, 10.0 * S + OY, 999.0 * S, 112.0 * S)
const SIGN := Rect2(256.0 * S, 34.0 * S + OY, 608.0 * S, 92.0 * S)
const TITLE_SLOT := Rect2(285.0 * S, 46.0 * S + OY, 550.0 * S, 66.0 * S)
const SPRIG_LEFT := Rect2(201.0 * S, 50.0 * S + OY, 113.0 * S, 79.0 * S)
const SPRIG_RIGHT := Rect2(807.0 * S, 50.0 * S + OY, 113.0 * S, 79.0 * S)
const SUBTITLE := Rect2(374.0 * S, 119.0 * S + OY, 372.0 * S, 38.0 * S)
const SUBTITLE_SLOT := Rect2(403.0 * S, 125.0 * S + OY, 314.0 * S, 20.5 * S)

const WALLET := Rect2(77.0 * S, 167.0 * S + OY, 474.0 * S, 70.0 * S)
const WALLET_LABEL := Rect2(100.0 * S, 180.0 * S + OY, 118.0 * S, 38.5 * S)
const WALLET_DIGITS := Rect2(218.0 * S, 181.2 * S + OY, 312.0 * S, 36.0 * S)

const PAYOUT := Rect2(569.0 * S, 167.0 * S + OY, 474.0 * S, 70.0 * S)
const PAYOUT_LABEL := Rect2(592.0 * S, 180.0 * S + OY, 118.0 * S, 38.5 * S)
const PAYOUT_DIGITS := Rect2(710.0 * S, 181.2 * S + OY, 312.0 * S, 36.0 * S)

## 3×3 符号窗：reel_well / reel_bezel 在 WINDOW，裁切开孔在 GLASS（比前框内缘宽 1px，前框无缝压边）。
const WINDOW := Rect2(72.0 * S, 249.0 * S + OY, 725.0 * S, 466.0 * S)
const GLASS := Rect2(102.0 * S, 276.0 * S + OY, 665.0 * S, 405.0 * S)
const GLASS_REFLECTION := Rect2(102.0 * S, 277.0 * S + OY, 665.0 * S, 62.0 * S)
const GLASS_CORNER_RADIUS := 8.5

## 三列对称落位（以 reel_bezel 实际开孔 1.0..663.5 / 1.0..403.5 居中，消除左右偏心）。
const REEL_TILE_ORIGIN := Vector2(7.25 * S, 6.25 * S)
const REEL_TILE_SIZE := Vector2(210.0 * S, 128.0 * S)
const REEL_TILE_STEP := Vector2(220.0 * S, 132.0 * S)
const REEL_ICON_SIZE := Vector2(72.0, 72.0)

## 轮窗黄铜两侧 14 颗灯珠中心（1120×1060 坐标）。
const LAMP_SRC_CENTERS := [
	Vector2(89, 311), Vector2(89, 368), Vector2(89, 425), Vector2(89, 482),
	Vector2(89, 539), Vector2(89, 596), Vector2(89, 653),
	Vector2(780, 311), Vector2(780, 368), Vector2(780, 425), Vector2(780, 482),
	Vector2(780, 539), Vector2(780, 596), Vector2(780, 653),
]
const LAMP_SIZE := Vector2(36.0 * S, 36.0 * S)

## 摇杆区：底座、杆身、球头共用插口支点 BASE = (924, 606)。
const LEVER := Rect2(792.0 * S, 249.0 * S + OY, 264.0 * S, 466.0 * S)
const LEVER_BASE_RECT := Rect2(839.0 * S, 527.0 * S + OY, 177.0 * S, 166.0 * S)
const BASE := Vector2(924.0 * S, 606.0 * S + OY)
const LEVER_SHAFT_PIVOT_X := 18.0
const LEVER_SHAFT_PIVOT_Y := 237.0
const LEVER_SHAFT_W := 37.0
const LEVER_SHAFT_H := 247.0
const LEVER_BALL_W := 107.0
const LEVER_BALL_H := 113.0
const LEVER_BALL_PIVOT_X := 53.0
const LEVER_BALL_PIVOT_Y := 54.0
const LEVER_ARM_LENGTH := 226.0

## 下部控制台与控件。
const CONSOLE := Rect2(68.0 * S, 722.0 * S + OY, 984.0 * S, 289.0 * S)
const WAGER := Rect2(85.0 * S, 735.0 * S + OY, 456.0 * S, 62.0 * S)
const WAGER_LABEL := Rect2(106.0 * S, 745.2 * S + OY, 90.0 * S, 36.0 * S)
const WAGER_DIGITS := Rect2(266.0 * S, 748.2 * S + OY, 254.0 * S, 30.0 * S)
const RAIL := Rect2(552.0 * S, 735.0 * S + OY, 492.0 * S, 62.0 * S)
const RAIL_INNER := Rect2(566.0 * S, 745.2 * S + OY, 464.0 * S, 36.0 * S)
const RULES := Rect2(85.0 * S, 810.0 * S + OY, 389.0 * S, 182.0 * S)
const SIGN2 := Rect2(483.0 * S, 813.0 * S + OY, 223.0 * S, 174.0 * S)
## 派彩概率键落在木牌下半部居中偏左，避开右下角雏菊花簇。
const TAG := Rect2(516.0 * S, 916.0 * S + OY, 148.0 * S, 54.0 * S)
const FOOTER_BLOOMS := Rect2(670.0 * S, 951.0 * S + OY, 82.0 * S, 57.0 * S)
const BIG := Rect2(719.0 * S, 806.0 * S + OY, 320.0 * S, 103.0 * S)
const FUNC := [
	Rect2(723.0 * S, 922.0 * S + OY, 154.0 * S, 60.0 * S),
	Rect2(883.0 * S, 922.0 * S + OY, 154.0 * S, 60.0 * S),
]

## 顶栏工具条（最小化 / 音量 / 退出）：落在遮阳棚右上空位，避开右侧雏菊花枝。
const TOOLBAR_RIGHT := 722.0
const TOOLBAR_TOP := 34.0
const TOOLBAR_SIZE := 28.0
const TOOLBAR_GAP := 4.0

# ---------------------------------------------------------------- 调色板
const TITLE_INK := Color("35543b")
const CREAM_TEXT := Color("fff0c8")
const RESULT_GOLD := Color("ffe4a2")
const LED_ORANGE := Color("ff9458")
const LED_WARN := Color("ff5238")
const WOOD_INK := Color("5a3216")
const WOOD_HINT := Color("754827")

# ---------------------------------------------------------------- 七段数码管字形
const SEG_MASKS := ["abcdef", "bc", "abdeg", "abcdg", "bcfg", "acdfg", "acdefg", "abc", "abcdefg", "abcdfg"]
const SEG_SHAPES := {
	"a": [Vector2(5, 1), Vector2(23, 1), Vector2(27, 4), Vector2(22, 7), Vector2(6, 7), Vector2(2, 4)],
	"b": [Vector2(23, 9), Vector2(27, 5), Vector2(29, 9), Vector2(29, 23), Vector2(26, 26), Vector2(22, 22)],
	"c": [Vector2(22, 31), Vector2(26, 27), Vector2(29, 31), Vector2(29, 45), Vector2(26, 49), Vector2(22, 45)],
	"d": [Vector2(6, 47), Vector2(22, 47), Vector2(26, 51), Vector2(23, 54), Vector2(5, 54), Vector2(2, 50)],
	"e": [Vector2(1, 31), Vector2(4, 27), Vector2(8, 31), Vector2(8, 45), Vector2(4, 49), Vector2(1, 45)],
	"f": [Vector2(1, 9), Vector2(4, 5), Vector2(8, 9), Vector2(8, 22), Vector2(4, 26), Vector2(1, 22)],
	"g": [Vector2(6, 24), Vector2(22, 24), Vector2(26, 27), Vector2(22, 30), Vector2(6, 30), Vector2(2, 27)],
	",": [Vector2(5, 45), Vector2(13, 45), Vector2(7, 55), Vector2(2, 55)],
}
static var _payline_card_style: StyleBoxFlat
static var _brass_buttons: Dictionary = {}

## 生成与 exit_button 同系的立体黄铜圆钮贴图（全局缓存，各状态只建一次）。
static func brass_round_texture(state: String) -> Texture2D:
	if _brass_buttons.has(state):
		return _brass_buttons[state]
	const N := 96
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var cx := 48.0
	var cy := 46.5 if state != "pressed" else 48.0
	var r_outer := 43.5
	var r_rim_in := 35.0
	var r_disc := 33.5
	var gain := 1.08 if state == "hover" else (0.88 if state == "pressed" else (0.76 if state == "disabled" else 1.0))
	for y in range(N):
		for x in range(N):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var d := sqrt(dx * dx + dy * dy)
			# 底部立体投影（与 exit_button_normal 阴影走向一致）
			var sd := sqrt(dx * dx + pow(dy - 5.0, 2.0))
			var col := Color(0, 0, 0, 0)
			if sd < r_outer + 2.0:
				var sa := (1.0 - smoothstep(r_outer - 3.0, r_outer + 2.0, sd)) * 0.58
				col = Color(0.24, 0.11, 0.04, sa)
			if d <= r_outer + 1.2:
				var ny := clampf(dy / r_outer, -1.0, 1.0)
				var nx := clampf(dx / r_outer, -1.0, 1.0)
				var light := clampf(0.54 - ny * 0.44 - nx * 0.16, 0.0, 1.0)
				var face: Color
				if d > r_outer - 2.6:
					face = Color("6b3b12").lerp(Color("a86e2a"), light)
				elif d > r_rim_in:
					var bevel := smoothstep(r_rim_in, r_outer - 3.0, d)
					var ring_light := clampf(0.5 + 0.5 * sin((bevel * 1.15 - ny * 0.55) * PI), 0.0, 1.0)
					face = Color("a76a25").lerp(Color("ffe6a6"), ring_light * 0.85)
				elif d > r_disc:
					face = Color("5a3616")
				else:
					var inner_t := clampf((dy + r_disc) / (r_disc * 2.0), 0.0, 1.0)
					face = Color("fdf1cb").lerp(Color("e7c27c"), inner_t * 0.82)
					# 左上微高光
					var spec := 1.0 - smoothstep(0.0, r_disc * 0.85, Vector2(dx + 8.0, dy + 10.0).length())
					face = face.lerp(Color(1.0, 0.99, 0.94), spec * 0.28)
				face = Color(minf(1.0, face.r * gain), minf(1.0, face.g * gain), minf(1.0, face.b * gain), 1.0)
				var cov := 1.0 - smoothstep(r_outer - 0.6, r_outer + 1.0, d)
				col = col.blend(Color(face.r, face.g, face.b, cov))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_brass_buttons[state] = tex
	return tex

# ---------------------------------------------------------------- 静态层（只画一次）
static func draw_part(view, id: String, rect: Rect2, tint: Color = Color.WHITE) -> void:
	var texture := art(id)
	if texture != null:
		view.draw_texture_rect(texture, rect, false, tint)

## The rear rim and its recessed lower ledge are static. No material runs on the rolling reels.
static func draw_case_return(view: Control) -> void:
	var bed := Rect2(12, 11, 739, 705)
	C.fill_round(view, bed, 30.0, Color("743c2b"), Color("412c24"))
	# A slim edge bead separates the outer return from the front, not a second face.
	C.fill_round(view, bed.grow_individual(-1.5, -1, -2.0, -3.0), 29, Color("be8653"), Color("8f5e3d"))
	C.fill_round(view, bed.grow_individual(-2, -3, -4.5, -6), 28, Color("835038"), Color("553328"))

static func draw_base_moulding(view: Control) -> void:
	# Flared wooden foot, with brass caps. Keep the hardware clear of the console.
	var foot := Rect2(63, 701.5, 629, 9)
	C.fill_round(view, foot, 4.5, Color("69452d"), Color("432d27"))
	view.draw_line(Vector2(76, 703), Vector2(679, 703), Color("d2a16b"), 1, true)
	for x in [83.0, 664.0]:
		var cap := Rect2(x, 701.5, 9, 8)
		C.fill_round(view, cap, 2, Color("f7d69b"), Color("9c6331"))
		view.draw_line(Vector2(x + 2, 704), Vector2(x + 6, 704), Color("f9e6bc"), 1, true)

## 整机静态层：按严格 z 顺序铺入透明 PNG 切片与静态文字、连线点阵。
static func shell(view, font: Font, title_size: int) -> void:
	# Original transparent silhouette, offset toward the light: the right and bottom
	# reveal the dark return of the cabinet, without shifting the glass or hit targets.
	draw_case_return(view)
	draw_part(view, "cabinet_shell", Rect2(CANVAS_RECT.position + Vector2(-1, -2), CANVAS_RECT.size - Vector2(6, 7)))
	draw_base_moulding(view)
	draw_part(view, "scalloped_canopy", CANOPY)
	draw_part(view, "wallet_meter", WALLET)
	draw_part(view, "payout_meter", PAYOUT)
	draw_part(view, "marquee", SIGN)
	draw_part(view, "subtitle_plate", SUBTITLE)
	draw_part(view, "floral_sprig_left", SPRIG_LEFT)
	draw_part(view, "floral_sprig_right", SPRIG_RIGHT)
	draw_part(view, "console_fascia", CONSOLE)
	draw_part(view, "reel_well", WINDOW)
	draw_part(view, "lever_plate", LEVER)
	draw_part(view, "stake_plate", WAGER)
	draw_part(view, "result_plate", RAIL)
	draw_part(view, "payline_plate", RULES)
	draw_part(view, "notice_wood", SIGN2)
	draw_part(view, "footer_blooms", FOOTER_BLOOMS)
	draw_part(view, "lever_base", LEVER_BASE_RECT)

	# 标题与副标题（使用游戏字体，自动适配大字号）
	var title_pts := C.fit_points(font, "田园 · 摇杆老虎机", TITLE_SLOT, title_size, 18, 12.0, 1.0)
	text(view, font, "田园 · 摇杆老虎机", Rect2(TITLE_SLOT.position + Vector2(0, 1.0), TITLE_SLOT.size),
		title_pts, Color(1, 0.97, 0.88, 0.45))
	text(view, font, "田园 · 摇杆老虎机", TITLE_SLOT, title_pts, TITLE_INK)

	var sub_pts := C.fit_points(font, "按有效连线数派彩", SUBTITLE_SLOT, 12 + (title_size - 28) / 2, 10, 8.0, 1.0)
	text(view, font, "按有效连线数派彩", SUBTITLE_SLOT, sub_pts, CREAM_TEXT)

	# 顶部与投入表头标签
	var meter_pts := C.fit_points(font, "持有金币", WALLET_LABEL, 14 + maxi(0, (title_size - 28) / 2), 11, 4.0, 1.0)
	text(view, font, "持有金币", WALLET_LABEL, meter_pts, CREAM_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	text(view, font, "本轮派彩", PAYOUT_LABEL, meter_pts, CREAM_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	text(view, font, "下注", WAGER_LABEL, meter_pts, CREAM_TEXT, HORIZONTAL_ALIGNMENT_LEFT)

	# 连线派奖说明（绑定真实 Rules.LINES 8 条规则）
	draw_paylines(view, font)

## 前压层（在转轮 SubViewport 之上）：顶部玻璃反光 + 黄铜开孔前框。
static func draw_glass(view) -> void:
	draw_part(view, "reel_glass_reflection", GLASS_REFLECTION)
	draw_part(view, "reel_bezel", WINDOW)

## 轮窗两侧 14 颗灯珠（在 reel_bezel 之上）。
static func draw_lamps(view, lit_states: Array = []) -> void:
	var tex_on := art("lamp_on")
	var tex_off := art("lamp_off")
	var half := LAMP_SIZE * 0.5
	for i in range(LAMP_SRC_CENTERS.size()):
		var src: Vector2 = LAMP_SRC_CENTERS[i]
		var center := pt(src.x, src.y)
		var lit := true if i >= lit_states.size() else bool(lit_states[i])
		var texture := tex_on if lit else tex_off
		if texture != null:
			view.draw_texture_rect(texture, Rect2(center - half, LAMP_SIZE), false)

## 增强版 14 颗黄铜灯珠：在原贴图基础上叠加光晕与情绪配色（听牌橙金 / 双线暖浪 / 大奖彩虹狂欢）。
static func draw_lamps_fx(view, specs: Array) -> void:
	var tex_on := art("lamp_on")
	var tex_off := art("lamp_off")
	var half := LAMP_SIZE * 0.5
	for i in range(LAMP_SRC_CENTERS.size()):
		var src: Vector2 = LAMP_SRC_CENTERS[i]
		var center := pt(src.x, src.y)
		var spec: Dictionary = specs[i] if i < specs.size() else {"power": 0.5, "tint": Color("ffe594")}
		var power: float = clampf(float(spec.get("power", 0.5)), 0.0, 1.2)
		var tint: Color = spec.get("tint", Color("ffe594"))
		var texture := tex_on if power >= .28 else tex_off
		if texture != null:
			view.draw_texture_rect(texture, Rect2(center - half, LAMP_SIZE), false)
		if power > .22:
			C.disc(view, center, 13.5 + 4.5 * minf(1.0, power), Color(tint, .22 * power))
			C.disc(view, center, 7.6, Color(tint.lightened(.35), .48 * minf(1.0, power)))
			C.disc(view, center, 3.6, Color(1.0, .99, .90, .78 * minf(1.0, power)))

# ---------------------------------------------------------------- 实体摇杆（零断层 + 电弧充能与发炮反冲）
## 底座固定在静态层；杆身只做纵向透视缩短、插口固定在 BASE，球头永不压扁。
static func lever(view, pull: float, hover: float, charge: float = 0.0, recoil: float = 0.0,
		clock: float = 0.0, font: Font = null) -> void:
	var t := clampf(pull, 0.0, 1.0)
	var ch := clampf(charge, 0.0, 1.0)
	var rec := clampf(recoil, 0.0, 1.0)
	# 充能时底座亮起呼吸能量光环
	if ch > .03 or rec > .03:
		var energy := maxf(ch, rec * .85)
		var pulse := .65 + .35 * sin(clock * 15.0)
		C.disc(view, BASE, 58.0 + 10.0 * energy, Color("ffe066", .18 * energy * pulse))
		view.draw_arc(BASE, 48.0 + 4.0 * pulse, 0.0, TAU, 40, Color("ffe885", .52 * energy), 2.8, true)
	var jitter := sin(clock * 58.0) * ch * 2.2 if ch > .08 else 0.0
	var angle := deg_to_rad(-12.0 * t + 9.0 * rec + jitter)
	var length := lerpf(1.0, 0.72, t)
	var shaft_tex := art("lever_shaft")
	var ball_tex := art("lever_ball")
	view.draw_set_transform(BASE, angle, Vector2.ONE)
	if shaft_tex != null:
		var sx := -LEVER_SHAFT_PIVOT_X * S
		var sy := -LEVER_SHAFT_PIVOT_Y * S * length
		var sw := LEVER_SHAFT_W * S
		var sh := LEVER_SHAFT_H * S * length
		view.draw_texture_rect(shaft_tex, Rect2(sx, sy, sw, sh), false)
	var ball_center := Vector2(0.0, -LEVER_ARM_LENGTH * length * S)
	if ch > .04 or rec > .04:
		var glow := maxf(ch, rec)
		C.disc(view, ball_center, 46.0 + 18.0 * glow, Color("ff8c38", .24 * glow))
		C.disc(view, ball_center, 36.0 + 10.0 * glow, Color("ffe97a", .42 * glow))
		view.draw_arc(ball_center, 39.0 + 4.0 * glow, clock * 8.0, clock * 8.0 + PI * 1.35 * glow,
			24, Color("fff6c4", .85 * glow), 2.6, true)
	if ball_tex != null:
		var scale_b := 1.0 + .07 * ch
		var bw := LEVER_BALL_W * S * scale_b
		var bh := LEVER_BALL_H * S * scale_b
		var bx := -LEVER_BALL_PIVOT_X * S * scale_b
		var by := (-LEVER_BALL_PIVOT_Y * scale_b - LEVER_ARM_LENGTH * length) * S
		var tint := Color.WHITE.lerp(Color(1.07, 1.03, 1.0), clampf(hover, 0.0, 1.0) * (1.0 - t * 0.6))
		if ch > .05:
			tint = tint.lerp(Color(1.22, 1.12, 0.92), ch * .8)
		view.draw_texture_rect(ball_tex, Rect2(bx, by, bw, bh), false, tint)
	view.draw_set_transform(Vector2.ZERO)
	if ch > .12 and font != null:
		var bar := Rect2(LEVER.position.x + 16.0, LEVER.end.y - 26.0, LEVER.size.x - 32.0, 18.0)
		C.fill_round(view, bar, 9.0, Color("381d0b", .78), Color("221006", .85))
		C.box(view, bar, Color.TRANSPARENT, Color("ffe078", .75), 9, 1)
		text(view, font, "⚡ 暴击充能 %d%%" % roundi(ch * 100.0), bar, 10, Color("ffe88a"))

# ---------------------------------------------------------------- 数码管读数
static func draw_wallet_readout(view, value_text: String, pulse: float = 0.0) -> void:
	if pulse > .03:
		C.box(view, WALLET.grow(1.5), Color.TRANSPARENT, Color("ffe680", pulse * .85), 11, 2)
	var tint := LED_ORANGE.lerp(Color("fff2a6"), clampf(pulse * .78, 0.0, 1.0))
	draw_segments(view, WALLET_DIGITS, value_text, tint, 8)

static func draw_payout_readout(view, value_text: String, pulse: float = 0.0, lit: bool = false) -> void:
	if pulse > .03:
		C.box(view, PAYOUT.grow(1.5), Color.TRANSPARENT, Color("ffe680", pulse * .85), 11, 2)
	var base := Color("ffb84d") if lit else LED_ORANGE
	var tint := base.lerp(Color("fff4b2"), clampf(pulse * .78, 0.0, 1.0))
	draw_segments(view, PAYOUT_DIGITS, value_text, tint, 8)

static func draw_stake_readout(view, value_text: String, warning: bool) -> void:
	draw_segments(view, WAGER_DIGITS, value_text, LED_WARN if warning else LED_ORANGE, 5)

## 向量七段数码管：带暗淡未亮底段与收窄千位逗号，长数字（200,000,000）自动完整显示。
static func draw_segments(view, box: Rect2, value_text: String, color: Color, min_digits: int = 8) -> void:
	if value_text.is_empty() or box.size.x <= 0.0 or box.size.y <= 0.0:
		return
	var digit_count := 0
	for i in range(value_text.length()):
		if value_text.substr(i, 1) != ",":
			digit_count += 1
	var pad := maxi(0, min_digits - digit_count)
	var chars := PackedStringArray()
	for _i in range(pad):
		chars.append(" ")
	for i in range(value_text.length()):
		chars.append(value_text.substr(i, 1))
	var total_units := 0.0
	for ch in chars:
		total_units += 14.0 if ch == "," else 32.0
	var scale_factor := minf(box.size.y / 57.0, box.size.x / maxf(1.0, total_units + 5.0))
	var cursor_x := box.end.x - total_units * scale_factor
	var top := box.position.y + (box.size.y - 55.0 * scale_factor) * 0.5
	var faint := Color(color, 0.08)
	for ch in chars:
		if ch == ",":
			var pts := PackedVector2Array()
			for p: Vector2 in SEG_SHAPES[","]:
				pts.append(Vector2(cursor_x + scale_factor * (p.x - p.y * 0.055), top + scale_factor * p.y))
			view.draw_colored_polygon(pts, color)
			cursor_x += 14.0 * scale_factor
			continue
		var mask: String = SEG_MASKS[int(ch)] if ch.is_valid_int() else ("g" if ch == "-" else "")
		for key in "abcdefg":
			var pts := PackedVector2Array()
			for p: Vector2 in SEG_SHAPES[key]:
				pts.append(Vector2(cursor_x + scale_factor * (p.x - p.y * 0.055), top + scale_factor * p.y))
			view.draw_colored_polygon(pts, color if mask.contains(key) else faint)
		cursor_x += 32.0 * scale_factor

# ---------------------------------------------------------------- 连线说明面板
static func draw_paylines(view, font: Font) -> void:
	if _payline_card_style == null:
		_payline_card_style = StyleBoxFlat.new()
		_payline_card_style.bg_color = Color("142c22")
		_payline_card_style.border_color = Color("6b643e")
		_payline_card_style.set_border_width_all(1)
		_payline_card_style.set_corner_radius_all(4)
		_payline_card_style.anti_aliasing = true

	var title_rect := area(106.0, 818.0, 180.0, 22.0)
	var badge_rect := area(296.0, 818.0, 156.0, 22.0)
	text(view, font, "连线派奖说明", title_rect, 11, CREAM_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	text(view, font, "有效线 ×%d" % Rules.LINES.size(), badge_rect, 10, Color("c4d3a2"), HORIZONTAL_ALIGNMENT_RIGHT)

	var card_w := 81.0 * S
	var card_h := 56.0 * S
	var step_x := 89.0 * S
	var step_y := 63.0 * S
	var grid_origin := pt(105.5, 849.0)
	for i in range(mini(Rules.LINES.size(), 8)):
		var col := i % 4
		var row := i / 4
		var card := Rect2(grid_origin + Vector2(col * step_x, row * step_y), Vector2(card_w, card_h))
		view.draw_style_box(_payline_card_style, card)
		text(view, font, str(i + 1), Rect2(card.position.x, card.position.y + 1.0, card.size.x, 11.0),
			9, Color("f7deb0"))
		var dot_origin := card.position + Vector2(card.size.x * 0.5 - 12.0, 16.0)
		var dot_step := Vector2(12.0, 8.2)
		var line: Array = Rules.LINES[i]
		var poly := PackedVector2Array()
		for cell in line:
			var idx := int(cell)
			poly.append(dot_origin + Vector2((idx % 3) * dot_step.x, (idx / 3) * dot_step.y))
		if poly.size() > 1:
			view.draw_polyline(poly, Color("d4aa52"), 1.4, true)
		for cell in range(9):
			var live: bool = cell in line
			var p := dot_origin + Vector2((cell % 3) * dot_step.x, (cell / 3) * dot_step.y)
			view.draw_circle(p, 2.2 if live else 1.35, Color("f8dc94") if live else Color("4a6849"), true, -1, true)

## 动态高亮左下角已命中的迷你连线卡片（只画亮起项，静态底卡继续留在背景层）。
static func draw_lit_paylines(view, font: Font, lit_indices: PackedInt32Array, clock: float) -> void:
	if lit_indices.is_empty():
		return
	var card_w := 81.0 * S
	var card_h := 56.0 * S
	var step_x := 89.0 * S
	var step_y := 63.0 * S
	var grid_origin := pt(105.5, 849.0)
	for raw_i in lit_indices:
		var i := int(raw_i)
		if i < 0 or i >= mini(Rules.LINES.size(), 8):
			continue
		var col := i % 4
		@warning_ignore("integer_division")
		var row := i / 4
		var card := Rect2(grid_origin + Vector2(float(col) * step_x, float(row) * step_y), Vector2(card_w, card_h))
		var pulse := .75 + .25 * sin(clock * 10.0 + float(i))
		C.fill_round(view, card, 4.0, Color("2e5c38"), Color("1b3d24"))
		C.box(view, card, Color.TRANSPARENT, Color("ffe26a", .75 + .25 * pulse), 4, 2)
		text(view, font, str(i + 1), Rect2(card.position.x, card.position.y + 1.0, card.size.x, 11.0),
			9, Color("fff7be"))
		var dot_origin := card.position + Vector2(card.size.x * 0.5 - 12.0, 16.0)
		var dot_step := Vector2(12.0, 8.2)
		var line: Array = Rules.LINES[i]
		var poly := PackedVector2Array()
		for cell in line:
			var idx := int(cell)
			@warning_ignore("integer_division")
			poly.append(dot_origin + Vector2(float(idx % 3) * dot_step.x, float(idx / 3) * dot_step.y))
		if poly.size() > 1:
			view.draw_polyline(poly, Color("ffe46e"), 2.1, true)
		for cell in range(9):
			var live: bool = cell in line
			@warning_ignore("integer_division")
			var p := dot_origin + Vector2(float(cell % 3) * dot_step.x, float(cell / 3) * dot_step.y)
			view.draw_circle(p, 2.7 if live else 1.35, Color("fffad0") if live else Color("4a6849"), true, -1, true)

# ---------------------------------------------------------------- 三态实体按钮（无矩形底影）
static func dome_button(view, rect: Rect2, label: String, font: Font, enabled: bool, hover: float,
		pressed: bool, font_bonus: int = 0) -> void:
	var id := "pull_button_disabled" if not enabled else (
		"pull_button_pressed" if pressed else "pull_button_normal")
	var shade := Color.WHITE
	if enabled and not pressed and hover > 0.0:
		shade = Color(1.07, 1.04, 1.02)
	draw_part(view, id, rect, shade)
	var center_y := rect.position.y + rect.size.y * (0.495 if pressed else 0.462)
	var box_h := rect.size.y * 0.56
	var text_rect := Rect2(rect.position.x + 14.0, center_y - box_h * 0.5, rect.size.x - 28.0, box_h)
	var pts := C.fit_points(font, label, text_rect, 22 + font_bonus, 14, 6.0, 1.0)
	var ink := CREAM_TEXT if enabled else Color("cbb89b")
	text(view, font, label, Rect2(text_rect.position + Vector2(0, 1.2), text_rect.size), pts, Color("5a1608", 0.72))
	text(view, font, label, text_rect, pts, ink)

static func small_key(view, rect: Rect2, label: String, font: Font, enabled: bool, hover: float,
		pressed: bool, font_bonus: int = 0) -> void:
	var id := "utility_button_disabled" if not enabled else (
		"utility_button_pressed" if pressed else "utility_button_normal")
	var shade := Color.WHITE
	if enabled and not pressed and hover > 0.0:
		shade = Color(1.07, 1.06, 1.03)
	draw_part(view, id, rect, shade)
	var center_y := rect.position.y + rect.size.y * (0.470 if pressed else 0.435)
	var box_h := rect.size.y * 0.52
	var text_rect := Rect2(rect.position.x + 8.0, center_y - box_h * 0.5, rect.size.x - 16.0, box_h)
	var pts := C.fit_points(font, label, text_rect, 12 + font_bonus, 9, 4.0, 1.0)
	var ink := CREAM_TEXT if enabled else Color("b4aa96")
	text(view, font, label, Rect2(text_rect.position + Vector2(0, 1.0), text_rect.size), pts, Color("0c1c12", 0.7))
	text(view, font, label, text_rect, pts, ink)

static func tag(view, rect: Rect2, label: String, font: Font, enabled: bool, hover: bool,
		pressed: bool, font_bonus: int = 0) -> void:
	small_key(view, rect, label, font, enabled, 1.0 if hover else 0.0, pressed, font_bonus)

# ---------------------------------------------------------------- 文字工具
static func text(view, font: Font, message: String, rect: Rect2, points: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if font == null or message.is_empty():
		return
	var baseline := rect.position.y + (rect.size.y + font.get_ascent(points) - font.get_descent(points)) * 0.5 - float(points) * 0.06
	view.draw_string(font, Vector2(rect.position.x, baseline), message, align, rect.size.x, points, color)

static func carved(view, font: Font, message: String, rect: Rect2, points: int,
		color: Color = WOOD_INK) -> void:
	if font == null or message.is_empty():
		return
	var fit := C.fit_points(font, message, rect, points, 9, 4.0, 1.0)
	var baseline := rect.position.y + (rect.size.y + font.get_ascent(fit) - font.get_descent(fit)) * 0.5
	view.draw_string(font, Vector2(rect.position.x, baseline + 1.0), message,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fit, Color(1, 0.94, 0.80, 0.48))
	view.draw_string(font, Vector2(rect.position.x, baseline), message,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fit, color)
