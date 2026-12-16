extends SceneTree
# 空战 V3：规则、固定步和事务。输入及绘制另由 s5_sky_v3_ui_test 验证。
const Battle := preload("res://scripts/garden_guard/sky_battle.gd")
const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const Progress := preload("res://scripts/garden_guard/sky_progress.gd")
const Cards := preload("res://scripts/garden_guard/sky_cards.gd")
var failures := []
var counts := {}
var data := {}
var group := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	counts[group] = counts.get(group, 0) + 1
	if not ok and failures.size() < 40:
		failures.append([group, what])

func craft(n := 1, seed_value := 93410, gear: Dictionary = {}) -> Battle:
	var b := Battle.new(n, seed_value, gear)
	b.begin_cards(13, 7, true)
	return b

func card_pool() -> void:
	group = "V01"
	check(Cards.CATALOG.size() == 26 and Cards.BASICS.size() == 8 and Cards.UTILITIES.size() == 10, "full catalog")
	check(Cards.candidates([], {}).is_empty(), "empty catalog no phantom card")
	check(Cards.candidates(["guard"], {"fan": [], "guard": [], "beam_pair": []}) == ["fan"], "missing pair: valid base only")
	check(Cards.candidates(["guard","guard_pair"], Cards.CATALOG).is_empty(), "no third draw")
	var tiny := Cards.new(13,7,0,3)
	check(tiny.thresholds == [1] and Cards.new(13,7,0,0).thresholds.is_empty(), "short or empty sortie")
	for preset in [{"power":6, "weapons":Battle.WEAPONS, "energy":100}, {"energy":0}]:
		var ready := craft(1,24,preset)
		check(ready.hull == 3 and ready.cards.options(ready) == Cards.OPENING, "valid at full hull, full or empty gear")
		var available := ready.cards.enabled_utility(ready)
		check("repair" not in available and ("cell" in available) == (ready.energy < 100), "applicability")
	for n in [1,2,5]:
		var cap := craft(n)
		cap.cards.event_preference = "squad"
		cap.next_flight = 3
		select(cap, "fan")
		for i in 30: cap.spawn_enemy(0, .5, 0, i + 100)
		cap.push_flight(0, 1)
		cap.stage_time = 1
		cap.spawn_pending()
		check(cap.enemies.live.size() == 30 and cap.enemies.missed > 0 and cap.cards.event_state == "canceled", "full enemy pool cancels goal")
	var seen := {}
	for n in [1, 2, 5, 6, 50, 100]:
		for seed_value in 100:
			var b := Battle.new(n, seed_value)
			b.begin_cards(13, 7, false, true)
			var c := b.cards
			var options := c.options(b)
			check(options == c.offer and options.size() == 3 and Cards.NEW_BASICS[posmod(n - 2, Cards.NEW_BASICS.size())] in options and options[2] == "guard",
				"preflight offer grouped")
			check(b.blocked() and b.clock == 0.0 and b.cards.issued == 1, "only one later in-flight cutoff")
			for base in Cards.BASICS:
				c.picks.assign([base])
				b.hull = 2
				var pairs := c.options(b)
				check(pairs == c.options(b) and pairs.size() == 3 and pairs[0] == base + "_pair" and base not in pairs 					and pairs[1] in Cards.BASICS and pairs[2] in c.enabled_utility(b), "stable pair " + str(base))
				for id in pairs: seen[id] = true
			check(b.config == Battle.Routes.stage(n, seed_value), "RNG isolation")
	check(seen.size() == Cards.CATALOG.size(), "all twenty-six entries reachable")

func state(b: Battle) -> Array:
	return [b.phase, b.phase_time, b.clock, b.stage_time, b.economy_seconds, b.economy_credit,
		b.next_flight, b.pending, b.spawn_serial, b.body_serial, b.drop_index, b.balance, b.boss_seconds, b.blank_peak,
		b.loadout(), b.player, b.cannon, b.secondary, b.invincible, b.pulse_age,
		b.pulse_serial, b.combo, b.chain_left, b.drops, b.lasers, b.enemies.live, b.effects.live,
		b.hostile.live, b.friendly.live, b.damage_by, b.cards.beam_left, b.cards.event_state, b.cards.deadline,
		b.cards.picks, b.cards.offer, b.cards.special_left].duplicate(true)

