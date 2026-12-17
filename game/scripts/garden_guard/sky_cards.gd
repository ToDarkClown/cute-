extends RefCounted

# 只随当前 Battle 存活。ID 不写装备、档案或结算事务。
const Tuning := preload("res://scripts/garden_guard/sky_tuning.gd")
const Routes := preload("res://scripts/garden_guard/sky_routes.gd")
const CATALOG := {
	"fan": ["侧翼齐射", "斜射两翼，扫左右编队", "清群"],
	"fan_pair": ["双翼联动", "双重斜射，兼顾内外两线", "萝卜弹幕"],
	"beam": ["聚焦光束", "对齐一列，光束贯穿全线", "贯穿"],
	"beam_pair": ["分光镜", "并行双轨，压住两条航线", "双轨光束"],
	"guard": ["萝卜护盾", "挡下一次伤害，放心贴近输出", "防御"],
	"guard_pair": ["共鸣护圈", "补盾，破盾清掉近身敌弹", "守护冲击波"],
	"rocket": ["追踪萝卜", "边躲边打，优先追击精英", "追击"],
	"rocket_pair": ["集束尾翼", "两枚追弹，分头拦截", "蜂群导弹"],
	"arc": ["跳跃电火", "靠近机群，电火跳到邻机", "近群"],
	"arc_pair": ["导电云", "最多串电 4 架敌机，专克密集编队", "雷云电网"],
	"bank": ["折光种弹", "斜射碰边后折入中路", "借边反弹"],
	"bank_pair": ["双棱校准", "两翼同时发射，一次折射", "双棱回廊"],
	"leaf": ["回旋叶刃", "飞到前方，回程还能打", "双程穿切"],
	"leaf_pair": ["双叶回环", "两柄向两侧回旋切过", "双叶回环"],
	"pod": ["爆荚榴弹", "接敌或飞到中场时爆开", "定距范围"],
	"pod_pair": ["满荚开花", "爆开时扫到更广的机群", "丰收爆荚"],
	"focus": ["校准器", "主炮命中首领，伤害 +8%", "通用"],
	"cadence": ["快速供弹", "主炮开火间隔缩短 6%", "通用"],
	"magnet": ["拾取磁场", "更远处就能吸来掉落补给", "通用"],
	"repair": ["紧急修复", "立即恢复一点机体耐久", "通用"],
	"buffer": ["缓冲装甲", "受伤后的无敌保护延长 0.25 秒", "通用"],
	"cell": ["应急电池", "立即加 30 脉冲能量", "通用"],
	"recycle": ["脉冲回收", "每次释放后回收 12 能量", "通用"],
	"reach": ["扩散线圈", "脉冲清弹范围扩大 10%", "通用"],
	"precision": ["瞄准翼片", "主炮弹速提高 12%", "通用"],
	"escort": ["侧翼支援", "两翼定期追加平行僚机弹", "通用"],
}
const OPENING := ["fan", "beam", "guard"]
const BASICS := ["fan", "beam", "guard", "rocket", "arc", "bank", "leaf", "pod"]
const NEW_BASICS := ["bank", "pod", "leaf"]
const GROUPS := [["arc", "fan"], ["beam", "rocket"], ["guard"]]
const UTILITIES := ["buffer", "cadence", "cell", "escort", "focus", "magnet", "precision", "reach", "recycle", "repair"]
const EXTRA_DAMAGE := ["fan", "beam", "arc", "rocket", "escort", "bank", "leaf", "pod"]
const SHOT_LEAF := 4
const SHOT_POD := 5
const SHOT_BANK := 6
const SPECIAL_INTERVAL := {"leaf": 2.20, "pod": 2.27, "bank": 1.82}
const LEAF_TURN_TIME := 1.42
const BEAM_INTERVAL := 1.2
const BEAM_HALF := 6.0
const BEAM_OFFSET := 14.0
const SHOCK_RADIUS := 64.0
const OFFER_GAP := 2.0
const DELAY_LIMIT := 3.0

var activity_id: int
var attempt: int
var seed_value: int
var stage_number: int
var introduction: bool
var briefing := false
var picks: Array[String] = []
var offer: Array = []
var issued := 0
var thresholds := []
var saw_target := false
var requested := -1.0
var last_pick := -10.0
var moved := false
var collected := 0
var volleys := 0
var beam_left := 0.0
var rocket_left := 0.0
var arc_left := 0.0
var escort_left := 0.0
var special_left := {}
var bank_turn := -1
var shield := 0
var blocks := 0
var damage := 0.0
var repaired := false
var energy_supplied := 0
var refunded_serial := 0

