extends "res://scripts/garden_guard/s7_cast_origins.gd"
## Generated M13 runtime projection; source of truth: tests/m45_q_sluice_cast.gd
## Isolated V5 sluice role badge layout. Geometry, order, alpha, animation
## and all native warning draw commands inherited unchanged.
const Prof=preload("res://tests/m32_perf_clock.gd")
var local_search:=OS.get_environment("M45_LEGACY_CAST")!="1"

func _draw()->void:
	var at:=Prof.clock()
	super._draw()
	Prof.count("q_cast_draw",at)

func _safe_tag(head:Vector2,w:float,occupied:Array[Rect2])->Rect2:
	if not trial_fast_layout or not local_search:return super._safe_tag(head,w,occupied)
	var at:=Prof.clock()
	var result:=local_tag(head,w,occupied)
	Prof.count("q_cast_layout",at)
	return result

static func local_tag(head:Vector2,w:float,occupied:Array[Rect2])->Rect2:
	# Every candidate is a rounded 18px-high rectangle in an exact fixed order.
	# Union the extrema of both widths. Clamp then round, exactly as native.
	# Reject only obstacles which no possible candidate could intersect; keep
	# original obstacle ordering (and the exact narrow-phase predicate).
	var wide:=maxf(w,18.0)
	var lo:=Vector2(roundf(clampf(head.x-7.0-wide*.5,FRAME.position.x,FRAME.end.x-wide)),
		roundf(clampf(head.y-57.0,FRAME.position.y,FRAME.end.y-18.0)))
	var right:=roundf(clampf(head.x+7.0-wide*.5,FRAME.position.x,FRAME.end.x-wide))+wide
	var bottom:=roundf(clampf(head.y-21.0,FRAME.position.y,FRAME.end.y-18.0))+18.0
	var bounds:=Rect2(lo,Vector2(right,bottom)-lo).grow(.5)
	var nearby:Array[Rect2]=[]
	for zone:Rect2 in occupied:
		if bounds.intersects(zone):nearby.append(zone)
	return _safe_tag_fast(head,w,nearby)

