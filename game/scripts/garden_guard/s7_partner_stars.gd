extends Control
## One three-slot emblem. Recruit cards show the live expedition, garden
## cards show the profile. An upgrade bought mid-wave never fills a live star.
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")
const Goals := preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")

var filled := 0
var pending := 0
var upgrade_ready := false
var garden_caption := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func bind(model: RefCounted, actor: String, expedition: bool) -> String:
	var id := "spec_" + actor
	var offer: Dictionary = model.growth_offer(id)
	visible = not offer.is_empty()
	if not visible:
		return ""
	var owned: int = offer.rank
	filled = Growth.rank(model.state.battle, id) if expedition else owned
	pending = maxi(0, owned - filled)
	upgrade_ready = offer.ready and pending == 0
	var title := "专精「%s」" % Growth.items()[id].name
	var hint := ""
	garden_caption = title + "\n"
	if pending > 0:
		hint = "本局 %d 星，下次出征 %d 星" % [filled, owned]
	elif offer.maxed:
		hint = "已满星"
		garden_caption += hint
	elif not offer.gate_open:
		var gate := Goals.level_label(model, offer.gate)
		hint = "通关%s后，到天赋树升 %d 星" % [gate, owned + 1]
		garden_caption = "天赋树 · 伙伴专精\n通关%s后可升星" % gate.replace(" ", "")
	elif offer.ready:
		hint = "可在天赋树升至 %d 星" % (owned + 1)
		garden_caption += "天赋树可升 %d 星" % (owned + 1)
	else:
		hint = "天赋树升 %d 星%s" % [owned + 1, offer.reason]
		garden_caption = "天赋树 · 升 %d 星\n%s" % [owned + 1, offer.reason]
	accessibility_name = "%s，%d 星，%s" % [title, filled, hint]
	tooltip_text = "%s · %s" % [title, hint]
	queue_redraw()
	return tooltip_text

func _draw() -> void:
	var step := size.x / 3.0
	var radius := minf(step, size.y) * .45
	for slot in 3:
		var center := Vector2(step * (slot + .5), size.y * .5)
		var points := PackedVector2Array()
		for i in 10:
			var ray := Vector2.UP.rotated(i * TAU / 10.0)
			points.append(center + ray * radius * (1.0 if i % 2 == 0 else .53))
		var lit := slot < filled
		var new_rank := slot >= filled and slot < filled + pending
		var edge := Color("99551b") if lit else Color("46814c") if new_rank or (upgrade_ready and slot == filled) else Color("98784e")
		var fill := Color("ffca43") if lit else Color("c9e3ad") if new_rank else Color("fff9e9")
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, edge, 1.1, true)

## The noninteractive detail row wraps at small window widths.
func add_detail(parent: Container, model: RefCounted, actor: String, expedition: bool, point_size: int, compact: bool = false) -> void:
	var line := HBoxContainer.new()
	line.name = "PartnerSpecialty_" + actor
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	name = "SpecialtyStars"
	custom_minimum_size = Vector2(48, 16)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(self)
	var label := Label.new()
	label.name = "SpecialtyHint"
	var full_caption := bind(model, actor, expedition)
	label.text = garden_caption if compact and visible else full_caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", point_size)
	label.add_theme_color_override("font_color", Kit.LEAF_DARK if upgrade_ready else Kit.INK_SOFT)
	line.add_child(label)
	line.visible = not label.text.is_empty()
