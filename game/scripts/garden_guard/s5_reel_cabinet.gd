extends RefCounted
## 田园摇杆老虎机（3×3 转轮）的专属机台美术。
##
## 视觉基准是 `slot_machine_reference_kit/target_reference.png`：
## 暖红珐琅机壳、黄铜厚包边、奶油标题牌、墨绿摇杆面板、亚克力符号窗、
## 红色七段管、树脂球头。整机按 L0–L6 分层绘制：
##   背景 → 窗口总边框 → 珐琅机壳 → 内凹安装槽 → 金属框架 → 面板/摇杆/文字 → 玻璃反光
##
## 光影统一：一盏灯在左上，所有凸起件向右下投影，所有凹陷件顶部内阴影。
## 这里只画东西：不读钱包、不结算、不认识奖项规则。

const C = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

# ---------------------------------------------------------------- 美术素材
## 只存放无法用程序稳定复现的件：树脂球头、黄铜杆身、机械底座、美术字标题牌、红按钮。
const KIT_TEXTURE_PATHS := {
	"lever_ball": "res://assets/garden_guard/s5_reel_kit/lever_ball.png",
	"lever_shaft": "res://assets/garden_guard/s5_reel_kit/lever_shaft.png",
	"lever_base": "res://assets/garden_guard/s5_reel_kit/lever_base.png",
	"marquee": "res://assets/garden_guard/s5_reel_kit/marquee.png",
	"pull_button": "res://assets/garden_guard/s5_reel_kit/pull_button.png",
}
static var _art: Dictionary = {}

## 同一张切片只读一次，绘制里不再反复创建纹理。
static func art(id: String) -> Texture2D:
	if _art.has(id):
		return _art[id]
	var path: String = KIT_TEXTURE_PATHS.get(id, "")
	if path.is_empty():
		return null
	var texture := load(path) as Texture2D
	_art[id] = texture
	return texture

## 把一张带透明边的圆形切片按「可见直径」铺到目标圆上。
## `inset` 是切片里圆形内容占整幅的比例（见素材生成脚本）。
static func art_circle(view, id: String, center: Vector2, radius: float, inset: float,
		tint: Color = Color.WHITE) -> void:
	var texture := art(id)
	if texture == null:
		return
	var half := radius / inset
	view.draw_texture_rect(texture, Rect2(center - Vector2(half, half), Vector2(half, half) * 2.0),
		false, tint)

# ---------------------------------------------------------------- 布局
# 整机 760×720。所有区域都留出实体结构的厚度，互不重叠。
const SHELL := Rect2(3, 3, 754, 714)
const AWNING := Rect2(16, 10, 728, 60)
const SIGN := Rect2(150, 20, 460, 54)
const SUBTITLE := Rect2(244, 76, 332, 26)
const WALLET := Rect2(26, 106, 318, 60)
const PAYOUT := Rect2(356, 106, 236, 60)
const TAG := Rect2(602, 108, 124, 56)
const FACE := Rect2(11, 172, 738, 518)
const WINDOW := Rect2(40, 188, 440, 308)
const GLASS := Rect2(58, 206, 404, 276)
const LEVER := Rect2(492, 188, 214, 308)
const WAGER := Rect2(40, 504, 300, 54)
const RAIL := Rect2(352, 504, 354, 54)
const RULES := Rect2(28, 566, 270, 122)
const SIGN2 := Rect2(306, 570, 190, 112)
const BIG := Rect2(512, 560, 194, 80)
const FUNC := [Rect2(514, 646, 92, 36), Rect2(612, 646, 92, 36)]
const PLINTH := Rect2(18, 688, 724, 24)

## 摇杆：球头、杆身、机械底座各自独立，只替换表现。
const BASE := Vector2(599, 414)
const BALL := Vector2(599, 268)
const PULLED := Vector2(624, 352)
const BALL_RADIUS := 46.0
const BASE_RADIUS := 71.0
const SHAFT_WIDTH := 30.0

# ---------------------------------------------------------------- 调色板
# 全部从参考图取样：漆面偏朱红，黄铜偏暖，绿色压得很深。
const RED_HOT := Color("dc5c36")
const RED_MID := Color("c84828")
const RED_DEEP := Color("7f1e0e")
const RED_EDGE := Color("4e1006")
const RED_SHADE := Color("3c0a03")
const CREAM := Color("fff3d8")
const CREAM_MID := Color("ffe2b2")
const CREAM_DEEP := Color("d3a367")
const GREEN_TOP := Color("2e5b41")
const GREEN := Color("21452f")
const GREEN_DEEP := Color("122a1c")
const WOOD := Color("e0b47c")
const WOOD_DEEP := Color("b8834a")
const WOOD_INK := Color("57300f")
const GLASS_DEEP := Color("1a0703")
const VELVET := Color("42201a")
const VELVET_DEEP := Color("220d08")

# ---------------------------------------------------------------- 整机
## 一整台机台的静态层：外框 → 机壳 → 遮阳棚 → 招牌 → 数码窗 → 符号窗 → 摇杆 → 控制台 → 底座。
static func shell(view, font: Font, title_size: int) -> void:
	window_edge(view)
	enamel_body(view)
	face_recess(view)
	C.awning(view, AWNING, 10.0)
	sign_plate(view, font, title_size)
	subtitle(view, font)
	led_frame(view, WALLET, "持有金币", "coin", font)
	led_frame(view, PAYOUT, "本轮派彩", "clover", font)
	board(view)
	lever_panel(view)
	console(view, font)
	plinth(view)
	decor(view)

## L1：界定游戏窗口范围的闭合实体边框。
## 深红木底 → 暖黄铜厚包边 → 内侧暗压边 → 机壳。外圈必须有明确边缘，
## 不能只压一条细描边，也不能让机台看起来直接贴在画布上。
static func window_edge(view) -> void:
	C.fill_round(view, SHELL, 24, Color("33110a"), Color("170604"))
	C.metal_frame(view, SHELL.grow(-2.6), 22, Color("b07a3a"), .80)
	C.fill_round(view, SHELL.grow(-5.4), 20, Color("6b2010"), Color("3c0f06"))
	# 铜边内侧的暗压边：机壳嵌在框里，框比机壳高一层。
	C.fill_round(view, Rect2(SHELL.position + Vector2(7.4, 8.4), SHELL.size - Vector2(14.8, 16.4)),
		18, Color(0, 0, 0, .50), Color(0, 0, 0, .22))
	view.draw_line(SHELL.position + Vector2(16, 6.0), Vector2(SHELL.end.x - 16, SHELL.position.y + 6.0),
		Color(1, .88, .68, .30), 1.2, true)
	view.draw_line(Vector2(SHELL.position.x + 6.0, SHELL.position.y + 16),
		Vector2(SHELL.position.x + 6.0, SHELL.end.y - 16), Color(1, .88, .68, .22), 1.0, true)
	view.draw_line(Vector2(SHELL.position.x + 16, SHELL.end.y - 6.0),
		Vector2(SHELL.end.x - 16, SHELL.end.y - 6.0), Color(.20, .03, .01, .55), 1.6, true)