func timeline(fps: int) -> Array:
	var b := craft()
	b.invincible = 99
	var c := b.cards
	var result := []
	for frame in 65 * fps:
		b.advance(1.0 / fps, Vector2.ZERO, Battle.HOME)
		if c.offer.is_empty():
			continue
		result.append([b.next_flight, roundi(b.clock * 120)])
		check(b.balance == 0.0 and b.phase == "waves", "no catch-up")
		var before := state(b)
		for i in 10 * fps:
			b.advance(1.0 / fps, Vector2.ONE, Vector2(130, 285))
		check(before == state(b) and not b.use_super(), "10 s freeze")
		var turn := c.picks.size() + 1
		var id := "beam" if turn == 1 else "beam_pair"
		check(not b.choose_card(12, 7, turn, id) and not b.choose_card(13, 6, turn, id)
			and not b.choose_card(13, 7, turn - 1, id) and not b.choose_card(13, 7, turn, "absent"), "stale choice")
		check(b.choose_card(13, 7, turn, id) and not b.choose_card(13, 7, turn, id), "one choice")
		var frozen := b.clock
		check(not b.blocked() and b.clock == frozen, "immediate unfreeze without retroactive time")
		b.advance(Battle.STEP, Vector2.ZERO, Battle.HOME)
		check(is_equal_approx(b.clock - frozen, Battle.STEP), "single resumed tick")
		if turn == 2: break
	check(result.size() == 2 and result[0][0] >= int(c.thresholds[0]) and result[1][0] >= int(c.thresholds[1]), "schedule thresholds")
	return result

func schedule() -> void:
	group = "V02"
	var first := timeline(30)
	data.triggers = first
	for fps in [60, 120]:
		check(first == timeline(fps), "fps invariance")
	var b := craft()
	b.cards.saw_target = true
	b.next_flight = int(b.cards.thresholds[0])
	b.shot(b.hostile, b.player - Vector2(0, 50), Vector2(0, 149), 0)
	b.advance(.05, Vector2.ZERO, Battle.HOME)
	check(not b.cards.frozen(), "predicted danger")
	b.hostile.clear()
	b.laser(b.player.x, 12, .9, 82)
	b.advance(.05, Vector2.ZERO, Battle.HOME)
	check(not b.cards.frozen(), "laser")
	b.lasers.clear()
	b.energy = 100
	check(b.use_super(), "pulse")
	b.advance(.05, Vector2.ZERO, Battle.HOME)
	check(not b.cards.frozen(), "pulse lock")
	b.pulse_age = -1
	b.next_flight = b.flights.size()
	b.config.gate = 0
	b.pending.clear()
	b.enemies.clear()
	b.advance(.05, Vector2.ZERO, Battle.HOME)
	check(b.phase == "waves" and b.cards.frozen() and "warning" not in b.sounds, "offer before entry")
	check(b.choose_card(13, 7, 1, "guard"), "short route pick")
	b.advance(.05, Vector2.ZERO, Battle.HOME)
	check(b.phase == "entry" and not b.cards.frozen() and b.sounds.count("warning") == 1, "no double offer in short route")
	b = craft()
	b.cards.saw_target = true
	b.next_flight = int(b.cards.thresholds[0])
	b.hull = 1
	b.shot(b.hostile, b.player, Vector2.ZERO, 0)
	b.advance(Battle.STEP, Vector2.ZERO, Battle.HOME)
	check(b.phase == "crash" and b.cards.offer.is_empty(), "crash before offer")

func select(b: Battle, id: String) -> void:
	b.cards.offer = [id] # 定靶实验用确定配置；自然候选由 V01 单独检查。
	check(b.choose_card(13, 7, b.cards.picks.size() + 1, id), "choose " + id)

