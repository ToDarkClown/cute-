extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_waves.gd
## P batch owns its encounter composition; no access to the current formation.
## Allocate locked rows first. New rows are plain legal members of this same
## mission. Existing identities, payloads and anchor ticks stay intact.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const LOW={"G105":[9,11,8,8],"G010":[2,4,2,9],"G051":[14,15,11,20,16],"G124":[8,10,13,14],"G015":[5,6,4,7],"G134":[10,14,12,9,16,18]}

static func locked(r:Dictionary)->bool:
	return r.get("boss",false) or r.get("elite",false) or r.has("counterraid_group") or r.has("ambush_progress") or r.get("cart_hunter",false)

static func apportion(weights:Array,total:int)->Array:
	var sum:=0
	for n in weights:sum+=int(n)
	var q:Array=[];var remainder:Array=[]
	var left:=total
	for n in weights:
		var v:=floori(float(total*int(n))/float(sum))
		q.append(v);remainder.append(total*int(n)%sum if int(n)>0 else -1);left-=v
	for i in left:
		var slot:=remainder.find(remainder.max());q[slot]+=1;remainder[slot]=-1
	return q

static func _thicken(rows:Array,target:int,plain:Array)->void:
	var n:=0
	while rows.size()<target:
		var slot:=0;var gap:=-1
		for i in range(rows.size()-1):
			var d:int=int(rows[i+1].at_tick)-int(rows[i].at_tick)
			if d>gap:gap=d;slot=i
		var a:Dictionary=rows[slot]
		rows.insert(slot+1,{"at_tick":int(a.at_tick)+floori(float(maxi(0,gap))/2.0),"lane":a.lane,"enemy":plain[n%plain.size()],"m32_added":true})
		n+=1

static func _assign(rows:Array,q:Array,sample:String,wi:int)->String:
	var remain:=q.duplicate()
	for r:Dictionary in rows:
		var mapped_basket:bool=sample=="P10" and not r.has("r2_source") and not r.get("m32_added",false)
		if not locked(r) and not mapped_basket:continue
		var lane:int=int(r.lane)%q.size()
		if r.has("counterraid_group"):lane=0 if r.counterraid_group=="north" else 1
		if sample=="P11" and (r.has("ambush_progress") or r.get("cart_hunter",false)):lane=0
		if int(remain[lane])<=0:return "锁定行超出入口配额："+str([sample,wi+1,r,lane,q])
		remain[lane]-=1;r.lane=lane
	var visible_index:=0
	for r:Dictionary in rows:
		if locked(r) or (sample=="P10" and not r.has("r2_source") and not r.get("m32_added",false)):continue
		var lane:=-1
		var pref:=int(r.lane)%q.size()
		# Preserve an authored physical inlet (including dual basket parity)
		# where the new preferred distribution still has space.
		if sample in ["P04","P06","P10","P11"] and int(remain[pref])>0:lane=pref
		elif sample=="P09":
			# Start the long road first; once in play the short inlet receives
			# its own announced group. W3+ thus attacks in two different depths.
			for k in remain.size():
				if int(remain[k])>0:lane=k;break
		else:
			# Interleave simultaneous entrances, but alternate the lead side in
			# the middle of the light winter stage.
			var offset:=wi%q.size() if sample=="P07" and wi in [1,2] else 0
			for k in remain.size():
				var j:=(k+visible_index+offset)%remain.size()
				if int(remain[j])>0:lane=j;break
		if lane<0:lane=remain.find(remain.max())
		if lane<0 or int(remain[lane])<=0:return "无法分配普通行"
		r.lane=lane;remain[lane]-=1;visible_index+=1
	return "" if int(remain.max())==0 else "剩余未分配入口："+str(remain)

