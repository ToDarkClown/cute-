extends RefCounted
## Pure serializable model. All rewards commit here, never in animation callbacks.
const STEP = 0.05
static var immutable_data: Dictionary = {}
var data: Dictionary
var state: Dictionary
var events: Array = []

func _init() -> void:
	if immutable_data.is_empty(): immutable_data = normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/s2_frozen/content.json")))
	data = immutable_data
	state = fresh()

static func normalize(value: Variant) -> Variant:
	# JSON numbers are floats. Stable IDs/counters must retain integer dictionary
	# keys across saves (Godot deliberately distinguishes float and int keys).
	if value is float and is_finite(value) and value == floor(value): return int(value)
	if value is Array:
		var result: Array = []
		for item in value: result.append(normalize(item))
		return result
	if value is Dictionary:
		var result: Dictionary = {}
		for key in value: result[key] = normalize(value[key])
		return result
	return value

func fresh() -> Dictionary:
	return {"schema_version":2,"content_version":"GG1.0.0-full","save_sequence":0,"mode":"main","profile":{"supply":0,"cleared":[],"settled":[],"unlocked":["bigmouth","healer"],"crops":["daikon"],"decor":[],"unlock_events":[],"third_plot":false},"camp":{"crop":false,"crop_id":"daikon","guardian":"bigmouth","decor":"","remaining":0.0,"watered":false,"cycle":0,"harvested":[],"online":0.0,"raid_in":120.0,"raid_elapsed":-1.0,"raid_id":0,"care_in":0.0,"sleep":false},"settings":{"volume":0.65,"camp_mute":true,"reduced_motion":false,"large_text":false,"topmost":true,"compatibility":false,"desktop_scale":1.0},"battle":{},"mission_counter":0}

func level(id: String = "") -> Dictionary:
	if id.is_empty(): id=state.battle.get("level","L01")
	return lookup(data.levels,id)

func map_data() -> Dictionary:
	return lookup(data.maps,state.battle.get("map","M01"))

func lookup(items: Array, id: String) -> Dictionary:
	for item in items:
		if item.id==id: return item
	return {}

func available_level(id: String) -> bool:
	var l=level(id)
	return not l.is_empty() and (l.unlock_after==null or l.unlock_after in state.profile.cleared)

func start_mission(assist: bool = false, level_id: String = "L01") -> bool:
	if not available_level(level_id) or (assist and state.profile.supply < 1): return false
	var l=level(level_id)
	state.mission_counter += 1
	if assist: state.profile.supply -= 1
	state.battle = {"id":"mission_%d" % state.mission_counter,"level":level_id,"map":l.map,"ruleset":"S2" if data.levels.size()>1 else "S1","seed":int((level_id+str(state.mission_counter)).hash()),"phase":"prep","wave":0,"tick":0,"spawn_cursor":0,"next_id":1,"food":l.initial_food,"hp":l.granary_hp,"shield":1 if assist else 0,"assist_used":assist,"guardians":[],"enemies":[],"plots":[2,-1,-1] if state.profile.third_plot else [2,-1],"plot_crops":["daikon","daikon","daikon"] if state.profile.third_plot else ["daikon","daikon"],"repair_used":false,"upgrades":[],"candidates":[],"grown_waves":[],"kills":0,"leaks":0}
	return true

func migrate(old: Dictionary) -> Dictionary:
	var s=normalize(old.duplicate(true))
	if s.schema_version!=1: return s
	s.schema_version=2; s.content_version="GG1.0.0-full"
	for key in ["unlocked","crops","decor","unlock_events","third_plot"]: s.profile[key]=fresh().profile[key]
	s.camp.crop_id="daikon"; s.camp.guardian="bigmouth"; s.camp.decor=""
	if not s.battle.is_empty():
		s.battle.ruleset="S1"; s.battle.seed=int(s.battle.id.hash()); s.battle.plot_crops=[]
		for p in s.battle.plots: s.battle.plot_crops.append("daikon")
		for e in s.battle.enemies: e.free_ticks=0;e.charged=false;e.slow=0.0
	var previous=state; state=s
	for id in s.profile.cleared: unlock_clear(id)
	state=previous
	return s