func power_tests() -> void:
	group = "V04"
	var b := craft()
	select(b, "fan")
	for i in 3:
		b.cannon = 0
		b.step_guns(Battle.STEP)
	check(b.friendly.live.size() == 5, "extra per third")
	for bullet in b.friendly.live.slice(3):
		check(is_equal_approx(absf(rad_to_deg(Vector2.UP.angle_to(bullet.v))), 19.0)
			and is_equal_approx(bullet.damage, Battle.Tuning.CANNON_DAMAGE[0] * .45), "fan angle and damage")
	select(b, "fan_pair")
	b.friendly.clear()
	for i in 6:
		b.cannon = 0
		b.step_guns(Battle.STEP)
	check(b.friendly.live.size() == 18 and is_equal_approx(absf(rad_to_deg(Vector2.UP.angle_to(
		b.friendly.live.back().v))), 10.0), "replaced fan")
	for i in 200:
		b.cannon = 0
		b.step_guns(Battle.STEP)
	check(b.friendly.live.size() == 180, "bounded friendly")
	b = craft()
	select(b, "beam")
	b.spawn_enemy(0, .5, 0, 1)
	b.spawn_enemy(0, .5, 0, 2)
	b.spawn_enemy(0, .5, 0, 3)
	b.enemies.live[1].armed = true
	b.enemies.live[2].armed = true
	b.enemies.live[1].p.y = 95.0
	b.enemies.live[2].p.y = 95.0
	b.enemies.live[1].hp = 1.0
	b.cards.beam_left = 0
	b.step_guns(Battle.STEP)
	check(b.enemies.live.size() == 2 and is_equal_approx(b.enemies.live[0].hp, 36)
			and is_equal_approx(b.enemies.live[1].hp, 28), "beam armed only / recycled slot")
	select(b, "beam_pair")
	b.change_phase("boss")
	b.boss_hp = 80
	b.boss_position = Vector2(200, 200)
	b.cards.beam_left = 0
	b.step_guns(Battle.STEP)
	check(b.boss_hp == 80, "entry invulnerable")
	b.boss_vulnerable = true
	b.cards.beam_left = 0
	b.step_guns(Battle.STEP)
	check(b.boss_hp == 66, "two lines capped at 14")
	b.step_guns(Battle.STEP)
	check(b.boss_hp == 66, "cooldown respected")
	b = craft()
	select(b, "guard")
	b.shot(b.hostile, b.player, Vector2.ZERO, 0)
	b.shot(b.hostile, b.player, Vector2.ZERO, 0)
	b.step_shots(Battle.STEP)
	check(b.hull == 3 and b.cards.blocks == 1 and b.invincible == Battle.Tuning.INVULN, "one shield for two collisions")
	select(b, "guard_pair")
	b.invincible = 0
	for dx in [63, 65]:
		b.shot(b.hostile, b.player + Vector2(dx, 0), Vector2.ZERO, 0)
	b.damage_player("laser")
	b.step_lasers(Battle.STEP)
	check(b.hull == 3 and b.cards.blocks == 2 and b.hostile.live.size() == 1 and b.energy == 0
		and b.economy_credit == 0 and b.score == 0, "64 px shield shockwave")
	b.invincible = 0
	b.damage_player("contact")
	check(b.hull == 2, "shield gone")
	check(b.loadout() == {"power": 1, "weapons": [], "energy": 0}, "temporary only")
	b = craft()
	select(b, "guard")
	select(b, "guard_pair")
	b.laser(b.player.x, 16, 0, 102)
	b.shot(b.hostile, b.player + Vector2(63, 0), Vector2(160,0), 0)
	b.step_lasers(Battle.STEP)
	check(b.cards.blocks == 1 and b.hostile.live.is_empty() and b.lasers.size() == 1, "laser break clears nearby shots in same fixed step")
	b = craft(1, 8, {"power": 6, "weapons": Battle.WEAPONS, "energy": 75})
	select(b, "beam")
	select(b, "fan")
	for i in 400:
		b.advance(Battle.STEP, Vector2.ZERO, Battle.HOME)
	check(b.power == 6 and b.weapons == Battle.WEAPONS and b.beam_on and b.cards.picks == ["beam","fan"], "both with old weapons")

func dummy(b: Battle, x: float, y: float, id: int) -> void:
	b.spawn_enemy(0, .5, 0, id)
	var e: Dictionary = b.enemies.live.back()
	e.p = Vector2(x, y)
	e.x = x
	e.age = -500
	e.hp = 1e8
	e.max_hp = e.hp
	e.armed = true
	e.shooter = false
	e.speed = 0.0

func ranges() -> void:
	group = "V04_ranges"
	data.ranges = []
	for preset in [1, 6]:
		var gear := {"power": preset, "weapons": Battle.WEAPONS if preset == 6 else [], "energy": 0}
		for scene in ["single", "six", "boss", "boss_close"]:
			for path in [[], ["fan"], ["beam"], ["guard"], ["rocket"], ["arc"], ["fan", "fan_pair"], ["beam", "beam_pair"], ["guard", "guard_pair"], ["rocket", "rocket_pair"], ["arc", "arc_pair"]]:
				var b := craft(1, 93410, gear)
				for id in path: select(b, id)
				if scene.begins_with("boss"):
					b.change_phase("boss")
					b.boss_vulnerable = true
					b.boss_position = Vector2(200, 310 if scene == "boss_close" else 182)
					b.boss_hp = 1e8
					b.boss_max = b.boss_hp
				else:
					dummy(b, 200, 210, 0)
					if scene == "six":
						for p in [Vector2(200, 120), Vector2(110, 291), Vector2(290, 291), Vector2(138, 355), Vector2(262, 355)]:
							dummy(b, p.x, p.y, b.enemies.live.size())
				for tick in 1200:
					b.step_effects(Battle.STEP)
					b.step_guns(Battle.STEP)
					b.step_shots(Battle.STEP)
					b.sounds.clear()
				var total := 0.0
				for amount in b.damage_by.values(): total += float(amount)
				check(total > 0 and b.friendly.peak <= 180, "dps sample")
				data.ranges.append({"targets": scene, "power": preset, "picks": path, "dps": total / 10.0,
					"damage_by": b.damage_by, "peak": b.friendly.peak})

