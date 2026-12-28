extends SceneTree

# 萝卜空战 V4（经典雷电系）验收：
# - 六系互斥主武器（散射/激光/电浆/飞弹/回刃/棱镜）Lv1..Lv5 升级、满级过载与保留等级切系
# - 非吸附物理掉落（墙面反弹 + 底边一次轻弹，绝不自动飞向玩家）
# - 护航僚机 / 能量护盾 / 机体修复 / 脉冲电池 / 黄金勋章连拾 / 擦弹 / 补给运输艇
# - 更长关卡节奏 + 每 3 关首领（非首领关以决胜精英编队收尾）
# - 通关升空离场 → 3 秒半透明结算 → 自动进下关底部入场 + 降档继承；死亡正常弹窗重置

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Routes = Battle.Routes
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const Progress = preload("res://scripts/garden_guard/sky_progress.gd")
const Audio = preload("res://scripts/garden_guard/sky_audio.gd")
const Driver = preload("res://tests/sky_driver.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")

var failures: Array[String] = []
var assertions := 0
var clears: Array[Dictionary] = []
var perf := {}
var visible := false
var report_path := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)

func advance_for(run: Battle, seconds: float) -> void:
	var steps := int(round(seconds * 60.0))
	for index in range(maxi(1, steps)):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)

class Silent:
	var volume := .6
	func free_effect() -> AudioStreamPlayer:
		return null
	func play_effect(_player: AudioStreamPlayer, _stream: AudioStream, _pitch: float, _gain: float) -> void:
		pass

func check_generation() -> void:
	check(Routes.SHIPS.size() == 12 and Routes.FORMATIONS.size() == 18 and Routes.SKILLS.size() == 15,
		"content inventory")
	for stage in range(1, 16):
		var c := Routes.stage(stage, 7)
		check(bool(c.has_boss) == (stage % 3 == 0), "boss every 3rd stage: %d" % stage)
		check(bool(c.has_boss) or not c.finale_elites.is_empty(), "non-boss stage has finale elite squad: %d" % stage)
		check(c.drops.is_empty() and not c.cargo_waves.is_empty(), "no thin-air drops; enemy cargo waves configured: %d" % stage)
		check(c.carriers.size() == 2, "two supply carriers per stage: %d" % stage)
		check(c.gate >= 92.0 and c.gate <= 135.0, "extended stage length in tuned band: %d (%.1f s)" % [stage, c.gate])
	for stage in [7, 9, 15, 20, 50, 100, 10000]:
		for seed_value in [2, 337, 48050, 566932]:
			var config := Routes.stage(stage, seed_value)
			check(config == Routes.stage(stage, seed_value), "deterministic generation %d" % stage)
			check(bool(config.has_boss) == (stage % 3 == 0) and config.skills.size() >= 4, "boss schedule and skills %d" % stage)
			var unique := {}
			for skill in config.skills:
				unique[skill] = true
			check(unique.size() == config.skills.size(), "distinct skill combination")
			var schedule := Routes.arrivals(config)
			check(schedule.size() >= 60 and schedule.size() <= 210, "extended formation density budget")
			check(config.gate > schedule.back()[0] and config.gate < 140.0, "bounded waves and gate")
			for event in schedule:
				check(event[1] in range(12) and event[2] > .05 and event[2] < .95, "valid unit and entry lane")
	var custom := Routes.stage(21, 86, 44, [2, 5, 9], [2, 8], [3], [0, 1, 3, 8], ["super"])
	check(custom.theme == 3 and custom.flights.all(func(f): return f[1] in [2, 8])
		and custom.skills.all(func(k): return k in [0, 1, 3, 8])
		and custom.cargo_waves.values().has("super"),
		"custom pools are honored")

func formation_sizes() -> void:
	for index in range(Routes.CAMPAIGN.size()):
		var config := Routes.stage(index + 1, 7)
		for entry in config.flights:
			var size: int = entry[2].size()
			check(size >= 2 and size <= 12, "hand formation size %d" % index)
			check(size >= 5 or int(entry[1]) >= 16, "opening formation stays small")
		var gaps := []
		for entry in config.flights:
			gaps.append(float(entry[0]))
		for index2 in range(1, gaps.size()):
			check(gaps[index2] - gaps[index2 - 1] >= 3.4, "formation spacing keeps a readable beat")