## 前压边独立于背景与特效，按同一轮廓连续包住四边。
static func outer_trim(view) -> void:
	C.box(view, SHELL, Color.TRANSPARENT, Color("36130d"), 24, 2)
	C.box(view, SHELL.grow(-2.5), Color.TRANSPARENT, Color("b88348"), 22, 2)
	C.box(view, SHELL.grow(-5.0), Color.TRANSPARENT, Color("702416"), 19, 2)
	C.box(view, SHELL.grow(-7.0), Color.TRANSPARENT, Color("3b1b11"), 17, 1)

## L2：暖红珐琅机壳。曲面明暗来自四段叠加：底色渐变 + 顶部受光带 +
## 左侧竖向反射 + 右/下压暗，再补一圈内沿高光与底部收口。
static func enamel_body(view) -> void:
	var face := SHELL.grow(-11.0)
	C.fill_round(view, face, 15, RED_HOT, RED_DEEP)
	# 中段最暖的一块反光：漆面是弧的，不是一条直线渐变。
	C.fill_round(view, Rect2(face.position + Vector2(0, face.size.y * .18),
		Vector2(face.size.x, face.size.y * .24)), 14, Color(RED_MID, .40), Color(RED_MID, 0.0))
	# 顶部受光带：紧贴内沿的一条窄带，越往下越弱。
	C.fill_round(view, Rect2(face.position, Vector2(face.size.x, face.size.y * .09)),
		14, Color(1, .74, .50, .16), Color(1, .74, .50, 0.0))
	# 左上柔光：光源在左上，这里是整台机子最亮的一块，但只在角上。
	C.ellipse(view, Vector2(face.position.x + face.size.x * .20, face.position.y + 26),
		face.size.x * .20, .18, Color(1, .82, .62, .10))
	# 左侧竖向反射带 + 右侧压暗：曲面感来自这两条不对称的光。
	C.fill_round_h(view, Rect2(face.position + Vector2(1, 18), Vector2(face.size.x * .055, face.size.y - 40)),
		12, Color(1, .88, .72, .09), Color(1, .88, .72, 0.0))
	C.fill_round_h(view, Rect2(Vector2(face.end.x - face.size.x * .09, face.position.y + 18),
		Vector2(face.size.x * .085, face.size.y - 40)), 12,
		Color(RED_SHADE, 0.0), Color(RED_SHADE, .26))
	# 控制台那一段整体压暗：机壳向前弯下去，光到不了。
	C.fill_round(view, Rect2(Vector2(face.position.x, face.position.y + face.size.y * .74),
		Vector2(face.size.x, face.size.y * .26)), 14, Color(RED_SHADE, 0.0), Color(RED_SHADE, .30))
	# 内沿：左上一条细窄高光、右下一圈暗边。
	var r := 15.0
	C.line(view, Vector2(face.position.x + r, face.position.y + 1.1),
		Vector2(face.end.x - r, face.position.y + 1.1), Color(1, .84, .64, .50), 1.2)
	C.line(view, Vector2(face.position.x + 1.1, face.position.y + r),
		Vector2(face.position.x + 1.1, face.end.y - r), Color(1, .84, .64, .34), 1.0)
	C.line(view, Vector2(face.position.x + r, face.end.y - 1.4),
		Vector2(face.end.x - r, face.end.y - 1.4), Color(.32, .05, .02, .50), 1.6)
	# 底部收口：机台有厚度，漆面不能直接切在台面上。
	C.fill_round(view, Rect2(face.position.x + 8, face.end.y - 8, face.size.x - 16, 6),
		3.0, Color(.46, .10, .05, .30), Color(.32, .06, .03, .55))

# ---------------------------------------------------------------- 安装槽
## 机台下半部是一整块压进机壳的凹面：符号窗、摇杆、控制台都装在它上面。
## 只用一层很缓的压暗 + 顶部内阴影表达凹陷，不画硬边矩形，
## 否则又变成「一块板贴在另一块板上」。
static func face_recess(view) -> void:
	C.fill_round(view, FACE, 22, Color(.26, .04, .02, 0.0), Color(.26, .04, .02, .18))
	# 顶部内阴影：凹面的上沿挡住顶灯。
	C.vgrad(view, Rect2(FACE.position + Vector2(18, 0), Vector2(FACE.size.x - 36, 16)),
		Color(.18, .02, .01, .38), Color(.18, .02, .01, 0.0))
	# 左右两侧的内壁：面板越往里越暗。
	C.fill_round_h(view, Rect2(FACE.position + Vector2(1, 14), Vector2(9, FACE.size.y - 28)),
		8, Color(.18, .02, .01, .20), Color(.18, .02, .01, 0.0))
	C.fill_round_h(view, Rect2(Vector2(FACE.end.x - 10, FACE.position.y + 14),
		Vector2(9, FACE.size.y - 28)), 8, Color(.18, .02, .01, 0.0), Color(.18, .02, .01, .16))
	# 凹面里再被灯照到的一圈很淡的暖光：中心偏上。
	C.ellipse(view, Vector2(FACE.get_center().x, FACE.position.y + 40),
		FACE.size.x * .34, .12, Color(1, .78, .56, .05))

# ---------------------------------------------------------------- 顶部
## 奶油珐琅牌承托清理后的原美术字。
static func sign_plate(view, font: Font, title_size: int) -> void:
	var texture := art("marquee")
	C.signboard(view, SIGN, "" if texture != null else "田园 · 摇杆老虎机", font, title_size)
	if texture != null:
		var size := texture.get_size() * .64
		view.draw_texture_rect(texture, Rect2(SIGN.get_center() - size * .5, size), false)