func event_tests() -> void:
	group = "V04_event"
	for outcome in ["success", "escape", "timeout"]:
		var b := craft()
		select(b, "fan")
		b.next_flight = 3
		b.push_flight(0, 1)
		b.stage_time = 1
		b.spawn_pending()
		var c := b.cards
		check(c.event_state == "active" and b.enemies.live.size() >= 3, "event squad")
		var team := b.enemies.live.size()
		var first: Dictionary = b.enemies.live.back()
		first.p.y = 102
		b.step_enemies(Battle.STEP)
		b.hit_enemy(team - 1, 500)
		b.spawn_enemy(0, .5, 0, 300)
		check(not c.marked(b.enemies.live.back()), "recycled slot not targeted")
		for i in team - 1:
			b.enemies.live[i].p.y = 105.0
		b.step_enemies(Battle.STEP)
		check(c.deadline > b.clock + 5.9, "timer starts after last armed")
		if outcome == "success":
			for i in range(team - 2, -1, -1):
				b.hit_enemy(i, 500)
			check(c.event_state == "success" and b.enemies.live.size() == 1, "early kill counted")
		elif outcome == "escape":
			b.enemies.live[0].p.y = 640.0
			b.step_enemies(Battle.STEP)
			check(c.event_state == "failed", "escaped target")
		else:
			b.clock = c.deadline + .01
			c.after_step(b)
			check(c.event_state == "failed", "time limit")
		check(b.hull == 3 and b.economy_credit <= 12 * team, "no bonus / penalty")

func contact() -> void:
	group = "碰撞"
	var b := craft()
	# 敌我两端都未重叠，轨迹经过机腹。
	check(Battle.swept_hull(Vector2(-24,0), Vector2(26,0), 12, 1.2), "relative swept hit")
	check(not Battle.swept_hull(Vector2(-24,15), Vector2(26,15), 12, 1.2), "fails wide visual wing only")
	b.spawn_enemy(0, .5, 0, 3)
	var e := b.enemies.live[0]
	e.p = b.player
	e.prev = e.p
	b.step_contact(b.player, b.boss_position, false)
	check(b.hull == 3 and b.contact_hits == 0, "unarmed")
	e.armed = true
	b.step_contact(b.player, b.boss_position, false)
	check(b.hull == 2 and e.hp == e.max_hp and b.score == 0 and b.economy_credit == 0, "visible little fighter costs one, no rewards")
	check(b.hits.size() == 1 and b.hits[0].begins_with("contact@") and b.effects.live.back().kind == "contact", "collision visual")
	b.invincible = 0
	b.step_contact(b.player, b.boss_position, false)
	check(b.hull == 2, "sustained overlap not retriggered")
	e.p = Vector2(48, 520)
	e.prev = e.p
	b.step_contact(b.player, b.boss_position, false)
	e.p = b.player
	e.prev = e.p
	select(b, "guard")
	b.step_contact(b.player, b.boss_position, false)
	b.damage_player("bullet")
	check(b.hull == 2 and b.cards.blocks == 1 and b.collision_serial == 2, "shield and same-step bullet share invulnerability")
	e.p = Vector2(b.player.x, 570)
	e.prev = b.player
	b.invincible = 0
	b.step_contact(b.player, b.boss_position, false)
	check(b.contact_hits == 2, "off-field enemy suppressed")
	b.enemies.clear()
	b.change_phase("entry")
	b.boss_position = b.player
	b.step_contact(b.player, b.boss_position, false)
	check(b.hull == 2, "entry excluded")
	b.change_phase("boss")
	b.boss_hp = 100
	b.step_contact(b.player, b.boss_position, false)
	check(b.hull == 2, "boss not vulnerable")
	b.boss_vulnerable = true
	b.step_contact(b.player, b.boss_position, true)
	check(b.hull == 1 and b.hits.back().begins_with("boss@") and b.boss_hp == 100, "boss belly overlap")
	b.change_phase("crash")
	b.invincible = 0
	b.step_contact(b.player, b.boss_position, true)
	check(b.hull == 1, "death state exempt")
	for type in [0, 3, 7, 8, 11]:
		b = craft()
		b.spawn_enemy(type, .5, 0, type)
		e = b.enemies.live[0]
		e.armed = true
		e.p = b.player + Vector2(20,0)
		e.prev = e.p
		b.player += Vector2(40,0)
		b.step_contact(b.player - Vector2(40,0), b.boss_position, false)
		check(b.hull == 2, "swept past type %d" % type)