func raiden_rules() -> void:
	# 1. 无自动掉弹 + 非吸附物理掉落 + 击杀载弹敌机才爆补给。
	var drift := Battle.new(1, 7)
	drift.flights = [[999.0, 0, []]]
	drift.next_flight = 0
	drift.config.gate = 1.0e9
	drift.carrier_index = drift.config.carriers.size()
	drift.invincible = 1.0e9
	drift.player = Vector2(70.0, 500.0)
	for _tick in range(1200):
		drift.empty_clock = 0.0
		drift.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(drift.phase == "waves" and drift.drops.is_empty(), "no automatic thin-air weapon drops spawn without killing enemies")
	drift.spawn_enemy(0, .75, 0.0, 1, -1, false, "laser")
	var scout = drift.enemies.live.back()
	scout.p = Vector2(310.0, 180.0)
	scout.armed = true
	drift.hit_enemy(0, 9999.0, "test")
	check(drift.drops.size() == 1 and drift.drops[0].kind == "laser", "killing marked cargo enemy drops weapon capsule")
	for _tick2 in range(120):
		drift.empty_clock = 0.0
		drift.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(drift.weapon == "spread" and drift.drops.size() == 1 and drift.drops[0].p.x > 160.0,
		"drops never home toward player without manual pickup")

	# 2. 六系主武器升级、满级过载与经典雷电「保留等级切换武器系」。
	var arm := Battle.new(1, 7)
	arm.next_flight = arm.flights.size()
	arm.config.gate = 1.0e9
	arm.invincible = 1.0e9
	check(arm.weapon == "spread" and arm.power == 1, "starts with spread Lv1")
	arm.collect({"kind": "laser"})
	check(arm.weapon == "laser" and arm.power == 1 and arm.weapon_switches == 1, "switching weapon preserves Lv1")
	for _step in range(4):
		arm.collect({"kind": "laser"})
	check(arm.weapon == "laser" and arm.power == 5, "same weapon upgrades up to Lv5")
	var score_before := arm.score
	arm.collect({"kind": "laser"})
	check(arm.power == 5 and arm.overdrive > 3.0 and arm.overdrive_count == 1 and arm.score == score_before + Tuning.OVERDRIVE_SCORE,
		"same weapon at Lv5 triggers Overdrive bonus")
	# 满级激光吃散射：激光立即消失，切换为满级散射！
	arm.collect({"kind": "spread"})
	check(arm.weapon == "spread" and arm.power == 5 and "laser" not in arm.weapons and not arm.beam_on,
		"classic Raiden switch: max laser eating spread replaces laser with max spread")
	# 逐个验证剩余 4 系武器也能保留等级切入并真实输出伤害。
	for w in ["plasma", "missile", "blade", "prism", "laser", "spread"]:
		arm.collect({"kind": w})
		arm.cannon = 0.0
		check(arm.weapon == w and arm.power == 5, "switch preserves Lv5 for " + w)
		arm.enemies.clear()
		arm.spawn_enemy(3, .5, 0.0, 1)
		var target = arm.enemies.live.back()
		target.p = Vector2(200, 260)
		target.x = 200
		target.speed = 0.0
		target.armed = true
		target.fire = 999.0
		arm.player = Vector2(200, 500)
		var hp_before: float = target.hp
		advance_for(arm, 0.85)
		check(arm.enemies.live.is_empty() or float(arm.enemies.live[0].hp) < hp_before - 40.0,
			"weapon deals real combat damage: " + w)

	# 3. 辅助道具独立不替换主武器，护盾抵伤，方案A一击扣命重置Lv1+爆残骸胶囊+满脉冲，1UP加命，勋章连拾与漏捡重置。
	var sup := Battle.new(1, 7)
	sup.next_flight = sup.flights.size()
	sup.config.gate = 1.0e9
	sup.carrier_index = sup.config.carriers.size()
	sup.collect({"kind": "plasma"})
	for _p in range(4):
		sup.collect({"kind": "plasma"})
	check(sup.weapon == "plasma" and sup.power == 5, "plasma Lv5")
	sup.collect({"kind": "wing"})
	sup.collect({"kind": "wing"})
	sup.collect({"kind": "shield"})
	sup.collect({"kind": "super"})
	check(sup.weapon == "plasma" and sup.power == 5 and sup.wing_count == 2 and sup.shield == 1 and sup.energy == 100,
		"utility drops stack independently without replacing primary weapon")
	sup.damage_player("test")
	check(sup.lives == 3 and sup.shield == 0 and sup.power == 5 and sup.invincible > 0.5,
		"shield absorbs hit without losing life or weapon power")
	# 方案 A：无盾满级受击直接扣 1 条命、重置 Lv1、弹出 1 枚同系强化胶囊并补满脉冲！
	sup.invincible = 0.0
	sup.energy = 10
	sup.drops.clear()
	sup.damage_player("test")
	check(sup.lives == 2 and sup.power == 1 and sup.wing_count == 0 and sup.energy == 100
		and sup.respawn_state == "explode"
		and sup.drops.size() == 1 and sup.drops[0].kind == "plasma"
		and sup.drops[0].p.distance_to(sup.crash_pos) > 25.0,
		"Scheme A respawn: loses 1 life, enters crash explosion, resets to Lv1, refills pulse, ejects wreckage capsule")
	advance_for(sup, Tuning.RESPAWN_EXPLODE_TIME + 0.12)
	check(sup.respawn_state == "fly_in" and sup.player.y > Battle.HOME.y,
		"Scheme A respawn: new aircraft flies in from bottom edge after explosion")
	advance_for(sup, Tuning.RESPAWN_FLY_TIME + 0.08)
	check(sup.respawn_state.is_empty() and sup.player.distance_to(Battle.HOME) < 1.0 and sup.invincible >= 2.8,
		"Scheme A respawn: lands at HOME with 3s blinking invulnerability")
	sup.invincible = 0.0
	sup.collect({"kind": "life"})
	check(sup.lives == 3, "1UP pickup adds 1 reserve life")
	for _l in range(4):
		sup.collect({"kind": "life"})
	check(sup.lives == Tuning.LIVES_MAX, "1UP caps reserve lives at 5")
	sup.collect({"kind": "medal"})
	sup.collect({"kind": "medal"})
	check(sup.medals_collected == 2 and sup.medal_chain == 2, "medal chain builds on pickup")
	sup.spawn_drop("medal", Vector2(340.0, Battle.FIELD.end.y - 30.0), Vector2(0.0, 50.0))
	advance_for(sup, 1.35)
	check(sup.medal_chain == 0, "missed medal resets medal chain")

	# 4. 跨关继承：切关不降子弹、完整保留武器与僚机，残机继承且击破首领奖 +1 命（上限 5）。
	check(Progress.carry_gear({"power": 5, "weapons": ["laser", "wing2"], "energy": 80, "lives": 2}, false)
		== {"power": 5, "weapons": ["laser", "wing2"], "energy": 0, "lives": 2}, "non-boss clear preserves full Lv5 + wings + lives")
	check(Progress.carry_gear({"power": 4, "weapons": ["plasma", "wing"], "energy": 50, "lives": 2}, true)
		== {"power": 4, "weapons": ["plasma", "wing"], "energy": 0, "lives": 3}, "boss clear grants +1 reserve life")
	check(Progress.carry_gear({"power": 5, "weapons": ["spread"], "energy": 0, "lives": 5}, true)
		== {"power": 5, "weapons": ["spread"], "energy": 0, "lives": 5}, "boss clear 1UP caps at 5 lives")

	# 5. Boss 战阶段破甲掉武器胶囊 + 每 26 秒派出补给艇。
	var bsup := Battle.new(3, 93410, {"power": 1, "weapons": ["laser"], "energy": 0, "lives": 2})
	bsup.next_flight = bsup.flights.size()
	bsup.carrier_index = bsup.config.carriers.size()
	bsup.change_phase("boss")
	bsup.boss_vulnerable = true
	bsup.boss_hp = bsup.boss_max
	bsup.boss_position = Battle.BOSS_HOME
	bsup.invincible = 1.0e9
	bsup.cannon = 1.0e9
	bsup.boss_delay = 1.0e9
	bsup.drops.clear()
	bsup.hit_boss(bsup.boss_max * 0.55, "test")
	check(bsup.boss_phase == 2 and bsup.drops.any(func(d): return d.kind == "laser")
		and bsup.drops.filter(func(d): return d.kind == "medal").size() == 2,
		"boss phase break drops weapon upgrade capsule and 2 medals")
	bsup.boss_supply_cd = 0.05
	advance_for(bsup, 0.2)
	check(bsup.enemies.live.any(func(e): return bool(e.get("carrier", false))),
		"boss fight periodically dispatches a supply carrier drone")

	# 5. 通关升空离场与下关底部入场动画状态机。
	var trans := Battle.new(1, 7, {"power": 3, "weapons": ["laser"], "energy": 0}, true)
	check(trans.phase == "enter_fly" and trans.player.y > Battle.FIELD.end.y, "next stage starts below bottom edge")
	advance_for(trans, Tuning.ENTER_FLY_TIME + 0.1)
	check(trans.phase == "waves" and trans.player.distance_to(Battle.HOME) < 1.0, "enter_fly settles cleanly at HOME")
	trans.player = Vector2(130.0, 440.0)
	trans.begin_exit_fly()
	check(trans.phase == "exit_fly" and is_equal_approx(trans.player.x, 130.0), "exit_fly starts from exact controlled position")
	advance_for(trans, 0.3)
	check(is_equal_approx(trans.player.x, 130.0) and trans.player.y < 400.0, "exit_fly accelerates straight upward")
	advance_for(trans, 0.9)
	check(trans.phase == "won" and trans.player.y < Battle.FIELD.position.y, "exit_fly leaves top of screen and resolves to won")

