extends Node2D
## Cast presentation only for all 7 B-tier cel-shaded active skills.
## Rear passes anchor effects cleanly to the ground; foreground anime FX never mutate combat, HP, or time.

const CART_CHARGE := preload("res://assets/garden_guard/active_skill_fx/cart_charge_b.png")
const CART_IMPACT := preload("res://assets/garden_guard/active_skill_fx/cart_impact_b.png")
const SOUP_HEAL := preload("res://assets/garden_guard/active_skill_fx/soup_heal_b.png")
const RAKE_GALE := preload("res://assets/garden_guard/active_skill_fx/rake_gale_b.png")
const STRAW_DROP := preload("res://assets/garden_guard/active_skill_fx/straw_drop_b.png")
const STRAW_SCARECROW := preload("res://assets/garden_guard/active_skill_fx/straw_scarecrow_b.png")
const STRAW_HIT := preload("res://assets/garden_guard/active_skill_fx/straw_hit_b.png")
const DRUM_AURA := preload("res://assets/garden_guard/active_skill_fx/drum_aura_b.png")
const DRUM_VOLLEY := preload("res://assets/garden_guard/active_skill_fx/drum_volley_b.png")
const QUIET_SNAP := preload("res://assets/garden_guard/active_skill_fx/quiet_snap_b.png")
const REPAIR_MEND := preload("res://assets/garden_guard/active_skill_fx/repair_mend_b.png")

const SHEETS := {
	"cart_charge_b": CART_CHARGE,
	"cart_impact_b": CART_IMPACT,
	"soup_heal_b": SOUP_HEAL,
	"rake_gale_b": RAKE_GALE,
	"straw_drop_b": STRAW_DROP,
	"straw_scarecrow_b": STRAW_SCARECROW,
	"straw_hit_b": STRAW_HIT,
	"drum_aura_b": DRUM_AURA,
	"drum_volley_b": DRUM_VOLLEY,
	"quiet_snap_b": QUIET_SNAP,
	"repair_mend_b": REPAIR_MEND,
}

const TIMES := {
	"whistle_focus": 0.92,
	"radish_aid": 0.94,
	"grass_hedge": 0.88,
	"radish_decoy": 0.82,
	"bean_bomb": 0.94,
	"quiet_whistle": 0.82,
	"store_bolt": 0.92,
	"skill_straw_shot": 0.42,
	"soup_recovery": 0.52,
}

var rear: Node2D
var casts: Array[Dictionary] = []
var straw: Dictionary = {}
var straw_tick := 0
var reduced := false
var large := false
var font: Font
var heart: Texture2D

func setup(below: Node2D) -> void:
	rear = below
	rear.draw.connect(draw_under)

func assets(label_font: Font, icon: Texture2D, large_text: bool) -> void:
	font = label_font
	heart = icon
	large = large_text

func set_straw(value: Dictionary, tick: int) -> void:
	if straw != value or (not value.is_empty() and tick != straw_tick):
		straw = value.duplicate()
		straw_tick = tick
		invalidate()

func clear() -> void:
	casts.clear()
	straw = {}
	invalidate()

func invalidate() -> void:
	queue_redraw()
	if is_instance_valid(rear):
		rear.queue_redraw()

func play_cast(event: Dictionary, point: Vector2, relax: bool) -> void:
	var id: String = event.get("tool", event.kind)
	if not TIMES.has(id):
		return
	reduced = relax
	var legacy: bool = event.kind == "s5_tool" and event.get("skill_revision", 0) == 0
	var entries: Array = event.get("fx_targets", []).duplicate(true)
	if id == "skill_straw_shot":
		entries = [{"from": event.position, "point": event.target}]
	if casts.size() >= 12:
		casts.pop_front()
	casts.append({
		"id": id,
		"point": point,
		"anchor": tpoint(event.get("position", [point.x, point.y])),
		"age": 0.0,
		"seconds": float(TIMES[id]),
		"targets": entries,
		"path": event.get("skill_path", PackedVector2Array()),
		"legacy": legacy,
		"amount": int(event.get("repair_amount", event.get("heal_amount", 0))),
		"boss_interrupt": bool(event.get("boss_interrupt", false)),
	})
	invalidate()

func advance(seconds: float, relax: bool) -> void:
	var changed := reduced != relax
	reduced = relax
	if not casts.is_empty():
		for spell in casts:
			spell.age = float(spell.age) + seconds
		casts.assign(casts.filter(func(e): return float(e.age) < float(e.seconds)))
		changed = true
	if changed:
		invalidate()

func tpoint(u: Array) -> Vector2:
	return Vector2(float(u[0]), float(u[1]))

func safe(at: Vector2, margin := 14.0) -> Vector2:
	return Vector2(clampf(at.x, margin, 960.0 - margin), clampf(at.y, margin, 540.0 - margin))

func fade(age: float, starts: float, ends: float) -> float:
	if age < 0.0 or age >= ends:
		return 0.0
	return 1.0 - smoothstep(starts, ends, age)

func swell(age: float, duration := 0.21) -> float:
	if reduced:
		return 1.0
	var f := clampf(age / duration, 0.0, 1.0)
	return lerpf(0.58, 1.06, 1.0 - pow(1.0 - f, 3.0)) - 0.10 * smoothstep(0.47, 1.0, f)

func dir(from: Vector2, to: Vector2) -> Vector2:
	var axis := (to - from).normalized()
	return Vector2.RIGHT if axis.is_zero_approx() else axis

func _draw_256_sheet(layer: CanvasItem, sheet: Texture2D, cols: int, frame: int, at: Vector2, size: Vector2, angle: float, a: float, flip_y := 1.0) -> void:
	if a < 0.01 or frame < 0:
		return
	var src := Rect2((frame % cols) * 256, floori(float(frame) / float(cols)) * 256, 256, 256)
	layer.draw_set_transform(at, angle, Vector2(1.0, flip_y))
	layer.draw_texture_rect_region(sheet, Rect2(-size * 0.5, size), src, Color(1, 1, 1, minf(a, 1.0)), false, true)
	layer.draw_set_transform(Vector2.ZERO)

func _draw_cel_star_fg(layer: CanvasItem, at: Vector2, rx: float, ry: float, a: float, fill: Color, ink: Color) -> void:
	if a < 0.03 or rx < 2.0:
		return
	var pts := PackedVector2Array([
		at + Vector2(0, -ry),
		at + Vector2(rx * 0.28, -ry * 0.28),
		at + Vector2(rx, 0),
		at + Vector2(rx * 0.28, ry * 0.28),
		at + Vector2(0, ry),
		at + Vector2(-rx * 0.28, ry * 0.28),
		at + Vector2(-rx, 0),
		at + Vector2(-rx * 0.28, -ry * 0.28),
	])
	layer.draw_colored_polygon(pts, Color(fill, a))
	var ring := pts.duplicate()
	ring.append(pts[0])
	layer.draw_polyline(ring, Color(ink, a * 0.9), 1.4, true)

