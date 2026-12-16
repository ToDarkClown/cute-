extends RefCounted
## Finds off-road rooms in board space. Grid is a conservative shortlist;
## actual asset footprints still go through the main planner's exact checks.
const STEP := 16
const COLS := 60
const ROWS := 34
const BOARD := Rect2(3,3,954,534)
const MARGINS := {"pads":31.0,"roads":33.0,"facilities":36.0,"entries":52.0,"goals":66.0,"wetlands":34.0}
const SNOW_NOTES := "res://data/s7_vistas/snow_rooms.json"
static var _notes: Dictionary = {}

static func notes(level_id: String) -> Dictionary:
	if _notes.is_empty() and FileAccess.file_exists(SNOW_NOTES):
		var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(SNOW_NOTES))
		if loaded is Dictionary:
			_notes = loaded
	return _notes.get(level_id,{})

static func _mark(mask: PackedByteArray, bounds: Rect2, center := Vector2.ZERO, radius := 0.0) -> void:
	var first := Vector2i((bounds.position / STEP).floor()).clamp(Vector2i.ZERO,Vector2i(COLS-1,ROWS-1))
	var last := Vector2i((bounds.end / STEP).ceil()).clamp(Vector2i.ONE,Vector2i(COLS,ROWS))
	for y in range(first.y,last.y):
		for x in range(first.x,last.x):
			if radius > 0.0:
				var low := Vector2(x*STEP,y*STEP)
				if center.distance_squared_to(center.clamp(low,low+Vector2.ONE*STEP)) >= radius*radius:
					continue
			mask[y*COLS+x] = 1

static func rooms(board: Dictionary, blocked: Array[Rect2]) -> Array[Rect2]:
	var mask := PackedByteArray()
	mask.resize(COLS*ROWS)
	for r in blocked:
		_mark(mask,r)
	for key in MARGINS:
		var radius := float(MARGINS[key])
		for raw in board.get(key,[]):
			var pt: Vector2 = raw if raw is Vector2 else Vector2(raw[0],raw[1])
			_mark(mask,Rect2(pt-Vector2.ONE*radius,Vector2.ONE*radius*2),pt,radius)
	var h := PackedInt32Array()
	h.resize(COLS+1)
	var options: Dictionary = {}
	for y in ROWS:
		for x in COLS:
			h[x] = h[x] + 1 if mask[y*COLS+x] == 0 else 0
		var stack: Array[int] = []
		for x in COLS+1:
			while not stack.is_empty() and h[stack.back()] > h[x]:
				var height := h[stack.pop_back()]
				var left: int = 0 if stack.is_empty() else int(stack.back()) + 1
				var width := x-left
				if width < 6 or height < 4:
					continue
				var r := Rect2(left*STEP,(y-height+1)*STEP,width*STEP,height*STEP).intersection(BOARD)
				if r.size.x >= 89.0 and r.size.y >= 60.0:
					options[r] = sqrt(r.get_area()) * (.72 + .0025*minf(minf(r.size.x,r.size.y),112.0))
			stack.append(x)
	var ranked: Array = options.keys()
	ranked.sort_custom(func(a: Rect2,b: Rect2) -> bool: return options[a] > options[b])
	var selected: Array[Rect2] = []
	for r: Rect2 in ranked:
		var redundant := false
		for prior in selected:
			if r.intersection(prior).get_area() > r.get_area()*.49:
				redundant = true
				break
		if not redundant:
			selected.append(r)
		if selected.size() == 9:
			break
	return selected