func additional_cards() -> void:
	group = "V04_B"
	var b := craft()
	dummy(b,200,450,71)
	dummy(b,340,152,88)
	b.enemies.live[1].elite = true
	select(b,"rocket")
	b.cards.fire_rocket(b)
	check(b.friendly.live.size() == 1 and b.friendly.live[0].target == b.enemies.live[1].serial and b.friendly.live[0].damage == 14.0, "prefer elite")
	select(b,"rocket_pair")
	b.friendly.clear()
	b.cards.fire_rocket(b)
	check(b.friendly.live.size() == 2 and b.friendly.live[0].target != b.friendly.live[1].target, "distinct homing pair")
	b.enemies.clear()
	b.friendly.clear()
	b.cards.fire_rocket(b)
	check(b.friendly.live.is_empty(), "cannot stockpile without target")
	b = craft()
	dummy(b,100,260,1)
	dummy(b,290,260,1)
	var older := int(b.enemies.live[0].serial)
	var newer := int(b.enemies.live[1].serial)
	b.enemies.live[1].elite = true
	check(older != newer, "repeatable pattern seed is not a body id")
	b.shot(b.friendly,b.player,Vector2.UP * 200,1,14,0,"rocket",older)
	b.step_shots(Battle.STEP)
	check(b.friendly.live[0].target == older and b.friendly.live[0].aim < -PI / 2,
		"reused flight pattern cannot redirect a live lock to a new reinforcement")
	b.enemies.remove(0)
	b.friendly.live[0].retarget = 0.0
	b.step_shots(Battle.STEP)
	check(b.friendly.live[0].target == newer and b.friendly.live[0].aim > -PI / 2,
		"lost target legitimately reacquires by unique id")
	b.friendly.clear()
	b.enemies.clear()
	select(b,"arc")
	for i in 4:
		dummy(b,200 + 30 * i,450 - 15 * i,200 + i)
		b.enemies.live[i].hp = 11
	b.cards.fire_arc(b)
	check(b.enemies.live[0].hp == 2 and b.enemies.live[1].hp == 5 and b.enemies.live[2].hp == 11, "jump to a neighbor")
	select(b,"arc_pair")
	b.cards.fire_arc(b)
	check(b.enemies.live.size() == 2 and b.enemies.live[0].hp == 6 and b.enemies.live[1].hp == 6, "chain ignores recycled slot")
	b = craft()
	select(b,"fan")
	select(b,"focus")
	b.boss_hp = 100
	b.boss_max = 100
	b.boss_position = Vector2(200,175)
	b.change_phase("boss")
	b.boss_vulnerable = true
	b.shot(b.friendly,b.boss_position,Vector2.ZERO,0,10)
	b.step_shots(Battle.STEP)
	b.shot(b.friendly,b.boss_position,Vector2.ZERO,1,10)
	b.step_shots(Battle.STEP)
	check(is_equal_approx(b.boss_hp,79.2), "focus cannon, not missile")
	b = craft()
	select(b,"fan")
	select(b,"cadence")
	b.cannon = 0
	b.step_guns(Battle.STEP)
	check(is_equal_approx(b.cannon + Battle.STEP, Battle.Tuning.CANNON_INTERVAL[0] * .94), "cadence only")
	b = craft()
	select(b,"fan")
	select(b,"precision")
	b.cannon = 0
	b.step_guns(Battle.STEP)
	check(is_equal_approx(Vector2(b.friendly.live[0].v).length(),Battle.Tuning.CANNON_SPEED * 1.12), "speed, not dps")
	b = craft()
	select(b,"guard")
	select(b,"buffer")
	b.damage_player()
	check(is_equal_approx(b.invincible, Battle.Tuning.INVULN), "buffer not added to shield")
	b.invincible = 0
	b.damage_player()
	check(is_equal_approx(b.invincible, Battle.Tuning.INVULN + .25), "buffer hull protection")
	b = craft()
	select(b,"guard")
	b.hull = 2
	select(b,"repair")
	check(b.hull == 3 and b.cards.repaired, "one point repaired")
	b = craft()
	select(b,"guard")
	b.energy = 91
	select(b,"cell")
	check(b.energy == 100 and b.loadout().energy == 100 and b.cards.energy_supplied == 9, "cell capped, carries only energy")
	b = craft()
	select(b,"guard")
	select(b,"recycle")
	b.energy = 100
	check(b.use_super(), "pulse for refund")
	for i in 160: b.step_pulse(Battle.STEP)
	b.cards.end_pulse(b)
	check(b.energy == 12 and b.cards.energy_supplied == 12, "refund at most once per completed pulse")
	b = craft()
	select(b,"guard")
	select(b,"reach")
	b.energy = 100
	b.use_super()
	for i in 106: b.step_pulse(Battle.STEP)
	check(is_equal_approx(b.pulse_radius, Battle.Tuning.PULSE_RADIUS * 1.1), "pulse enlarged logic")
	b = craft()
	select(b,"guard")
	select(b,"escort")
	b.cards.fire(b,.2)
	check(b.friendly.live.size() == 2 and b.friendly.live[0].damage == 5 and b.weapons.is_empty(), "temporary escort, not equipped wing")
	b = craft()
	select(b,"guard")
	select(b,"magnet")
	b.drops.append({"kind":"power","age":.17,"p":b.player - Vector2(57,0)})
	b.step_drops(.1)
	check(float(b.drops[0].p.x) > b.player.x - 45, "early magnet pull")
	b.drops.clear()
	b.drop_index = b.config.drops.size()
	check("magnet" not in b.cards.enabled_utility(b), "magnet excluded without drops")
	# 即将越界的定时分裂弹与锁定弹不能误导触发时序。
	b = craft(3)
	b.pattern(Vector2(200,197),8,PI/2,200,true)
	check(b.hostile.live.any(func(v): return v.type == 2 and v.split > 0), "boss 3 edge split seeds")
	b = craft(4)
	b.shot(b.hostile,Vector2(165,224),Vector2(0,128),3)
	for i in 175: b.step_shots(Battle.STEP)
	check(not Vector2(b.hostile.live[0].lock).is_finite(), "steering stage has no terminal reticle")
	for i in 10: b.step_shots(Battle.STEP)
	var lock: Vector2 = b.hostile.live[0].lock
	b.player.x = 281
	var heading: Vector2 = b.hostile.live[0].v
	b.step_shots(Battle.STEP)
	check(lock.is_finite() and lock == b.hostile.live[0].lock and heading == b.hostile.live[0].v,"end marker from fixed trajectory")