func _draw_cel_leaf_fg(layer: CanvasItem, at: Vector2, length: float, angle: float, a: float, golden: bool) -> void:
	if a < 0.03 or length < 3.0:
		return
	var hw := length * 0.24
	var pts := PackedVector2Array([
		Vector2(-length * 0.52, 0.0),
		Vector2(-length * 0.10, -hw),
		Vector2(length * 0.52, -hw * 0.18),
		Vector2(length * 0.04, hw * 0.86),
	])
	var ink := Color("5e2d16" if golden else "245235", a * 0.92)
	var fill := Color("f4b03c" if golden else "72c96c", a)
	var rib := Color("fff8cf" if golden else "ecffbf", a * 0.92)
	layer.draw_set_transform(at, angle, Vector2.ONE)
	layer.draw_colored_polygon(pts, fill)
	var outline := pts.duplicate()
	outline.append(pts[0])
	layer.draw_polyline(outline, ink, 1.5, true)
	layer.draw_line(Vector2(-length * 0.34, 0.0), Vector2(length * 0.34, -hw * 0.1), rib, 1.2, true)
	layer.draw_set_transform(Vector2.ZERO)

# ============================================================================
# Polyline utilities & shared Bean Cart impact schedule
# ============================================================================
static func _polyline_length(path: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total

static func _sample_polyline(path: PackedVector2Array, frac: float) -> Dictionary:
	if path.is_empty():
		return {"pos": Vector2.ZERO, "dir": Vector2.RIGHT}
	if path.size() == 1:
		return {"pos": path[0], "dir": Vector2.RIGHT}
	var total := _polyline_length(path)
	if total <= 0.01:
		return {"pos": path[0], "dir": Vector2.RIGHT}
	var want := clampf(frac, 0.0, 1.0) * total
	var acc := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var seg := a.distance_to(b)
		if acc + seg >= want or i == path.size() - 1:
			var t := clampf((want - acc) / maxf(0.001, seg), 0.0, 1.0)
			var seg_dir := (b - a).normalized()
			if seg_dir.is_zero_approx():
				seg_dir = Vector2.RIGHT
			return {"pos": a.lerp(b, t), "dir": seg_dir}
		acc += seg
	return {"pos": path[path.size() - 1], "dir": Vector2.RIGHT}

static func _sub_polyline(path: PackedVector2Array, f0: float, f1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if path.size() < 2 or f1 <= f0 + 0.002:
		return out
	var total := _polyline_length(path)
	if total <= 0.01:
		return out
	var d0 := clampf(f0, 0.0, 1.0) * total
	var d1 := clampf(f1, 0.0, 1.0) * total
	out.append(_sample_polyline(path, f0).pos)
	var acc := 0.0
	for i in range(1, path.size()):
		var seg := path[i - 1].distance_to(path[i])
		acc += seg
		if acc > d0 + 1.0 and acc < d1 - 1.0:
			out.append(path[i])
	out.append(_sample_polyline(path, f1).pos)
	return out

static func _project_on_polyline(path: PackedVector2Array, pt: Vector2) -> Dictionary:
	if path.size() < 2:
		return {"frac": 0.25, "dir": Vector2.RIGHT}
	var total := _polyline_length(path)
	if total <= 0.01:
		return {"frac": 0.25, "dir": Vector2.RIGHT}
	var best_d2 := INF
	var best_frac := 0.25
	var best_dir := Vector2.RIGHT
	var acc := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var seg := a.distance_to(b)
		var snap := Geometry2D.get_closest_point_to_segment(pt, a, b)
		var d2 := snap.distance_squared_to(pt)
		if d2 < best_d2:
			best_d2 = d2
			best_frac = clampf((acc + a.distance_to(snap)) / total, 0.0, 1.0)
			var sd := (b - a).normalized()
			best_dir = Vector2.RIGHT if sd.is_zero_approx() else sd
		acc += seg
	return {"frac": best_frac, "dir": best_dir}

static func cart_hit_schedule(path: PackedVector2Array, targets: Array) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var prev_time := -0.05
	var hit_rank := 0
	for i in targets.size():
		var ent: Dictionary = targets[i]
		if int(ent.get("hp_change", 0)) >= 0:
			continue
		var pt := Vector2(float(ent.point[0]), float(ent.point[1]))
		var proj := _project_on_polyline(path, pt)
		var raw_t := 0.045 + float(proj.frac) * 0.34
		var hit_t := maxf(raw_t, prev_time + 0.062)
		prev_time = hit_t
		var scale_v: float = [1.0, 0.81, 0.65][mini(hit_rank, 2)]
		hits.append({
			"rank": hit_rank,
			"id": int(ent.get("id", -1)),
			"point": pt,
			"dir": Vector2(proj.dir),
			"time": hit_t,
			"scale": scale_v,
		})
		hit_rank += 1
	return hits

# ============================================================================
# 1. WHISTLE_FOCUS (顺垄豆车)
# ============================================================================
func _draw_cart_under(e: Dictionary, age: float) -> void:
	var path: PackedVector2Array = e.path
	if path.size() < 2:
		return
	var head_u := 0.72 if reduced else clampf((age - 0.02) / 0.38, 0.0, 1.0)
	var tail_u := 0.0 if reduced else clampf((age - 0.24) / 0.48, 0.0, 0.96)
	var track_a := fade(age, 0.34, 0.78)
	if track_a > 0.02 and head_u > tail_u + 0.02:
		var seg := _sub_polyline(path, tail_u, head_u)
		if seg.size() >= 2:
			rear.draw_polyline(seg, Color("7d3619", track_a * 0.42), 20.0, true)
			rear.draw_polyline(seg, Color("f28b30", track_a * 0.68), 11.5, true)
			rear.draw_polyline(seg, Color("fff3b8", track_a * 0.90), 4.2, true)
			for side: float in [-1.0, 1.0]:
				var off_pts := PackedVector2Array()
				for k in seg.size():
					var p0 := seg[maxi(0, k - 1)]
					var p1 := seg[mini(seg.size() - 1, k + 1)]
					var n := (p1 - p0).normalized().orthogonal()
					off_pts.append(seg[k] + n * side * 7.5)
				rear.draw_polyline(off_pts, Color("5c2714", track_a * 0.55), 2.4, true)
	var launch_a := fade(age, 0.06, 0.26)
	if launch_a > 0.02:
		var start_s := _sample_polyline(path, 0.02)
		var lpos: Vector2 = start_s.pos
		var ldir: Vector2 = start_s.dir
		var lperp := ldir.orthogonal()
		for side: float in [-1.0, 1.0]:
			var flare_end := lpos - ldir * (24.0 + 18.0 * (1.0 - launch_a)) + lperp * side * 18.0
			rear.draw_line(lpos, flare_end, Color("e86d24", launch_a * 0.85), 5.0, true)
			rear.draw_line(lpos, flare_end, Color("fff7cc", launch_a), 2.2, true)
	var hits := cart_hit_schedule(path, e.targets)
	for h in hits:
		var local: float = 0.09 if reduced else age - float(h.time)
		if local < 0.0 or local > 0.46:
			continue
		var ha := fade(local, 0.10, 0.44)
		var hu := 0.55 if reduced else clampf(local / 0.34, 0.0, 1.0)
		var rx := lerpf(12.0, 44.0 * float(h.scale), ease(hu, 0.42))
		rear.draw_set_transform(Vector2(h.point) + Vector2(0, 4), 0.0, Vector2(1.0, 0.42))
		rear.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 24, Color("8c3818", ha * 0.72), 3.6, true)
		rear.draw_arc(Vector2.ZERO, rx * 0.78, 0.0, TAU, 20, Color("ffe58f", ha * 0.88), 2.2, true)
		rear.draw_set_transform(Vector2.ZERO)

func _draw_cart_over(e: Dictionary, age: float) -> void:
	var path: PackedVector2Array = e.path
	if path.size() >= 2:
		var head_u := 0.52 if reduced else clampf((age - 0.015) / 0.40, 0.0, 1.0)
		var cart_a := fade(age, 0.38, 0.54)
		if cart_a > 0.02:
			var sample := _sample_polyline(path, head_u)
			var cpos: Vector2 = sample.pos + Vector2(0, -14)
			var cdir: Vector2 = sample.dir
			var frame := 4 if reduced else int(floori(age * 36.0)) % 16
			var flip_y := -1.0 if cdir.x < 0.0 else 1.0
			var size := Vector2(174, 132) * (0.84 + 0.24 * minf(1.0, age / 0.06))
			_draw_256_sheet(self, CART_CHARGE, 4, frame, cpos, size, cdir.angle(), cart_a, flip_y)
		if not reduced and age >= 0.36 and age < 0.64:
			var end_s := _sample_polyline(path, 1.0)
			var bu := clampf((age - 0.36) / 0.28, 0.0, 1.0)
			var ba := 1.0 - bu
			var epos: Vector2 = end_s.pos + Vector2(0, -12)
			var edir: Vector2 = end_s.dir
			for k in 5:
				var ang := edir.angle() + (float(k) - 2.0) * 0.42
				var sp := epos + Vector2.from_angle(ang) * (10.0 + bu * 36.0)
				_draw_cel_star_fg(self, sp, 7.5 * ba, 7.5 * ba, ba, Color("fff3b8"), Color("7a3216"))
	var hits := cart_hit_schedule(path, e.targets)
	for h in hits:
		var local: float = 0.08 if reduced else age - float(h.time)
		if local < 0.0 or local >= 0.64:
			continue
		var hpos: Vector2 = Vector2(h.point) + Vector2(0, -16)
		var hdir: Vector2 = h.dir
		var hscale: float = float(h.scale)
		var frame := 2 if reduced else mini(15, floori(local * 26.0))
		var flip_y := -1.0 if hdir.x < 0.0 else 1.0
		if not reduced and local < 0.085:
			var fu := 1.0 - local / 0.085
			for k in 6:
				var sp := (float(k) / 5.0) * 2.0 - 1.0
				var rdir := hdir.rotated(sp * 0.95)
				var p0 := hpos + rdir * (16.0 * hscale)
				var p1 := hpos + rdir * (68.0 * hscale * (0.65 + 0.35 * fu))
				draw_line(p0, p1, Color("6b2912", fu * 0.78), 4.0 * hscale, true)
				draw_line(p0, p1, Color("fffbe0", fu), 2.0 * hscale, true)
		_draw_256_sheet(self, CART_IMPACT, 4, frame, hpos + hdir * (8.0 * hscale), Vector2(218, 218) * hscale, hdir.angle(), fade(local, 0.36, 0.62), flip_y)

# ============================================================================
# 2. RADISH_AID (萝卜汤) & compact follow-up ticks
# ============================================================================
func _draw_soup_under(p: Vector2, age: float) -> void:
	var pool_a := fade(age, 0.32, 0.78)
	if pool_a <= 0.02:
		return
	var u := 0.55 if reduced else ease(clampf(age / 0.42, 0.0, 1.0), 0.42)
	var rx := lerpf(16.0, 44.0, u)
	rear.draw_set_transform(p + Vector2(0, 3), 0.0, Vector2(1.0, 0.36))
	rear.draw_circle(Vector2.ZERO, rx * 0.88, Color("86e38f", pool_a * 0.34), true, -1, true)
	rear.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 28, Color("2e7d50", pool_a * 0.62), 2.8, true)
	rear.draw_arc(Vector2.ZERO, rx * 0.76, 0.0, TAU, 24, Color("fff9cf", pool_a * 0.85), 2.0, true)
	rear.draw_set_transform(Vector2.ZERO)

