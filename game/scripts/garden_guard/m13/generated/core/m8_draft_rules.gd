extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_draft_rules.gd
## M8-only rule overlay. Historical ids remain valid for retries and comparison.
## Each row is name, short mark, free direction, individual E1, individual E2.
const COPY := {
	"bigmouth_bump":["反撞护田","撞","受治疗或拦着咬四口，就能撞到后队。","咬三口蓄劲，反撞再推回一截。","反撞推得更远，每波最多推两次。"],
	"bigmouth_cover":["替身护卫","护","拦怪时替附近伙伴接一次果壳。","挡弹先站稳，连烤栗与它的余火也能接。","架势更久，每波最多接两次。"],
	"healer_relay":["接力救护","接","治疗后，叶子再飞给旁边一名伤员。","第二跳恢复首跳的六成半，可飞出医师圈。","还能接第三人，最多两次，按首跳四成治疗。"],
	"healer_leaf":["留一片叶","叶","空闲存叶；队友受伤跌破三成半血时急救。","两次有效主疗也能存叶，危急受击先得4盾。","救援先得6盾，重新存叶后每波可再救一次。"],
	"fog_corridor":["连绵阵雨","雨","飞往怪群，沿这段路洒下更宽的雨带。","雨带向来路多铺一段。","雨落更久，后半场再往来路铺一段。"],
	"fog_runner":["追风雨","追","云追着一只前排来客落雨，优先追疾跑者。","领跑者倒下、被拦或出圈，余雨可追下一只。","雨云接棒时至少还能追雨一秒。"],
	"bell_duet":["双人合奏","奏","集中给两位伙伴打拍子，让他们出手更快。","优先忙碌伙伴，双方实打或实疗后出手更早。","合拍提前七成普通间隔，每波最多两次。"],
	"bell_watch":["守望铃","铃","铃声不再加速，给最多三位伙伴发盾。","两位伙伴接连受伤或本铃盾受击，护铃早一秒。","下一拍更早，最危险者再多得2盾。"],
	"deepseek_rebound":["回场篮板","弹","一球最多推开五只，单只推得近些。","每波首次推回两只，在落点再砸一次。","落点重拍提升至八成半伤害。"],
	"deepseek_pool":["缓冲球印","印","取消后推，留下三秒的减速球印。","球印顺着走出的来客滚动，保留短暂余效。","球印滚得更远，落点至少再留一秒多。"],
	"claude_fold":["火垄","垄","抛出火萝卜，火从落点沿来路铺开。","火垄向来路铺得更长。","第二跳再点燃一段火路，多烧一只。"],
	"claude_trap":["余烬","烬","命中的来客走出火区，仍带走余火。","离火后还能多烧一跳。","余烬结束或目标倒下，火星可传给另一只。"],
	"longneck_pierce":["穿垄叶刃","穿","第四发沿直线再穿一个敌人。","穿得更远，还能再穿第二个。","第二个穿透目标也吃到七成伤害。"],
	"longneck_snipe":["摘掉后援","瞄","第四发优先点正在施法的投手；手动集火优先。","出手时可截断未投的果壳或烤栗，每波一次。","每波可截两次，只打断未出手的投掷。"],
	"mushroom_burst":["拦截爆散","爆","优先炸大嘴拦下的来客；手动集火优先。","每波首个有效拦截点次爆，再炸后队。","后队的次爆变为全额伤害。"],
	"mushroom_mat":["菌毯接力","菌","普攻稍弱，落点留下一块减速菌毯。","菌毯成熟，有怪就炸；空毯不浪费机会。","第一响后再炸新踩进来的，最多五只不同来客。"]
}

static func install(book:Dictionary)->void:
	for id:String in COPY:
		var c:Array=COPY[id]
		book[id].merge({"name":c[0],"mark":c[1],"base":c[2],"up":c[3],"up2":c[4]},true)

static func schedule(total:int,cap:int)->Array:
	if total<=1:return []
	if cap<=1 or total==2:return [1]
	if total==3:return [1,2]
	if total==4 or total==5:return [1,2] if cap==2 else [1,2,3]
	if total==6:return [1,3] if cap==2 else [1,2,4]
	if total==7:return [1,3] if cap==2 else [1,3,5]
	# Future longer trials: explicitly stay before the final boundary.
	return [1,maxi(2,ceili(total*0.40))] if cap==2 else [1,maxi(2,ceili(total*0.32)),mini(total-1,ceili(total*0.65))]

