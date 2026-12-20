extends RefCounted
## Approved G152 master gate atlas. The old water film is only retained for comparison fixtures.
const GATE_ATLAS := "res://assets/garden_guard_s7_4/special_pilots/g152_inset_gate.png"
const ROAD_FILM := "res://assets/garden_guard_s7_4/special_pilots/g152_road_film.png"
const GATE_EXTENT := Vector2(64.0,28.5)
const FRAME_EXTENT := Vector2(168.0,76.0)
const GATE_PIVOT_X := 0.46875
const FILM_EXTENT := Vector2(122.0,32.0)
static var gates: Texture2D
static var film: Texture2D
static var _checked := false
static var _film_checked := false

static func ready() -> bool:
	if not _checked:
		_checked = true
		if ResourceLoader.exists(GATE_ATLAS):gates=load(GATE_ATLAS) as Texture2D
	return gates != null

static func paint_gates(canvas: Node2D, fork: Vector2, side: int, warning: bool, age: float) -> void:
	var blend:=smoothstep(0.0,.30,age) if not warning and age>=0.0 and age<.30 else 1.0
	for u in range(2):
		# Across the physical north/south branch; stone curbs hug road shoulders, handwheel sits on meadow verge.
		var anchor:=fork+Vector2(0.0,-26.25 if u==0 else 21.25)
		var bounds:=Rect2(anchor-Vector2(GATE_EXTENT.x*GATE_PIVOT_X,GATE_EXTENT.y*.50),GATE_EXTENT)
		var opened:=blend if u==side else 1.0-blend
		if opened<1.0:
			canvas.draw_texture_rect_region(gates,bounds,Rect2(Vector2.ZERO,FRAME_EXTENT),Color.WHITE)
		if opened>0.0:
			canvas.draw_texture_rect_region(gates,bounds,Rect2(Vector2(FRAME_EXTENT.x,0.0),FRAME_EXTENT),Color(1.0,1.0,1.0,opened))

static func paint_water(canvas: Node2D, at: Vector2) -> void:
	# Archived G152 comparison only. Formal ground water no longer samples this image.
	if not _film_checked:
		_film_checked=true
		if ResourceLoader.exists(ROAD_FILM):film=load(ROAD_FILM) as Texture2D
	if film!=null:canvas.draw_texture_rect(film,Rect2(at-FILM_EXTENT*.5,FILM_EXTENT),false)