func _draw_soup_over(e: Dictionary, p: Vector2, age: float) -> void:
	var frame := 7 if reduced else mini(19, floori(age * 24.0))
	_draw_256_sheet(self, SOUP_HEAL, 5, frame, p + Vector2(0, -48), Vector2(214, 214), 0.0, fade(age, 0.66, 0.90), 1.0)
	if not e.targets.is_empty():
		var amount := int(e.targets[0].get("hp_change", 0))
		if amount > 0:
			draw_heal_amount(p, amount, age, true)

func _draw_soup_recovery_tick(p: Vector2, amount: int, age: float) -> void:
	var a := fade(age, 0.24, 0.50)
	if a > 0.02:
		var u := 0.50 if reduced else clampf(age / 0.48, 0.0, 1.0)
		var offsets: Array[Vector2] = [Vector2(-24, -22), Vector2(26, -30), Vector2(-14, -44)]
		for i in offsets.size():
			var bpos := safe(p + offsets[i] + Vector2(sin(u * 5.0 + i * 2.1) * 4.0, -u * (20.0 + i * 5.0)), 14.0)
			var r := (4.8 - i * 0.7) * (1.0 - u * 0.28)
			draw_circle(bpos, r + 1.1, Color("296b45", a * 0.75), true, -1, true)
			draw_circle(bpos, r, Color("9ef09a", a * 0.92), true, -1, true)
			draw_circle(bpos + Vector2(-1.2, -1.2), r * 0.42, Color("fffef0", a), true, -1, true)
		var star_pos := safe(p + Vector2(22, -46 - u * 16.0), 14.0)
		_draw_cel_star_fg(self, star_pos, 6.2 * a, 7.6 * a, a, Color("fff7c2"), Color("995c1e"))
	draw_heal_amount(p, amount, age, false)

