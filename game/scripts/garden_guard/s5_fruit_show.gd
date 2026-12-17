extends RefCounted
## 22 种正式奖项的演出导演。
##
## 只读已经提交的开奖快照和机台现成的时间轴（`awards_at` / `award_times` / `duration`）：
## 不掷骰、不改格位、不改倍率、不写钱包、不重新结算。
##
## 输出只有两层：
##   1. `cell_light(lamp)`：给机台自己的灯格绘制提供内部透光颜色与强度；
##   2. `draw_overlay(control)`：在灯格之上画局部闪光、花瓣与铭牌联动。
##
## 22 个奖项共用一套「灯语言」，但每个奖项的配色、灯序方向、收尾都不同；
## 不是同一个追光动画换一行文字。
##
## 生命周期：`prepare()` 建立本局计划，`clear()` 把计划、格位表和收尾时间一起丢掉。
## 这里没有 Tween、没有节点、没有延迟回调，所以不存在旧回合的残留。

const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")

## 每个奖项的灯语：引擎组合 + 主色 + 副色。
## cells 只用 cell_light() 的格内灯光，不再叠加移动光点。
const SHOWS := {
	"lucky_lamp": {"engines": ["lamp"], "tint": Color("f3a93c"), "accent": Color("ffe9b0")},
	"small_apple": {"engines": ["hop"], "tint": Color("ffa552"), "accent": Color("ffe08a")},
	"double_cannon": {"engines": ["ray2"], "tint": Color("ff8a5c"), "accent": Color("8fd2ff")},
	"small_four": {"engines": ["cells"], "tint": Color("f0a93a"), "accent": Color("fff0bd")},
	"lightning": {"engines": ["arc"], "tint": Color("9fdcff"), "accent": Color("f2fbff")},
	"small_triple": {"engines": ["cells"], "tint": Color("7ee6c0"), "accent": Color("d9fff0")},
	"large_four": {"engines": ["pair"], "tint": Color("f2a63c"), "accent": Color("fff3c8")},
	"flower_shower": {"engines": ["cells"], "tint": Color("ffb0d8"), "accent": Color("ffe9a8")},
	"four_seas": {"engines": ["cells"], "tint": Color("7fd0ff"), "accent": Color("d8f2ff")},
	"train": {"engines": ["cells"], "tint": Color("f2ab3a"), "accent": Color("9ae5c5")},
	"large_triple": {"engines": ["plate"], "tint": Color("f0a93a"), "accent": Color("fff0bd")},
	"lucky_six": {"engines": ["plate", "ring"], "tint": Color("f3ac42"), "accent": Color("ffe6b0")},
	"eight_dragons": {"engines": ["plate"], "tint": Color("f4c04a"), "accent": Color("fff6d2")},
	"nine_lotus": {"engines": ["plate", "lotus"], "tint": Color("f7b3d4"), "accent": Color("ffe9b8")},
	"small_slam": {"engines": ["plate", "sweep"], "tint": Color("a9e6a2"), "accent": Color("e6ffd8")},
	"all_win": {"engines": ["cells"], "tint": Color("9fe8b8"), "accent": Color("ffe0a2")},
	"double_award": {"engines": ["badge"], "tint": Color("ffa06a"), "accent": Color("ffe1a8")},
	"chain_award": {"engines": ["cells"], "tint": Color("9fc6ff"), "accent": Color("ffd8a0")},
	"extra_award": {"engines": ["cells"], "tint": Color("c9a8ff"), "accent": Color("ffd8a0")},
	"grand_slam": {"engines": ["plate", "badge", "ring"], "tint": Color("f5bd2f"), "accent": Color("fff4c4")},
	"chicken_super": {"engines": ["cells"], "tint": Color("ffb03a"), "accent": Color("fff0bd")},
	"jackpot": {"engines": ["plate"], "tint": Color("f4c451"), "accent": Color("fff8dc")},
}

const FALLBACK := {"engines": ["lamp"], "tint": Color("ffc45e"), "accent": Color("ffe9b0")}

var view: Control
## 本局的演出分段。每段 = 一个真实奖项事件（复合奖的父级是没有格位的标题段）。
var plan: Array = []
## 已落地的格位：lamp -> {tint, accent, land, start, seg, seg_to, seg_from}
var cells: Dictionary = {}
var root_id := ""
var finish_at := -1.0
var hold_until := 0.0
var awards_at := 0.0
var reveal_at := 0.0

# ---------------------------------------------------------------- 计划

func setup(cabinet: Control) -> void:
	view = cabinet

func clear() -> void:
	plan.clear()
	cells.clear()
	root_id = ""
	finish_at = -1.0
	hold_until = 0.0

func empty() -> bool:
	return plan.is_empty()