## 招牌下的浓缩版副标题：深绿珐琅条 + 黄铜细边。
static func subtitle(view, font: Font) -> void:
	C.contact_shadow(view, SUBTITLE, 11, 3.0, .30)
	C.metal_frame(view, SUBTITLE, 11, C.BRASS, .90)
	var face_rect := SUBTITLE.grow(-3.4)
	C.fill_round(view, face_rect, 8, Color("1e4430"), Color("0d2116"))
	C.vgrad(view, Rect2(face_rect.position + Vector2(2, 1), Vector2(face_rect.size.x - 4, 7)),
		Color(1, 1, .9, .16), Color(1, 1, .9, 0.0))
	text(view, font, "按有效连线数派彩", face_rect, 11, Color("f1dfb0"))

# ---------------------------------------------------------------- 数码窗
## 黄铜安装框 → 内凹深槽 → 黑玻璃 → 顶部铭条。数字由每帧的七段管绘制。
static func led_frame(view, rect: Rect2, caption: String, icon: String, font: Font) -> void:
	C.contact_shadow(view, rect, 13, 4.0, .32)
	C.metal_frame(view, rect, 13, C.BRASS, 1.0)
	# 黄铜框向内收一级台阶，玻璃是压进去的。
	var step := rect.grow(-3.6)
	C.fill_round(view, step, 10, Color("a8763a"), Color("6b4519"))
	var glass := glass_of(rect)
	C.fill_round(view, glass, 8, GLASS_DEEP, Color("070201"))
	C.fill_round(view, glass.grow(-1.2), 7, Color("3d1a0b"), Color("100502"))
	# 顶部铭条：这一格是「持有金币」还是「本轮派彩」。
	var header := Rect2(glass.position + Vector2(1, 1), Vector2(glass.size.x - 2, 15))
	C.fill_round(view, header, 6, Color("1d3c29"), Color("0b1a10"))
	view.draw_line(Vector2(header.position.x + 6, header.position.y + 1.0),
		Vector2(header.end.x - 6, header.position.y + 1.0), Color(1, 1, .9, .20), 1.0, true)
	text(view, font, caption, header, 9, Color("ecd9a6"))
	# 玻璃：顶部一条暖光 + 一道斜向扫光 + 底部内阴影。
	C.vgrad(view, Rect2(glass.position + Vector2(1, 16), Vector2(glass.size.x - 2, 6)),
		Color(1, .90, .72, .10), Color(1, .90, .72, 0.0))
	view.draw_colored_polygon(PackedVector2Array([
		glass.position + Vector2(glass.size.x * .74, 17), glass.position + Vector2(glass.size.x * .86, 17),
		glass.position + Vector2(glass.size.x * .70, glass.size.y - 1),
		glass.position + Vector2(glass.size.x * .58, glass.size.y - 1)]), Color(1, 1, 1, .045))
	C.vgrad(view, Rect2(Vector2(glass.position.x + 1, glass.end.y - 6), Vector2(glass.size.x - 2, 5)),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .36))
	match icon:
		"coin":
			view.draw_texture_rect(Kit.coin_icon(34), Rect2(glass.position + Vector2(7, glass.size.y - 26),
				Vector2(19, 19)), false, Color(1, 1, 1, .96))
		"clover":
			clover(view, glass.position + Vector2(16, glass.size.y - 16), 8.0)

static func glass_of(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(6.2, 6.2), rect.size - Vector2(12.4, 12.4))

## 四叶草：本轮派彩的标志。
static func clover(view, center: Vector2, size: float) -> void:
	C.disc(view, center + Vector2(0, size * .18), size * 1.12, Color(0, 0, 0, .32))
	for index in range(4):
		var angle := TAU * float(index) / 4.0 - PI * .5
		var at := center + Vector2(cos(angle), sin(angle)) * size * .46
		C.ellipse(view, at, size * .40, .92, Color("3f7b3a"))
		C.ellipse(view, at - Vector2(size * .06, size * .10), size * .26, .92, Color("67a94f"))
	C.disc(view, center, size * .20, Color("2c5c2c"))
	view.draw_line(center + Vector2(size * .1, size * .3), center + Vector2(size * .3, size * .9),
		Color("2c5c2c"), maxf(1.4, size * .18), true)

## 挂在机壳上的小铜牌：派彩概率。
static func tag(view, rect: Rect2, text_value: String, font: Font,
		enabled: bool, hover: bool, pressed: bool) -> void:
	C.contact_shadow(view, rect, 10, 3.2, .30)
	C.metal_frame(view, rect, 10, C.BRASS, .95)
	var face_rect := rect.grow(-3.0)
	face_rect.position.y += 1.0 if pressed else 0.0
	var top := Color("76522d") if enabled and hover else Color("5d3c1e")
	C.fill_round(view, face_rect, 7, top if enabled else Color("422e20"), Color("2f1c0b"))
	C.line(view, Vector2(face_rect.position.x + 6, face_rect.position.y + 1.0),
		Vector2(face_rect.end.x - 6, face_rect.position.y + 1.0), Color(C.BRASS_GLOW, .34), 1.0)
	C.line(view, Vector2(face_rect.position.x + 6, face_rect.end.y - 1.0),
		Vector2(face_rect.end.x - 6, face_rect.end.y - 1.0), Color(0, 0, 0, .40), 1.2)
	C.engrave(view, font, text_value, face_rect, 13, Color("ffe7b2") if enabled else Color("c3ac83"), Color("2a1407"))
	for side in [rect.position.x + 6.5, rect.end.x - 6.5]:
		C.rivet(view, Vector2(side, rect.get_center().y), 2.0)

# ---------------------------------------------------------------- 符号窗
## 3×3 符号窗：接触阴影 → 压铸黄铜厚框（三层台阶 + 曲面反光）→ 深色内腔 → 四角螺钉。
## 九个格位由转轮本身绘制（会随转轮滚动），这里只做固定的窗口结构。
static func board(view) -> void:
	C.contact_shadow(view, WINDOW, 24, 8.0, .42)
	frame_only(view)
	# 绒面内腔：顶部暗、底部略亮，九格压在它上面。
	C.fill_round(view, GLASS, 12, VELVET, VELVET_DEEP)
	C.ellipse(view, Vector2(GLASS.get_center().x, GLASS.position.y + 10), GLASS.size.x * .34, .07,
		Color(1, .80, .56, .07))
	C.vgrad(view, Rect2(Vector2(GLASS.position.x + 2, GLASS.end.y - 12), Vector2(GLASS.size.x - 4, 10)),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .34))
	C.box(view, GLASS, Color.TRANSPARENT, Color(0, 0, 0, .50), 12, 2)
	C.line(view, Vector2(GLASS.position.x + 14, GLASS.end.y - 1.6),
		Vector2(GLASS.end.x - 14, GLASS.end.y - 1.6), Color(1, .84, .60, .18), 1.1)
	# 四角螺钉压在铜框上。
	for corner in [WINDOW.position + Vector2(8, 8), Vector2(WINDOW.end.x - 8, WINDOW.position.y + 8),
			Vector2(WINDOW.position.x + 8, WINDOW.end.y - 8), Vector2(WINDOW.end.x - 8, WINDOW.end.y - 8)]:
		C.rivet(view, corner, 3.0)
	bulb_column(view, 26.0, 208.0, 478.0, 7)
	bulb_column(view, 734.0, 208.0, 478.0, 7)

