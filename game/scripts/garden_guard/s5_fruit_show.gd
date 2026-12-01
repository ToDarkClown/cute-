extends RefCounted
## 22 种正式奖项的演出导演。
##
## 只读已经提交的开奖快照和机台现成的时间轴（`awards_at` / `award_times` / `duration`）：
## 不掷骰、不改格位、不改倍率、不写钱包、不重新结算。
##
## 输出只有两层：
##   1. `cell_light(lamp)`：给机台自己的灯格绘制提供内部透光颜色与强度；
##   2. `draw_overlay(control)`：在灯格之上画光束、电弧、花瓣、灯路与铭牌联动。
##
## 22 个奖项共用一套「灯语言」，但每个奖项的配色、灯序方向、连接结构和收尾都不同；
## 不是同一个追光动画换一行文字。
##
## 生命周期：`prepare()` 建立本局计划，`clear()` 把计划、格位表和收尾时间一起丢掉。
## 这里没有 Tween、没有节点、没有延迟回调，所以不存在旧回合的残留。

const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")

## 每个奖项的灯语：引擎组合 + 主色 + 副色。
## engines 决定「这盏灯怎么走」，不是只改文字。
## V4.1：幸运送灯只剩跑灯追光——横跨机台的连线光束已删除，`lamp` 只负责
## 命中格自己的内部绽放与落地光环，不再画任何连接线。
const SHOWS := {
	"lucky_lamp": {"engines": ["lamp"], "tint": Color("f3a93c"), "accent": Color("ffe9b0")},
	"small_apple": {"engines": ["hop"], "tint": Color("ffa552"), "accent": Color("ffe08a")},
	"double_cannon": {"engines": ["ray2"], "tint": Color("ff8a5c"), "accent": Color("8fd2ff")},
	"small_four": {"engines": ["chain"], "tint": Color("f0a93a"), "accent": Color("fff0bd")},
	"lightning": {"engines": ["arc"], "tint": Color("9fdcff"), "accent": Color("f2fbff")},
	"small_triple": {"engines": ["link"], "tint": Color("7ee6c0"), "accent": Color("d9fff0")},
	"large_four": {"engines": ["pair"], "tint": Color("f2a63c"), "accent": Color("fff3c8")},
	"flower_shower": {"engines": ["petal"], "tint": Color("ffb0d8"), "accent": Color("ffe9a8")},
	"four_seas": {"engines": ["edges"], "tint": Color("7fd0ff"), "accent": Color("d8f2ff")},
	"train": {"engines": ["train"], "tint": Color("f2ab3a"), "accent": Color("9ae5c5")},
	"large_triple": {"engines": ["plate", "link"], "tint": Color("f0a93a"), "accent": Color("fff0bd")},
	"lucky_six": {"engines": ["plate", "ring"], "tint": Color("f3ac42"), "accent": Color("ffe6b0")},
	"eight_dragons": {"engines": ["plate", "ribbon"], "tint": Color("f4c04a"), "accent": Color("fff6d2")},
	"nine_lotus": {"engines": ["plate", "lotus"], "tint": Color("f7b3d4"), "accent": Color("ffe9b8")},
	"small_slam": {"engines": ["plate", "sweep"], "tint": Color("a9e6a2"), "accent": Color("e6ffd8")},
	"all_win": {"engines": ["console"], "tint": Color("9fe8b8"), "accent": Color("ffe0a2")},
	"double_award": {"engines": ["badge"], "tint": Color("ffa06a"), "accent": Color("ffe1a8")},
	"chain_award": {"engines": ["stage"], "tint": Color("9fc6ff"), "accent": Color("ffd8a0")},
	"extra_award": {"engines": ["stage"], "tint": Color("c9a8ff"), "accent": Color("ffd8a0")},
	"grand_slam": {"engines": ["plate", "badge", "ring"], "tint": Color("f5bd2f"), "accent": Color("fff4c4")},
	"chicken_super": {"engines": ["train", "column"], "tint": Color("ffb03a"), "accent": Color("fff0bd")},
	"jackpot": {"engines": ["plate", "column"], "tint": Color("f4c451"), "accent": Color("fff8dc")},
}