func unlock_clear(id: String) -> void:
	var event="first_clear_"+id
	if event in state.profile.unlock_events: return
	state.profile.unlock_events.append(event)
	for item in level(id).get("first_clear_unlocks",[]):
		if item in ["longneck","fog"] and not item in state.profile.unlocked: state.profile.unlocked.append(item)
		elif item in ["leafy","edamame"] and not item in state.profile.crops: state.profile.crops.append(item)
		elif item=="third_plot": state.profile.third_plot=true
		elif item.begins_with("camp_decor_") and not item in state.profile.decor: state.profile.decor.append(item)

func stats(actor: String) -> Dictionary:
	var d=definition(actor).duplicate(true)
	for id in state.battle.get("upgrades",[]):
		var u=lookup(data.upgrades,id)
		if u.is_empty() or u.target!=actor: continue
		if u.stat=="cooldown_multiplier": d.interval_ticks=maxi(1,int(round(d.interval_ticks*u.amount)))
		else: d[u.stat]=d.get(u.stat,0)+u.amount
	if d.has("block"): d.block=mini(2,d.block)
	if d.has("slow"): d.slow=minf(.5,d.slow)
	return d

func crop(id: String) -> Dictionary:
	return lookup(data.crops,id)

func crop_name(id: String) -> String:
	return {"daikon":"白萝卜","leafy":"叶菜","edamame":"毛豆"}.get(id,id)

func mature(index: int) -> bool:
	return state.battle.plots[index]>=crop(state.battle.plot_crops[index]).main_waves

func definition(actor: String, guardian: bool = true) -> Dictionary:
	for d in data.guardians if guardian else data.enemies:
		if d.id == actor: return d
	return {}

func pad_position(pad: int) -> Vector2:
	var p = map_data().pads[pad]
	return Vector2(p[0],p[1])

func path_length(lane: int) -> float:
	var points = map_data().paths[lane]
	var result = 0.0
	for i in range(1,points.size()): result += Vector2(points[i][0]-points[i-1][0],points[i][1]-points[i-1][1]).length()
	return result

func enemy_position(e: Dictionary) -> Vector2:
	var points = map_data().paths[int(e.lane)]
	var left: float = e.distance
	for i in range(1,points.size()):
		var a = Vector2(points[i-1][0],points[i-1][1])
		var b = Vector2(points[i][0],points[i][1])
		var length = a.distance_to(b)
		if left <= length: return a.lerp(b,left/length)
		left -= length
	return Vector2(points[-1][0],points[-1][1])

func place(actor: String, pad: int, moving_id: int = -1) -> bool:
	var b = state.battle
	if b.is_empty() or b.phase != "prep" or pad < 0 or pad >= map_data().pads.size() or not actor in state.profile.unlocked: return false
	for g in b.guardians:
		if g.pad == pad and g.id != moving_id: return false
	if moving_id >= 0:
		for g in b.guardians:
			if g.id == moving_id and g.actor == actor:
				g.pad = pad
				return true
		return false
	var d = definition(actor)
	if b.food < d.cost or b.guardians.size() >= 4: return false
	b.food -= d.cost
	b.guardians.append({"id":b.next_id,"actor":actor,"pad":pad,"hp":stats(actor).hp,"cooldown":0,"target":-1,"pose":"idle","pose_until":0})
	b.next_id += 1
	return true

func recall(id: int) -> bool:
	var b = state.battle
	if b.phase != "prep": return false
	for i in range(b.guardians.size()):
		if b.guardians[i].id == id:
			b.food += definition(b.guardians[i].actor).cost
			b.guardians.remove_at(i)
			return true
	return false