var event_state := ""
var event_kind := ""
var event_preference := "squad"
var flight_id := -1
var members := {}
var remaining := 0
var unarmed := 0
var deadline := -1.0
var outcome_until := 0.0
var safe_collision := 0

func _init(id: int, number: int, route_seed: int, n: int, stage := 1, intro := true) -> void:
	activity_id = id
	attempt = number
	seed_value = route_seed
	stage_number = stage
	introduction = intro
	if n > 0:
		thresholds.append(ceili(n * .25))
		if n >= 4: thresholds.append(ceili(n * .75))
	var authored := ["squad", "dodge", "elite", "dodge", "elite"]
	event_preference = authored[stage - 1] if stage <= 5 else ["squad", "elite", "dodge"][posmod(seed_value + stage, 3)]

static func take_group(group: Array, catalog: Dictionary, owned: Array, selected: Array, rng: RandomNumberGenerator) -> void:
	var choices := group.filter(func(key): return catalog.has(key) and key not in owned and key not in selected)
	if choices.is_empty(): return
	choices.sort()
	selected.append(choices[rng.randi_range(0, choices.size() - 1)])

# 稳定 ID、版本和独立随机数。不以存档重试次数刷初始牌，不消费航线 RNG。
static func candidates(owned: Array, catalog: Dictionary, seed := 0, stage := 1,
		intro := true, usable: Array = []) -> Array:
	if owned.size() >= 2: return []
	var items := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, stage, owned, 4])
	if owned.is_empty():
		if intro:
			for id in OPENING:
				if catalog.has(id): items.append(id)
		else:
			# 列在正常选装里，不让新弹型只在少数种子/高层随机看到。
			var featured: String = NEW_BASICS[posmod(stage - 2, NEW_BASICS.size())]
			var featured_slot := 1 if featured == "pod" else 0
			for i in GROUPS.size():
				if i == featured_slot and catalog.has(featured):
					items.append(featured)
				else:
					take_group(GROUPS[i], catalog, owned, items, rng)
	else:
		var pair := str(owned.front()) + "_pair"
		if catalog.has(owned.front()) and catalog.has(pair): items.append(pair)
		if intro: take_group(NEW_BASICS, catalog, owned, items, rng)
		if items.size() < 2: take_group(BASICS, catalog, owned, items, rng)
		take_group(usable, catalog, owned, items, rng)
	for id in BASICS:
		if items.size() == 3: break
		if catalog.has(id) and id not in owned and id not in items: items.append(id)
	return items

func enabled_utility(b) -> Array:
	var available := UTILITIES.duplicate()
	if int(b.hull) >= Tuning.HULL_MAX: available.erase("repair")
	if int(b.energy) >= 100: available.erase("cell")
	if b.drops.is_empty() and b.drop_index >= b.config.drops.size(): available.erase("magnet")
	return available

func options(b) -> Array:
	return candidates(picks, CATALOG, seed_value, stage_number, introduction, enabled_utility(b))

func on_launch(b) -> void:
	if introduction or thresholds.is_empty(): return
	thresholds[0] = 0
	briefing = true
	issued = 1
	offer = options(b)

func frozen() -> bool:
	return not offer.is_empty()

func select(b, id: int, number: int, turn: int, choice: String) -> bool:
	if id != activity_id or number != attempt or turn != picks.size() + 1 or b.phase != "waves" \
			or choice not in offer or choice in picks or not CATALOG.has(choice):
		return false
	if choice.ends_with("_pair") and choice.trim_suffix("_pair") not in picks: return false
	if choice in UTILITIES and choice not in enabled_utility(b): return false
	offer.clear()
	picks.append(choice)
	last_pick = b.clock
	briefing = false
	match choice:
		"guard", "guard_pair":
			shield = 1
		"fan", "fan_pair":
			volleys = 0
		"beam", "beam_pair":
			beam_left = .1
		"rocket", "rocket_pair":
			rocket_left = .18
		"arc", "arc_pair":
			arc_left = .18
		"escort":
			escort_left = .15
		"bank", "leaf", "pod", "bank_pair", "leaf_pair", "pod_pair":
			special_left[choice.trim_suffix("_pair")] = .12
		"repair":
			b.hull = mini(Tuning.HULL_MAX, int(b.hull) + 1)
			repaired = true
		"cell":
			var charge := int(b.energy)
			b.energy = mini(100, charge + 30)
			energy_supplied += b.energy - charge
	if picks.size() == 1: event_state = "waiting"
	b.sounds.append("upgrade" if choice.ends_with("_pair") else "ui")
	return true