func event_b() -> void:
	group = "V04_event_B"
	# 用真正生成的编队、出弹函数与伤害路由。没有额外敌机。
	var b := craft(3)
	select(b,"fan")
	b.next_flight = 7
	b.push_flight(0,1)
	b.stage_time = 1
	b.spawn_pending()
	for enemy in b.enemies.live: enemy.p.y = 108
	b.step_enemies(Battle.STEP)
	var c := b.cards
	check(c.event_kind == "elite" and c.event_state == "active" and c.deadline > b.clock + 7.95 and c.members.size() == 1,
		"elite beam only after first live elite is armed")
	b.next_flight = int(c.thresholds[1])
	c.issued = 1
	b.clock = c.deadline - 1.0
	c.after_step(b)
	check(c.offer.is_empty() and c.event_state == "active", "second draft does not truncate elite timer")
	for i in b.enemies.live.size():
		if c.marked(b.enemies.live[i]):
			b.hit_enemy(i, 2000, "laser")
			break
	check(c.event_state == "success" and b.economy_credit < 100, "regular killed elite, no bonus")
	for collision in [false,true]:
		b = craft(2)
		select(b, "guard")
		b.next_flight = 3
		b.push_flight(0, 1)
		b.stage_time = 1
		b.spawn_pending()
		c = b.cards
		check(c.event_kind == "dodge" and c.deadline < 0, "not until first live projectile")
		for enemy in b.enemies.live:
			enemy.p.y = 130
			enemy.age = 1.0
			enemy.fire = 0.0
			enemy.shooter = true
		b.step_enemies(Battle.STEP)
		check(c.deadline > b.clock + 5.95 and not b.hostile.live.is_empty(), "six seconds from actual shot")
		if collision: b.damage_player("contact")
		b.clock = c.deadline + .01
		c.after_step(b)
		check(c.event_state == ("failed" if collision else "success") and b.hull == 3 and b.score == 0,
			"shield hit counts / no penalty")