static func _late_ranged(stage:Dictionary,wi:int,rows:Array,raw_types:Dictionary,templates:Dictionary)->void:
	if wi<stage.waves.size()-2 or rows.any(func(s):return s.get("boss",false)):return
	for kind:String in ["shell_thrower","chestnut_slinger"]:
		if not raw_types.has(kind) or rows.any(func(s):return s.enemy==kind):continue
		var template:Dictionary=templates[kind]
		if kind=="shell_thrower" and not Balance.valid_throw_spawn(stage,wi+1,template):continue
		# Only exchange one of the added bodies, never replace a shipped row.
		for j in range(rows.size()-1,0,-1):
			var r:Dictionary=rows[j]
			if not r.get("m32_added",false) or r.get("m32_ranged",false):continue
			var candidate:=template.duplicate(true)
			candidate.merge({"lane":r.lane,"at_tick":r.at_tick,"m32_added":true,"m32_ranged":true},true)
			rows[j]=candidate;break

static func apply(stage:Dictionary,sample:String,band:String,spec:Dictionary,current_rules:bool=false)->Dictionary:
	var out:={"error":"","audit":[]}
	if stage.waves.size()!=spec.N.size() or band not in ["L","N","H"]:
		out.error="底本与配额波数不符："+sample;return out
	var plain:Array=[];var legal:Dictionary={};var ranged:Dictionary={}
	for w:Dictionary in stage.waves:
		for r:Dictionary in w.spawns:
			legal[r.enemy]=true
			if r.enemy in ["shell_thrower","chestnut_slinger"] and not ranged.has(r.enemy):
				var temp:={"enemy":r.enemy}
				for k in ["throw_damage","throw_armor"]:
					if r.has(k):temp[k]=r[k]
				ranged[r.enemy]=temp
	for e in ["slime","armadillo","shell_slime"]:
		if legal.has(e):plain.append(e)
	if plain.is_empty():out.error="本图无合法普通补行";return out
	for wi in stage.waves.size():
		var w:Dictionary=stage.waves[wi]
		var rows:Array=w.spawns
		if rows.is_empty():out.error="空波";return out
		var base:=rows.size()
		var fixed:=rows.filter(locked).size()
		var goal:=int(spec.N[wi])
		if band=="L":goal=int(LOW[stage.id][wi]) if LOW.has(stage.id) else base
		elif band=="H":goal+=floori(float(goal-fixed)*.2)
		if goal<=0:out.error="怪量目标须为正";return out
		if current_rules:goal=maxi(base,goal)
		if goal<base:out.error="不允许删减底本出场行："+str([sample,wi+1,goal,base]);return out
		_thicken(rows,goal,plain)
		if band!="L":_late_ranged(stage,wi,rows,legal,ranged)
		var q:=apportion(spec.quota[wi],goal)
		out.error=_assign(rows,q,sample,wi)
		if out.error!="":return out
		var prev:=-1;var elite:=0;var potential:=goal;var count:Dictionary={}
		for r:Dictionary in rows:
			count[r.enemy]=int(count.get(r.enemy,0))+1
			if r.enemy=="sprout_slime":potential+=2
			if r.get("elite",false):elite+=1
			if int(r.at_tick)<prev or int(r.at_tick)>3600 or int(r.lane)<0 or int(r.lane)>=q.size() or not legal.has(r.enemy):
				out.error="非法出场行："+str([sample,wi+1,r]);return out
			if (r.enemy=="shell_thrower" or r.has("throw_damage") or r.has("throw_armor")) and not Balance.valid_throw_spawn(stage,wi+1,r):
				out.error="投手属性无效："+str([sample,wi+1,r]);return out
			prev=r.at_tick
		if int(rows[0].at_tick)!=0 or (not current_rules and (goal>80 or potential>56)) or elite>1:
			out.error="波次超出安全边界："+str([sample,wi+1,goal,elite,potential]);return out
		w.erase("resolved_threat");w.erase("pressure_focus")
		out.audit.append({"wave":wi+1,"source":base,"planned":goal,"locked":fixed,"quota":q,"potential":potential,"enemies":count})
	return out
