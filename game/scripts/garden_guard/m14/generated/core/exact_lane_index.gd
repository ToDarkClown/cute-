extends RefCounted
## Exact indexed lookup, not a curve approximation. No unit ID or moving position is cached.
## The original left-to-right subtraction and this one subtraction agree when all
## traversed spans are nonnegative integers: each positive binary64 remainder is
## exactly representable (its magnitude never increases). Decline all other lanes.
var bound:Dictionary={}
var lanes:Array=[]

func bind(m)->void:
	var route:Dictionary=m.state.battle.route
	if is_same(bound,route):return
	m.map_data()
	bound=route;lanes.clear()
	for l in m.logical_lanes.size():
		var p:PackedVector2Array=m.logical_lanes[l]
		var lengths:PackedFloat64Array=m.logical_lengths[l]
		var starts:=PackedInt32Array();var slots:=PackedInt32Array();var sum_:=0
		var ok:bool=lengths.size()+1==p.size() and lengths.size()>0
		for d in lengths:
			if d<=0.0 or d!=floor(d) or d>8192 or sum_+d>32768:ok=false;break
			starts.append(sum_);sum_+=int(d)
		if ok:
			slots.resize(sum_+1)
			for i in lengths.size():
				for j in range(starts[i]+1,starts[i]+int(lengths[i])+1):slots[j]=i
		lanes.append([p,lengths,starts,slots] if ok else [])

func center(lane:int,d:float)->Vector2:
	if lane<0 or lane>=lanes.size() or not is_finite(d):return Vector2.INF
	var row:Array=lanes[lane]
	if row.is_empty():return Vector2.INF
	var points:PackedVector2Array=row[0];var slots:PackedInt32Array=row[3]
	if d>slots.size()-1:return points[-1]
	var j:int=slots[ceili(d)] if d>0 else 0
	var starts:PackedInt32Array=row[2];var spans:PackedFloat64Array=row[1]
	return points[j].lerp(points[j+1],(d-starts[j])/spans[j])