func new_ordnance() -> void:
	group = "V3.1 projectile"
	var b := craft()
	select(b, "bank")
	b.cards.fire_specials(b, .13)
	check(b.friendly.live.size() == 1 and b.friendly.live[0].type == Cards.SHOT_BANK, "one seed before evolution")
	b.friendly.clear()
	select(b, "bank_pair")
	b.cards.fire_specials(b, .13)
	check(b.friendly.live.size() == 2 and b.friendly.live[0].v.x * b.friendly.live[1].v.x < 0, "two lanes after evolution")
	b.friendly.clear()
	b.shot(b.friendly, Vector2(20.5,420),Vector2(-360,-385),Cards.SHOT_BANK,16,0,"bank")
	b.step_shots(Battle.STEP)
	check(b.friendly.live[0].bounced and b.friendly.live[0].v.x > 0 and b.friendly.live[0].damage == 20.0, "reflection changes direction and impact")
	b.step_shots(Battle.STEP)
	check(b.friendly.live[0].damage == 20.0, "reflection modifier only once")
	b = craft()
	select(b, "leaf")
	dummy(b,303,299,98)
	b.enemies.live[0].hp = 100.0
	b.shot(b.friendly, Vector2(200,507),Vector2(30,-480),Cards.SHOT_LEAF,11,0,"leaf")
	for i in 80: b.step_shots(Battle.STEP)
	check(b.enemies.live[0].hp == 89.0 and not b.friendly.live[0].returning, "outbound clips one time")
	for i in 78: b.step_shots(Battle.STEP)
	check(b.enemies.live[0].hp == 78.0 and b.friendly.live[0].returning, "returns and tags once")
	for i in 54: b.step_shots(Battle.STEP)
	check(b.friendly.live.is_empty() and b.enemies.live[0].hp == 78.0, "no loop")
	b = craft()
	select(b, "pod")
	for offset in [0.0, 20.0, 45.0]:
		dummy(b,200 + offset,315,int(offset))
		b.enemies.live.back().hp = 100
	b.shot(b.friendly, Vector2(200,340),Vector2(0,-397),Cards.SHOT_POD,20,.52,"pod")
	for i in 8: b.step_shots(Battle.STEP)
	check(b.friendly.live.is_empty() and b.enemies.live[0].hp < 85 and b.enemies.live[1].hp < 95
		and b.enemies.live[2].hp == 100, "limited impact splash and removes one pod")
	select(b, "pod_pair")
	b.pod_burst(Vector2(200,315),24)
	check(b.enemies.live[2].hp < 100 and b.economy_credit == 0, "larger splash without phantom credit")
	check(Progress.launch_gear({"phase":"clear","stage":1},2,{"power":6}).is_empty(),"fresh launch disregards receipt")
	check(Progress.launch_gear({"phase":"flight","stage":2},2,{"power":5,"energy":34,"weapons":["laser"]}).power == 5,"old archive readable")
	for n in [1,2,3,4,5,6,10,50,100]:
		var r := Battle.Routes.stage(n,93410)
		check(r.flights.size() == (16 if n <= 5 else (14 if n % 5 == 0 else 13)), "active extended flights " + str(n))
		check(r.drops[7][0] == 66 and r.drops[8][0] == 74 and r.gate > r.flights.back()[0], "paced pickups and natural entry")

func warnings() -> void:
	group = "V04_boss"
	for n in [1,2,5,6,10,20,50,100]:
		var b := craft(n)
		for side in [38.0, 200.0, 362.0]:
			for skill in b.config.skills:
				b.change_phase("boss")
				b.boss_vulnerable = true
				b.boss_hp = b.boss_max
				b.boss_phase = 3 if n % 5 == 0 else 2
				b.hostile.clear()
				b.enemies.clear()
				b.lasers.clear()
				b.player = Vector2(side, 500)
				b.burst_count = 0
				b.pending_skill = int(skill)
				b.warning = .86 if skill in [3, 13] else .66
				b.warning_x = clampf(side, 44, 356)
				b.aim = Vector2(200, 202).angle_to_point(b.player)
				var lanes: Array = b.warning_lanes()
				var expected_origin := b.telegraph_origin()
				var seconds := b.warning
				while b.pending_skill >= 0 and b.phase_time < 1.0:
					b.phase_time += Battle.STEP
					b.step_boss(Battle.STEP)
				check(b.pending_skill < 0 and b.phase_time >= seconds - .001, "visible warmup")
				if skill in [3, 13]:
					check(lanes.size() == b.lasers.size(), "predicted lane count")
					var escape := false
					for x in range(38, 363, 4):
						if absf(x - side) > Battle.Tuning.PLAYER_SPEED * seconds * .6: continue
						var safe := true
						for lane in lanes:
							if absf(float(x) - lane.x) <= lane.width * .5 + absf(lane.drift) * (lane.warmup + .34) + 10.0:
								safe = false
						if safe: escape = true
					check(escape, "movable escape lane")
					for i in lanes.size():
						var actual: Dictionary = b.lasers[i]
						check(actual.x == lanes[i].x and actual.width == lanes[i].width and actual.drift == lanes[i].drift, "predicted coverage")
				elif skill == 0 and not b.hostile.live.is_empty():
					check(expected_origin.distance_to(b.hostile.live[0].p) < 1.2, "anticipated fan source")
					check(b.hostile.live.size() == 7, "fan count")