## 建立本局演出。`round` 必须是已提交的快照；`view.award_times` 必须已经排好。
## V4.1：节奏完全由机台按真实格数算好（0.60 s/格、开火车 0.70 s/格），
## 导演不再自己乘任何等级倍率，只按时间轴把灯语铺到真实格位上。
func prepare(round: Dictionary) -> void:
	clear()
	if view == null or round.is_empty() or not round.has("fruit_result"):
		return
	var events: Array = round.fruit_result.get("events", [])
	if events.is_empty():
		return
	root_id = str(round.get("special", ""))
	awards_at = view.awards_at
	reveal_at = view.reveal_at
	var cursor := 0
	for event in events:
		var id := str(event.id)
		var book: Dictionary = SHOWS.get(id, FALLBACK)
		var count: int = event.path.size() if event.get("path") is Array else 0
		if event.compound or (count == 0 and id != "jackpot"):
			# 复合奖的父级本身没有格位：它只留一段「标题时间」，等子奖项把它填满。
			plan.append({
				"id": id, "name": str(event.name), "level": int(event.level), "order": int(event.order),
				"engines": book.engines, "tint": book.tint, "accent": book.accent,
				"cells": [], "from": maxf(0.0, reveal_at), "to": maxf(awards_at, reveal_at + .1),
				"title_only": true,
			})
			continue
		if count == 0:
			# 幸运彩金没有格位：它的落点是中央屏真正到账的那一刻。
			var paid_at := maxf(view.direct_at, reveal_at)
			plan.append({
				"id": id, "name": str(event.name), "level": int(event.level), "order": int(event.order),
				"engines": book.engines, "tint": book.tint, "accent": book.accent,
				"cells": [], "from": maxf(0.0, reveal_at), "to": paid_at + .58,
				"title_only": false,
			})
			finish_at = maxf(finish_at, paid_at)
			continue
		var lamps: Array = []
		var from := INF
		var to := 0.0
		for index in range(count):
			if cursor + index >= view.award_times.size():
				break
			var timing: Vector3 = view.award_times[cursor + index]
			lamps.append({"lamp": int(event.path[index]), "start": timing.x, "travel": timing.y, "land": timing.z})
			from = minf(from, timing.x)
			to = maxf(to, timing.z)
		cursor += count
		if lamps.is_empty():
			continue
		var segment := {
			"id": id, "name": str(event.name), "level": int(event.level), "order": int(event.order),
			"engines": book.engines, "tint": book.tint, "accent": book.accent,
			"cells": lamps, "from": from, "to": to, "title_only": false,
		}
		plan.append(segment)
		for lamp in lamps:
			cells[int(lamp.lamp)] = {
				"tint": book.tint, "accent": book.accent, "land": float(lamp.land),
				"start": float(lamp.start), "seg_from": from, "seg_to": to,
				"index": int(cells.size()),
			}
		finish_at = maxf(finish_at, to)
	# 标题段在第一个子奖项开始处收尾。
	for index in range(plan.size()):
		if plan[index].title_only and index + 1 < plan.size():
			plan[index].to = maxf(plan[index].from + .30, float(plan[index + 1].from) - .02)
	hold_until = view.duration

## 当前正在播的分段；用于中央屏显示复合奖的子奖项名称。
func active_segment() -> Dictionary:
	if plan.is_empty():
		return {}
	var clock: float = view.elapsed
	var current: Dictionary = plan[0]
	for segment in plan:
		if clock >= float(segment.from) - .04:
			current = segment
	return current

func current_name(round: Dictionary) -> String:
	var segment := active_segment()
	if segment.is_empty():
		return str(Rules.Fruit.config.awards.get(root_id, {}).get("name", ""))
	# 复合奖的父级标题期间显示父级正式名称，进入子奖项后换成子奖项名称。
	if bool(segment.get("title_only", false)):
		var parent := str(Rules.Fruit.config.awards.get(root_id, {}).get("name", ""))
		return parent if parent != "" else str(segment.name)
	return str(segment.name)

func current_tint() -> Color:
	var segment := active_segment()
	return segment.get("tint", Color("ffc45e")) as Color

func segment_count() -> int:
	var count := 0
	for segment in plan:
		if not segment.title_only:
			count += 1
	return count

# ---------------------------------------------------------------- 格位透光

## 某一格的内部透光。返回 {} 表示这一格没有演出光。
## `glow` 0…1，`done` 表示这一段已经派完，进入「保持亮灯」。
## V4.1：落地后从 1.0 收到结果亮度就**不再衰减**——格子的光不会比灯路先熄，
## 演出结束后由机台的结果保持层用同一亮度接手（`RESULT_GLOW`）。
func cell_light(lamp: int) -> Dictionary:
	if cells.is_empty() or not cells.has(lamp):
		return {}
	var info: Dictionary = cells[lamp]
	var clock: float = view.elapsed
	var land: float = info.land
	if clock < land:
		return {}
	var strength := lerpf(1.0, view.RESULT_GLOW, clampf((clock - land) / .18, 0.0, 1.0))
	return {"tint": info.tint, "accent": info.accent, "glow": clampf(strength, 0.0, 1.0),
		"done": clock > info.seg_to}

