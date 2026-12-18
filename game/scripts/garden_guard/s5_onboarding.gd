extends RefCounted
## Observable facts only. No calls to place(), use_tool(), settle() or the disk.
const FIRST := "G001"
const LATER := {
	"longneck":"长颈打得远，看看它能照顾哪条路。",
	"fog":"雾团能减速，让跑得快的多挨几下。",
	"mushroom":"来客挤在一起？蘑菇投手能打到一片。",
	"deepseek":"鸡太美能把来客往回推，给前排喘口气。",
	"claude":"萝卜猫能在路上布下纸封，看看它的射程。",
	"bell":"铃铛团子能帮身边的伙伴打得更快。"
}

# Reload-safe discovery identifiers; regular campaign popups still explain
# permanent talents, specialization and other rewards as they are earned.
const SKILL_LESSONS := {
	"radish_aid":"萝卜汤开了。可以带上它，照顾一位受伤的守卫。",
	"grass_hedge":"扫叶大耙开了。快漏怪时，可以把小怪扫回去。",
	"radish_decoy":"弹弓稻草人开了。它守一路，不占守卫名额。",
	"bean_bomb":"开工鼓开了。给正在交战的守卫加把劲。",
	"quiet_whistle":"收声哨开了。可以打断投手和支援怪施法。",
	"store_bolt":"应急修补开了。仓库、粮筐或菜车受损时能补 1 点。"
}

const KEYS := [
	"new","M04","whistle_focus","radish_aid","harvest","leafy","heal","lanes","thrower","bigmouth",
	"longneck","fog","mushroom","deepseek","claude","bell","growth","arcade","garden.sow","garden.pick","garden.pet",
	"plant","wave.info","talent.entry","levels.entry","route.pick","route.info","speed","heal.start","shift","recall",
	"skill.manual","skill.equip","skill.cast","skill.pass","facility","plot.third","edamame",
	"skill.radish_aid","skill.grass_hedge","skill.radish_decoy","skill.bean_bomb","skill.quiet_whistle","skill.store_bolt",
	"S01","S02","S03","S04","S05","sky.done","skip.main","skip.garden","skip.sky","skip.growth","skip.arcade"
]

static func resume(values: Variant) -> Dictionary:
	# Do not reinterpret or overwrite ambiguous legacy/future arrays.
	var restored := {}
	if not values is Array or values.size()>KEYS.size() or "guide1.new" not in values: return {}
	for id in values:
		if not id is String or not id.begins_with("guide1."): return {}
		var key: String = id.trim_prefix("guide1.")
		if not key in KEYS or restored.has(key): return {}
		restored[key] = true
	return restored

static func valid_list(raw: Variant) -> bool:
	if not raw is Array or raw.size()>64: return false
	var owned := false
	for id in raw:
		if not id is String or id.length()>64: return false
		if id.begins_with("guide1."): owned=true
	# Earlier versions never wrote steps. Leave unknown arrays intact and quiet.
	return not owned or not resume(raw).is_empty()

static func hint(id: String, target: String, copy: String, index := -1, extra := "") -> Dictionary:
	return {"id":id,"target":target,"copy":copy,"index":index,"extra":extra}

# First contact between this actual range circle and a lane, in travel pixels.
static func contact(path: Array, point: Vector2, radius: float) -> float:
	var walked := 0.0
	for i in range(1, path.size()):
		var a := Vector2(path[i-1][0],path[i-1][1])
		var b := Vector2(path[i][0],path[i][1])
		var length := a.distance_to(b)
		if length <= 0.0: continue
		var axis := a.direction_to(b)
		var along := (point-a).dot(axis)
		var half_sq := radius * radius - pow((point-a).cross(axis), 2)
		if half_sq >= 0:
			var half := sqrt(half_sq)
			if along + half >= 0 and along - half <= length:
				return walked + maxf(0, along-half)
		walked += length
	return INF

static func lanes(m: RefCounted) -> Array:
	var result := []
	for spawn in m.wave_queue():
		if spawn.lane not in result: result.append(spawn.lane)
	return result