func activation() -> void:
	var run := Battle.new(1, 93410)
	run.next_flight = run.flights.size()
	run.config.gate = 1.0e9
	run.invincible = 1.0e9
	run.spawn_enemy(0, .5, 0.0, 0)
	var enemy = run.enemies.live.back()
	enemy.p = Vector2(200, Battle.FIELD.position.y - 6)
	enemy.x = 200
	check(not enemy.armed, "enemy enters without a live hitbox")
	run.shot(run.friendly, Vector2(200, 200), Vector2(0, -980), 0, 20.0)
	for index in range(12):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(enemy.hp == enemy.max_hp, "bullets pass through an entering enemy")
	check(run.nearest(Vector2(200, 400)) < 0, "homing and chain ignore an entering enemy")
	var score := run.score
	run.hit_enemy(0, 99999.0, "pulse")
	check(run.score == score and run.economy_credit == 0, "entering enemy grants no score or credit")
	check(run.enemies.live.is_empty(), "entering enemy is discarded without a drop")

	var live := Battle.new(1, 93410)
	live.next_flight = live.flights.size()
	live.config.gate = 1.0e9
	live.invincible = 1.0e9
	live.spawn_enemy(0, .5, 0.0, 0)
	var armed = live.enemies.live.back()
	armed.p = Vector2(200, 150)
	armed.x = 200
	armed.speed = 0.0
	armed.fire = 1.0e9
	live.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(armed.armed and live.nearest(Vector2(200, 400)) == 0, "visible enemy joins combat")
	var before: float = armed.hp
	live.shot(live.friendly, Vector2(200, 260), Vector2(0, -520), 0, 12.0)
	for index in range(24):
		live.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(armed.hp == before - 12.0, "armed enemy takes bullet damage")

func player_rules() -> void:
	var run := Battle.new(1, 7)
	run.flights = [[999.0, 0, []]]
	run.next_flight = 0
	run.carrier_index = run.config.carriers.size()
	run.config.gate = 1.0e9
	check(run.hull == 3 and Tuning.HULL_MAX == 3, "three lives per sortie")
	run.advance(.1, Vector2.RIGHT, Vector2.INF)
	check(run.player.x > Battle.HOME.x + 24 and run.bank > 0, "keyboard response and banking")
	run.sounds.clear()
	run.damage_player("test")
	check(run.hull == 2 and run.respawn_state == "explode" and not run.player_controllable()
		and not run.player_vulnerable() and run.sounds.has("boss_boom")
		and run.effects.live.any(func(fx): return fx.kind == "debris"),
		"fatal hit triggers crash explosion with debris and blocks control during respawn")
	run.damage_player("test")
	run.damage_player("test")
	check(run.hull == 2, "explosion and respawn state prevent stacked hits")
	advance_for(run, 0.44)
	check(run.respawn_state == "explode" and run.crash_beats == 2, "secondary crash blasts fire during breakup")
	advance_for(run, 0.34)
	check(run.respawn_state == "fly_in" and run.player.y > Battle.HOME.y + 4.0,
		"replacement craft enters from bottom edge after explosion")
	for _tick in range(90):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		if run.respawn_state.is_empty():
			break
	check(run.respawn_state.is_empty() and run.player.distance_to(Battle.HOME) < 1.0
		and run.invincible >= 2.95 and run.invincible <= Tuning.RESPAWN_INVULN,
		"replacement craft arrives at HOME with exact 3-second invulnerability")
	run.damage_player("test")
	check(run.hull == 2, "3-second invulnerability prevents stacked hits after arrival")
	run.invincible = 0.0
	run.damage_player("test")
	check(run.hull == 1 and run.phase == "waves" and run.respawn_state == "explode", "second life loss starts respawn")
	for _tick2 in range(120):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		if run.respawn_state.is_empty():
			break
	check(run.respawn_state.is_empty() and run.invincible >= 2.95, "second respawn restores full 3s invulnerability")
	run.invincible = 0.0
	run.damage_player("test")
	check(run.hull == 0 and run.phase == "crash", "third hit starts final crash animation")
	for index in range(90):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.phase == "lost", "crash resolves to failure")
	check(run.hits.size() == 3 and run.hits.back().begins_with("test"), "hit causes are recorded")