## 只画窗口的框体（不含内腔）。背景层画一次，玻璃层再压一次：
## 转轮格子滚动时越出安装槽的部分被框挡住，读作「藏在窗口里」。
static func frame_only(view) -> void:
	# 外圈黄铜：暗底 → 主体 → 顶部曲面反光。厚度靠这三层读出来。
	C.metal_frame(view, WINDOW, 24, C.BRASS, 1.0)
	# 框顶的一条弧形反射：铜是抛光的，光带落在上三分之一。
	C.fill_round(view, Rect2(WINDOW.position + Vector2(10, 1.6), Vector2(WINDOW.size.x - 20, 6.0)),
		12, Color(1, .95, .80, .34), Color(1, .95, .80, 0.0))
	C.fill_round_h(view, Rect2(WINDOW.position + Vector2(1.6, 10), Vector2(5.0, WINDOW.size.y - 20)),
		10, Color(1, .95, .80, .22), Color(1, .95, .80, 0.0))
	# 第二级台阶：铜框向玻璃收进去的一级斜面。
	var step := WINDOW.grow(-8.0)
	C.fill_round(view, step, 18, Color("cf9d5b"), Color("7a4b1e"))
	view.draw_line(Vector2(step.position.x + 22, step.position.y + 1.4),
		Vector2(step.end.x - 22, step.position.y + 1.4), Color(1, .97, .86, .55), 1.4, true)
	view.draw_line(Vector2(step.position.x + 22, step.end.y - 1.4),
		Vector2(step.end.x - 22, step.end.y - 1.4), Color(.28, .14, .04, .60), 1.7, true)
	# 第三级：内腔的暗压边，玻璃比铜框低一档。
	C.fill_round(view, step.grow(-3.4), 15, Color("6b4118"), Color("3a2006"))

## 机身两侧的灯柱：只做环境光，不参与跑灯与派彩。
static func bulb_column(view, x: float, top: float, bottom: float, count: int) -> void:
	var strip := Rect2(x - 7.0, top - 13, 14, bottom - top + 26)
	C.drop_shadow(view, strip, 7, .30)
	C.fill_round(view, strip, 7.0, Color("6a3f16"), Color("3d220b"))
	C.fill_round(view, strip.grow(-1.4), 5.8, Color("c1904a"), Color("8a5c26"))
	C.line(view, Vector2(x - 3.2, strip.position.y + 8), Vector2(x - 3.2, strip.end.y - 8),
		Color(1, .92, .74, .40), 1.2)
	for index in range(count):
		var t := float(index) / float(maxi(1, count - 1))
		var y: float = top + (bottom - top) * t
		C.bulb(view, Vector2(x, y), 4.8, .95 if index % 2 == 0 else .44, C.AMBER_HOT)

## 窗口玻璃：只在四边压一圈内阴影，反光收在左上角一小片。
## 整窗斜向白光会把角色洗掉，这里不用。
static func draw_glass(view) -> void:
	var inner := GLASS.grow(-1)
	C.vgrad(view, Rect2(inner.position, Vector2(inner.size.x, 9)),
		Color(0, 0, 0, .22), Color(0, 0, 0, 0.0))
	C.vgrad(view, Rect2(Vector2(inner.position.x, inner.end.y - 8), Vector2(inner.size.x, 8)),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .26))
	C.fill_round_h(view, Rect2(inner.position, Vector2(9, inner.size.y)), 4,
		Color(0, 0, 0, .20), Color(0, 0, 0, 0.0))
	C.fill_round_h(view, Rect2(Vector2(inner.end.x - 8, inner.position.y), Vector2(8, inner.size.y)), 4,
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .16))
	# 一小片很淡的玻璃反光，落在左上角，不越过第一格。
	view.draw_colored_polygon(PackedVector2Array([
		Vector2(inner.position.x + 6, inner.position.y), Vector2(inner.position.x + 54, inner.position.y),
		Vector2(inner.position.x + 26, inner.position.y + 74), Vector2(inner.position.x, inner.position.y + 74)]),
		Color(1, 1, 1, .035))
	C.box(view, GLASS.grow(1.0), Color.TRANSPARENT, Color("321808"), 13, 2)
	C.line(view, Vector2(inner.position.x + 13, inner.end.y),
		Vector2(inner.end.x - 13, inner.end.y), Color(1, .72, .44, .33), 1.3)

