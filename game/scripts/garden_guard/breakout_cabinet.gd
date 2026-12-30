extends Control

const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Craft = preload("res://scripts/garden_guard/s8_craft_frame.gd")
const FIELD := Rect2(22, 69, 436, 268)
const SCORE_WELL := Rect2(138, 10, 92, 42)
const COIN_WELL := Rect2(236, 10, 96, 42)
const POWER_TRAY := Rect2(138, 346, 296, 36)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(480, 400)
	var shell := Control.new()
	shell.name = "CabinetTeakShell"
	shell.position = Vector2.ZERO
	shell.size = Vector2(480, 400)
	shell.mouse_filter = MOUSE_FILTER_IGNORE
	shell.draw.connect(_draw_shell.bind(shell))
	add_child(shell)

	var playfield := TextureRect.new()
	playfield.name = "Playfield"
	playfield.position = FIELD.position
	playfield.size = FIELD.size
	playfield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	playfield.stretch_mode = TextureRect.STRETCH_SCALE
	playfield.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	playfield.mouse_filter = MOUSE_FILTER_IGNORE
	playfield.texture = Journal.texture("scene/breakout/brk_playfield")
	add_child(playfield)

	var craft := Control.new()
	craft.name = "CabinetCraftTrim"
	craft.position = Vector2.ZERO
	craft.size = Vector2(480, 400)
	craft.mouse_filter = MOUSE_FILTER_IGNORE
	craft.draw.connect(_draw_craft.bind(craft))
	add_child(craft)

func _draw_shell(c: Control) -> void:
	# 方案 B：完整三层倒角蜂蜜柚木外壳 + 香槟金双细嵌线（与原亮田园场地无缝融为一体）
	Craft.draw_teak_shell(c, Rect2(0, 0, 480, 400), 14.0, 4.5, true)

func _draw_craft(c: Control) -> void:
	var outer := Rect2(0, 0, 480, 400)
	# 左上木工砖块金徽章托（标题直接刻在温润柚木顶框上，告别突兀白贴片）
	var med := Rect2(14, 16, 28, 28)
	Craft.draw_medallion(c, med, 7.0)
	# 精致三联微型砖块浮雕图标
	for r_i in range(2):
		for c_i in range(2):
			var bw := 8.5 if r_i == 0 else (5.5 if c_i == 0 else 11.5)
			var bx := med.position.x + 5.0 + (float(c_i) * 9.5 if r_i == 0 else float(c_i) * 6.5)
			var by := med.position.y + 7.5 + float(r_i) * 7.0
			Craft.draw_grad_round(c, Rect2(bx, by, bw, 5.2), 1.5, Color("d97642"), Color("a84b22"), 3)
			Craft.draw_round_stroke(c, Rect2(bx, by, bw, 5.2), 1.5, Color("5e280d", 0.65), 0.7, 3)
	# 顶栏嵌入式暖奶油羊皮纸双仪表（得分 / 预计金币，右端留给 ? 与 4 枚顶栏铜钮）
	Craft.draw_enamel_well(c, SCORE_WELL, 9.0, "parchment")
	Craft.draw_enamel_well(c, COIN_WELL, 9.0, "parchment")
	# 底栏超宽（296px）强化道具凹陷暖柚木槽，独立徽章卡片一目了然
	Craft.draw_enamel_well(c, POWER_TRAY, 9.0, "timber_tray")
	# 中心玩法区嵌入式舞台景深槽 + 四角木工香槟金铜扣包角
	Craft.draw_stage_well(c, FIELD, 8.0)
	Craft.draw_corners(c, outer, "craft", 17.0, 2.0)