func pulse_rules() -> void:
	var run := Battle.new(3, 93410, {"power": 5, "weapons": ["spread"], "energy": 100})
	run.next_flight = run.flights.size()
	run.config.gate = 1.0e9
	run.change_phase("boss")
	run.boss_vulnerable = true
	run.boss_hp = 100000.0
	run.boss_max = 100000.0
	run.boss_lock = 1.0e9
	run.boss_position = Vector2(200, 130)
	run.invincible = 1.0e9
	run.cannon = 1.0e9
	run.use_super()
	check(run.pulse_age >= 0.0 and run.energy == 0 and not run.use_super(), "pulse consumes full charge once")
	var start := run.player
	for index in range(12):
		run.advance(1.0 / 60.0, Vector2.LEFT, Vector2.INF)
	check(run.player.x < start.x - 20, "movement stays free during the pulse")
	advance_for(run, .12)
	check(run.boss_hp == 100000.0, "boss is untouched before the ring reaches it")
	advance_for(run, .6)
	check(absf(run.boss_hp - (100000.0 - Tuning.PULSE_BOSS_DAMAGE)) < .01, "pulse damages the boss once")
	check(Tuning.PULSE_BOSS_DAMAGE < run.boss_max * .05, "pulse cannot delete a full-health boss")
	check(run.hostile.live.is_empty(), "pulse clears hostile bullets in its path")

	var sweep := Battle.new(1, 93410, {"power": 3, "weapons": ["spread"], "energy": 100})
	sweep.next_flight = sweep.flights.size()
	sweep.config.gate = 1.0e9
	for index in range(6):
		sweep.spawn_enemy(0, .18 + .13 * index, 0.0, index)
		sweep.enemies.live.back().p = Vector2(60 + index * 56, 140)
		sweep.enemies.live.back().armed = true
	sweep.use_super()
	advance_for(sweep, Tuning.PULSE_CHARGE + Tuning.PULSE_BURST + Tuning.PULSE_SWEEP + .05)
	check(sweep.enemies.live.is_empty(), "pulse sweeps a small formation")

func boss_rules() -> void:
	# 第 9 关为大型三阶段首领关（每 3 关首领，第 9/15/18 关为三阶段大型首领）。
	var run := Battle.new(9, 93410, {"power": 5, "weapons": ["laser"], "energy": 100})
	run.next_flight = run.flights.size()
	run.carrier_index = run.config.carriers.size()
	run.config.gate = 0.0
	run.invincible = 1.0e9
	run.cannon = 1.0e9
	run.stage_time = 400.0
	run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.phase == "entry" and not run.boss_vulnerable, "boss enters behind a warning")
	advance_for(run, 1.0)
	check(not run.boss_vulnerable and run.boss_hp == 0.0, "boss cannot be damaged during entry")
	advance_for(run, Tuning.BOSS_ENTRY)
	check(run.phase == "boss" and run.boss_vulnerable and run.boss_hp == run.boss_max, "boss opens damage after entry")
	check(run.boss_max >= 25000.0, "4x major boss health supports an epic fight")
	run.boss_delay = 0.0
	for index in range(600):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		if run.pending_skill >= 0:
			break
	check(run.pending_skill >= 0 and run.warning > 0, "boss telegraphs before attacking")
	for index in range(70):
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	check(run.hostile.live.size() + run.lasers.size() + run.enemies.live.size() > 0, "boss pattern produces a real threat")

	# 第 3 关首战 Boss #1 专项压迫感检验：4 倍血量（15200）+ 高密度多波弹幕与翼炮压制。
	var boss1 := Battle.new(3, 93410)
	boss1.next_flight = boss1.flights.size()
	boss1.carrier_index = boss1.config.carriers.size()
	boss1.change_phase("boss")
	boss1.boss_vulnerable = true
	boss1.boss_hp = boss1.boss_max
	boss1.boss_position = Battle.BOSS_HOME
	boss1.invincible = 1.0e9
	boss1.cannon = 1.0e9
	boss1.boss_delay = 0.1
	boss1.boss_turret_cd = 0.4
	advance_for(boss1, 5.5)
	check(is_equal_approx(boss1.boss_max, 15200.0), "stage 3 first boss has 4x HP (15200)")
	check(boss1.hostile.peak >= 50, "stage 3 first boss sustains dense barrage pressure (peak %d)" % boss1.hostile.peak)

	var phases := 0
	var guard := 0
	while run.phase == "boss" and guard < 4000:
		run.boss_lock = 0.0
		run.hit_boss(run.boss_max * .06, "test")
		phases = maxi(phases, run.boss_phase)
		guard += 1
	check(phases == 3, "major boss walks three phases")
	check(run.phase == "death", "boss death starts a staged sequence")
	check(run.hostile.live.is_empty() and run.lasers.is_empty(), "death clears the danger field")
	advance_for(run, Tuning.BOSS_DEATH + 0.15)
	check(run.phase == "exit_fly", "boss death leads into upward fly-out animation")
	advance_for(run, Tuning.EXIT_FLY_MAX + 0.1)
	check(run.phase == "won", "exit_fly resolves to victory")
	check(Tuning.BOSS_DEATH >= 2.0 and Tuning.BOSS_DEATH <= 3.0, "death stays inside the two to three second budget")