# 清屏提前排队也只认实际批次；没有观察窗口的极短关不连弹两次。
func due(b) -> bool:
	return issued < thresholds.size() and saw_target and b.next_flight >= thresholds[issued] \
		and b.clock - last_pick >= OFFER_GAP

func safe(b, relaxed: bool) -> bool:
	if b.pulse_age >= 0 or not b.lasers.is_empty() or b.pending_skill >= 0:
		return false
	if not relaxed and not b.pending.is_empty():
		return false
	var center: Vector2 = b.player
	for bullet in b.hostile.live:
		var p: Vector2 = bullet.p
		if p.distance_squared_to(center) < 24.0 * 24.0: return false
		if not relaxed and Geometry2D.get_closest_point_to_segment(center, p, p + bullet.v * .5).distance_squared_to(center) < 30.0 * 30.0:
			return false
	for enemy in b.enemies.live:
		if not enemy.armed or float(enemy.hp) <= 0: continue
		var d: float = enemy.radius + (14 if relaxed else 32)
		if center.distance_squared_to(enemy.p) < d * d:
			return false
	return true

# 仅在 120 Hz 步尾申请冻结。死亡/坠毁和真正入场优先。
func after_step(b) -> void:
	if b.phase != "waves":
		cancel_event()
		requested = -1
		offer.clear()
		return
	if event_state == "active" and event_kind == "dodge" and deadline >= 0:
		if b.collision_serial != safe_collision:
			finish_event(b, false)
		elif b.clock >= deadline:
			finish_event(b, true)
	elif event_state == "active" and deadline >= 0 and b.clock >= deadline:
		finish_event(b, false)
	if not due(b): return
	# 正在拦截且还有时间时继续飞，不用第二次选装截断本来承诺的八秒。
	if event_state == "active" and event_kind == "elite" and deadline > b.clock: return
	if requested < 0:
		requested = b.clock
		cancel_event()
	if not safe(b, b.clock - requested >= DELAY_LIMIT): return
	requested = -1
	issued += 1
	offer = options(b)
	if offer.is_empty():
		push_error("Sky: empty draft in stage %d" % b.config.number)

func on_volley(b) -> void:
	if "fan" not in picks: return
	volleys += 1
	var paired := "fan_pair" in picks
	if volleys < (2 if paired else 3): return
	volleys = 0
	var amount: float = Tuning.CANNON_DAMAGE[b.power - 1]
	for side in [-1, 1]:
		var angles := [19.0, 10.0] if paired else [19.0]
		for degrees in angles:
			b.shot(b.friendly, b.player + Vector2(side * 11, -12),
				Vector2.UP.rotated(deg_to_rad(degrees * side)) * Tuning.CANNON_SPEED, 3,
				amount * ((.40 if degrees == 19.0 else .27) if paired else .45), 0, "fan")

func fire(b, dt: float) -> void:
	if b.phase not in ["waves", "entry", "boss"]: return
	if "beam" in picks:
		beam_left -= dt
		if beam_left < .000001:
			beam_left += BEAM_INTERVAL
			fire_beam(b)
	if b.phase == "death": return
	if "rocket" in picks:
		rocket_left = maxf(0, rocket_left - dt)
		if rocket_left <= .000001:
			rocket_left = 2.4
			fire_rocket(b)
	if "arc" in picks:
		arc_left = maxf(0, arc_left - dt)
		if arc_left <= .000001:
			arc_left = 1.8
			fire_arc(b)
	if b.phase == "death": return
	fire_specials(b, dt)
	if "escort" in picks:
		escort_left -= dt
		if escort_left <= .000001:
			escort_left += 1.5
			for side in [-1,1]:
				b.shot(b.friendly, b.player + Vector2(side * 26, 4), Vector2.UP * Tuning.WING_SPEED,
					2, 5.0, 0, "escort")

