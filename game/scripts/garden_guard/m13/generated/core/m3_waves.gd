extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3_waves.gd
## M3 isolated authored queue adapter. Input is an already-cloned, R2-populated level.
## No access to run state, formation size, wallet or saves: threats cannot follow army size.
const TARGETS := {
	"S0":[[10,14,12,9,16,18],[12,16,16,11,22,26],[14,20,20,14,28,32]],
	"S1":[[9,11,8,8],[10,14,11,13],[12,18,14,18]],
	"S3":[[10,14,12,9,16,18],[10,15,14,10,20,24],[12,18,18,12,24,28]]}
const CENTRAL := [[6,0,4,0],[5,6,0,4],[0,5,5,4],[5,0,0,5],[6,4,5,5],[6,6,6,6]]
const BANDS := ["L","N","H"]
const MIXES := ["base","shell","chestnut","mixed"]
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")

static func family(sample:String)->String:
	return "S3" if sample.to_upper() in ["S3","S3I"] else ("S0" if sample=="S2" else sample)

static func targets(sample:String,band:String)->Array:
	if not TARGETS.has(family(sample)) or band not in BANDS:return []
	return TARGETS[family(sample)][BANDS.find(band)].duplicate()

static func apply(level:Dictionary,sample:String,band:String="L",mix:String="base",pattern:String="standard")->void:
	var goals:=targets(sample,band)
	if goals.size()!=level.waves.size() or mix not in MIXES:return
	var shell:Dictionary={}
	for w:Dictionary in level.waves:
		for row:Dictionary in w.spawns:
			if row.enemy=="shell_thrower" and not row.get("elite",false) and shell.is_empty():
				shell={"enemy":row.enemy,"throw_damage":row.throw_damage}
				if row.has("throw_armor"):shell.throw_armor=row.throw_armor
	for i in goals.size():
		var wave:Dictionary=level.waves[i]
		var rows:Array=wave.spawns
		var changed:bool=rows.size()<goals[i]
		# Preserve existing time/ID/elite rows and the last spawn tick. Pad the longer gaps
		# within the original horizon, not beyond it. Sort by explicit source order on ties.
		if changed:_thicken(rows,goals[i],i)
		if family(sample)=="S3" or (sample=="S2" and pattern in ["alternate","simultaneous"]):
			_redistribute(rows,sample,i,pattern,band);changed=true
			wave.erase("pressure_focus")
		if mix!="base" and band=="N" and i>0 and i!=3 and i>=goals.size()-2:
			if mix in ["shell","mixed"]:_replace(level,rows,i,shell)
			if mix in ["chestnut","mixed"]:_replace(level,rows,i,{"enemy":"chestnut_slinger"})
			changed=true
		# S1 has four waves; its last is the finish, not the G134 W4 respite.
		if sample=="S1" and i==3 and mix!="base" and band=="N":
			if mix in ["shell","mixed"]:_replace(level,rows,i,shell)
			if mix in ["chestnut","mixed"]:_replace(level,rows,i,{"enemy":"chestnut_slinger"})
			changed=true
		if changed:wave.erase("resolved_threat")

static func _thicken(rows:Array,target:int,wave:int)->void:
	var n:=0
	while rows.size()<target:
		var best:=0
		var gap:=-1
		for j in range(rows.size()-1):
			var distance:int=rows[j+1].at_tick-rows[j].at_tick
			if distance>gap:best=j;gap=distance
		var left:Dictionary=rows[best]
		var e:={"at_tick":int(left.at_tick)+maxi(0,floori(gap*.5)),"lane":int(left.lane),
			"enemy":"armadillo" if (n+wave)%4==2 else "slime","m3_added":true}
		rows.insert(best+1,e);n+=1

static func _redistribute(rows:Array,sample:String,wi:int,pattern:String,band:String)->void:
	if sample=="S2":
		for j in rows.size():
			rows[j].lane=(wi+j)%2 if pattern=="simultaneous" else (wi+int(j>=ceili(rows.size()*.57)))%2
		return
	var teach:bool=band=="N"
	# Natural central arms lost W5, not from a lack of land: show west alone on W1,
	# let W5/W6 present two announced fronts, rather than four near-simultaneous arrivals.
	# H is the original concurrent pressure control, L stays a strict old-queue lane remap.
	var weights:Array=[10,0,0,0] if teach and wi==0 else CENTRAL[wi]
	var sum:=0
	for x:int in weights:sum+=x
	var quota:=[0,0,0,0]
	var remnants:=[0,0,0,0]
	for lane in 4:
		quota[lane]=floori(float(rows.size()*int(weights[lane]))/sum)
		remnants[lane]=rows.size()*int(weights[lane])%sum
	var assigned:int=quota[0]+quota[1]+quota[2]+quota[3]
	for _n in range(rows.size()-assigned):
		var best:int=remnants.find(remnants.max());quota[best]+=1;remnants[best]=-1
	var lanes:Array[int]=[]
	# First teach one mouth before the next; finale splits into two fronts instead of
	# opening four identical lanes on the same frame. Never move authored timestamps.
	for side in [[0,2],[1,3]]:
		# W2 pressure starts in the east; W3 starts north; W4 alternates west/south.
		var pair:Array=side.duplicate()
		if wi==1:pair=[1,3] if side[0]==0 else [0,2]
		if wi==2:pair=[2,1] if side[0]==0 else [3,0]
		if wi in [0,3] or (teach and wi in [1,4]):
			for lane:int in pair:
				for _x in quota[lane]:lanes.append(lane)
		else:
			while quota[pair[0]]+quota[pair[1]]>0:
				for lane:int in pair:
					if quota[lane]>0:lanes.append(lane);quota[lane]-=1
	for j in rows.size():
		rows[j].lane=lanes[j]
		if teach and wi in [4,5]:
			# One pause BETWEEN the two arriving formations. Move the entire second group,
			# not a lone straggler; actor stats, quotas and the response UI stay unchanged.
			if lanes[j] in [1,3]:rows[j].at_tick+=50 if wi==4 else 44

static func _replace(level:Dictionary,rows:Array,wi:int,unit:Dictionary)->void:
	if unit.is_empty():return
	if unit.enemy=="shell_thrower" and not Balance.valid_throw_spawn(level,wi+1,unit):return
	var selected:=-1
	var best:=-INF
	for i in rows.size():
		var r:Dictionary=rows[i]
		if not r.enemy in ["slime","armadillo","shell_slime"] or r.get("elite",false) or r.has("boss") or r.has("ambush_progress") or r.has("counterraid_group"):continue
		# Do not overwrite the lead actor. Prefer enough time and a different
		# lane from other ranged actors, so their real aim animations are distinguishable.
		if i==0:continue
		var dist:=180.
		for o:Dictionary in rows:
			if o.enemy in ["shell_thrower","chestnut_slinger"]:
				dist=minf(dist,absi(r.at_tick-o.at_tick)+(0. if o.lane==r.lane else 18.))
		var score:float=dist+minf(12.,r.at_tick*.08)+(1. if r.get("m3_added",false) else 0.)
		if score>best:best=score;selected=i
	if selected<0:return
	var old:Dictionary=rows[selected]
	var replacement:=unit.duplicate()
	replacement.merge({"at_tick":old.at_tick,"lane":old.lane,"m3_replaced":old.enemy})
	rows[selected]=replacement

static func lane_counts(rows:Array,lanes:int)->Array:
	var counts:Array=[];counts.resize(lanes);counts.fill(0)
	for s:Dictionary in rows:counts[int(s.lane)]+=1
	return counts