func fly_stage(stage: int, gear: Dictionary) -> Dictionary:
	var run := Battle.new(stage, 93410, gear)
	var target := Battle.HOME
	var start := Time.get_ticks_usec()
	for frame in range(440 * 60):
		if frame % 2 == 0:
			target = Driver.careful(run, target)
		if run.invincible <= 0.1 and (run.hostile.live.size() >= 24 or (run.phase in ["boss", "finale"] and run.hostile.live.size() >= 16)):
			run.use_super()
		run.advance(1.0 / 60.0, Vector2.ZERO, target)
		run.sounds.clear()
		if run.phase in ["won", "lost"]:
			break
	var row := {"stage": stage, "has_boss": bool(run.config.has_boss), "phase": run.phase,
		"seconds": snappedf(run.clock, .01), "lives": run.lives, "hull": run.hull, "score": run.score,
		"weapon": run.weapon, "final_power": run.power, "boss_phase": run.boss_phase,
		"boss_seconds": snappedf(run.boss_seconds, .01), "blank_peak": snappedf(run.blank_peak, .01),
		"alive_avg": snappedf(run.alive_sum / maxf(.01, run.alive_time), .01),
		"alive_peak": run.enemies.peak, "bullet_peak": run.hostile.peak,
		"combo_peak": run.combo_peak, "medals": run.medals_collected, "graze": run.graze_count,
		"hits": run.hits, "gear": run.loadout(), "boss_cleared": run.boss_cleared,
		"enemy_slots": run.enemies.live.size() + run.enemies.spare.size(),
		"hostile_slots": run.hostile.live.size() + run.hostile.spare.size(),
		"friendly_slots": run.friendly.live.size() + run.friendly.spare.size(),
		"cpu_ms": (Time.get_ticks_usec() - start) / 1000.0}
	return row

func flights_test() -> void:
	var gear := {}
	for stage in [1, 2, 3, 6, 9]:
		var row := {}
		for attempt in range(4):
			Driver.salt = float(attempt) * 7.3 + float(stage)
			row = fly_stage(stage, gear)
			row["attempts"] = attempt + 1
			if row.phase == "won":
				break
		Driver.salt = 0.0
		check(row.phase == "won", "full flight clears stage %d (%s, lives %d)" % [stage, row.phase, row.lives])
		check(row.blank_peak < 2.0, "no empty screen longer than two seconds (%.2f s)" % row.blank_peak)
		check(row.alive_avg >= 3.0, "sustained enemy population")
		check(row.alive_peak >= 8, "formations overlap on screen")
		check(row.enemy_slots == Battle.ENEMY_CAP and row.hostile_slots == Battle.HOSTILE_CAP
			and row.friendly_slots == Battle.FRIENDLY_CAP, "pool conservation")
		check(row.combo_peak >= 5, "combo chains build during the stage")
		check(row.lives >= 1, "scripted pilot survives")
		if row.has_boss:
			check(row.boss_seconds >= 35.0 and row.boss_seconds <= 260.0,
				"stage %d 4x boss fight stays in the tuned band (%.1f s)" % [stage, row.boss_seconds])
		else:
			check(row.boss_seconds == 0.0, "non-boss stage %d clears via finale elites without boss" % stage)
		check(stage != 9 or row.boss_phase == 3, "stage 9 major boss reaches phase three")
		gear = Progress.carry_gear(row.gear, bool(row.boss_cleared))
		row.erase("gear")
		clears.append(row)

func boss_rush() -> void:
	for spec in [[3, 4, ["laser", "wing"]], [9, 5, ["plasma", "wing2"]]]:
		var run := Battle.new(int(spec[0]), 93410, {"power": int(spec[1]), "weapons": spec[2], "energy": 100, "lives": 3})
		run.next_flight = run.flights.size()
		run.carrier_index = run.config.carriers.size()
		run.pending.clear()
		run.enemies.clear()
		run.config.gate = 0.0
		run.invincible = 1.0e9
		run.stage_time = 500.0
		var target := Battle.HOME
		var start := Time.get_ticks_usec()
		for frame in range(300 * 60):
			if frame % 6 == 0:
				target = Driver.choose(run, target)
			if run.phase == "boss":
				run.use_super()
			run.advance(1.0 / 60.0, Vector2.ZERO, target)
			run.sounds.clear()
			if run.phase == "won":
				break
		check(run.phase == "won", "boss rush clears stage %d" % int(spec[0]))
		check(run.boss_seconds >= 35.0 and run.boss_seconds <= 240.0,
			"stage %d 4x boss fight length inside the tuned band (%.1f s)" % [int(spec[0]), run.boss_seconds])
		check(not run.config.major or run.boss_phase == 3, "major boss completes three phases")
		perf["boss_stage%d" % int(spec[0])] = {"seconds": snappedf(run.boss_seconds, .01),
			"phases": run.boss_phase, "hull": run.hull, "cpu_ms": (Time.get_ticks_usec() - start) / 1000.0}