# 弹型的出发间隔归单一临时状态。进化替换同一发射口，而不是另外叠发。
func fire_specials(b, dt: float) -> void:
	for id in special_left:
		special_left[id] = maxf(0.0, float(special_left[id]) - dt)
		if float(special_left[id]) > .000001: continue
		special_left[id] = SPECIAL_INTERVAL[id]
		var paired: bool = str(id) + "_pair" in picks
		var from: Vector2 = b.player
		match id:
			"bank":
				for side in [-1, 1] if paired else [bank_turn]:
					var v := Vector2(side * 360, -385)
					b.shot(b.friendly, from + Vector2(side * 8, -15), v, SHOT_BANK, 12.0 if paired else 16.0, 0.0, "bank")
				bank_turn = -bank_turn
			"leaf":
				for side in [-1,1] if paired else [bank_turn]:
					b.shot(b.friendly, from + Vector2(0,-14), Vector2(side * 30, -480), SHOT_LEAF,
						7.0 if paired else 11.0, 0.0, "leaf")
				bank_turn = -bank_turn
			"pod":
				b.shot(b.friendly, from + Vector2(0,-18), Vector2(0,-397), SHOT_POD,
					24.0 if paired else 20.0, .60 if paired else .52, "pod")

func fire_beam(b) -> void:
	var paired := "beam_pair" in picks
	for dx in [-BEAM_OFFSET, BEAM_OFFSET] if paired else [0.0]:
		var p: Vector2 = b.player + Vector2(dx, 0)
		var amount := 7.0 if paired else 8.0
		b.effect("short_beam", p, .17, BEAM_HALF, Color("b7e9ff"))
		for i in range(b.enemies.live.size() - 1, -1, -1):
			var enemy: Dictionary = b.enemies.live[i]
			if not b.valid_enemy(enemy) or enemy.p.y > p.y or absf(p.x - enemy.p.x) > BEAM_HALF + enemy.radius:
				continue
			b.hit_enemy(i, amount, "beam")
		if b.phase == "boss" and b.boss_vulnerable and p.y > b.boss_position.y \
				and absf(p.x - b.boss_position.x) <= BEAM_HALF + b.boss_radius():
			b.hit_boss(amount, "beam")
			if b.phase == "death": break
	b.sounds.append("laser")

func fire_rocket(b) -> void:
	var paired := "rocket_pair" in picks
	var from: Vector2 = b.player
	var target: int = b.rocket_target(from)
	if target < 0 and not (b.phase == "boss" and b.boss_vulnerable): return
	var first := -1 if target < 0 else int(b.enemies.live[target].serial)
	var second := -1
	if paired and first >= 0:
		var alternate: int = b.rocket_target(from, first)
		second = first if alternate < 0 else int(b.enemies.live[alternate].serial)
	for side in [-1,1] if paired else [0]:
		b.shot(b.friendly, from + Vector2(side * 14, -8), Vector2(side * 180, -300), 1,
			10.0 if paired else 14.0, 0, "rocket", second if side > 0 else first)
	b.sounds.append("missile")

func fire_arc(b) -> void:
	var paired := "arc_pair" in picks
	var previous: Array = []
	var from: Vector2 = b.player
	for link in (4 if paired else 2):
		var target := -1
		var reach := 240.0 if link == 0 else (120.0 if paired else 100.0)
		var distance := reach * reach
		for i in b.enemies.live.size():
			var enemy: Dictionary = b.enemies.live[i]
			if not b.valid_enemy(enemy) or enemy.serial in previous: continue
			var d := from.distance_squared_to(enemy.p)
			if d >= distance: continue
			distance = d
			target = i
		if target < 0:
			if link == 0 and b.phase == "boss" and b.boss_vulnerable and from.distance_squared_to(b.boss_position) < distance:
				b.electric(from, b.boss_position, Color("c3f69a"))
				b.hit_boss(9.0, "arc")
				b.sounds.append("chain")
			break
		var aimed: Dictionary = b.enemies.live[target]
		var position: Vector2 = aimed.p
		previous.append(aimed.serial) # 命中前保存，池释放会交换索引/清字典。
		b.electric(from, position, Color("c3f69a"))
		b.hit_enemy(target, 9.0 if link == 0 else (5.0 if paired else 6.0), "arc")
		from = position
		if link == 0: b.sounds.append("chain")

func end_pulse(b) -> void:
	if "recycle" in picks and b.pulse_serial > refunded_serial:
		refunded_serial = b.pulse_serial
		var before := int(b.energy)
		b.energy = mini(100, before + 12)
		energy_supplied += b.energy - before
		if before < 100 and b.energy >= 100:
			b.tell("丰收脉冲就绪")
			b.sounds.append("ready")