# ============================================================================
# 3. GRASS_HEDGE (扫叶大耙 — approved B-tier hurricane!)
# ============================================================================
func _rake_groups(targets: Array) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for ent in targets:
		var from := tpoint(ent.get("from", ent.point))
		var to := tpoint(ent.point)
		var delta := to - from
		if delta.length_squared() < 2.0:
			continue
		var axis := delta.normalized()
		var matched := false
		for g in groups:
			if Vector2(g.axis).dot(axis) > 0.72:
				g.count = int(g.count) + 1
				g.axis = (Vector2(g.axis) + axis).normalized()
				g.from_sum = Vector2(g.from_sum) + from
				g.to_sum = Vector2(g.to_sum) + to
				g.max_dist = maxf(float(g.max_dist), delta.length())
				matched = true
				break
		if not matched:
			groups.append({"axis": axis, "from_sum": from, "to_sum": to, "count": 1, "max_dist": delta.length()})
	for g in groups:
		var c := float(g.count)
		var f_mid: Vector2 = Vector2(g.from_sum) / c
		var t_mid: Vector2 = Vector2(g.to_sum) / c
		g.origin = f_mid
		g.dest = t_mid
		g.anchor = f_mid.lerp(t_mid, 0.78)
	return groups

func _draw_rake_under(e: Dictionary, age: float) -> void:
	var groups := _rake_groups(e.targets)
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		var axis: Vector2 = g.axis
		var scale := 1.0 if gi == 0 else 0.72
		var wash_a := fade(age, 0.14, 0.62) * 0.42
		if wash_a > 0.02:
			var prog := 0.55 if reduced else ease(clampf(age / 0.34, 0.0, 1.0), 0.38)
			var wash_at: Vector2 = Vector2(g.origin).lerp(Vector2(g.dest), prog) + Vector2(0, 6)
			rear.draw_set_transform(wash_at, axis.angle(), Vector2(1.0, 0.55))
			rear.draw_circle(Vector2.ZERO, 78.0 * scale * (0.65 + 0.45 * prog), Color("88d67e", wash_a * 0.55), true, -1, true)
			rear.draw_arc(Vector2.ZERO, 84.0 * scale * (0.58 + 0.52 * prog), -1.15, 1.15, 20, Color("fffbe0", wash_a * 1.15), 3.6, true)
			rear.draw_set_transform(Vector2.ZERO)
	for ent in e.targets:
		var from := tpoint(ent.get("from", ent.point))
		var to := tpoint(ent.point)
		var delta := to - from
		var dist := delta.length()
		if dist < 2.0:
			continue
		var axis := delta / dist
		var perp := axis.orthogonal()
		var rail_a := fade(age, 0.16, 0.62)
		if rail_a > 0.02:
			var lead_u := 0.92 if reduced else clampf(ease(clampf(age / 0.20, 0.0, 1.0), 0.35), 0.0, 1.0)
			var tail_u := 0.08 if reduced else clampf(smoothstep(0.10, 0.50, age), 0.0, 0.92)
			var p_start := from.lerp(to, tail_u) + Vector2(0, 2)
			var p_end := from.lerp(to, lead_u) + Vector2(0, 2)
			if p_end.distance_squared_to(p_start) > 4.0:
				var w_outer := 18.0 * (0.55 + 0.45 * rail_a)
				var w_inner := 7.5 * (0.55 + 0.45 * rail_a)
				rear.draw_line(p_start, p_end, Color("3c8f58", rail_a * 0.44), w_outer, true)
				rear.draw_line(p_start, p_end, Color("b8ec92", rail_a * 0.72), w_inner * 1.45, true)
				rear.draw_line(p_start, p_end, Color("fffce2", rail_a * 0.92), w_inner * 0.58, true)
				for side: float in [-1.0, 1.0]:
					var off: Vector2 = perp * side * 11.0
					rear.draw_line(p_start + off * 0.8, p_end + off, Color("fff7cf" if side > 0.0 else "69bf70", rail_a * 0.68), 2.1, true)
		var brake_age := 0.10 if reduced else age - 0.14
		var brake_a := fade(brake_age, 0.08, 0.42)
		if brake_a > 0.02 and brake_age >= 0.0:
			var bu := 0.55 if reduced else clampf(brake_age / 0.28, 0.0, 1.0)
			var is_short := dist < 64.0
			var rx := lerpf(10.0, 30.0 * (1.12 if is_short else 1.0), ease(bu, 0.45))
			rear.draw_set_transform(to + Vector2(0, 4), 0.0, Vector2(1.0, 0.38))
			rear.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 24, Color("38704b", brake_a * 0.62), 3.4 if is_short else 2.4, true)
			rear.draw_arc(Vector2.ZERO, rx * 0.84, -1.8, 1.8, 18, Color("fff8d6", brake_a * 0.88), 2.2, true)
			rear.draw_set_transform(Vector2.ZERO)
		if not reduced and age >= 0.04 and age < 0.30:
			for k in 3:
				var frac := clampf(0.18 + k * 0.26, 0.0, 0.82)
				var echo_at := from.lerp(to, frac) + Vector2(0, -14)
				var ea := fade(age - k * 0.025, 0.06, 0.24) * 0.58
				if ea > 0.02:
					rear.draw_set_transform(echo_at, axis.angle(), Vector2(1.0, 0.85))
					rear.draw_arc(Vector2.ZERO, 15.0 + k * 3.0, -1.05, 1.05, 14, Color("fff7cc" if k == 0 else "7cd67b", ea), 3.0 - k * 0.6, true)
					rear.draw_set_transform(Vector2.ZERO)