func audio_rules() -> void:
	var required := ["shot", "shot_heavy", "blade", "prism", "hit", "hit_heavy", "pop", "pop_mid", "elite", "boss_boom",
		"final", "missile", "laser", "chain", "hurt", "shield_break", "upgrade", "one_up", "pickup", "medal", "graze", "boost",
		"combo", "charge", "super", "ready", "warning", "tell", "boss_ready", "phase", "win", "lose"]
	for cue in required:
		check(Audio.CUES.has(cue), "combat cue present: " + cue)
	for cue in Audio.CUES:
		check(cue in Audio.PRIORITY, "cue ordered by priority: " + cue)
	var cues := Audio.new()
	var stream: AudioStreamWAV = cues.music_stream("stage")
	var boss: AudioStreamWAV = cues.music_stream("boss")
	check(stream.data.size() > Audio.RATE and boss.data.size() > Audio.RATE, "both battle loops are generated")
	check(stream.mix_rate == Audio.RATE and stream.format == AudioStreamWAV.FORMAT_16_BITS, "music is 16 bit")
	var boss_len := float(boss.data.size() * .5) / Audio.RATE
	check(boss_len > 6.0 and boss_len < 16.0, "boss loop length is usable")
	var clip := Audio.synth("shot")
	check(clip.data.size() == roundi(Audio.CUES.shot[1] * Audio.RATE) * 2, "cue sample count matches its spec")
	var batch: Array[String] = ["shot", "shot", "hit", "pop"]
	var silent := Silent.new()
	check(not cues.play(batch, silent, 10.0, 0, true) and batch.is_empty(), "muted playback clears the batch")
	var live_batch: Array[String] = ["shot", "shot", "hit", "pop"]
	cues.play(live_batch, silent, 10.0, 0, false)
	check(live_batch.is_empty(), "playback consumes the cue batch")

func rules_and_save() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://garden_guard_sky_isolated"
	model.state = model.fresh()
	model.start_mission()
	check(store.save(model.state), "old-compatible save without optional module keys")
	check(model.camp_goals.start_activity(Progress.KIND), "start through companion model")
	var active: Dictionary = model.state.camp.activity
	check(active.phase == "select" and active.stage == 1 and not Progress.select_stage(active, 2, 1), "stage gate")
	check(Progress.select_stage(active, 1, 1), "begin unlocked flight")
	var old_coins: int = model.state.profile.coins
	var clear_gear := {"power": 5, "weapons": ["laser", "wing2"], "energy": 90, "lives": 2}
	check(Progress.settle(model, true, 830, clear_gear, 0, 0, true), "settlement accepted once")
	check(active.next_loadout == {"power": 5, "weapons": ["laser", "wing2"], "energy": 0, "lives": 3},
		"boss settlement preserves full weapon/wings and awards +1 life")
	check(not Progress.settle(model, true, 830, clear_gear) and model.state.profile.coins == old_coins + 200,
		"repeat settlement has no credit")
	check(store.save(model.state), "save settled result: " + store.error)
	var saved: Variant = store.load_state()
	check(saved is Dictionary and saved.camp.activity.phase == "clear" and saved.camp.sky_progress.cleared == 1,
		"committed result and record survive disk reload")
	if saved is Dictionary:
		model.state = saved
	model.camp_goals.stop_activity()
	check(model.camp_goals.start_activity(Progress.KIND), "reopen after exit")
	active = model.state.camp.activity
	check(active.stage == 2 and Progress.select_stage(active, 1, 2), "checkpoint and replay")
	check(Progress.settle(model, true, 930, Battle.new(1, 1).loadout()) and model.state.profile.coins == old_coins + 200,
		"replay updates best without repeating wallet gain")
	check(model.state.camp.sky_progress.best_score == 930, "highest score persists")
	var corrected := model.state.duplicate(true)
	corrected.camp.activity.next_loadout.weapons = ["laser", "laser"]
	check(not store.valid(corrected), "corrupt duplicate equipment rejected")

func fill_stress(run: Battle) -> void:
	run.change_phase("boss")
	run.boss_vulnerable = true
	run.boss_position = Vector2(200, 164)
	run.boss_hp = run.boss_max
	run.boss_lock = 100.0
	run.boss_supply_cd = 1.0e9
	run.invincible = 100
	run.cannon = 100
	run.drop_index = run.config.drops.size()
	for index in range(Battle.ENEMY_CAP + 8):
		run.spawn_enemy(6, (index % 10 + .5) / 10.0, 0, index)
		if index < Battle.ENEMY_CAP:
			run.enemies.live.back().p.y = 127 + int(index / 10) * 36
			run.enemies.live.back().armed = true
	for index in range(Battle.HOSTILE_CAP + 10):
		var p := Vector2(29 + (index % 20) * 17, 134 + int(index / 20) * 20)
		run.shot(run.hostile, p, Vector2(0, 19), index % 4)
	for index in range(Battle.FRIENDLY_CAP + 10):
		var p := Vector2(29 + (index % 20) * 17, 526 - int(index / 20) * 11)
		run.shot(run.friendly, p, Vector2(0, -9), 0, 1.0)

func pool_endurance() -> void:
	var run := Battle.new(99, 4771)
	var increments: Array[float] = []
	for round_id in range(20):
		fill_stress(run)
		check(run.hostile.live.size() == Battle.HOSTILE_CAP and run.friendly.live.size() == Battle.FRIENDLY_CAP
			and run.enemies.live.size() == Battle.ENEMY_CAP, "pressure caps %d" % round_id)
		for index in range(600):
			var t := Time.get_ticks_usec()
			run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
			increments.append((Time.get_ticks_usec() - t) / 1000.0)
			run.sounds.clear()
		check(run.hostile.live.is_empty() and run.friendly.live.is_empty() and run.enemies.live.is_empty(),
			"all offscreen/expired slots reclaimed %d" % round_id)
	increments.sort()
	perf.pool_endurance = {"seconds": run.clock, "physics_calls": increments.size(),
		"p95_ms": increments[int(increments.size() * .95)], "worst_ms": increments.back(),
		"enemy_cap": run.enemies.peak, "bullet_cap": run.hostile.peak, "friendly_cap": run.friendly.peak}

func frames() -> void:
	await process_frame
	await process_frame
	await process_frame

