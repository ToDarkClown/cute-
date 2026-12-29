extends "res://scripts/garden_guard/m14/generated/session.gd"
## Exact spatial lookup used by the opt-in controlled native comparison. All
## game state is still evaluated by the original model, not a replay snapshot.
var m15_geometry_enabled:=false
var m15_geometry_receipt:=false
var m15_center_hits:=0
var m15_center_misses:=0
var m15_pad_reads:=0
var m15_length_reads:=0
var _m15_scoped:=false
var _m15_route:Dictionary={}
var _m15_points:Array[Dictionary]=[]

func tick()->void:
	if not m15_geometry_enabled or not m13_perf_on or state.battle.get("phase","")!="battle" or not is_s5() or not state.battle.has("route"):
		super.tick();return
	map_data()
	_m15_route=state.battle.route
	_m13_lane.bind(self)
	for i in logical_lanes.size():_m15_points.append({})
	_m15_scoped=true
	super.tick()
	_m15_scoped=false;_m15_route={};_m15_points.clear()

func centerline(e:Dictionary)->Vector2:
	if not _m15_scoped or not is_same(_m15_route,state.battle.get("route")):return super.centerline(e)
	var lane:=int(e.lane)
	var d:=float(e.distance)
	if lane<0 or lane>=_m15_points.size() or not is_finite(d):return super.centerline(e)
	# Do not key on unit id alone: skills, gate transfer and knockback can
	# mutate position during a single tick. No quantization or side offset.
	var within:Dictionary=_m15_points[lane]
	if within.has(d):
		if m15_geometry_receipt:m15_center_hits+=1
		return within[d]
	if m15_geometry_receipt:m15_center_misses+=1
	var p:=_m13_lane.center(lane,d)
	if p==Vector2.INF:p=super.centerline(e)
	within[d]=p
	return p

func pad_position(pad:int)->Vector2:
	if not _m15_scoped or not is_same(_m15_route,state.battle.get("route")):return super.pad_position(pad)
	if m15_geometry_receipt:m15_pad_reads+=1
	return logical_pads[pad]

func path_length(lane:int)->float:
	if not _m15_scoped or not is_same(_m15_route,state.battle.get("route")):return super.path_length(lane)
	if m15_geometry_receipt:m15_length_reads+=1
	return lane_lengths[lane]