func _draw_rake_over(e: Dictionary, age: float) -> void:
	var groups := _rake_groups(e.targets)
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		var axis: Vector2 = g.axis
		var perp := axis.orthogonal()
		var scale := 1.0 if gi == 0 else 0.70
		var anchor: Vector2 = Vector2(g.anchor) + Vector2(0, -14)
		var carry := 0.0 if reduced else ease(clampf(age / 0.46, 0.0, 1.0), 0.42) * 54.0 * scale
		var draw_at := anchor - axis * 8.0 * scale + axis * carry
		var sheet_size := Vector2(328, 246) * scale
		if not reduced and age >= 0.035 and age < 0.125:
			var fu := 1.0 - clampf((age - 0.035) / 0.09, 0.0, 1.0)
			for k in 9:
				var spread := (float(k) / 8.0) * 2.0 - 1.0
				var ray_dir := axis.rotated(spread * 0.78)
				var r0 := 22.0 + float(k % 3) * 14.0
				var r1 := r0 + (104.0 if k % 2 == 0 else 68.0) * (0.55 + 0.45 * fu)
				var origin_pt := Vector2(g.origin) + Vector2(0, -16) + axis * 12.0
				draw_line(origin_pt + ray_dir * r0, origin_pt + ray_dir * r1, Color("295439", fu * 0.72), 4.6 if k % 2 == 0 else 2.8, true)
				draw_line(origin_pt + ray_dir * r0, origin_pt + ray_dir * r1, Color("fffbe0", fu * 0.96), 2.3 if k % 2 == 0 else 1.4, true)
		var frame := 6 if reduced else mini(19, floori(age * 24.0))
		var flip_y := -1.0 if cos(axis.angle()) < 0.0 else 1.0
		_draw_256_sheet(self, RAKE_GALE, 5, frame, draw_at, sheet_size, axis.angle(), (0.90 if reduced else 1.0) * fade(age, 0.64, 0.86), flip_y)
		var leaf_count := 13 if gi == 0 else 5
		for l in leaf_count:
			var seed_v := float(l * 37 + gi * 91)
			var delay := fmod(seed_v * 0.0017, 0.12)
			var lu := 0.48 if reduced else clampf((age - delay) / 0.64, 0.0, 1.0)
			if lu <= 0.01 or lu >= 0.99:
				continue
			var l_alpha := minf(1.0, lu * 6.0) * (1.0 - smoothstep(0.62, 1.0, lu))
			var lane_off := ((float(l) / maxf(1.0, float(leaf_count - 1))) * 2.0 - 1.0) * 92.0 * scale
			if absf(lane_off) < 16.0:
				lane_off = (18.0 if l % 2 == 0 else -18.0) * scale
			var travel := (ease(lu, 0.36) * 0.68 + lu * 0.32) * 158.0 * scale
			var pos := Vector2(g.origin) + Vector2(0, -16) + axis * (travel - 18.0) + perp * (lane_off + sin(lu * 9.0 + seed_v) * 10.0)
			var leaf_len := lerpf(11.0, 19.0, fmod(seed_v * 0.13, 1.0)) * (0.75 + 0.35 * sin(lu * PI))
			var leaf_ang := axis.angle() + (seed_v * 0.21) + (0.0 if reduced else lu * (6.2 if l % 2 == 0 else -5.4))
			_draw_cel_leaf_fg(self, pos, leaf_len, leaf_ang, l_alpha * 0.95, l % 2 == 1)
		if not reduced and age >= 0.06 and age < 0.48:
			var wu := clampf((age - 0.06) / 0.42, 0.0, 1.0)
			var wa := sin(wu * PI) * 0.88
			for s: float in [-1.0, 1.0]:
				var flank: Vector2 = perp * s * lerpf(42.0, 86.0, wu) * scale
				var p_tail: Vector2 = Vector2(g.origin) + Vector2(0, -14) + flank + axis * lerpf(-10.0, 74.0, wu) * scale
				var p_head: Vector2 = p_tail + axis * lerpf(68.0, 32.0, wu) * scale
				draw_line(p_tail, p_head, Color("489c5e", wa * 0.72), 4.2, true)
				draw_line(p_tail + axis * 8.0, p_head, Color("fffbe0", wa), 2.0, true)

# ============================================================================
# 4. RADISH_DECOY (弹弓稻草人 — quiet planted figurine + drop burst + real shots only!)
# ============================================================================
func _draw_scarecrow_stand(layer: CanvasItem) -> void:
	if straw.is_empty():
		return
	var foot := Vector2(float(straw.x), float(straw.y))
	var drop_y := 0.0
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	var flip_x := 1.0
	if not reduced:
		for c in casts:
			var cage: float = float(c.age)
			if c.id == "radish_decoy" and Vector2(c.anchor).distance_squared_to(foot) < 9.0:
				# Snappy cartoon sky-drop slam -> big rubbery squash -> elastic stand-tall!
				if cage < 0.06:
					var du := cage / 0.06
					drop_y = lerpf(58.0, 0.0, du * du)
					sx = lerpf(0.74, 0.84, du)
					sy = lerpf(1.36, 1.22, du)
				elif cage < 0.28:
					var su := (cage - 0.06) / 0.22
					var sq := sin(su * PI) * (1.0 - su * 0.4)
					if su < 0.45:
						sx = 1.0 + 0.34 * sin(su / 0.45 * PI)
						sy = 1.0 - 0.32 * sin(su / 0.45 * PI)
					else:
						var rebound := sin((su - 0.45) / 0.55 * PI)
						sx = 1.0 - 0.14 * rebound
						sy = 1.0 + 0.16 * rebound
					rot = 0.08 * sq
			elif c.id == "skill_straw_shot" and not c.targets.is_empty():
				var src := tpoint(c.targets[0].from)
				var dst := tpoint(c.targets[0].point)
				if src.distance_squared_to(foot) < 9.0 and cage < 0.24:
					flip_x = -1.0 if dst.x < foot.x else 1.0
					# Pull-back & snappy slingshot recoil strictly when firing!
					if cage < 0.05:
						var pu := cage / 0.05
						rot = -flip_x * 0.22 * pu
						sx = 1.0 + 0.10 * pu
						sy = 1.0 - 0.08 * pu
					else:
						var ru := (cage - 0.05) / 0.19
						var snap := sin(ru * PI) * (1.0 - ru * 0.5)
						rot = flip_x * 0.26 * snap
						sx = 1.0 - 0.10 * snap
						sy = 1.0 + 0.14 * snap
	# Ground contact shadow (quiet, never glows when idle!)
	var shadow_scale := clampf(1.0 - drop_y / 90.0, 0.55, 1.0)
	layer.draw_set_transform(foot + Vector2(0, 2), 0.0, Vector2(shadow_scale, 0.32 * shadow_scale))
	layer.draw_circle(Vector2.ZERO, 19.0, Color("564334", 0.30 * shadow_scale), true, -1, true)
	layer.draw_circle(Vector2.ZERO, 11.0, Color("564334", 0.22 * shadow_scale), true, -1, true)
	layer.draw_set_transform(Vector2.ZERO)
	# Draw cute hand-drawn mini scarecrow figurine anchored cleanly at foot (y=117/128 of texture)
	var fig_size := Vector2(62.0, 62.0)
	layer.draw_set_transform(foot - Vector2(0, drop_y), rot, Vector2(flip_x * sx, sy))
	layer.draw_texture_rect(STRAW_SCARECROW, Rect2(-fig_size.x * 0.5, -fig_size.y * 0.91, fig_size.x, fig_size.y), false, Color.WHITE)
	layer.draw_set_transform(Vector2.ZERO)