func push_key(window: Window, key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = down
	window.push_input(event, true)

func snapshot(app: Node, name: String) -> void:
	if not visible:
		return
	await RenderingServer.frame_post_draw
	var image: Image = app.companion_window.get_texture().get_image()
	check(image != null and image.save_png(report_path.get_base_dir() + "/sky_" + name + ".png") == OK,
		"capture " + name)

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

func ui_test() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames()
	app.switch_mode("garden")
	app.s4_menu.play_menu()
	await frames()
	var sections: Array[Node] = app.modal.find_children("*", "Button", true, false)
	for button in sections:
		if button.text == "分数挑战":
			button.pressed.emit()
			break
	await frames()
	var entry: Button = app.modal.find_child("Arcade_play_sky", true, false)
	check(entry != null and not entry.disabled, "score challenge route visible")
	if entry == null:
		app.queue_free()
		return
	entry.pressed.emit()
	await frames()
	var view: Control = app.desktop_view.find_child("RadishSky", true, false)
	check(view != null and app.companion_window.content_scale_size == Progress.CANVAS,
		"portrait source window and view")
	if view == null:
		app.queue_free()
		return
	await snapshot(app, "select")
	view.find_child("SkyLaunch", true, false).pressed.emit()
	await frames()
	var active: Dictionary = app.model.state.camp.activity
	var run: Battle = app.model.camp_goals.sky_run
	check(run.cards == null, "no mid-flight card popup system active in Raiden V4")
	if active.paused:
		push_key(app.companion_window, KEY_P, true)
	push_key(app.companion_window, KEY_D, true)
	view._process(.1)
	push_key(app.companion_window, KEY_D, false)
	check(run.player.x > Battle.HOME.x + 25, "window keyboard reaches flight")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(95, 465)
	app.companion_window.push_input(motion, true)
	view._process(.1)
	check(run.player.x < Battle.HOME.x, "window pointer reaches flight")
	app.companion_window.focus_exited.emit()
	var time := run.clock
	view._process(.1)
	check(active.paused and time == run.clock, "focus loss pauses and clears controls")
	await snapshot(app, "pause")
	push_key(app.companion_window, KEY_P, true)
	view._process(.1)
	check(not active.paused and run.clock > time, "P resumes")

	# 验证死亡仍弹出正常结算窗，且重开恢复基础装备。
	for index in range(3):
		run.respawn_state = ""
		run.invincible = 0.0
		run.damage_player("test")
	check(run.hull == 0 and run.phase == "crash", "three hits end the flight")
	for index in range(120):
		view._process(.05)
	check(active.phase == "lost" and active.coins == 0 and view.find_child("SkyReport", true, false) != null,
		"failure shows normal result modal without payment")
	await snapshot(app, "lost_modal")
	view.find_child("SkyContinue", true, false).pressed.emit()
	run = app.model.camp_goals.sky_run
	check(active.phase == "flight" and run.hull == 3 and run.weapon == "spread" and run.power == 1,
		"retry button starts a fresh flight")

	# 可见模式下展示激光/电浆/胶囊掉落画面与无缝通关过场！
	if visible:
		run.collect({"kind": "laser"})
		for _i in range(3):
			run.collect({"kind": "laser"})
		run.collect({"kind": "wing"})
		run.collect({"kind": "shield"})
		run.spawn_drop("spread", Vector2(115, 310), Vector2(20, 40))
		run.spawn_drop("plasma", Vector2(290, 260), Vector2(-20, 40))
		run.spawn_drop("life", Vector2(115, 220), Vector2(12, 36))
		run.spawn_drop("medal", Vector2(200, 240), Vector2(0, 40))
		run.spawn_enemy(0, .72, 0.0, 98, -1, false, "missile")
		run.enemies.live.back().p = Vector2(285, 175)
		run.enemies.live.back().armed = true
		run.spawn_enemy(8, .5, 0.0, 99)
		run.enemies.live.back().p = Vector2(200, 180)
		run.enemies.live.back().armed = true
		view._process(.05)
		await snapshot(app, "laser_drops")
		run.collect({"kind": "plasma"})
		run.collect({"kind": "plasma"})
		view._process(.05)
		await snapshot(app, "plasma_switch")
		# 展示玩家坠毁爆炸解体 → 底部飞入 → 3秒闪烁无敌实机画面！
		run.shield = 0
		run.invincible = 0.0
		run.player = Vector2(200, 480)
		run.damage_player("test")
		for _i in range(4):
			view._process(.03)
		await snapshot(app, "respawn_explode")
		for _i in range(28):
			view._process(.03)
			if run.respawn_state == "fly_in" and run.respawn_timer >= 0.22:
				break
		await snapshot(app, "respawn_fly_in")
		for _i in range(25):
			view._process(.03)
			if run.respawn_state.is_empty():
				break
		await snapshot(app, "respawn_blink")
		# 展示第 3 关首战 Boss #1 4倍血量与高密度弹幕压迫感！
		var boss_preview := Battle.new(3, 93410, {"power": 4, "weapons": ["laser", "wing"], "energy": 60, "lives": 3})
		boss_preview.next_flight = boss_preview.flights.size()
		boss_preview.carrier_index = boss_preview.config.carriers.size()
		boss_preview.change_phase("boss")
		boss_preview.boss_vulnerable = true
		boss_preview.boss_hp = boss_preview.boss_max
		boss_preview.boss_position = Battle.BOSS_HOME
		boss_preview.invincible = 1.0e9
		boss_preview.boss_delay = 0.1
		boss_preview.boss_turret_cd = 0.35
		app.model.camp_goals.sky_run = boss_preview
		for _i in range(70):
			view._process(.03)
		await snapshot(app, "boss_barrage")
		app.model.camp_goals.sky_run = run
		# 恢复满级电浆状态，继续验证关底通关 → 升空离场 → 3 秒半透明结算 → 自动进第 2 关底部飞入！
		run.weapon = "plasma"
		run.power = 5
		run.sync_weapons()
		run.lives = 2
		run.hull = 2
		run.player = Vector2(148, 450)
		run.begin_exit_fly()
		view._process(.02)
		check(active.phase == "clear" and active.next_loadout.power == 5 and active.next_loadout.lives == 2
			and "plasma" in active.next_loadout.weapons,
			"clear commits immediately preserving plasma Lv5 and 2 remaining lives")
		for _i in range(10):
			view._process(.03)
		await snapshot(app, "exit_fly")
		for _i in range(40):
			view._process(.03)
			if run.phase == "won":
				break
		check(run.phase == "won" and view.intermission_left > 2.5, "3s translucent intermission appears after exit_fly")
		await snapshot(app, "intermission")
		for _i in range(120):
			view._process(.04)
			if int(active.stage) == 2:
				break
		run = app.model.camp_goals.sky_run
		check(active.phase == "flight" and int(active.stage) == 2 and run.phase == "enter_fly"
			and run.weapon == "plasma" and run.power == 5 and run.lives == 2,
			"auto-enters stage 2 with bottom fly-in, full plasma Lv5, and 2 inherited lives")
		for _i in range(8):
			view._process(.03)
		await snapshot(app, "enter_fly")
		for _i in range(30):
			view._process(.04)
		check(run.phase == "waves", "enter_fly hands control to player")
	else:
		# 无界面模式完整走一遍：满级激光通关 → 升空离场 → 3秒半透明结算 → 自动进第2关底部飞入（不降级 + 继承残机）！
		run.collect({"kind": "laser"})
		for _i in range(4):
			run.collect({"kind": "laser"})
		run.collect({"kind": "wing"})
		run.collect({"kind": "wing"})
		run.lives = 2
		run.hull = 2
		run.player = Vector2(142, 460)
		run.begin_exit_fly()
		view._process(.017)
		check(active.phase == "clear" and view.find_child("SkyReport", true, false) == null,
			"live clear commits immediately without blocking modal")
		for _i in range(45):
			view._process(.03)
			if run.phase == "won":
				break
		check(run.phase == "won" and view.intermission_left > 2.5, "translucent 3s intermission runs after exit_fly")
		for _i in range(120):
			view._process(.04)
			if int(active.stage) == 2:
				break
		run = app.model.camp_goals.sky_run
		check(active.phase == "flight" and int(active.stage) == 2 and run.weapon == "laser"
			and run.power == 5 and run.wing_count == 2 and run.lives == 2 and run.phase == "enter_fly",
			"auto-advances to stage 2 preserving laser Lv5 + 2 wings + 2 lives with bottom fly-in")
		for _i in range(35):
			view._process(.04)
		check(run.phase == "waves" and run.player.distance_to(Battle.HOME) < 1.0,
			"stage 2 enter_fly finishes cleanly at HOME")

	# 脉冲 HUD 即时读数校验。
	run.enemies.clear()
	run.pending.clear()
	run.hostile.clear()
	run.drops.clear()
	run.cannon = 999.0
	run.wing_cd = 999.0
	run.next_flight = run.flights.size()
	run.drop_index = run.config.drops.size()
	run.carrier_index = run.config.carriers.size()
	run.config.gate = 1.0e9
	run.empty_clock = 0.0
	run.energy = 0
	view.energy_display = 0.0
	run.collect({"kind": "super"})
	view._process(.016)
	var hud_pickup: Dictionary = view.pulse_hud_state(run)
	check(run.energy == 100 and not view.super_button.disabled and hud_pickup.ready
		and int(hud_pickup.pips) == 5 and float(hud_pickup.bar_units) == 5 and float(hud_pickup.easing_units) < 2.5,
		"super pickup immediately shows 5/5 with ready state while bar animates up")
	for _i in range(60):
		run.empty_clock = 0.0
		view._process(.02)
	check(view.energy_display >= 99.0, "animated pulse bar catches up after pickup")
	check(run.use_super(), "ready pulse releases cleanly")
	view._process(.016)
	var hud_release: Dictionary = view.pulse_hud_state(run)
	check(run.energy == 0 and view.super_button.disabled and not hud_release.ready
		and int(hud_release.pips) == 0 and float(hud_release.bar_units) == 0 and float(hud_release.easing_units) > 2.5,
		"pulse release immediately drops readout to 0/5 while bar animates down")
	for _i in range(60):
		run.empty_clock = 0.0
		view._process(.02)
	check(view.energy_display <= 1.0, "animated pulse bar catches up after release")

	if visible:
		await native_pressure(app, run)
	push_key(app.companion_window, KEY_ESCAPE, true)
	await frames()
	check(app.model.state.camp.activity.is_empty() and app.model.camp_goals.sky_run == null
		and not app.desktop_view.activity_open(), "Escape closes and releases the battle")
	app.queue_free()
	await frames()

func native_pressure(app: Node, run: Battle) -> void:
	run.enemies.clear()
	run.friendly.clear()
	run.hostile.clear()
	fill_stress(run)
	await snapshot(app, "pressure")
	for index in range(8):
		await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for index in range(140):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - start) / 1000.0)
		start = now
	samples.sort()
	perf.native_pressure = {"frames": samples.size(), "p50_ms": samples[int(samples.size() * .5)],
		"p95_ms": samples[int(samples.size() * .95)], "worst_ms": samples.back(),
		"peak_hostile": run.hostile.peak, "peak_enemies": run.enemies.peak, "peak_friendly": run.friendly.peak}
	check(samples[int(samples.size() * .95)] < 33.34, "visible pressure p95 stays above 30 FPS")

func run() -> void:
	report_path = OS.get_cmdline_user_args()[0]
	visible = DisplayServer.get_name() != "headless"
	if visible:
		Engine.max_fps = 60
	check_generation()
	formation_sizes()
	raiden_rules()
	activation()
	player_rules()
	pulse_rules()
	boss_rules()
	boss_rush()
	audio_rules()
	rules_and_save()
	flights_test()
	pool_endurance()
	await ui_test()
	var report := FileAccess.open(report_path, FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "campaign": clears,
		"performance": perf}, "\t"))
	report.close()
	print("RADISH SKY %d assertions, %d failures %s" % [assertions, failures.size(), str(failures)])
	quit(0 if failures.is_empty() else 1)