func absorb(b) -> bool:
	if shield <= 0: return false
	shield = 0
	blocks += 1
	b.invincible = Tuning.INVULN
	var paired := "guard_pair" in picks
	if paired:
		# 延后到遍历敌弹结束时清弹，不能在回收循环中打乱索引。
		b.clear_burst = SHOCK_RADIUS
	b.effect("shock", b.player, .32, SHOCK_RADIUS if paired else 36.0, Color("aff5d4"))
	b.sounds.append("pickup")
	b.tell("护盾挡住了" if not paired else "护圈清弹")
	return true

# 事件只标记自然编队。是否真出弹由 enemy_attack 回报，不对无目标等待计时。
func watch_batch(b, index: int, entries: Array) -> void:
	if event_state != "waiting" or entries.is_empty(): return
	var elite_count := 0
	for entry in entries:
		if int(entry[0]) >= Routes.ELITE_FROM: elite_count += 1
	var next_draft: int = b.flights.size() if issued >= thresholds.size() else int(thresholds[issued])
	var goal := event_preference
	if goal == "elite" and elite_count == 0:
		for flight in range(index + 1, mini(next_draft - 1, b.flights.size())):
			for entry in b.flights[flight][2]:
				if int(entry[0]) >= Routes.ELITE_FROM: return
		goal = "squad"
	if goal == "elite" and elite_count > 0:
		remaining = 1
	elif goal == "squad" and entries.size() >= 3 and elite_count == 0:
		remaining = entries.size()
	elif goal == "dodge" and elite_count == 0:
		remaining = entries.size()
	else:
		return
	flight_id = index
	event_kind = goal
	unarmed = remaining
	event_state = "active"

func spawned(batch: int, serial: int, elite: bool) -> void:
	if event_state != "active" or batch != flight_id: return
	if event_kind != "elite" or (elite and deadline < 0): members[serial] = true

func marked(enemy: Dictionary) -> bool:
	return event_state == "active" and members.has(enemy.get("serial", -1))

func armed(b, enemy: Dictionary) -> void:
	saw_target = true
	if not marked(enemy): return
	if event_kind == "elite":
		if deadline < 0:
			members.clear()
			members[enemy.serial] = true
			deadline = b.clock + 8.0
		return
	unarmed -= 1
	if unarmed == 0 and event_kind == "squad": deadline = b.clock + 6.0

func enemy_fired(b, enemy: Dictionary) -> void:
	if event_kind == "dodge" and marked(enemy) and deadline < 0:
		deadline = b.clock + 6.0
		safe_collision = b.collision_serial

func removed(b, enemy: Dictionary, killed: bool) -> void:
	if not marked(enemy): return
	members.erase(enemy.serial)
	remaining -= 1
	if event_kind == "dodge":
		if members.is_empty() and deadline < 0 and remaining <= 0: cancel_event()
		return
	if not killed or remaining == 0: finish_event(b, killed)

func finish_event(b, success: bool) -> void:
	members.clear()
	event_state = "success" if success else "failed"
	outcome_until = b.clock + 1.25

func cancel_event() -> void:
	if event_state in ["waiting", "active"]:
		members.clear()
		event_state = "canceled"
		outcome_until = 0

func goal(clock: float) -> String:
	if event_state == "active":
		var seconds := "  ·  %d 秒" % ceili(deadline - clock) if deadline > clock else ""
		match event_kind:
			"elite": return "精英拦截" + seconds
			"dodge": return "安全穿越" + seconds if deadline >= 0 else ""
			_: return "整队击破  ·  %d 架%s" % [remaining, seconds]
	if event_state == "success" and outcome_until > clock:
		match event_kind:
			"elite": return "已拦截精英"
			"dodge": return "安全穿越"
			_: return "全队击破"
	return ""

func combo_name() -> String:
	if picks.is_empty(): return ""
	if picks.back().ends_with("_pair"): return CATALOG[picks.back()][2]
	var names := PackedStringArray()
	for id in picks: names.append(CATALOG[id][0])
	return " + ".join(names)

func report_line(_b) -> String:
	if picks.is_empty(): return ""
	var stat := ""
	if blocks > 0: stat = "挡下 %d 次" % blocks
	elif damage > 0: stat = "额外伤害 %d" % roundi(damage)
	elif repaired: stat = "修复 1 耐久"
	elif energy_supplied > 0: stat = "补能 %d" % energy_supplied
	return combo_name() if stat.is_empty() else combo_name() + "   ·   " + stat
