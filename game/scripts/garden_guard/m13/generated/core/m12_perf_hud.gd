extends "res://scripts/garden_guard/m13/generated/core/m10_enemy_hud.gd"
## Generated M13 runtime projection; source of truth: tests/m12_perf_hud.gd
## Source layout/rendering/styles remain inherited. Only nonnegative overlap
## accumulation short-circuits when the candidate provably cannot win.
var perf_reference:=false

func _placement(origin:Vector2, dims:Vector2, offsets:Array[Vector2], occupied:Array[Rect2], previous:Vector2)->Dictionary:
	if perf_reference:return super._placement(origin,dims,offsets,occupied,previous)
	var best:=_rect(origin,dims)
	var best_overlap:=INF
	var best_score:=INF
	var picked:=Vector2.ZERO
	for delta:Vector2 in offsets:
		var score:=delta.length_squared()+.30*delta.distance_squared_to(previous)
		# Every remaining area is >= 0. The source retains the first in a tie.
		if best_overlap==0.0 and score>=best_score:continue
		var candidate:=_rect(origin+delta,dims)
		var padded:=candidate.grow(1)
		var area:=0.0
		var eliminated:=false
		for zone:Rect2 in occupied:
			if padded.intersects(zone):
				area+=padded.intersection(zone).get_area()
				if area>=best_overlap and score>=best_score:
					eliminated=true
					break
		if eliminated:continue
		if area<best_overlap or (is_equal_approx(area,best_overlap) and score<best_score):
			best=candidate;best_overlap=area;best_score=score;picked=delta
		if delta==Vector2.ZERO and area==0.0:break
	return {"rect":best,"offset":picked,"free":is_zero_approx(best_overlap)}