const FALLBACK := {"engines": ["ray"], "tint": Color("ffc45e"), "accent": Color("ffe9b0")}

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

func draw_overlay(control: Control) -> void:
	# 只在本局演出里画：`motion` 结束之后由机台的结果保持层接手。
	if plan.is_empty() or view == null or view.motion.is_empty():
		return
	var clock: float = view.elapsed
	if clock < reveal_at - .01:
		return
	for segment in plan:
		if clock < float(segment.from) - .02:
			continue
		# 最后一段跟着统一收尾走：先在完成保持里留满，再用消散阶段淡出，
		# 所以电弧、花瓣、莲花这些有完整生命周期的特效不会被硬切。
		var last: bool = float(segment.to) >= finish_at - .001
		var fade_from: float = float(segment.to) + (view.AWARD_HOLD if last else .10)
		var fade_to: float = float(segment.to) + (view.AWARD_HOLD + view.AWARD_DISSIPATE if last else .55)
		var fade := 1.0 - smoothstep(fade_from, fade_to, clock)
		if fade <= .01:
			continue
		draw_segment(control, segment, fade)

func draw_segment(control: Control, segment: Dictionary, fade: float) -> void:
	var clock: float = view.elapsed
	var tint: Color = segment.tint
	var accent: Color = segment.accent
	for engine in segment.engines:
		match engine:
			"ray": _ray(control, segment, tint, accent, fade)
			"lamp": _lamp(control, segment, tint, accent, fade)
			"ray2": _ray2(control, segment, tint, accent, fade)
			"hop": _hop(control, segment, tint, accent, fade)
			"chain": _chain(control, segment, tint, accent, fade)
			"arc": _arc(control, segment, tint, accent, fade)
			"link": _link(control, segment, tint, accent, fade)
			"pair": _pair(control, segment, tint, accent, fade)
			"petal": _petal(control, segment, tint, accent, fade)
			"edges": _edges(control, segment, tint, accent, fade)
			"ribbon": _ribbon(control, segment, tint, accent, fade)
			"lotus": _lotus(control, segment, tint, accent, fade)
			"sweep": _sweep(control, segment, tint, accent, fade)
			"console": _console(control, segment, tint, accent, fade)
			"train": _train(control, segment, tint, accent, fade)
			"column": _column(control, segment, tint, accent, fade)
			"badge": _badge(control, segment, tint, accent, fade, "×2")
			"ring": _ring(control, segment, tint, accent, fade)
			"stage": _stage(control, segment, tint, accent, fade)
			"plate": _plate(control, segment, tint, accent, fade)

# ---------------------------------------------------------------- 基础笔触

## 一条正在生长的光束：宽晕、核心、更亮的头。
func beam(control: Control, from: Vector2, to: Vector2, progress: float, tint: Color, power: float = 1.0) -> void:
	var reach := clampf(progress, 0.0, 1.0)
	if reach <= 0.0:
		return
	var head := from.lerp(to, reach)
	control.draw_line(from, head, Color(tint, .12 * power), 14.0, true)
	control.draw_line(from, head, Color(tint, .30 * power), 6.0, true)
	control.draw_line(from, head, Color(tint.lerp(Color.WHITE, .45), .86 * power), 2.2, true)
	Cabinet.disc(control, head, 6.6, Color(tint, .30 * power))
	Cabinet.disc(control, head, 2.8, Color(1.0, .98, .92, .88 * power))