static func recommend(m: RefCounted, actor: String, incoming: Array) -> Dictionary:
	var best := -1
	var covered := 0
	var earliest := INF
	var error := ""
	var legal := false
	var map: Dictionary = m.map_data()
	for pad in map.pads.size():
		var reason: String = m.placement_error(actor, pad)
		if not reason.is_empty():
			if error.is_empty() or reason != "部署位置已占用": error = reason
			continue
		legal = true
		var radius: float = m.guardian_stats({"actor":actor,"pad":pad}).radius
		var hits := 0
		var at := INF
		for lane in incoming:
			var first := contact(map.paths[lane], m.pad_position(pad), radius)
			if is_finite(first):
				hits += 1
				at = minf(at, first)
		if hits > covered or (hits == covered and at < earliest):
			covered = hits
			earliest = at
			best = pad

	return {"pad":best, "error":"" if legal else error}

static func recommend_healer(m: RefCounted) -> Dictionary:
	var b: Dictionary = m.state.battle
	var allies: Array = b.guardians.filter(func(g): return g.hp > 0 and g.actor != "healer")
	if allies.is_empty(): return {"pad":-1, "bigmouth":false, "error":""}
	var best := -1
	var best_score := [-1, -1, -1, -1]
	var best_dist := INF
	var error := ""
	var legal := false
	for pad in m.map_data().pads.size():
		var reason: String = m.placement_error("healer", pad)
		if not reason.is_empty():
			if error.is_empty() or reason != "部署位置已占用": error = reason
			continue
		legal = true
		var radius: float = m.guardian_stats({"actor":"healer","pad":pad}).radius
		var at: Vector2 = m.pad_position(pad)
		var wounded_bm := 0
		var bm := 0
		var wounded := 0
		var covered := 0
		var nearest_wbm := INF
		var nearest_bm := INF
		var nearest_w := INF
		var nearest_any := INF
		for g in allies:
			var dist := at.distance_to(m.pad_position(g.pad))
			if dist > radius: continue
			var hurt: bool = g.hp < m.guardian_stats(g).hp
			covered += 1
			nearest_any = minf(nearest_any, dist)
			if hurt:
				wounded += 1
				nearest_w = minf(nearest_w, dist)
			if g.actor == "bigmouth":
				bm += 1
				nearest_bm = minf(nearest_bm, dist)
				if hurt:
					wounded_bm += 1
					nearest_wbm = minf(nearest_wbm, dist)
		if covered == 0: continue
		var score := [wounded_bm, bm, wounded, covered]
		var dist := nearest_wbm if wounded_bm > 0 else nearest_bm if bm > 0 else nearest_w if wounded > 0 else nearest_any
		var better := false
		for i in 4:
			if score[i] != best_score[i]:
				better = score[i] > best_score[i]
				break
		if better or (score == best_score and dist < best_dist):
			best_score = score
			best_dist = dist
			best = pad
	return {"pad":best, "bigmouth":best >= 0 and best_score[1] > 0, "error":"" if legal else error}

static func uncovered(m: RefCounted, incoming: Array) -> int:
	var paths: Array = m.map_data().paths
	for lane in incoming:
		var covered := false
		for g in m.state.battle.guardians:
			if g.hp <= 0: continue
			var d: Dictionary = m.guardian_stats(g)
			if d.damage > 0 and is_finite(contact(paths[lane],m.pad_position(g.pad),d.radius)):
				covered = true
				break
		if not covered: return lane
	return -1

static func harvest(m: RefCounted) -> Dictionary:
	for i in m.state.battle.plots.size():
		if m.mature(i): return hint("harvest","plot","菜熟了！点这里收粮，再安排守卫。",i)
	return {}

static func first_prep(m: RefCounted, selected: String) -> Dictionary:
	var b: Dictionary = m.state.battle
	if not selected.is_empty():
		if m.stats(selected).damage <= 0:
			if m.can_start(): return {}
			return hint("healer_first", "bigmouth", "医师能治伤，还得有位能打的伙伴。") if deployable(m, "bigmouth") else shortage(m,"bigmouth")
		var pick := recommend(m,selected,lanes(m))
		if pick.pad >= 0:
			return hint("M02","pad","放到路旁的草垫上，能早些拦住它们。",pick.pad,"其他空草垫也行，右键可以取消。")
		if not pick.error.is_empty(): return shortage(m,selected)
		return hint("M02","board","选一块空草垫，看看圆圈能否够到路。")
	if not m.can_start():
		if not deployable(m, "bigmouth"): return shortage(m, "bigmouth")
		return hint("M01","bigmouth","先选大嘴，它会自动攻击。",-1,"点右边的守卫，再点路旁的草垫。")
	if b.wave == 0: return hint("M03","start","准备好啦，点这里开始守护！",-1,"也可以按空格开波。")
	return {}