## 派奖完成的那一下脉冲：中央金额放大、外框收尾都用它。
func completion_pulse() -> float:
	if finish_at <= 0.0 or view == null:
		return 0.0
	var age: float = view.elapsed - finish_at
	if age < 0.0:
		return 0.0
	if age < .09:
		return age / .09
	return maxf(0.0, 1.0 - smoothstep(.09, .62, age))

func finishing() -> bool:
	return finish_at > 0.0 and view != null and view.elapsed >= finish_at

# ---------------------------------------------------------------- 叠加层

func visual_time() -> float:
	return view.elapsed + view.hold_age

func draw_overlay(control: Control) -> void:
	if plan.is_empty() or view == null:
		return
	if view.motion.is_empty():
		if view.hold_live() and not view.app.model.state.settings.reduced_motion:
			draw_segment(control, plan.back(), .82 + .14 * cos(view.hold_age * 3.0))
		return
	var clock: float = view.elapsed
	if clock < reveal_at - .01:
		return
	for segment in plan:
		if clock < float(segment.from) - .02:
			continue
		# 最后一段无缝衔接结果循环，之前的子奖仍依次淡出。
		var fade := 1.0
		if segment != plan.back():
			fade -= smoothstep(float(segment.to) + .10, float(segment.to) + .55, clock)
		if fade <= .01:
			continue
		draw_segment(control, segment, fade)

func draw_segment(control: Control, segment: Dictionary, fade: float) -> void:
	var tint: Color = segment.tint
	var accent: Color = segment.accent
	for engine in segment.engines:
		match engine:
			"lamp": _lamp(control, segment, tint, accent, fade)
			"ray2": _ray2(control, segment, tint, accent, fade)
			"hop": _hop(control, segment, tint, accent, fade)
			"arc": _arc(control, segment, tint, accent, fade)
			"pair": _pair(control, segment, tint, accent, fade)
			"lotus": _lotus(control, segment, tint, accent, fade)
			"sweep": _sweep(control, segment, tint, accent, fade)
			"badge": _badge(control, segment, tint, accent, fade, "×2")
			"ring": _ring(control, segment, tint, accent, fade)
			"plate": _plate(control, segment, tint, accent, fade)

# ---------------------------------------------------------------- 基础笔触

## 段内某格「已经走过来」的进度（0 未出发，1 已落地）。
func cell_progress(item: Dictionary) -> float:
	var clock: float = view.elapsed
	return clampf((clock - float(item.start)) / maxf(.001, float(item.land) - float(item.start)), 0.0, 1.0)

func landed(segment: Dictionary) -> Array:
	var result := []
	for item in segment.cells:
		if view.elapsed >= float(item.land):
			result.append(item)
	return result

# ---------------------------------------------------------------- 引擎