func business() -> void:
	group = "V05"
	for case in ["pick", "death", "retry", "record"]:
		var m := Model.new()
		m.state = m.fresh()
		m.start_mission()
		var store := Store.new()
		store.folder = "user://sky_v3_" + case
		var balance := int(m.state.profile.coins)
		var done := int(m.state.profile.arcade_completed)
		check(m.camp_goals.start_activity("play_sky"), "open")
		var a: Dictionary = m.state.camp.activity
		var old := {"power": 3, "weapons": ["wing", "laser"], "energy": 61}
		check(Progress.select_stage(a, 1, 1, old), "start original")
		var b := Battle.new(1, 93410, old)
		m.camp_goals.sky_run = b
		b.begin_cards(a.id, a.economy_attempt, true)
		b.next_flight = int(b.cards.thresholds[0])
		b.cards.saw_target = true
		b.advance(.05, Vector2.ZERO, Battle.HOME)
		check(not b.cards.offer.is_empty(), "pending choices")
		b.economy_credit = 100
		b.economy_seconds = 15
		b.score = 78
		if case == "record":
			check(store.save(m.state), "in-flight save")
			var loaded = store.load_state()
			check(loaded is Dictionary and loaded.camp.activity.phase == "flight" and loaded.camp.activity.loadout == old
				and loaded.camp.activity.sky_version == 1 and not loaded.camp.activity.has("cards"), "legacy flight header")
			if loaded is Dictionary:
				var gear: Dictionary = loaded.camp.activity.loadout
				var restarted := Battle.new(1, 93410, gear)
				check(restarted.loadout() == old and restarted.clock == 0 and loaded.profile.coins == balance, "full sortie restart")
			continue
		var won: bool = case == "death"
		if won:
			check(b.choose_card(a.id, a.economy_attempt, 1, "fan"), "valid choice")
			b.change_phase("boss")
			b.boss_vulnerable = true
			b.boss_hp = 1
			b.hit_boss(1)
			check(b.phase == "death", "boss death")
		var due := Progress.Registry.quote("play_sky", b.economy_credit, int(b.economy_seconds * 1000), 1 if won else 0)
		if case == "retry":
			m.economy_persist = func(): return false
			var profile: Dictionary = m.state.profile.duplicate(true)
			m.camp_goals.stop_activity()
			check(m.state.profile == profile and m.camp_goals.sky_run == b and m.state.camp.activity.phase == "flight"
				and b.cards.offer.size() == 3, "exit save rollback retains choices")
			m.economy_persist = Callable()
		m.camp_goals.stop_activity()
		check(m.camp_goals.sky_run == null and m.state.camp.activity.is_empty(), "exit")
		check(m.state.profile.coins == balance + due and m.state.profile.arcade_completed == done + 1
			and m.state.camp.sky_progress.cleared == int(won) and m.state.camp.sky_progress.best_score == b.score, "one payment")
		m.camp_goals.stop_activity()
		check(m.state.profile.coins == balance + due and m.state.profile.arcade_completed == done + 1, "no double-exit")
		check(store.save(m.state), "committed disk save")
		var state_after = store.load_state()
		check(state_after is Dictionary and state_after.profile.coins == balance + due and state_after.camp.activity.is_empty(), "reload payment")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name() != "headless":
		quit(2)
		return
	card_pool()
	schedule()
	power_tests()
	contact()
	additional_cards()
	new_ordnance()
	ranges()
	event_tests()
	event_b()
	warnings()
	business()
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"groups": counts, "failures": failures, "data": data}, "\t"))
	f.close()
	print(counts, failures)
	quit(0 if failures.is_empty() else 1)