## 一格转轮符号的亚克力面板。参考图的格子是「一块厚亚克力嵌在细铜边里」：
## 只有一道细边、一层上亮下暗、左上角一团柔光、底部一条厚度，不再叠多层描边。
static func acrylic_face(view, rect: Rect2, tint: Color) -> void:
	var radius := 11.0
	# 安装缝：格子嵌在深腔里，只在正下方留一条很窄的接触阴影。
	C.fill_round(view, Rect2(rect.position + Vector2(0.5, 2.6), rect.size), radius,
		Color(0, 0, 0, .30), Color(0, 0, 0, .12))
	# 金属细边：宽 3 px 的暖金，上沿亮、下沿暗，内侧再压一道白高光。
	var bezel := rect.grow(3.0)
	C.fill_round(view, bezel, radius + 3.0, Color("e6c184"), Color("a06f32"))
	C.fill_round(view, bezel.grow(-0.8), radius + 2.2, Color("d3a865"), Color("8f6026"))
	C.line(view, Vector2(bezel.position.x + radius + 3.0, bezel.position.y + 0.9),
		Vector2(bezel.end.x - radius - 3.0, bezel.position.y + 0.9), Color(1, .97, .86, .60), 1.3)
	C.line(view, Vector2(bezel.position.x + 0.9, bezel.position.y + radius + 3.0),
		Vector2(bezel.position.x + 0.9, bezel.end.y - radius - 3.0), Color(1, .97, .86, .40), 1.1)
	C.line(view, Vector2(bezel.position.x + radius + 3.0, bezel.end.y - 0.9),
		Vector2(bezel.end.x - radius - 3.0, bezel.end.y - 0.9), Color(.24, .12, .03, .55), 1.3)
	# 亚克力本体：上亮下暗，色相保持符号自己的粉彩。
	var deep := Color.from_hsv(tint.h, clampf(tint.s * 1.04, 0.0, 1.0), tint.v * .88)
	C.fill_round(view, rect, radius, tint.lightened(.10), deep)
	# 左上角一大片柔光：参考图里最亮的地方就这一处，边缘很软。
	C.ellipse(view, Vector2(rect.position.x + rect.size.x * .30, rect.position.y + rect.size.y * .22),
		rect.size.x * .40, .46, Color(1, 1, .97, .24))
	C.ellipse(view, Vector2(rect.position.x + rect.size.x * .16, rect.position.y + rect.size.y * .12),
		rect.size.x * .22, .26, Color(1, 1, 1, .16))
	# 右下角压暗：面板是有弧度的。
	C.fill_round_h(view, Rect2(Vector2(rect.end.x - rect.size.x * .26, rect.position.y + 4),
		Vector2(rect.size.x * .24, rect.size.y - 8)), radius - 1.0,
		Color(deep.darkened(.36), 0.0), Color(deep.darkened(.36), .18))
	# 底部厚度：内侧下沿一条暗带 + 一条反弹光，面板是厚的。
	C.fill_round(view, Rect2(Vector2(rect.position.x + 3, rect.end.y - 7.0),
		Vector2(rect.size.x - 6, 5.0)), radius - 2.0,
		Color(.22, .10, .04, 0.0), Color(.22, .10, .04, .22))
	C.line(view, Vector2(rect.position.x + radius * .8, rect.end.y - 1.4),
		Vector2(rect.end.x - radius * .8, rect.end.y - 1.4), Color(1, 1, .95, .30), 1.1)
	# 顶部一条极窄的内阴影：面板压进铜边里。
	C.fill_round(view, Rect2(rect.position + Vector2(2.0, 0.4), Vector2(rect.size.x - 4.0, 3.4)),
		radius - 1.0, Color(.20, .10, .04, .24), Color(.20, .10, .04, 0.0))

## 符号底下一圈落地阴影：符号是立在面板上的，不是贴纸。
static func symbol_shadow(view, rect: Rect2, tint: Color) -> void:
	C.ellipse(view, Vector2(rect.get_center().x, rect.end.y - 10.0), rect.size.x * .26, .16,
		Color(tint.darkened(.55), .18))

# ---------------------------------------------------------------- 实体摇杆
## 摇杆面板：深墨绿珐琅嵌在红壳里，黄铜外框 + 内凹内阴影 + 四角刻纹。
static func lever_panel(view) -> void:
	# 凹陷：面板比机壳低一层，先压一圈暗，再压铜边。
	C.fill_round(view, LEVER.grow(2.0), 18, Color(.24, .04, .01, .34), Color(.24, .04, .01, .10))
	C.metal_frame(view, LEVER, 16, C.BRASS, 1.0)
	var face_rect := LEVER.grow(-8.0)
	C.fill_round(view, face_rect, 12, GREEN_TOP, GREEN_DEEP)
	# 顶部内阴影：面板是凹进去的，光从上方进不来。
	C.fill_round(view, Rect2(face_rect.position + Vector2(1, 1), Vector2(face_rect.size.x - 2, 16)),
		11, Color(0, 0, 0, .30), Color(0, 0, 0, 0.0))
	C.fill_round_h(view, Rect2(face_rect.position + Vector2(1, 2), Vector2(10, face_rect.size.y - 4)),
		11, Color(0, 0, 0, .22), Color(0, 0, 0, 0.0))
	# 右下一点点环境反光，面板不是死板的纯色。
	C.ellipse(view, Vector2(face_rect.position.x + face_rect.size.x * .62, face_rect.end.y - 30),
		face_rect.size.x * .30, .14, Color(1, 1, .92, .05))
	# 刻纹：左右两角各一条垂下的藤，只比面板亮一点点。
	engraved_vine(view, Vector2(face_rect.position.x + 13, face_rect.position.y + 14), 74.0, 1.0)
	engraved_vine(view, Vector2(face_rect.end.x - 13, face_rect.position.y + 14), 74.0, -1.0)
	engraved_vine(view, Vector2(face_rect.position.x + 20, face_rect.end.y - 18), -58.0, 1.0)
	engraved_vine(view, Vector2(face_rect.end.x - 20, face_rect.end.y - 18), -58.0, -1.0)
	# 内沿：上暗下亮，面板压进铜框里。
	C.line(view, Vector2(face_rect.position.x + 12, face_rect.position.y + 1.0),
		Vector2(face_rect.end.x - 12, face_rect.position.y + 1.0), Color(0, 0, 0, .40), 1.6)
	C.line(view, Vector2(face_rect.position.x + 12, face_rect.end.y - 1.2),
		Vector2(face_rect.end.x - 12, face_rect.end.y - 1.2), Color(1, .92, .74, .22), 1.2)
	for corner in [LEVER.position + Vector2(7.5, 7.5), Vector2(LEVER.end.x - 7.5, LEVER.position.y + 7.5),
			Vector2(LEVER.position.x + 7.5, LEVER.end.y - 7.5), Vector2(LEVER.end.x - 7.5, LEVER.end.y - 7.5)]:
		C.rivet(view, corner, 2.6)
	mech_base(view, BASE, BASE_RADIUS)

## 面板上的刻纹藤：一条柔和的主茎 + 沿茎交错的小叶。
## 只在深绿面上加一层很淡的亮绿，近看才有，远看只是一点肌理。
static func engraved_vine(view, anchor: Vector2, length: float, side: float) -> void:
	var ink := Color(.07, .17, .11, .55)
	var leaf := Color(.38, .58, .36, .28)
	var steps := 7
	var points := PackedVector2Array()
	for index in range(steps + 1):
		var t := float(index) / float(steps)
		points.append(anchor + Vector2(side * 8.0 * sin(t * 2.0), length * t))
	view.draw_polyline(points, ink, 1.4, true)
	for index in range(1, steps):
		var at: Vector2 = points[index]
		var flip := 1.0 if index % 2 == 0 else -1.0
		var dir := Vector2(side * flip, -.42 * signf(length)).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var tip := at + dir * 14.0
		view.draw_colored_polygon(PackedVector2Array([
			at, at + dir * 7.0 + perp * 4.0, tip, at + dir * 7.0 - perp * 4.0]), leaf)