func _draw_straw_drop_under(p: Vector2, age: float) -> void:
	var a := fade(age, 0.16, 0.58)
	if a <= 0.02 or age < 0.04:
		return
	var u := 0.55 if reduced else ease(clampf((age - 0.04) / 0.34, 0.0, 1.0), 0.42)
	rear.draw_set_transform(p + Vector2(0, 2), 0.0, Vector2(1.0, 0.36))
	rear.draw_arc(Vector2.ZERO, lerpf(16.0, 48.0, u), 0.0, TAU, 26, Color("996436", a * 0.65), 3.0, true)
	rear.draw_set_transform(Vector2.ZERO)

func _draw_straw_drop_over(p: Vector2, age: float) -> void:
	var frame := 5 if reduced else mini(17, floori(age * 24.0))
	_draw_256_sheet(self, STRAW_DROP, 6, frame, p + Vector2(0, -34), Vector2(198, 198), 0.0, fade(age, 0.54, 0.80), 1.0)

func _draw_straw_shot(e: Dictionary, age: float) -> void:
	if e.targets.is_empty():
		return
	var ent: Dictionary = e.targets[0]
	var from := tpoint(ent.from) + Vector2(0, -28)
	var to := tpoint(ent.point) + Vector2(0, -14)
	var fly_dur := 0.115
	# Brief slingshot muzzle snap right at launch (0..0.09s)
	if not reduced and age < 0.09:
		var mu := 1.0 - age / 0.09
		_draw_cel_star_fg(self, from, 12.0 * mu, 12.0 * mu, mu, Color("fffbe0"), Color("99481d"))
	# Crisp golden bean pebble + parabolic fiery ribbon strictly during flight!
	var u := 0.72 if reduced else clampf(age / fly_dur, 0.0, 1.0)
	if age < fly_dur + 0.06:
		var tail_u := 0.15 if reduced else clampf((age - 0.045) / fly_dur, 0.0, 0.96)
		var arc_h := minf(26.0, from.distance_to(to) * 0.16)
		var mid := from.lerp(to, 0.5) - Vector2(0, arc_h)
		if u > tail_u + 0.02:
			var pts := PackedVector2Array()
			for s in 11:
				var f := lerpf(tail_u, u, float(s) / 10.0)
				pts.append(from.lerp(mid, f).lerp(mid.lerp(to, f), f))
			var ta := fade(age, fly_dur, fly_dur + 0.06)
			draw_polyline(pts, Color("8f3e19", ta * 0.80), 6.8, true)
			draw_polyline(pts, Color("ffbe42", ta * 0.95), 4.0, true)
			draw_polyline(pts, Color("fffce0", ta), 1.8, true)
		if u < 0.995:
			var head := from.lerp(mid, u).lerp(mid.lerp(to, u), u)
			draw_circle(head, 5.6, Color("6b2d14"), true, -1, true)
			draw_circle(head, 4.0, Color("ffd45c"), true, -1, true)
			draw_circle(head + Vector2(-1.2, -1.2), 1.7, Color("fffef0"), true, -1, true)
	# Crisp slingshot pebble impact burst on real arrival!
	var hit_age := 0.05 if reduced else (age - fly_dur)
	if hit_age >= 0.0 and hit_age < 0.32:
		var hf := 2 if reduced else mini(13, floori(hit_age * 42.0))
		_draw_256_sheet(self, STRAW_HIT, 7, hf, to, Vector2(128, 128), 0.0, fade(hit_age, 0.18, 0.31), 1.0)

# ============================================================================
# 5. BEAN_BOMB (开工鼓)
# ============================================================================
func _draw_drum_under(e: Dictionary, p: Vector2, age: float) -> void:
	for b in 2:
		var local := 0.08 if reduced else age - float(b) * 0.15
		if local < 0.0 or local > 0.30:
			continue
		var bu := 0.50 if reduced else clampf(local / 0.28, 0.0, 1.0)
		var ba := fade(local, 0.08, 0.28) * (0.78 if b == 0 else 0.92)
		var rx := lerpf(12.0, 46.0 + b * 8.0, ease(bu, 0.38))
		rear.draw_set_transform(p + Vector2(0, 3), 0.0, Vector2(1.0, 0.44))
		rear.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 28, Color("a82424", ba * 0.68), 4.2, true)
		rear.draw_arc(Vector2.ZERO, rx * 0.84, 0.0, TAU, 24, Color("ffe27a", ba * 0.92), 2.4, true)
		rear.draw_set_transform(Vector2.ZERO)
	for i in e.targets.size():
		var g: Dictionary = e.targets[i]
		var src := tpoint(g.from)
		var local := 0.12 if reduced else age - float(i) * 0.028
		if local < 0.0 or local > 0.68:
			continue
		var ga := fade(local, 0.32, 0.66)
		var gu := 0.55 if reduced else ease(clampf(local / 0.38, 0.0, 1.0), 0.42)
		rear.draw_set_transform(src + Vector2(0, 3), 0.0, Vector2(1.0, 0.36))
		rear.draw_circle(Vector2.ZERO, lerpf(16.0, 38.0, gu), Color("f57c3b", ga * 0.26), true, -1, true)
		rear.draw_arc(Vector2.ZERO, lerpf(18.0, 42.0, gu), 0.0, TAU, 24, Color("fff1a8", ga * 0.82), 2.4, true)
		rear.draw_set_transform(Vector2.ZERO)