func farm(index: int, clear: bool = false, crop_id: String = "daikon") -> String:
	var b = state.battle
	if b.phase != "prep" or index < 0 or index >= b.plots.size(): return "先完成这一波守护"
	var p = b.plots[index]
	if p == -1:
		if not crop_id in state.profile.crops: return "这种种子还未解锁"
		b.plot_crops[index]=crop_id
		b.plots[index] = 0
		return "已播种%s · 成功守住%d波后成熟" % [crop_name(crop_id),crop(crop_id).main_waves]
	var spec=crop(b.plot_crops[index])
	if p >= spec.main_waves:
		b.plots[index] = -1
		var amount=spec.main_food+(1 if "harvest_bonus" in b.upgrades else 0)
		b.food += amount
		return "+%d 筹备粮" % amount
	if clear:
		b.plots[index] = -1
		return "已清除幼苗 · 无产出"
	return "还需 %d 次成功守护" % (spec.main_waves-p)

func repair() -> bool:
	var b = state.battle
	if b.phase != "prep" or b.hp >= 10 or b.food < 2 or b.repair_used: return false
	b.food -= 2; b.hp += 1; b.repair_used = true
	return true

func can_start() -> bool:
	for g in state.battle.guardians:
		if stats(g.actor).get("damage",0)>0: return true
	return false

func start_wave() -> bool:
	var b = state.battle
	if b.phase != "prep" or not can_start(): return false
	b.phase = "battle"; b.tick = 0; b.spawn_cursor = 0
	return true

func choose_upgrade(id: String) -> bool:
	var b = state.battle
	if b.phase != "reward" or not id in b.candidates or id in b.upgrades: return false
	b.upgrades.append(id); b.candidates = []
	if id == "food_bonus": b.food += 2
	if id=="repair": b.hp=mini(10,b.hp+2)
	if id=="thick_hide":
		for g in b.guardians:
			if g.actor=="bigmouth": g.hp+=8
	b.phase = "prep"
	return true

func reward_candidates() -> Array:
	var b=state.battle
	if b.ruleset=="S1": return ["bite","herbs","food_bonus"]
	var pool: Array=[]
	for u in data.upgrades:
		if u.id in b.upgrades: continue
		if u.target in ["bigmouth","healer","longneck","fog"] and not u.target in state.profile.unlocked: continue
		if u.id=="repair" and b.hp>=10: continue
		pool.append(u.id)
	var rng=RandomNumberGenerator.new();rng.seed=b.seed+7919*b.wave
	var result: Array=[]
	while not pool.is_empty() and result.size()<3:
		var index=rng.randi_range(0,pool.size()-1);result.append(pool[index]);pool.remove_at(index)
	return result

func pose(entity: Dictionary, name: String, ticks: int) -> void:
	entity.pose = name; entity.pose_until = state.battle.tick+ticks