## 折线的前 t 段：给彩金光柱这类拐一次弯的光路使用。
func partial_path(points: PackedVector2Array, t: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	if points.size() < 2:
		return path
	var total := 0.0
	for index in range(points.size() - 1):
		total += points[index].distance_to(points[index + 1])
	var limit := total * clampf(t, 0.0, 1.0)
	var walked := 0.0
	path.append(points[0])
	for index in range(points.size() - 1):
		var span := points[index].distance_to(points[index + 1])
		if walked + span >= limit:
			var ratio := (limit - walked) / maxf(.001, span)
			path.append(points[index].lerp(points[index + 1], ratio))
			return path
		walked += span
		path.append(points[index + 1])
	return path

func spark(control: Control, at: Vector2, size: float, tint: Color, power: float) -> void:
	if power <= .01:
		return
	Cabinet.disc(control, at, size * 2.2, Color(tint, .12 * power))
	Cabinet.disc(control, at, size, Color(tint, .55 * power))
	Cabinet.disc(control, at, size * .45, Color(1, 1, 1, .85 * power))

func jagged(from: Vector2, to: Vector2, phase: float, reach: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := 6
	var direction := (to - from).normalized()
	var normal := Vector2(-direction.y, direction.x)
	for i in range(steps + 1):
		var ratio := float(i) / float(steps)
		if ratio > reach:
			break
		var offset := sin(phase * 11.3 + float(i) * 2.4) * (7.0 if i % 2 == 0 else -4.5)
		points.append(from.lerp(to, ratio) + normal * offset)
	return points

func polyline(control: Control, points: PackedVector2Array, tint: Color, power: float, width: float = 1.8) -> void:
	if points.size() < 2:
		return
	control.draw_polyline(points, Color(tint, .10 * power), width * 5.0, true)
	control.draw_polyline(points, Color(tint, .30 * power), width * 2.2, true)
	control.draw_polyline(points, Color(tint.lerp(Color.WHITE, .35), .78 * power), width, true)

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

## 幸运送灯：只画命中格自己的光——追击时的头部微光 + 落地光环 + 一点亮屑。
## 24 格的跑灯追光由机台的 `draw_special_chase_light()` 负责，
## 这里不再从派奖格拉一条横跨机台的连线（V4.1 删除的重复表现）。
func _lamp(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for item in segment.cells:
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		if progress < 1.0:
			Cabinet.disc(control, target, 5.0, Color(tint, .18 * fade * progress))
			continue
		var age: float = view.elapsed - float(item.land)
		var flare := 1.0 - smoothstep(0.0, .42, age)
		if flare > .01:
			control.draw_arc(target, 10.0 + 26.0 * smoothstep(0.0, .38, age), 0, TAU, 20,
				Color(accent, .50 * fade * flare), 2.0, true)
			spark(control, target, 3.0 + 6.0 * flare, accent, fade)

## 幸运送灯：从触发派奖格射出一道暖色追光。
func _ray(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	if segment.cells.is_empty():
		return
	var origin: Vector2 = view.lamp_center(int(view.fruit_round().stop))
	for item in segment.cells:
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		beam(control, origin, target, progress, tint, fade)
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			spark(control, target, 6.0 * (1.0 - smoothstep(.0, .34, age)) + 2.0, accent, fade)

## 双响炮：两道不同方向、不同颜色的追光，各自打在自己的格子上。
func _ray2(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var count: int = segment.cells.size()
	for index in range(count):
		var item: Dictionary = segment.cells[index]
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var from_left := index % 2 == 0
		var origin := Vector2(20.0 if from_left else 740.0, target.y)
		beam(control, origin, target, progress, tint if from_left else accent, fade)
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			control.draw_arc(target, 8.0 + 26.0 * smoothstep(0.0, .4, age), 0, TAU, 18,
				Color(accent if from_left else tint, .45 * fade * (1.0 - smoothstep(.0, .45, age))), 2.0, true)

## 小苹果：一颗果子从上一格抛进下一格，落筐时压一下。
func _hop(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var previous: Vector2 = view.lamp_center(int(view.fruit_round().stop))
	for item in segment.cells:
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var progress := cell_progress(item)
		if progress > 0.0:
			var lift := 30.0 + 8.0 * sin(float(item.lamp))
			var point := previous.lerp(target, progress)
			point.y -= sin(PI * progress) * lift
			control.draw_line(previous.lerp(point, .55), point, Color(tint, .16 * fade), 3.0, true)
			Cabinet.disc(control, point, 7.0, Color(tint, .22 * fade))
			Cabinet.disc(control, point, 3.4, Color(accent, .92 * fade))
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			var ring := 6.0 + 22.0 * smoothstep(0.0, .38, age)
			control.draw_arc(target + Vector2(0, 8), ring, PI, TAU, 14,
				Color(accent, .50 * fade * (1.0 - smoothstep(.0, .46, age))), 2.2, true)
		previous = target

## 小四喜：一条贯穿四格的连线，灯头沿着它走，落一格亮一格。
func _chain(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var points := PackedVector2Array()
	for item in segment.cells:
		points.append(view.lamp_center(int(item.lamp)))
	if points.size() < 2:
		return
	var clock: float = view.elapsed
	var head := 0
	for index in range(points.size() - 1):
		if clock >= float(segment.cells[index].land):
			head = index + 1
	for index in range(head):
		polyline(control, PackedVector2Array([points[index], points[index + 1]]), tint, .55 * fade, 1.2)
	# 正在走的那一段
	if head < points.size() - 1:
		var item: Dictionary = segment.cells[head]
		var progress := cell_progress(item)
		if progress > 0.0:
			beam(control, points[head], points[head + 1], progress, tint, fade)
	for index in range(points.size()):
		if clock >= float(segment.cells[index].land):
			spark(control, points[index], 4.5, accent, fade)

## 霹雳闪电：面板到各格之间的电弧，按真实顺序传导。
func _arc(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var source: Vector2 = SlotPanel.PANEL.get_center()
	var phase: float = view.elapsed * 6.0
	for item in segment.cells:
		if view.elapsed < float(item.start):
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var progress := cell_progress(item)
		var reach := maxf(.18, progress)
		var points := jagged(source, target, phase + float(item.lamp), reach)
		polyline(control, points, tint, fade, 1.6)
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			control.draw_circle(target, 12.0 + 16.0 * smoothstep(0, .26, age),
				Color(accent, .34 * fade * (1.0 - smoothstep(.0, .32, age))), true, -1, true)
		source = target

## 小三元 / 大三元 / 小满贯：落地的格位被一条金线串起来，并从面板引一条引线。
func _link(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var points := PackedVector2Array()
	for item in landed(segment):
		points.append(view.lamp_center(int(item.lamp)))
	if points.is_empty():
		return
	for index in range(points.size() - 1):
		polyline(control, PackedVector2Array([points[index], points[index + 1]]), tint, .62 * fade, 1.4)
	for point in points:
		Cabinet.disc(control, point, 5.0, Color(accent, .55 * fade))
	# 中央到第一格的一段引线：说明这些格子是这一局的奖项，不是随机亮。
	var origin: Vector2 = SlotPanel.PANEL.get_center()
	var reveal := clampf((view.elapsed - float(segment.from)) / .42, 0.0, 1.0)
	beam(control, origin, points[0], reveal, tint, .72 * fade)

## 大四喜：两批各两格，两批之间有一次金色脉冲。
func _pair(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var cells_list: Array = segment.cells
	for index in range(cells_list.size()):
		var item: Dictionary = cells_list[index]
		if view.elapsed < float(item.start):
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var partner: int = index - 1 if index % 2 == 1 else index + 1
		if partner >= 0 and partner < cells_list.size() and view.elapsed >= float(cells_list[partner].land):
			polyline(control, PackedVector2Array([target, view.lamp_center(int(cells_list[partner].lamp))]),
				tint, .58 * fade, 1.4)
		var progress := cell_progress(item)
		if progress < 1.0:
			beam(control, SlotPanel.PANEL.get_center(), target, progress, tint, fade)
		else:
			var age: float = view.elapsed - float(item.land)
			var ring := 7.0 + 20.0 * smoothstep(0, .3, age)
			control.draw_arc(target, ring, 0, TAU, 20, Color(accent, .42 * fade * (1.0 - smoothstep(0, .34, age))), 1.8, true)

## 天女散花：从中央屏散出花瓣状光点，五道光束各自飞向真实格位。
func _petal(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var origin: Vector2 = SlotPanel.PANEL.get_center()
	for item in segment.cells:
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		beam(control, origin, target, progress, tint, .70 * fade)
		var point := origin.lerp(target, progress)
		var drift := sin(progress * 6.0 + float(item.lamp)) * 16.0 * (1.0 - progress)
		point += Vector2(drift, -drift * .45)
		for petal in range(4):
			var angle := float(petal) * TAU / 4.0 + float(item.lamp) * .7
			var offset := Vector2.from_angle(angle) * (5.0 + 5.0 * sin(view.elapsed * 4.0 + petal))
			Cabinet.disc(control, point + offset, 2.6, Color(accent if petal % 2 == 0 else tint, .70 * fade))
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			for petal in range(6):
				var angle := float(petal) * TAU / 6.0
				var at := target + Vector2.from_angle(angle) * (10.0 + 26.0 * smoothstep(0, .5, age))
				var puff := 1.0 - smoothstep(.0, .5, age)
				Cabinet.disc(control, at, 3.0 * puff, Color(tint, .55 * fade * puff))

## 纵横四海：四条边各自向自己那一侧的格子派奖，方向一眼能看出来。
func _edges(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for item in segment.cells:
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		# 取这一格最近的一条外框边作为光路起点。
		var distances := [
			Vector2(target.x, 172.0), Vector2(target.x, 530.0),
			Vector2(20.0, target.y), Vector2(740.0, target.y),
		]
		var best: Vector2 = distances[0]
		for candidate in distances:
			if candidate.distance_to(target) < best.distance_to(target):
				best = candidate
		beam(control, best, target, progress, tint, fade)
		if progress >= 1.0:
			var age: float = view.elapsed - float(item.land)
			control.draw_line(best, target, Color(accent, .28 * fade * (1.0 - smoothstep(0, .6, age))), 1.2, true)

## 天龙八部：八条角色光路各自一条丝带，末端收在真实格位上。
func _ribbon(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	for index in range(segment.cells.size()):
		var item: Dictionary = segment.cells[index]
		var progress := cell_progress(item)
		if progress <= 0.0:
			continue
		var target: Vector2 = view.lamp_center(int(item.lamp))
		var origin := Vector2(SlotPanel.PANEL.get_center().x, SlotPanel.PANEL.end.y - 6)
		var points := PackedVector2Array()
		var steps := 14
		for step in range(steps + 1):
			var ratio := float(step) / float(steps) * progress
			if ratio > progress:
				break
			var point := origin.lerp(target, ratio)
			var wave := sin(ratio * PI * 2.0 + view.elapsed * 3.0 + float(index)) * 13.0 * (1.0 - ratio)
			points.append(point + Vector2(wave, -wave * .30))
		polyline(control, points, tint.lerp(accent, float(index) / 8.0), .66 * fade, 1.5)
		if progress >= 1.0:
			spark(control, target, 4.0, accent, fade)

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
			control.draw_line(target, target + direction * length, Color(accent, .60 * fade * open), 1.2, true)
		Cabinet.disc(control, target, 4.0 * open, Color(accent, .75 * fade))

## 小满贯：一圈快速扫过所有小倍率格，最后一起亮。
func _sweep(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var points: Array = []
	for item in segment.cells:
		points.append(view.lamp_center(int(item.lamp)))
	if points.size() < 2:
		return
	var clock: float = view.elapsed
	for index in range(points.size() - 1):
		var item: Dictionary = segment.cells[index]
		if clock < float(item.land):
			continue
		polyline(control, PackedVector2Array([points[index], points[index + 1]]),
			tint if index % 2 == 0 else accent, .40 * fade, 1.0)
	if finishing():
		var ring: float = 26.0 * completion_pulse()
		for point in points:
			control.draw_arc(point, 12.0 + ring, 0, TAU, 16, Color(accent, .40 * fade), 1.4, true)

## 通通有奖：每一格向它自己的下注台拉一条短光，说明金币归谁。
func _console(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var round: Dictionary = view.fruit_round()
	for item in segment.cells:
		if view.elapsed < float(item.land):
			continue
		var lamp := int(item.lamp)
		var target: Vector2 = view.lamp_center(lamp)
		var actor: int = int(Rules.TRACK[lamp][0])
		if actor < 0:
			continue
		var console: Vector2 = view.bet_position(actor) + Vector2(view.BET_SIZE.x * .5, 6)
		var age: float = view.elapsed - float(item.land)
		var reach := smoothstep(0.0, .26, age)
		control.draw_line(target, target.lerp(console, reach), Color(tint, .30 * fade * (1.0 - smoothstep(.24, .62, age))), 2.0, true)
		spark(control, console, 3.4 * (1.0 - smoothstep(.2, .55, age)), accent, fade)
	# 未下注角色的格位不连下注台：这里只用真实格位，不虚构归属。

## 灯区外侧的轨道点：把一格的中心朝盘面外推到这个格子的外沿再外扩 7px。
## 开火车与超级大奖沿着这条「机台导轨」跑，路径在灯格之外也看得见。
func track_point(lamp: int) -> Vector2:
	var rect: Rect2 = view.lamp_rect(lamp)
	var center := rect.get_center()
	var outward := (center - Vector2(383, 351)).normalized()
	var half := rect.size * .5
	var scale := minf(half.x / maxf(.001, absf(outward.x)), half.y / maxf(.001, absf(outward.y)))
	return center + outward * (scale + 7.0)

## 开火车 / 超级大奖：外圈导轨 + 车头灯 + 探照锥 + 烟。
func _train(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var clock: float = view.elapsed
	var stop := int(view.fruit_round().stop)
	var rail := PackedVector2Array()
	var previous := track_point(stop)
	rail.append(previous)
	var head := previous
	var found := false
	var heading := Vector2.RIGHT
	for item in segment.cells:
		var start: float = item.start
		var land: float = item.land
		var point := track_point(int(item.lamp))
		if clock >= land:
			rail.append(point)
			previous = point
			head = point
			found = true
			continue
		if clock >= start:
			var progress := clampf((clock - start) / maxf(.001, land - start), 0.0, 1.0)
			head = previous.lerp(point, progress)
			heading = (point - previous).normalized()
			rail.append(head)
			found = true
		break
	if not found:
		return
	# 导轨：一条压在灯格外侧的铜轨 + 一条亮芯。
	if rail.size() >= 2:
		control.draw_polyline(rail, Color("1d1208", .55 * fade), 11.0, true)
		control.draw_polyline(rail, Color(accent, .34 * fade), 5.0, true)
		control.draw_polyline(rail, Color(accent.lightened(.45), .60 * fade), 1.6, true)
	# 车头：更亮的一枚灯 + 前面一段探照锥。
	Cabinet.disc(control, head, 17.0, Color(tint, .14 * fade))
	Cabinet.disc(control, head, 8.4, Color(tint, .38 * fade))
	Cabinet.disc(control, head, 4.4, Color(accent, .95 * fade))
	var side := Vector2(-heading.y, heading.x)
	control.draw_colored_polygon(PackedVector2Array([
		head + side * 8.0, head + heading * 30.0, head - side * 8.0]), Color(tint, .16 * fade))
	# 车厢余辉：刚经过的几格尾巴上一颗小灯。
	for item in segment.cells:
		var age: float = clock - float(item.land)
		if age < 0.0 or age > .80:
			continue
		var at: Vector2 = track_point(int(item.lamp))
		var tail := 1.0 - smoothstep(.45, .80, age)
		Cabinet.disc(control, at, 2.8 * tail, Color(accent, .65 * fade * tail))
	# 烟：三团缓慢上升的灰白圆，只做动势，不做高频闪烁。
	for puff in range(3):
		var age: float = fposmod(clock * .8 + float(puff) * .33, 1.0)
		var at := head + Vector2(-6 - age * 10, -12 - age * 26)
		Cabinet.disc(control, at, 3.0 + age * 5.0, Color(0.92, 0.90, 0.84, .16 * (1.0 - age) * fade))

## 幸运彩金 / 超级大奖：彩金窗沿机台右侧的走线落到中央屏。
## 直角走线（窗 → 右边缘 → 屏幕右上角），不斜穿灯格，也不压住任何一格灯箱。
func _column(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	var rect: Rect2 = view.jackpot_window()
	var mouth := Vector2(rect.get_center().x, rect.end.y)
	var corner := Vector2(view.CANVAS.x - 22, rect.end.y)
	var gate := Vector2(view.CANVAS.x - 22, SlotPanel.PANEL.position.y + 4)
	var side := Vector2(SlotPanel.PANEL.end.x + 4, SlotPanel.PANEL.position.y + 4)
	var reach := smoothstep(0.0, .42, view.elapsed - float(segment.from))
	if reach <= 0.0:
		return
	var path := partial_path(PackedVector2Array([mouth, corner, gate, side]), reach)
	if path.size() >= 2:
		control.draw_polyline(path, Color(tint, .10 * fade), 16.0, true)
		control.draw_polyline(path, Color(tint, .30 * fade), 6.0, true)
		control.draw_polyline(path, Color(accent, .82 * fade), 2.0, true)
	# 光点沿着走线往屏幕里流。
	for mote in range(10):
		var phase: float = fposmod(view.elapsed * .85 + float(mote) * .097, 1.0)
		if phase > reach:
			continue
		var at := _path_at(PackedVector2Array([mouth, corner, gate, side]), phase)
		Cabinet.disc(control, at, 2.4, Color(accent, .70 * fade))

## 折线上按比例取点（0..1）。
func _path_at(points: PackedVector2Array, t: float) -> Vector2:
	var path := partial_path(points, 1.0)
	if path.is_empty():
		return Vector2.ZERO
	var total := 0.0
	for index in range(path.size() - 1):
		total += path[index].distance_to(path[index + 1])
	var limit := total * clampf(t, 0.0, 1.0)
	var walked := 0.0
	for index in range(path.size() - 1):
		var span := path[index].distance_to(path[index + 1])
		if walked + span >= limit:
			return path[index].lerp(path[index + 1], (limit - walked) / maxf(.001, span))
		walked += span
	return path[-1]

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

## 连环 / 追加：两段之间的分隔标记，明确「换一个奖项了」。
func _stage(control: Control, segment: Dictionary, tint: Color, accent: Color, fade: float) -> void:
	if bool(segment.get("title_only", false)):
		return
	var age: float = view.elapsed - float(segment.from)
	var power := fade * (1.0 - smoothstep(.0, .55, age))
	if power <= .01:
		return
	var y: float = SlotPanel.PANEL.position.y + 30
	var half := 60.0 * smoothstep(0.0, .22, age)
	control.draw_line(Vector2(SlotPanel.PANEL.get_center().x - half, y) + Vector2(-140, 0),
		Vector2(SlotPanel.PANEL.get_center().x - half, y) + Vector2(-88, 0), Color(tint, .55 * power), 1.4, true)
	control.draw_line(Vector2(SlotPanel.PANEL.get_center().x + half, y) + Vector2(88, 0),
		Vector2(SlotPanel.PANEL.get_center().x + half, y) + Vector2(140, 0), Color(tint, .55 * power), 1.4, true)

## 中央铭牌的灯路：从面板沿放射灯路走到命中的那枚铭牌。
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
	var end := center.lerp(plate, reach)
	control.draw_line(center, end, Color(tint, .12 * fade), 12.0, true)
	control.draw_line(center, end, Color(tint, .34 * fade), 4.0, true)
	control.draw_line(center, end, Color(accent, .85 * fade), 1.4, true)
	if reach >= 1.0:
		var pulse: float = .55 + .45 * cos(view.elapsed * 5.0)
		control.draw_arc(plate, 22.0, 0, TAU, 24, Color(accent, .28 * fade * pulse), 1.6, true)
		Cabinet.disc(control, plate, 3.0, Color(accent, .80 * fade * pulse))

# ---------------------------------------------------------------- 调试/测试

## 供测试核对「22 种奖项不是同一个演出」：返回引擎组合 + 主色。
func signature(id: String) -> Array:
	var book: Dictionary = SHOWS.get(id, FALLBACK)
	return [book.engines, (book.tint as Color).to_html(false)]

static func tint_of(id: String) -> Color:
	return SHOWS.get(id, FALLBACK).tint

static func accent_of(id: String) -> Color:
	return SHOWS.get(id, FALLBACK).accent