func _draw_drum_over(e: Dictionary, age: float) -> void:
	for i in e.targets.size():
		var g: Dictionary = e.targets[i]
		var src := tpoint(g.from)
		var dst := tpoint(g.point)
		var local := 0.14 if reduced else age - float(i) * 0.028
		if local < 0.0:
			continue
		if local < 0.86:
			var frame := 6 if reduced else mini(19, floori(local * 24.0))
			_draw_256_sheet(self, DRUM_AURA, 5, frame, src + Vector2(0, -52), Vector2(204, 204), 0.0, fade(local, 0.60, 0.85), 1.0)
		if dst.distance_to(src) > 6.0:
			var start_p := src + Vector2(0, -26)
			var end_p := dst + Vector2(0, -18)
			var mid_p := start_p.lerp(end_p, 0.5) + Vector2(0, -minf(34.0, start_p.distance_to(end_p) * 0.20))
			var fly_t := local - 0.055
			var fly_dur := 0.135
			if fly_t >= 0.0 and fly_t < fly_dur + 0.12:
				var head_u := 0.78 if reduced else clampf(fly_t / fly_dur, 0.0, 1.0)
				var tail_u := 0.10 if reduced else clampf((fly_t - 0.045) / fly_dur, 0.0, 0.96)
				if head_u > tail_u + 0.02:
					var pts := PackedVector2Array()
					for s in 13:
						var u := lerpf(tail_u, head_u, float(s) / 12.0)
						pts.append(start_p.lerp(mid_p, u).lerp(mid_p.lerp(end_p, u), u))
					var va := fade(fly_t, fly_dur, fly_dur + 0.11)
					draw_polyline(pts, Color("8f2420", va * 0.82), 9.5, true)
					draw_polyline(pts, Color("ffad33", va * 0.95), 5.6, true)
					draw_polyline(pts, Color("fffce0", va), 2.4, true)
					if head_u < 0.99:
						_draw_cel_star_fg(self, pts[pts.size() - 1], 11.0 * va, 11.0 * va, va, Color("fffbe0"), Color("992920"))
			var hit_local := 0.06 if reduced else (local - (0.055 + fly_dur))
			if hit_local >= 0.0 and hit_local < 0.56:
				var hf := 2 if reduced else mini(15, floori(hit_local * 28.0))
				_draw_256_sheet(self, DRUM_VOLLEY, 4, hf, end_p, Vector2(162, 162), 0.0, fade(hit_local, 0.34, 0.55), 1.0)

# ============================================================================
# 6. QUIET_WHISTLE (收声哨 — cool indigo-silver sonic scissor-snap, ZERO damage look!)
# ============================================================================
func _draw_quiet_under(e: Dictionary, age: float) -> void:
	# Strictly on truly silenced / interrupted enemies: inward-clamping indigo sonic ring!
	for ent in e.targets:
		var at := tpoint(ent.point)
		var a := fade(age, 0.18, 0.52)
		if a <= 0.02:
			continue
		var u := 0.55 if reduced else clampf(age / 0.16, 0.0, 1.0)
		var rx := lerpf(58.0, 24.0, ease(u, 0.35))
		rear.draw_set_transform(at + Vector2(0, 2), 0.0, Vector2(1.0, 0.38))
		rear.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 26, Color("4c3278", a * 0.72), 3.4, true)
		rear.draw_arc(Vector2.ZERO, rx * 0.78, 0.0, TAU, 22, Color("e6ddff", a * 0.85), 1.9, true)
		rear.draw_set_transform(Vector2.ZERO)

func _draw_quiet_over(e: Dictionary, age: float) -> void:
	var is_boss := bool(e.get("boss_interrupt", false))
	var scale := 1.30 if is_boss else 1.0
	for ent in e.targets:
		var at := tpoint(ent.point)
		var center := safe(at + Vector2(0, -34.0 * scale), 26.0)
		var frame := 5 if reduced else mini(17, floori(age * 24.0))
		_draw_256_sheet(self, QUIET_SNAP, 6, frame, center, Vector2(188, 188) * scale, 0.0, fade(age, 0.54, 0.80), 1.0)
		# Brief 2-frame crisp indigo-silver horizontal clamp spikes on the exact snap beat (~0.08s)!
		if not reduced and age >= 0.075 and age < 0.16:
			var fu := 1.0 - (age - 0.075) / 0.085
			for side: float in [-1.0, 1.0]:
				var p0 := center + Vector2(side * 16.0 * scale, 0.0)
				var p1 := center + Vector2(side * 72.0 * scale * (0.65 + 0.35 * fu), -side * 14.0)
				draw_line(p0, p1, Color("3b2561", fu * 0.82), 4.2, true)
				draw_line(p0, p1, Color("f5f4ff", fu), 2.0, true)
		# Crisp slashed-note "SILENCED!" emblem floating above-left (keeps face & HP bar 100% clear!)
		var badge_age := 0.12 if reduced else age - 0.09
		var ba := fade(badge_age, 0.34, 0.68) * smoothstep(0.0, 0.07, badge_age)
		if ba > 0.03:
			var lift := 0.0 if reduced else minf(10.0, badge_age * 26.0)
			var bp := safe(at + Vector2(-28.0 if at.x > 64.0 else 28.0, -56.0 - lift), 18.0)
			var r := 12.0 * (1.0 if reduced else swell(badge_age, 0.14))
			draw_circle(bp, r + 1.5, Color("291b42", ba * 0.90), true, -1, true)
			draw_circle(bp, r, Color("efeaff", ba * 0.94), true, -1, true)
			# Little eighth-note silhouette inside badge
			draw_circle(bp + Vector2(-2.5, 3.0), 3.0, Color("5a3b8c", ba), true, -1, true)
			draw_line(bp + Vector2(0.0, 2.5), bp + Vector2(0.0, -5.0), Color("5a3b8c", ba), 2.0, true)
			draw_line(bp + Vector2(0.0, -5.0), bp + Vector2(4.5, -3.2), Color("5a3b8c", ba), 2.0, true)
			# Bold diagonal indigo mute slash across the note!
			draw_line(bp + Vector2(-8.5, 8.0), bp + Vector2(8.5, -8.0), Color("291b42", ba), 4.0, true)
			draw_line(bp + Vector2(-8.5, 8.0), bp + Vector2(8.5, -8.0), Color("c9a8ff", ba), 2.0, true)

# ============================================================================
# 7. STORE_BOLT (应急修补 — compact, warm, unmistakable +1 & HP bar gleam!)
# ============================================================================
func _draw_repair_under(e: Dictionary, age: float) -> void:
	# Strictly around the ONE repaired granary/basket/cart base (never touches sibling basket!)
	var a := fade(age, 0.28, 0.72)
	if a <= 0.02:
		return
	var base := Vector2(e.point.x, e.anchor.y + 8.0)
	var u := 0.55 if reduced else ease(clampf(age / 0.36, 0.0, 1.0), 0.42)
	var rx := lerpf(22.0, 44.0, u)
	rear.draw_set_transform(base, 0.0, Vector2(1.0, 0.36))
	rear.draw_circle(Vector2.ZERO, rx * 0.85, Color("99e37d", a * 0.30), true, -1, true)
	rear.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 24, Color("3c7d48", a * 0.65), 2.6, true)
	rear.draw_set_transform(Vector2.ZERO)