## 机械底座：素材包里的黄铜安装盘（独立金属盘 + 铆钉 + 深色凹槽）。
## 不再叠同心圆环，只补一层贴着面板的接触阴影。
static func mech_base(view, center: Vector2, radius: float) -> void:
	C.ellipse(view, center + Vector2(1.0, radius * .90), radius * 1.02, .20, Color(0, 0, 0, .34))
	art_circle(view, "lever_base", center, radius, .9655)
	# 中心孔：比杆身宽一圈的深槽，杆身待会儿插进来。
	C.disc(view, center + Vector2(0, .8), 20.0, Color(.06, .03, .01, .55))
	C.disc(view, center, 18.0, Color(.03, .015, .005, .45))
	view.draw_arc(center, 19.4, PI * 1.02, PI * 1.98, 22, Color(1, .90, .70, .16), 1.4, true)

## 孔的前沿：压在杆身下半的一道窄暗弧，杆身才像从孔里伸出来。
static func base_socket(view, center: Vector2) -> void:
	var mouth := center + Vector2(0, 3)
	view.draw_arc(mouth, 17.5, .10, PI - .10, 24, Color("2b180e"), 5.0, true)
	view.draw_arc(mouth, 20.5, .10, PI - .10, 24, Color("684b31"), 1.6, true)

## 球头、杆身与孔沿按遮挡关系绘制。
static func lever(view, top: Vector2, hover: float) -> void:
	C.ellipse(view, top + Vector2(8.0, BALL_RADIUS * .82),
		BALL_RADIUS * .78, .30, Color(0, 0, 0, .20))
	shaft(view, BASE, top)
	base_socket(view, BASE)
	resin_ball(view, top, BALL_RADIUS, hover)

## 金属杆身：直接使用素材里的黄铜圆柱，按两端方向旋转后再画。
static func shaft(view, from: Vector2, to: Vector2) -> void:
	var axis := to - from
	var length := axis.length()
	if length < 1.0:
		return
	var texture := art("lever_shaft")
	var direction := axis / length
	# 局部 +y 指向 from（底座），图片顶部落在球头那一端，杆身不会被倒过来贴。
	var angle := direction.angle() + PI * .5
	# 杆身两端各插进球头和底座一点，接缝被两端盖住。
	var span := length + SHAFT_WIDTH * .31
	view.draw_set_transform(to, angle, Vector2.ONE)
	# 杆身投在面板上的影子：三层由宽到窄、由淡到浓，读作一根悬空的圆柱。
	for step in range(3):
		var offset := 3.2 + float(step) * 1.0
		view.draw_line(Vector2(offset, 2.0), Vector2(offset, span),
			Color(0, 0, 0, .06 + .03 * float(step)), SHAFT_WIDTH * (1.04 - .15 * float(step)), true)
	if texture != null:
		view.draw_texture_rect(texture, Rect2(-SHAFT_WIDTH * .5, 0, SHAFT_WIDTH, span), false)
	else:
		view.draw_line(Vector2(0, 0), Vector2(0, span), C.BRASS, SHAFT_WIDTH * .7, true)
	view.draw_set_transform(Vector2.ZERO)

## 红色树脂球头：素材包里的透明球，只补接触阴影与悬停的轻微提亮。
static func resin_ball(view, center: Vector2, radius: float, hover: float) -> void:
	var lift := radius * (1.0 + .012 * clampf(hover, 0.0, 1.0))
	var tint := Color(1, 1, 1).lerp(Color(1.08, 1.03, 1.0), clampf(hover, 0.0, 1.0))
	art_circle(view, "lever_ball", center, lift, .9375, tint)

# ---------------------------------------------------------------- 控制台
## 控制台静态层：下注条、战报条的凹槽，连线说明面板，木牌，大按钮底座，功能键底座。
static func console(view, font: Font) -> void:
	inset_strip(view, WAGER)
	inset_strip(view, RAIL)
	rule_panel(view, font)
	plank(view, SIGN2)
	# 大按钮的机械底座先画在背景层，圆顶每帧再画。
	var cradle := BIG.grow_individual(0, -2, 0, -2)
	C.contact_shadow(view, cradle, 30, 6.0, .50)
	C.metal_frame(view, cradle, 30, C.BRASS, 1.0)
	C.fill_round(view, cradle.grow(-4), 26, Color("623018"), Color("37130c"))
	for rect: Rect2 in FUNC:
		C.contact_shadow(view, rect, 10, 3.2, .32)
		C.metal_frame(view, rect, 10, C.BRASS, .85)
		C.fill_round(view, rect.grow(-3.2), 8, Color("2f5b3c"), Color("12261a"))

## 凹进面板的读数条：黄铜边 + 墨绿内腔。
static func inset_strip(view, rect: Rect2) -> void:
	C.contact_shadow(view, rect, 11, 3.4, .32)
	C.metal_frame(view, rect, 11, C.BRASS, .95)
	C.fill_round(view, rect.grow(-4.2), 8, Color("1d3a27"), Color("0c1a11"))
	C.vgrad(view, Rect2(rect.position + Vector2(6, 5), Vector2(rect.size.x - 12, 10)),
		Color(0, 0, 0, .50), Color(0, 0, 0, 0.0))
	C.line(view, Vector2(rect.position.x + 10, rect.end.y - 4.6),
		Vector2(rect.end.x - 10, rect.end.y - 4.6), Color(1, .90, .70, .18), 1.0)