func tick() -> void:
	var b = state.battle
	if b.is_empty() or b.phase != "battle": return
	events = []
	var queue = level().waves[int(b.wave)].spawns
	while b.spawn_cursor < queue.size() and queue[int(b.spawn_cursor)].at_tick <= b.tick:
		var spawn = queue[int(b.spawn_cursor)]; var d = definition(spawn.enemy,false)
		b.enemies.append({"id":b.next_id,"actor":spawn.enemy,"lane":spawn.lane,"distance":0.0,"hp":d.hp,"cooldown":0,"target":-1,"pose":"move","pose_until":0,"free_ticks":0,"charged":false,"slow":0.0})
		b.next_id += 1; b.spawn_cursor += 1
	for e in b.enemies:
		e.slow=0.0
		for g in b.guardians:
			if g.actor=="fog" and g.hp>0 and enemy_position(e).distance_to(pad_position(g.pad))<=stats("fog").radius: e.slow=maxf(e.slow,stats("fog").slow)
		if e.target == -1:
			e.free_ticks=e.get("free_ticks",0)+1
			if e.actor=="roller" and e.free_ticks>=60 and not e.charged: e.charged=true;pose(e,"curl",15)
			var speed=definition(e.actor,false).get("charge_speed",64) if e.get("charged",false) else definition(e.actor,false).speed
			e.distance += maxf(definition(e.actor,false).speed*.5,speed*(1.0-e.slow))*STEP
		if e.pose_until <= b.tick: e.pose = "move"
		if e.get("charged",false) and e.pose_until<=b.tick: e.pose="curled"
		e.target = -1
	# Recompute blockers by distance, then stable ID. One visitor per bigmouth.
	var occupied = {}
	for e in b.enemies:
		var nearby: Array = []
		for g in b.guardians:
			if g.hp > 0 and g.actor == "bigmouth" and occupied.get(g.id,0)<stats("bigmouth").block:
				var distance = enemy_position(e).distance_to(pad_position(g.pad))
				if distance <= stats("bigmouth").radius: nearby.append({"g":g,"distance":distance})
		nearby.sort_custom(func(a,c): return a.distance < c.distance if not is_equal_approx(a.distance,c.distance) else a.g.id < c.g.id)
		if not nearby.is_empty():
			e.target = nearby[0].g.id; occupied[e.target] = occupied.get(e.target,0)+1
			e.free_ticks=0;e.charged=false
	var damage = {}; var heals = {}
	for g in b.guardians:
		g.target = -1
		if g.pose_until <= b.tick: g.pose = "idle"
		if g.hp <= 0: continue
		g.cooldown = maxi(0,g.cooldown-1)
		var d = stats(g.actor)
		var candidates: Array = []
		if g.actor == "healer":
			for friend in b.guardians:
				if friend.hp > 0 and friend.hp < stats(friend.actor).hp and pad_position(friend.pad).distance_to(pad_position(g.pad)) <= d.radius: candidates.append(friend)
			candidates.sort_custom(func(a,c):
				var ar = float(a.hp)/stats(a.actor).hp; var cr = float(c.hp)/stats(c.actor).hp
				return ar < cr if not is_equal_approx(ar,cr) else a.id < c.id)
		else:
			for e in b.enemies:
				if enemy_position(e).distance_to(pad_position(g.pad)) <= d.radius: candidates.append(e)
			candidates.sort_custom(func(a,c):
				if a.target == g.id and c.target != g.id: return true
				if c.target == g.id and a.target != g.id: return false
				var ar = a.distance/path_length(a.lane); var cr = c.distance/path_length(c.lane)
				return ar > cr if not is_equal_approx(ar,cr) else a.id < c.id)
		if candidates.is_empty(): continue
		var target = candidates[0]; g.target = target.id
		if g.cooldown > 0: continue
		g.cooldown = d.interval_ticks
		if g.actor == "healer":
			heals[target.id] = heals.get(target.id,0)+d.heal
			pose(g,"heal",13); events.append({"kind":"heal","from":g.id,"to":target.id,"amount":d.heal})
		else:
			var amount = maxi(1,d.damage-definition(target.actor,false).get("armor",0))
			damage[target.id] = damage.get(target.id,0)+amount
			pose(g,"attack",7); events.append({"kind":"hit","from":g.id,"to":target.id,"amount":amount})
	for e in b.enemies:
		e.cooldown = maxi(0,e.cooldown-1)
		if e.target != -1:
			e.pose = "idle" if e.pose_until <= b.tick else e.pose
			if e.cooldown == 0:
				var d = definition(e.actor,false)
				e.cooldown = d.interval_ticks; damage[e.target] = damage.get(e.target,0)+d.damage
				pose(e,"attack",12); events.append({"kind":"hit","from":e.id,"to":e.target,"amount":d.damage})
	for g in b.guardians:
		if g.hp <= 0: continue
		g.hp = mini(stats(g.actor).hp,g.hp+heals.get(g.id,0))-damage.get(g.id,0)
		if g.hp > 0 and damage.get(g.id,0) > 0 and g.pose != "attack" and g.pose != "heal": pose(g,"hurt",5)
		if g.hp <= 0:
			g.hp = 0; events.append({"kind":"retreat","id":g.id,"actor":g.actor,"position":[pad_position(g.pad).x,pad_position(g.pad).y]})
	for i in range(b.enemies.size()-1,-1,-1):
		var e = b.enemies[i]; e.hp -= damage.get(e.id,0)
		if e.hp > 0 and damage.get(e.id,0) > 0 and e.pose != "attack": pose(e,"hurt",5)
		if e.hp <= 0:
			var p = enemy_position(e)
			events.append({"kind":"retreat","id":e.id,"actor":e.actor,"position":[p.x,p.y]})
			b.kills += 1; b.enemies.remove_at(i)
		elif e.distance >= path_length(e.lane):
			var amount = definition(e.actor,false).leak
			var absorbed = mini(amount,b.shield); b.shield -= absorbed; b.hp = maxi(0,b.hp-(amount-absorbed))
			b.leaks += 1; events.append({"kind":"leak","lane":e.lane,"amount":amount-absorbed}); b.enemies.remove_at(i)
	# Remove references to departed entities before saving.
	var alive: Array = []
	for e in b.enemies: alive.append(e.id)
	for g in b.guardians:
		if g.hp > 0: alive.append(g.id)
	for entity in b.enemies+b.guardians:
		if not entity.target in alive: entity.target = -1
	b.tick += 1
	if b.hp <= 0:
		b.phase = "defeat"; events.append({"kind":"defeat"})
	elif b.spawn_cursor == queue.size() and b.enemies.is_empty(): finish_wave()