## 幸运送灯：保留落地光环。
func _lamp(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for item in segment.cells:
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		if progress < 1.0:
			continue
		var age: float = view.elapsed - float(item.land)
		var flare := 1.0 - smoothstep(0.0, .42, age)
		if flare > .01:
			control.draw_arc(target, 10.0 + 26.0 * smoothstep(0.0, .38, age), 0, TAU, 20,
				Color(accent, .50 * fade * flare), 2.0, true)

## 双响炮：两个命中格交替亮起不同颜色的光环。
func _ray2(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var count: int = segment.cells.size()
	for index in range(count):
		var item: Dictionary = segment.cells[index]
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var even_hit := index % 2 == 0
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			control.draw_arc(target, 8.0 + 26.0 * smoothstep(0.0, .4, age), 0, TAU, 18,
				Color(accent if even_hit else tint, .45 * fade * (1.0 - smoothstep(.0, .45, age))), 2.0, true)

## 小苹果：落地时亮起半圈。
func _hop(control: Control, segment: Dictionary, _tint: Color, accent: Color, fade: float) -> void:
	for item in landed(segment):
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var age: float = view.elapsed - float(item.land)
		var ring := 6.0 + 22.0 * smoothstep(0.0, .38, age)
		control.draw_arc(target + Vector2(0, 8), ring, PI, TAU, 14,
			Color(accent, .50 * fade * (1.0 - smoothstep(.0, .46, age))), 2.2, true)

## 霹雳闪电：命中时格内闪光。
func _arc(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for item in segment.cells:
		if view.elapsed < float(item.start):
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var progress := cell_progress(item)
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			control.draw_circle(target, 12.0 + 16.0 * smoothstep(0, .26, age),
				Color(accent, .34 * fade * (1.0 - smoothstep(.0, .32, age))), true, -1, true)

## 大四喜：两批各两格，两批之间有一次金色脉冲。
func _pair(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for item in landed(segment):
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var age: float = view.elapsed - float(item.land)
		var ring := 7.0 + 20.0 * smoothstep(0, .3, age)
		control.draw_arc(target, ring, 0, TAU, 20, Color(accent, .42 * fade * (1.0 - smoothstep(0, .34, age))), 1.8, true)

## 九莲宝灯：九个格位上各开一朵程序化光花。
func _lotus(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for item in segment.cells:
		if view.elapsed < float(item.land):
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var age: float = view.elapsed - float(item.land)
		var open := smoothstep(0.0, .34, age)
		if open <= .02:
			continue
		for petal in range(6):
			var angle := float(petal) * TAU / 6.0 - PI * .5
			var length := 8.0 + 10.0 * open
			var width := maxf(1.4, 4.2 * open)
			var direction := Vector2.from_angle(angle)
			var normal := Vector2(-direction.y, direction.x)
			control.draw_colored_polygon(PackedVector2Array([
				target, target + direction * length * .55 + normal * width,
				target + direction * length, target + direction * length * .55 - normal * width,
			]), Color(tint, .34 * fade * open))

## 小满贯：一圈快速扫过所有小倍率格，最后一起亮。
func _sweep(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var points: Array = []
	for item in segment.cells:
		points.append(view.lamp_center(int(item.lamp)))
	if points.size() < 2:
		return
	if finishing():
		var ring: float = 26.0 * completion_pulse()
		for point in points:
			control.draw_arc(point, 12.0 + ring, 0, TAU, 16, Color(accent, .40 * fade), 1.4, true)

## ×2 提示：固定压在中央屏上方，靠真实倍率说明结算规则。
func _badge(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float, text: String) -> void:
	var rect := Rect2(SlotPanel.PANEL.position.x + SlotPanel.PANEL.size.x * .5 - 30,
		SlotPanel.PANEL.position.y - 16, 60, 24)
	var power := fade * smoothstep(0.0, .18, view.elapsed - float(segment.from))
	if power <= .01:
		return
	control.draw_style_box(_badge_style(tint, power), rect)
	Cabinet.engrave(control, view.app.ui_theme.default_font, text, rect, 15 + view.font_size_bonus,
		Color(Color.WHITE, power), Color("2a1a08"))

var badge_style := StyleBoxFlat.new()

func _badge_style(tint: Color, power: float) -> StyleBoxFlat:
	badge_style.bg_color = Color(tint.darkened(.55), .82 * power)
	badge_style.border_color = Color(tint, .95 * power)
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(6)
	return badge_style

## 六六大顺 / 大满贯：中央一圈向外扩散的金环。
func _ring(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var age: float = view.elapsed - float(segment.from)
	if age < 0.0:
		return
	var center: Vector2 = SlotPanel.PANEL.get_center()
	for wave in range(2):
		var phase: float = age - float(wave) * .22
		if phase < 0.0:
			continue
		var radius: float = 46.0 + phase * 120.0
		var alpha: float = (1.0 - smoothstep(.0, .70, phase)) * .40 * fade
		if alpha <= .01:
			continue
		control.draw_arc(center, radius, 0, TAU, 40, Color(tint, alpha), 2.2, true)
		control.draw_arc(center, radius + 4.0, 0, TAU, 40, Color(accent, alpha * .45), 1.0, true)

## 命中后点亮中央铭牌。
func _plate(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var ids: Array = SlotPanel.central_ids()
	var index: int = ids.find(str(segment.id))
	if index < 0:
		return
	var center: Vector2 = SlotPanel.PANEL.get_center()
	var plate: Vector2 = SlotPanel.plate_center(index)
	var age: float = view.elapsed - float(segment.from)
	if age < 0.0:
		return
	var reach := clampf(age / .34, 0.0, 1.0)
	if reach >= 1.0:
		var pulse: float = .55 + .45 * cos(visual_time() * 5.0)
		control.draw_arc(plate, 22.0, 0, TAU, 24, Color(accent, .28 * fade * pulse), 1.6, true)

# ---------------------------------------------------------------- 调试/测试

## 供测试核对「22 种奖项不是同一个演出」：返回引擎组合 + 主色。
func signature(id: String) -> Array:
	var book: Dictionary = SHOWS.get(id, FALLBACK)
	return [book.engines, (book.tint as Color).to_html(false)]

static func tint_of(id: String) -> Color:
	return SHOWS.get(id, FALLBACK).tint

static func accent_of(id: String) -> Color:
	return SHOWS.get(id, FALLBACK).accent