static func deployable(m: RefCounted, actor: String) -> bool:
	if not m.can_recruit(actor): return false
	for p in m.map_data().pads.size():
		if m.placement_error(actor,p).is_empty(): return true
	return false

static func shortage(m: RefCounted, actor: String) -> Dictionary:
	var ready := harvest(m)
	if not ready.is_empty(): return ready
	var error: String = m.placement_error(actor,0)
	for p in m.map_data().pads.size():
		if error != "部署位置已占用": break
		error = m.placement_error(actor,p)
	if error.is_empty(): return {}
	return hint("shortage","board",error if m.state.battle.guardians.is_empty() else error+"。可右键移除守卫。")

static func prep(m: RefCounted, selected: String, done: Callable) -> Dictionary:
	var b: Dictionary = m.state.battle
	if b.level in m.state.profile.cleared: return {}
	if b.level in [FIRST,"G002"] and selected.is_empty() and not done.call("harvest") and b.wave == 0:
		var opening_crop := harvest(m)
		if not opening_crop.is_empty(): return opening_crop
	if b.level == FIRST and b.wave == 0:
		var first := first_prep(m,selected)
		if not first.is_empty(): return first
	if selected == "healer" and not done.call("heal") and not b.guardians.any(func(g):return g.actor=="healer" and g.hp>0) and b.guardians.any(func(g):return g.hp>0 and g.actor!="healer"):
		var pick := recommend_healer(m)
		if pick.pad >= 0:
			var line := "放到大嘴守卫旁的草垫上，就能给它治疗。" if pick.bigmouth else "放到受伤伙伴旁的草垫上，就能给它治疗。"
			return hint("heal.pad","pad",line,pick.pad,"圆圈内的伙伴都会被照应，右键可取消。")
		if not pick.error.is_empty(): return shortage(m,"healer")
		return hint("heal.pad","board","选一块空草垫，让圆圈能覆盖到要治疗的伙伴。")
	if not selected.is_empty():
		if b.level in [FIRST,"G002"]:
			return first_prep(m,selected)
		return {}
	if b.level=="G004" and b.wave==0 and not done.call("longneck") and deployable(m,"longneck"):
		return hint("longneck","longneck",LATER.longneck)
	if b.level == FIRST and b.wave == 1 and not done.call("wave.info"):
		return hint("M05","forecast","点这面小旗，看看下一波从哪儿来。")
	if b.level == "G002":
		var active := lanes(m)
		if active.size() == 2:
			var open := uncovered(m,active)
			if open >= 0 and not done.call("lanes"):
				return hint("lanes","entry","这边还没人守。把大嘴放到这条路旁。",open)
		if not m.can_start(): return first_prep(m,selected)
	if b.level == "G006" and b.wave == 1 and not done.call("thrower"):
		for spawn in m.wave_queue():
			if spawn.enemy == "shell_thrower":
				var can_focus: bool = "whistle_focus" in b.tools and m.tool_open("whistle_focus") and b.food >= m.ACTIVE_SKILL_FOOD_COST and b.commands_left > 0
				return hint("thrower","entry",("投手会打后排，等它上路，试试顺垄豆车。" if m.new_skill_kit() else "投手会打后排，开波后试试哨声集火。") if can_focus else "投手会打后排，留心这一路。",spawn.lane)
	# Teach the starter harvest before the healer offer can monopolise
	# the same preparation window. Do not wait for leafy seeds to unlock.
	if b.level in ["G001","G002","G003","G004"] and (b.wave > 0 or b.harvest_count > 0):
		if not done.call("harvest"):
			var ripe := harvest(m)
			if not ripe.is_empty(): return ripe
		if not done.call("plant"):
			for i in b.plots.size():
				if b.plots[i] < 0 and m.battle_crop_open(b.plot_crops[i]):
					return hint("plant","plot","点空田播种。每守住一波，菜就长一轮。",i)
	if not done.call("heal") and b.guardians.any(func(g):return g.hp>0 and g.hp<m.guardian_stats(g).hp) and deployable(m,"healer") and not b.guardians.any(func(g):return g.actor=="healer" and g.hp>0):
		return hint("heal","healer","有伙伴受伤了，看看医师能照顾到哪儿。",-1,"点右边招募叶帽医师，再放到大嘴守卫旁。")
	if done.call("heal") and not done.call("heal.start") and m.can_start() and b.guardians.any(func(g):return g.actor=="healer" and g.hp>0):
		return hint("heal.start","start","医师放好啦，点这里开始守护！",-1,"也可以按空格开始下一波。")
	if not done.call("harvest") and m.battle_crop_open("leafy"):
		var crop := harvest(m)
		if not crop.is_empty(): return crop
	if not done.call("leafy") and m.battle_crop_open("leafy"):
		for i in b.plots.size():
			if b.plots[i] < 0:
				return hint("leafy","plot","叶菜长得快。右键空田能换种子。",i)
	if b.plots.size() > 2 and not done.call("plot.third"):
		return hint("plot.third","plot","第三块田开放啦！想种什么，右键这里换种。",2)
	if not done.call("edamame") and m.battle_crop_open("edamame"):
		for i in b.plots.size():
			if b.plots[i] < 0: return hint("edamame","plot","毛豆可以种啦。右键空田就能换。",i)
	# A newly opened partner takes precedence over earlier, untried alternatives.
	var actors := LATER.keys()
	var gates: Dictionary = m.campaign.progression.recruit_after
	actors.sort_custom(func(a,c):return gates.get(a,"") > gates.get(c,""))
	for actor in actors:
		if done.call(actor) or not m.can_recruit(actor) or m.campaign.progression.recruit_after.get(actor) not in m.state.profile.cleared: continue
		if b.guardians.any(func(g):return g.actor==actor and g.hp>0): continue
		if actor == "fog" and not m.wave_queue().any(func(e):return not e.get("boss",false) and m.definition(e.enemy,false).get("speed",0)>0): continue
		if actor == "bell" and not m.can_start(): continue
		if not deployable(m,actor): continue
		var text: String = LATER[actor]
		if actor == "bell" and b.form=="bell_calm": text = "铃铛团子能给身边的伙伴补上护盾。"
		if actor == "deepseek" and b.form=="deepseek_pool": text = "鸡太美能留下球印，减慢路过的来客。"
		return hint(actor,actor,text)
	if b.level in [FIRST,"G002"] and m.can_start():
		return hint("prep.start","start","布置好了，点这里继续守护。" if b.wave > 0 else "准备好了，点这里开始守护。")
	return {}