# A preview must not depend on optional reinforcements the player can still cancel.
# Both branches of an automatic gate may share an entrance: only the common,
# pre-fork approach is guaranteed for a lane when its later branch is unresolved.
static func future(m)->Dictionary:
	var b:Dictionary=m.state.battle
	var out:Dictionary={}
	var waves:Array=b.get("balance_level",{}).get("waves",[])
	var removed:String=str(b.get("counterraid_choice",""))
	var schedule_rows:Array=b.get("balance_level",{}).get("sluice_waves",[]) if b.has("sluice_auto") else []
	for i in range(int(b.wave),waves.size()):
		var counts:Dictionary={}
		for row:Dictionary in waves[i].spawns:
			var tag:String=str(row.get("counterraid_group",""))
			if not tag.is_empty() and (removed.is_empty() or removed==tag):continue
			var lane:int=int(row.get("lane",0))
			if i<schedule_rows.size() and not row.get("sluice_committed",false):
				var gate:Dictionary=schedule_rows[i]
				var physical:int=lane%2
				if gate.has("switch_tick") and int(row.get("at_tick",0))<int(gate.switch_tick):
					# Unknown fork-arrival tick depends on slowing and blocks. Any
					# promised opportunity here must reach both possible routes.
					lane=1000+physical
				else:
					lane=physical+2*int(gate.get("then",gate.get("open",0)))
			var key:String=str(row.get("enemy",""))
			if not counts.has(lane):counts[lane]={}
			var bucket:Dictionary=counts[lane]
			bucket[key]=int(bucket.get(key,0))+1
			if not row.get("boss",false) and not row.get("elite",false):bucket["_ordinary"]=1
			bucket["_total"]=int(bucket.get("_total",0))+1
		for lane:int in counts:
			if not out.has(lane):out[lane]={}
			var accum:Dictionary=out[lane]
			for k:String in counts[lane]:
				accum[k]=maxi(int(accum.get(k,0)),int(counts[lane][k]))
	return out

static func lane_reach(m,g:Dictionary,lane:int)->bool:
	if lane>=1000:return lane_reach(m,g,lane-1000) and lane_reach(m,g,lane-1000+2)
	var cache:Dictionary=m.m8_reach_cache
	var radius:float=float(m.guardian_stats(g).radius)
	var key:Vector3i=Vector3i(int(g.pad),roundi(radius),lane)
	if cache.has(key):return cache[key]
	m.map_data()
	var yes:=false
	if lane>=0 and lane<m.logical_lanes.size():
		var p:PackedVector2Array=m.logical_lanes[lane]
		var origin:Vector2=m.pad_position(g.pad)
		for i in range(1,p.size()):
			if Geometry2D.get_closest_point_to_segment(origin,p[i-1],p[i]).distance_squared_to(origin)<=radius*radius:
				yes=true;break
	cache[key]=yes
	return yes

static func allows(m,id:String,prospect:Dictionary)->bool:
	var b:Dictionary=m.state.battle
	var team:Array=b.guardians.filter(func(g):return g.hp>0)
	if not prospect.is_empty():team.append(prospect)
	var actor:String=m.route_info(id).get("actor","")
	var forecast:Dictionary=m.m8_forecast()
	for g:Dictionary in team:
		if g.actor!=actor:continue
		var center:Vector2=m.pad_position(g.pad)
		var radius:float=float(m.guardian_stats(g).radius)
		var friends:Array=team.filter(func(o):return o.id!=g.id and m.pad_position(o.pad).distance_to(center)<=radius)
		if actor=="healer":
			if id=="healer_leaf" and not friends.is_empty():return true
			for a:Dictionary in friends:
				if friends.any(func(o):return o.id!=a.id and m.pad_position(a.pad).distance_to(m.pad_position(o.pad))<=126):return true
			continue
		if actor=="bell":
			var targets:Array=friends.filter(func(o):return o.actor!="bell")
			if id=="bell_watch" and targets.size()>=2:return true
			if id=="bell_duet" and targets.size()>=2:return true
			continue
		for lane:int in forecast:
			if not lane_reach(m,g,lane):continue
			var counts:Dictionary=forecast[lane]
			# A paid third hit now works even on the only target, without a
			# healer, thrower, or ally. Still reject allies with no reachable
			# lane or no actual future enemies. Archived rules remain unchanged.
			if actor=="bigmouth" and id in ["bigmouth_bump","bigmouth_cover"] and bool(Engine.get_meta("garden_guard_player",false)):
				if counts.get("_total",0)>0:return true
				continue
			match id:
				"bigmouth_bump","longneck_pierce","deepseek_rebound","deepseek_pool":
					if counts.get("_total",0)>=2:return true
				"bigmouth_cover":
					if counts.has("shell_thrower") and team.any(func(o):return o.actor!="bigmouth" and m.pad_position(o.pad).distance_to(center)<=176):return true
				"longneck_snipe":
					if counts.has("shell_thrower") or counts.has("chestnut_slinger"):return true
				"fog_runner","fog_corridor":
					if counts.has("_ordinary"):return true
				"mushroom_burst":
					if team.any(func(o):return o.actor=="bigmouth" and lane_reach(m,o,lane) and m.pad_position(o.pad).distance_to(center)<=radius+m.guardian_stats(o).radius):return true
				_:
					if counts.get("_total",0)>0:return true
	return false