func _draw_repair_over(e: Dictionary, age: float) -> void:
	# Compact warm timber-gold clamp + clink sparkles + green sprout ring strictly on selected objective
	var frame := 5 if reduced else mini(17, floori(age * 24.0))
	var obj_center := Vector2(e.point.x, e.anchor.y - 14.0)
	_draw_256_sheet(self, REPAIR_MEND, 6, frame, obj_center, Vector2(150, 150), 0.0, fade(age, 0.56, 0.84), 1.0)
	# Crisp gleaming highlight outline around the objective's durability bar (e.point sits 34px above plate)
	var bar_a := fade(age, 0.14, 0.54)
	if bar_a > 0.03:
		var bar_center := Vector2(e.point.x, e.point.y + 34.0)
		var bar_rect := Rect2(bar_center - Vector2(56, 15), Vector2(112, 30))
		var hl := StyleBoxFlat.new()
		hl.bg_color = Color("d8ff9e", bar_a * 0.28)
		hl.border_color = Color("fff6a8", bar_a * 0.95)
		hl.set_border_width_all(2)
		hl.set_corner_radius_all(8)
		draw_style_box(hl, bar_rect)
	draw_repair(e, fade(age, 0.62, 0.92))

# ============================================================================
# Master draw dispatchers
# ============================================================================
func draw_under() -> void:
	if not is_instance_valid(rear):
		return
	_draw_scarecrow_stand(rear)
	for e in casts:
		if e.legacy:
			continue
		var age: float = float(e.age)
		var p: Vector2 = e.point
		match String(e.id):
			"whistle_focus": _draw_cart_under(e, age)
			"radish_aid": _draw_soup_under(p, age)
			"grass_hedge": _draw_rake_under(e, age)
			"radish_decoy": _draw_straw_drop_under(e.anchor, age)
			"bean_bomb": _draw_drum_under(e, p, age)
			"quiet_whistle": _draw_quiet_under(e, age)
			"store_bolt": _draw_repair_under(e, age)

func _draw() -> void:
	for e in casts:
		var p: Vector2 = e.point
		var age: float = float(e.age)
		if e.legacy:
			if e.id == "radish_aid" and not e.targets.is_empty():
				draw_heal_amount(p, int(e.targets[0].get("hp_change", 0)), age, true)
			else:
				for entry in e.targets:
					var at := tpoint(entry.point)
					var a := fade(age, 0.12, 0.42)
					_draw_cel_star_fg(self, at + Vector2(0, -18), 16.0 * a, 16.0 * a, a, Color("fff3b8"), Color("7a3216"))
			continue
		match String(e.id):
			"whistle_focus": _draw_cart_over(e, age)
			"radish_aid": _draw_soup_over(e, p, age)
			"soup_recovery": _draw_soup_recovery_tick(p, int(e.amount), age)
			"grass_hedge": _draw_rake_over(e, age)
			"radish_decoy": _draw_straw_drop_over(e.anchor, age)
			"skill_straw_shot": _draw_straw_shot(e, age)
			"bean_bomb": _draw_drum_over(e, age)
			"quiet_whistle": _draw_quiet_over(e, age)
			"store_bolt": _draw_repair_over(e, age)

func draw_heal_amount(at: Vector2, amount: int, age: float, major := false) -> void:
	if font == null or amount <= 0:
		return
	var begin: float = 0.0 if reduced else age
	var side_x: float = 34.0 if at.x < 884.0 else -34.0
	var lift: float = minf(16.0 if major else 9.0, begin * (32.0 if major else 22.0))
	var p := safe(at + Vector2(side_x if major else (24.0 if at.x < 903.0 else -24.0), (-62.0 if major else -54.0) - lift), 20.0)
	var fs: int = (24 if large else 21) if major else (16 if large else 14)
	var copy: String = "+%d" % amount
	var a := fade(age, 0.48 if major else 0.26, 0.88 if major else 0.50)
	var pop: float = 1.0 if (reduced or not major) else swell(age, 0.18)
	var tw := font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if major and a > 0.05:
		_draw_cel_star_fg(self, p + Vector2(tw * 0.56 + 7.0, -fs * 0.38), 8.0 * pop, 9.5 * pop, a, Color("fff8c4"), Color("995a1e"))
	draw_set_transform(p, 0.0, Vector2(pop, pop))
	draw_string_outline(font, Vector2(-tw * 0.5, 0.0), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5 if major else 3, Color("214d33" if major else "fff3c4", a))
	draw_string(font, Vector2(-tw * 0.5, 0.0), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("e9ffad" if major else "386944", a))
	draw_set_transform(Vector2.ZERO)

func draw_repair(e: Dictionary, a: float) -> void:
	if font == null or int(e.amount) < 1 or a < 0.02:
		return
	var at: Vector2 = e.point
	if not reduced:
		at.y -= 8.0 * ease(clampf(float(e.age) / 0.62, 0.0, 1.0), 0.45)
	var fs := 20 if large else 18
	var copy := "+%d 耐久" % int(e.amount)
	var size := Vector2(32.0 + ceilf(font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x), 29.0 if large else 26.0)
	at.x = clampf(at.x, size.x * 0.5 + 6.0, 954.0 - size.x * 0.5)
	at.y = clampf(at.y, size.y * 0.5 + 8.0, 532.0 - size.y * 0.5)
	var pop := 1.0 if reduced else swell(float(e.age), 0.18)
	draw_set_transform(at, 0.0, Vector2(pop, pop))
	var p := -size * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f6fbe2", a)
	style.border_color = Color("477d3f", a)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	draw_style_box(style, Rect2(p, size))
	if heart != null:
		draw_texture_rect(heart, Rect2(p + Vector2(8.0, (size.y - 14.0) * 0.5), Vector2(14, 14)), false, Color(1, 1, 1, a))
	draw_string(font, p + Vector2(26.0, (size.y - fs) * 0.5 + fs - 2.0), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("25592f", a))
	draw_set_transform(Vector2.ZERO)
	if a > 0.12:
		_draw_cel_star_fg(self, at + Vector2(size.x * 0.5 + 5.0, -size.y * 0.35), 6.5 * a, 7.5 * a, a, Color("fff8c4"), Color("995a1e"))