## 连线派奖说明：墨绿实体面板 + 8 条真实线路的微型 3×3 点阵。
static func rule_panel(view, font: Font) -> void:
	C.drop_shadow(view, RULES, 13, .36)
	C.metal_frame(view, RULES, 13, C.BRASS, .95)
	var face_rect := RULES.grow(-5.4)
	C.fill_round(view, face_rect, 9, GREEN_TOP, GREEN_DEEP)
	C.vgrad(view, Rect2(face_rect.position + Vector2(2, 2), Vector2(face_rect.size.x - 4, 18)),
		Color(1, 1, .9, .10), Color(1, 1, .9, 0.0))
	# 标题条：压深的一条，把说明和线路分开。
	var header := Rect2(face_rect.position + Vector2(3, 3), Vector2(face_rect.size.x - 6, 21))
	C.fill_round(view, header, 6, Color("12291b"), Color("08170e"))
	text(view, font, "连线派奖说明", Rect2(header.position.x + 7, header.position.y, header.size.x - 7, header.size.y),
		10, Color("e7d3a4"), HORIZONTAL_ALIGNMENT_LEFT)
	# 有效线徽章。
	var chip := Rect2(header.end.x - 62, header.position.y + 2, 58, 17)
	C.fill_round(view, chip, 6, C.BRASS, C.BRASS_DEEP)
	C.line(view, Vector2(chip.position.x + 4, chip.position.y + 1.0),
		Vector2(chip.end.x - 4, chip.position.y + 1.0), Color(1, .95, .80, .55), 1.0)
	text(view, font, "有效线 ×%d" % Rules.LINES.size(), chip, 9, Color("3d2208"))
	# 8 条线路：4 列 × 2 行，编号与点阵都来自真实规则数据。
	for index in range(Rules.LINES.size()):
		var col := index % 4
		var row := index / 4
		var cell := Rect2(face_rect.position.x + 5 + float(col) * 64.0,
			header.end.y + 3 + float(row) * 42.0, 63, 41)
		diagram(view, font, cell, index, Rules.LINES[index])

## 一条线路的微型示意：编号 + 3×3 点阵 + 连线。
static func diagram(view, font: Font, rect: Rect2, index: int, line: Array) -> void:
	text(view, font, str(index + 1), Rect2(rect.position.x + 3, rect.position.y + 2, 14, 12), 9,
		Color(C.BRASS_LIGHT, .95), HORIZONTAL_ALIGNMENT_LEFT)
	var origin := rect.position + Vector2(19, 13)
	var step := Vector2(13, 13)
	var active := {}
	for cell in line:
		active[int(cell)] = true
	# 未走到的格子：暗绿小点；走到的：奶油灯点 + 连线。
	for row in range(3):
		for col in range(3):
			var at := origin + Vector2(float(col) * step.x, float(row) * step.y)
			var cell := row * 3 + col
			if active.has(cell):
				C.disc(view, at, 3.7, Color(0, 0, 0, .38))
				C.disc(view, at, 3.0, Color("ffe3a4"))
			else:
				C.disc(view, at, 2.6, Color("0d1f14"))
				C.disc(view, at, 1.7, Color("2c4c34"))
	# 连线画在点上：先一层暗描边，再一层亮线。
	var points := PackedVector2Array()
	for cell in line:
		points.append(origin + Vector2(float(int(cell) % 3) * step.x, float(int(cell) / 3) * step.y))
	if points.size() >= 2:
		view.draw_polyline(points, Color(.05, .10, .06, .75), 3.0, true)
		view.draw_polyline(points, Color(1, .84, .48, .95), 1.6, true)

## 小木牌：真实木纹 + 边缘厚度 + 适度阴影，用来放提示与战报。
static func plank(view, rect: Rect2) -> void:
	# 厚度：先垫一层更深的木色，再盖牌面。
	C.contact_shadow(view, rect, 9, 5.0, .38)
	C.fill_round(view, Rect2(rect.position + Vector2(0, 3.4), rect.size), 9,
		Color("8a6031"), Color("6a4620"))
	# 牌面：上亮下暗的木头。
	C.fill_round(view, rect, 9, WOOD, WOOD_DEEP)
	# 木纹：几条缓慢起伏的线，越靠下越密。
	for index in range(11):
		var t := (float(index) + .5) / 11.0
		var y := rect.position.y + rect.size.y * t
		var grain := PackedVector2Array()
		for step in range(15):
			var u := float(step) / 14.0
			grain.append(Vector2(rect.position.x + 3 + (rect.size.x - 6) * u,
				y + sin(u * 6.2 + float(index) * 1.9) * 1.8))
		view.draw_polyline(grain, Color(WOOD_INK, .11), 1.0, true)
	# 两个木节。
	for knot in [Vector2(rect.position.x + rect.size.x * .20, rect.position.y + rect.size.y * .70),
			Vector2(rect.position.x + rect.size.x * .80, rect.position.y + rect.size.y * .28)]:
		for ring in range(3):
			view.draw_arc(knot, 2.2 + float(ring) * 1.5, 0, TAU, 14,
				Color(WOOD_INK, .09 + .04 * float(ring)), 1.0, true)
	# 边缘：上沿受光、下沿压暗、右侧一条厚度。
	C.line(view, Vector2(rect.position.x + 9, rect.position.y + 1.2),
		Vector2(rect.end.x - 9, rect.position.y + 1.2), Color(1, .94, .78, .62), 1.4)
	C.line(view, Vector2(rect.position.x + 9, rect.position.y + 3.0),
		Vector2(rect.end.x - 9, rect.position.y + 3.0), Color(WOOD_INK, .10), 1.6)
	C.line(view, Vector2(rect.position.x + 9, rect.end.y - 1.4),
		Vector2(rect.end.x - 9, rect.end.y - 1.4), Color(WOOD_INK, .52), 1.8)
	C.box(view, rect, Color.TRANSPARENT, Color(WOOD_INK, .58), 9, 1)
	# 四角铜钉。
	for corner in [rect.position + Vector2(7, 7), Vector2(rect.end.x - 7, rect.position.y + 7),
			Vector2(rect.position.x + 7, rect.end.y - 7), Vector2(rect.end.x - 7, rect.end.y - 7)]:
		C.rivet(view, corner, 2.1)

## 红色树脂圆顶按钮：直接用素材包里的实体按钮（含黄铜包边与机械底座）。
## 按压时整块下沉 + 压暗，不改变命中区域。
static func dome_button(view, rect: Rect2, label: String, font: Font, enabled: bool, hover: float,
		pressed: bool) -> void:
	var texture := art("pull_button")
	var sink := 3.0 if pressed else 0.0
	var face := rect.grow_individual(-7, -8, -7, -10)
	var pressed_face := Rect2(face.position + Vector2(0, sink), face.size)
	var shade := Color.WHITE
	if not enabled:
		shade = Color(.65, .54, .49)
	elif pressed:
		shade = Color(.85, .75, .70)
	elif hover > 0.0:
		shade = Color(1.08, 1.05, 1.03)
	if texture != null:
		view.draw_texture_rect(texture, Rect2(face.position + Vector2(0, 4), face.size),
			false, Color(.24, .13, .08))
		view.draw_texture_rect(texture, pressed_face, false, shade)
	else:
		C.fill_round(view, pressed_face, 24, RED_MID * shade, RED_EDGE)
	C.engrave(view, font, label, pressed_face, 24,
		Color("fff0d2") if enabled else Color("ddc3ae"), Color("501507"))