func finish_wave() -> void:
	var b = state.battle
	if b.phase != "battle" or b.wave in b.grown_waves: return
	b.grown_waves.append(b.wave)
	for i in range(b.plots.size()):
		if b.plots[i] >= 0: b.plots[i] = mini(crop(b.plot_crops[i]).main_waves,b.plots[i]+1)
	for g in b.guardians:
		g.hp = stats(g.actor).hp; g.cooldown = 0; g.target = -1; g.pose = "idle"
	b.repair_used = false; b.wave += 1
	if b.wave == level().waves.size():
		b.phase = "victory"
		settle()
	elif b.wave in [1,3,5]:
		b.phase = "reward"; b.candidates = reward_candidates()
	else: b.phase = "prep"
	events.append({"kind":"wave_end"})

func settle() -> bool:
	var b = state.battle
	if b.phase != "victory" or b.id in state.profile.settled: return false
	state.profile.settled.append(b.id)
	state.profile.supply = mini(3,state.profile.supply+1)
	b.first_clear=not b.level in state.profile.cleared
	if not b.level in state.profile.cleared: state.profile.cleared.append(b.level)
	unlock_clear(b.level)
	return true

func camp_farm(crop_id: String = "daikon") -> String:
	var c = state.camp
	if not c.crop:
		if not crop_id in state.profile.crops: return "这种种子还未解锁"
		c.crop = true; c.crop_id=crop_id; c.remaining = float(crop(crop_id).desktop_seconds); c.watered = false; c.cycle += 1
		return "播种了"+crop_name(crop_id)
	if c.remaining > 0: return crop_name(c.crop_id)+"正在慢慢长大"
	if state.profile.supply >= 3: return "补给袋已满 · 作物会安心留在田里"
	if c.cycle in c.harvested: return "已经收下这一株"
	c.harvested.append(c.cycle); c.crop = false; state.profile.supply += 1
	return "+1 营地补给"

func water() -> bool:
	var c = state.camp
	if not c.crop or c.remaining <= 0 or c.watered: return false
	c.watered = true; c.remaining = maxf(0,c.remaining-15)
	return true

func care(kind: String) -> bool:
	var c = state.camp
	if kind == "sleep": c.sleep = not c.sleep; return true
	c.sleep = false
	if c.care_in > 0: return false
	c.care_in = 20.0
	return true

func camp_tick(dt: float, visible: bool = true) -> void:
	if state.mode != "desktop" or not visible or dt > 2 or dt < 0: return
	var c = state.camp
	c.online += dt; c.care_in = maxf(0,c.care_in-dt)
	if c.crop: c.remaining = maxf(0,c.remaining-dt)
	if c.raid_elapsed >= 0:
		c.raid_elapsed += dt
		if c.raid_elapsed >= 8: c.raid_elapsed = -1.0
	else:
		c.raid_in -= dt
		if c.raid_in <= 0:
			c.raid_id += 1; c.raid_elapsed = 0.0; c.raid_in = 120.0