static func skill_course(m: RefCounted) -> bool:
	var b: Dictionary = m.state.battle
	return b.get("level") == "G003" and "G003" not in m.state.profile.cleared

static func skill(m: RefCounted, done: Callable) -> Dictionary:
	var b: Dictionary = m.state.battle
	if b.level in m.state.profile.cleared or b.commands_left <= 0 or b.food < m.ACTIVE_SKILL_FOOD_COST: return {}
	for id in ["whistle_focus","radish_aid"]:
		if done.call(id) or not id in b.tools or not m.tool_open(id): continue
		var target: Dictionary = m.quick_tool_target(id,Vector2.INF)
		if target.is_empty() or m.tool_preview(id,target.point,target.id).is_empty(): continue
		var message := ("点豆车瞄准，再左键点脚下的路。" if m.new_skill_kit() else "点哨声瞄准，再左键点来客集火。") if id=="whistle_focus" else "先瞄准，再左键点一名受伤守卫。"
		if id=="whistle_focus" and b.level=="G006" and b.wave == 1 and b.enemies.any(func(e):return e.actor=="shell_thrower" and m.targetable(e)):
			message=("按 %s 瞄准，左键点投手脚下的路。" if m.new_skill_kit() else "按 %s 瞄准，再左键点投手集火！") % ("Q" if b.tools.find(id)==0 else "W")
		return hint(id,"tool",message,b.tools.find(id))
	return {}

static func garden(m: RefCounted, done: Callable) -> Dictionary:
	var camp: Dictionary = m.state.camp
	var plots: Array = m.camp_goals.production_plots()
	var empty := -1
	for i in range(plots.size()+1):
		var bed: Dictionary = camp if i==0 else plots[i-1]
		var growing: bool = bed.crop if i==0 else not bed.crop_id.is_empty()
		if growing and bed.remaining<=0 and not done.call("garden.pick"):
			return hint("garden.pick","element","菜熟了，点这里收获。",i)
		if not growing and empty<0: empty=i
	if empty>=0 and not done.call("garden.sow") and not m.state.profile.crops.is_empty():
		return hint("garden.sow","element","点空田播种，右键可换种。",empty)
	if done.call("garden.pick") and not done.call("garden.pet") and not camp.sleep:
		return hint("garden.pet","element","摸摸旁边的小伙伴吧。")
	return {}