## 功能键：墨绿面板 + 黄铜边缘 + 曲面高光 + 按压行程。
static func small_key(view, rect: Rect2, label: String, font: Font, enabled: bool, hover: float,
		pressed: bool) -> void:
	var top := C.keycap(view, rect, 9, Color("2f5b3c"), C.BRASS, 1.0 if pressed else 0.0, enabled, hover)
	C.engrave(view, font, label, top, 12, Color("e9d7ab") if enabled else Color("8f8674"), Color("10231a"))

# ---------------------------------------------------------------- 底座
## 机台底部的收口：一道厚黄铜横梁 + 前沿高光 + 落地投影。
static func plinth(view) -> void:
	# 台面上沿的折边：控制台是往前翻出来的，折角处压一条深色。
	C.fill_round(view, Rect2(PLINTH.position.x + 6, PLINTH.position.y - 10, PLINTH.size.x - 12, 12),
		6, Color(.30, .05, .02, 0.0), Color(.30, .05, .02, .34))
	# 机台压在台面上的投影：只往下走，不往两边扩。
	C.fill_round(view, Rect2(PLINTH.position + Vector2(2, 7), Vector2(PLINTH.size.x - 4, PLINTH.size.y)),
		10, Color(0, 0, 0, .34), Color(0, 0, 0, .10))
	C.metal_frame(view, PLINTH, 10, C.BRASS, .95)
	C.fill_round(view, PLINTH.grow(-4.2), 7, Color("7d2113"), Color("480e05"))
	C.line(view, Vector2(PLINTH.position.x + 12, PLINTH.position.y + 4.4),
		Vector2(PLINTH.end.x - 12, PLINTH.position.y + 4.4), Color(1, .88, .68, .34), 1.3)
	# 前沿一条亮边：台面是往前伸出来的。
	C.line(view, Vector2(PLINTH.position.x + 12, PLINTH.end.y - 3.0),
		Vector2(PLINTH.end.x - 12, PLINTH.end.y - 3.0), Color(1, .84, .62, .18), 1.1)
	for side in [0.0, 1.0]:
		var x: float = PLINTH.position.x + 26 + (PLINTH.size.x - 52) * side
		C.rivet(view, Vector2(x, PLINTH.get_center().y), 3.0)

# ---------------------------------------------------------------- 田园装饰
## 只做低对比点缀：底角的雏菊与草叶、木牌旁的蘑菇、说明面板的藤。
static func decor(view) -> void:
	# 遮阳棚两端垂下的一小丛叶：把棚和机壳缝在一起。
	C.leaf(view, Vector2(24, 62), Vector2(.62, -.78).normalized(), 15.0, Color("5f8d4c"))
	C.leaf(view, Vector2(33, 74), Vector2(.72, .40).normalized(), 11.0, Color("729e5b"))
	C.leaf(view, Vector2(736, 62), Vector2(-.62, -.78).normalized(), 15.0, Color("5f8d4c"))
	C.leaf(view, Vector2(727, 74), Vector2(-.72, .40).normalized(), 11.0, Color("729e5b"))
	# 左下角：一丛草 + 两朵雏菊。
	C.grass(view, Vector2(30, 706), 16.0, 1.0)
	C.grass(view, Vector2(43, 708), 12.0, 1.0)
	C.daisy(view, Vector2(56, 692), 7.4)
	C.daisy(view, Vector2(69, 701), 5.0)
	# 右下角：对称的一小丛。
	C.grass(view, Vector2(730, 706), 16.0, -1.0)
	C.grass(view, Vector2(717, 708), 12.0, -1.0)
	C.daisy(view, Vector2(704, 692), 7.4)
	C.daisy(view, Vector2(691, 701), 5.0)
	# 木牌底下：两颗小蘑菇。
	mushroom(view, Vector2(297, 686), 9.0)
	mushroom(view, Vector2(508, 682), 7.4)
	# 说明面板右下角的一小段藤。
	C.vine(view, Vector2(RULES.end.x - 26, RULES.position.y + 7), 1.0, 8.0, Color("6f9a58"))
	# 符号窗两角的一片叶子：把红面板和铜框缝在一起。
	C.leaf(view, Vector2(54, 212), Vector2(.6, -.8).normalized(), 13.0, Color("6f9a58"))
	C.leaf(view, Vector2(466, 212), Vector2(-.6, -.8).normalized(), 13.0, Color("6f9a58"))

## 小蘑菇：伞盖 + 白点 + 菌柄。
static func mushroom(view, at: Vector2, size: float) -> void:
	C.ellipse(view, at + Vector2(0, 2), size * .9, .30, Color(0, 0, 0, .28))
	C.fill_round(view, Rect2(at + Vector2(-size * .16, -size * .10), Vector2(size * .32, size * .62)),
		size * .16, Color("f2e3c6"), Color("d9c19c"))
	C.disc(view, at + Vector2(0, -size * .22), size * .58, Color("b8352a"))
	C.disc(view, at + Vector2(-size * .08, -size * .32), size * .50, Color("d5482f"))
	C.disc(view, at + Vector2(-size * .22, -size * .40), size * .13, Color("fff4dd"))
	C.disc(view, at + Vector2(size * .18, -size * .30), size * .10, Color("fff4dd"))
	C.disc(view, at + Vector2(size * .02, -size * .16), size * .08, Color("fff4dd"))

# ---------------------------------------------------------------- 文字
## 居中对齐的文字；`align` 可以直接给左对齐。
static func text(view, font: Font, message: String, rect: Rect2, points: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var baseline := rect.position.y + rect.size.y * .5 + float(points) * .36
	view.draw_string(font, Vector2(rect.position.x, baseline), message, align,
		rect.size.x, points, color)

## 木牌上的刻字：深棕字 + 一层浅色浮雕。
static func carved(view, font: Font, message: String, rect: Rect2, points: int) -> void:
	var baseline := rect.position.y + rect.size.y * .5 + float(points) * .36
	view.draw_string(font, Vector2(rect.position.x, baseline + 1.0), message,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, points, Color(1, .93, .76, .45))
	view.draw_string(font, Vector2(rect.position.x, baseline), message,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, points, WOOD_INK)
