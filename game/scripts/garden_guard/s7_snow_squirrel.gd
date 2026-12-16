extends Node2D
## Half-speed snowbank hop. Routing and shared shelter reservations live in Snowbank.
const HOP_SECONDS := 0.366
const BASE_SIZE := Vector2(21,16)
const COLORS := [Color.WHITE, Color("e9f2ff"), Color("fff2d8"), Color("e1e7f3"), Color("fff5ee")]

var here := -1
var previous := -1
var destination := -1
var long_trip := false
var last_trip_was_long := false
var rest := 0.0
var elapsed := 0.0
var duration := 0.0
var landings := 0
var sprite: Sprite2D
var feet := Vector2.ZERO
var loft := 0.0
var rng := RandomNumberGenerator.new()
var tracks: Array[Vector3] = []
var _hops := 0
var _size := BASE_SIZE
var _start := Vector2.ZERO
var _end := Vector2.ZERO

func setup(texture: Texture2D, index: int, seed_value: int, shelter: int) -> void:
	here = shelter
	rest = 0.85 + index * 2.3
	rng.seed = seed_value
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.offset.y = -texture.get_height() * 0.47
	sprite.self_modulate = COLORS[index]
	_size *= float([1.0,0.90,0.94,0.84,0.88][index])
	add_child(sprite)
	sprite.hide()

static func ground_point(start: Vector2, end: Vector2, t: float) -> Vector2:
	return start.lerp(end,t) + Vector2(0.0,sin(t * PI) * (7.5 if end.x > start.x else 4.0))

func launch(dest: int, start: Vector2, end: Vector2) -> void:
	destination = dest
	_start = start
	_end = end
	_hops = hops_for(start.distance_to(end))
	duration = HOP_SECONDS * _hops
	elapsed = 0.0
	sprite.flip_h = end.x < start.x

static func hops_for(distance: float) -> int:
	return clampi(roundi(distance / 41.0),2,7)

func cancel() -> void:
	if destination >= 0 or not tracks.is_empty():
		destination = -1
		tracks.clear()
		sprite.hide()
		rest = maxf(rest,1.2)
		queue_redraw()

## Returns the newly occupied shelter once, after it has occluded the squirrel.
func advance(tick: float) -> int:
	rest = maxf(rest - tick,0.0)
	if destination < 0 and tracks.is_empty():
		return -1
	for i in range(tracks.size()-1,-1,-1):
		tracks[i].z -= tick
		if tracks[i].z <= 0.0:
			tracks.remove_at(i)
	queue_redraw()
	if destination < 0:
		return -1
	var last := floori(elapsed / duration * _hops)
	elapsed += tick
	var t := minf(elapsed / duration,1.0)
	if floori(t * _hops) != last and t < 1.0:
		var mark := ground_point(_start,_end,float(last+1)/_hops)
		tracks.append(Vector3(mark.x,mark.y,0.67))
	var phase := fposmod(t * _hops,1.0)
	var arc := 4.0 * phase * (1.0-phase)
	feet = ground_point(_start,_end,t)
	loft = arc * (8.0+sin(t*PI)*3.0)
	sprite.position = feet - Vector2(0,loft)
	sprite.rotation = (-0.15 * sin(TAU*phase)) * (-1.0 if sprite.flip_h else 1.0)
	sprite.scale = _size / sprite.texture.get_size() * Vector2(1.06+0.07*arc,0.85+0.18*arc)
	sprite.visible = t < 1.0
	if t < 1.0:
		return -1
	previous = here
	here = destination
	destination = -1
	last_trip_was_long = long_trip
	landings += 1
	rest = rng.randf_range(1.6,2.7)
	return here

func _draw() -> void:
	for mark in tracks:
		for side in [-1,1]:
			var at := Vector2(mark.x + side*1.4,mark.y+side*1.65)
			draw_circle(at+Vector2(0,0.8),1.7,Color(1,1,1,mark.z*0.87),true,-1.0,true)
			draw_circle(at,1.5,Color(0.45,0.42,0.58,mark.z*0.57),true,-1.0,true)
	if sprite != null and sprite.visible:
		draw_set_transform(feet,0,Vector2(1,0.29))
		draw_circle(Vector2.ZERO,8.6-loft*0.22,Color(0.32,0.29,0.42,0.21-loft*0.01),true,-1.0,true)
	draw_set_transform(Vector2.ZERO)
