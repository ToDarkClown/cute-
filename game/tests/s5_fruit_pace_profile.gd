extends SceneTree
## V4.1：实际演出时长的回归采样与单位时间产出估算。
##
## 用真实规则掷局，再把每一局喂给正式时间轴，统计整局秒数与每分钟金币产出。
## 同时输出 22 种奖项 + 开火车 2/12/24 格的「每格节拍 / 核心时长 / 收尾 / 总时长」。
## 不扣款、不入账、不写历史、不写任何正式存档。
##
## Run: godot --path game --headless --script res://tests/s5_fruit_pace_profile.gd -- <report.json>

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")

const ROUNDS := 4000
const SEED := 20261201

## 采样必须按「真实会播语音」的时间轴：否则揭晓停留会退回 0.92 s，
## 统计出来的整局时长比实际短一截。
class VoiceProfileView extends View:
	func fruit_audio_enabled() -> bool:
		return true

var app: Node
var view: Control

func _initialize() -> void:
	run.call_deferred()

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_profile_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.main_view.hide()
	app.model.state.mode = "pet"
	app.model.state.profile.coins = 900000
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.FRUIT):
		printerr("fruit cabinet does not start")
		quit(1)
		return
	view = VoiceProfileView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	await frames(4)
	var sample := measure()
	var timeline := timeline_table()
	var report := {"rounds": ROUNDS, "seed": SEED, "spin_seconds": View.SPIN_TIME,
		"cell_step": View.AWARD_CELL_STEP, "path_step": View.AWARD_PATH_STEP,
		"hold": View.AWARD_HOLD, "dissipate": View.AWARD_DISSIPATE,
		"summary": sample, "timeline": timeline}
	for row in timeline:
		print("TIMELINE ", JSON.stringify(row))
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  "))
	output.close()
	print("FRUIT_PACE_PROFILE ", JSON.stringify(sample))
	app.queue_free()
	await frames(2)
	quit(0)

## 22 种奖项 + 开火车 2/12/24 格 + 超级大奖整圈。开火车强制路径长度，便于逐项对比。
func timeline_table() -> Array:
	var rows: Array = []
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(Slots.FRUIT_BET_STEP)
	var pool := int(Slots.Fruit.config.jackpot.seed)
	var samples := [
		["lucky_lamp", 9, []], ["small_apple", 9, []], ["double_cannon", 9, []],
		["small_four", 9, []], ["lightning", 9, []], ["small_triple", 9, []],
		["large_four", 9, []], ["flower_shower", 9, []], ["four_seas", 9, []],
		["train", 9, Slots.Fruit.crossing(9, 2)], ["train", 9, Slots.Fruit.crossing(9, 12)],
		["train", 9, Slots.Fruit.crossing(9, 24)],
		["large_triple", 9, []], ["lucky_six", 9, []], ["eight_dragons", 9, []],
		["nine_lotus", 9, []], ["small_slam", 9, []], ["all_win", 9, []],
		["grand_slam", 9, []], ["chicken_super", int(Slots.Fruit.config.center_chicken), []],
		["jackpot", 9, []],
	]
	for sample in samples:
		var id: String = sample[0]
		var result := Slots.Fruit.resolve({"rng": 5}, bets, pool, int(sample[1]), id, sample[2])
		var a := Slots.new_game(Slots.FRUIT, 1)
		a.spun = true
		a.stake = Slots.bet_total(bets)
		Slots.apply_fruit_result(a, result)
		view.fruit_preview = a
		view.motion = "spin"
		view.elapsed = 0.0
		view.begin_fruit_round(a)
		var cells: int = 0
		for entry in result.events:
			cells += entry.path.size()
		var row := {"id": id, "cells": cells,
			"title": snappedf(view.awards_at - view.reveal_at, .001),
			"total": snappedf(view.duration, .001)}
		if not view.award_times.is_empty():
			row.step = snappedf(view.award_times[0].z - view.award_times[0].x, .001)
			row.span = snappedf(view.award_times[-1].z - view.award_times[0].x, .001)
			row.tail = snappedf(view.duration - view.award_times[-1].z, .001)
		else:
			row.step = snappedf(View.JACKPOT_LIGHT + View.JACKPOT_TAIL, .001)
			row.span = row.step
			row.tail = snappedf(View.JACKPOT_TAIL, .001)
		rows.append(row)
	view.skip_fruit_win()
	return rows

## 一次采样：真实掷局 → 正式时间轴 → 整局秒数。
func measure() -> Dictionary:
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(Slots.FRUIT_BET_STEP)
	var pool := int(Slots.Fruit.config.jackpot.seed)
	var total := 0.0
	var staked := 0
	var paid := 0
	var kinds := {}
	var slowest := 0.0
	var slowest_id := ""
	for index in range(ROUNDS):
		var result := Slots.Fruit.roll({"rng": SEED + index * 7919}, bets, pool)
		var a := Slots.new_game(Slots.FRUIT, 1)
		a.spun = true
		a.stake = Slots.bet_total(bets)
		Slots.apply_fruit_result(a, result)
		view.fruit_preview = a
		view.motion = "spin"
		view.elapsed = 0.0
		view.begin_fruit_round(a)
		var span: float = view.duration
		var id: String = str(a.special)
		if id.is_empty():
			id = "plain"
		var entry: Dictionary = kinds.get(id, {"count": 0, "seconds": 0.0, "net": 0})
		entry.count += 1
		entry.seconds = float(entry.seconds) + span
		entry.net = int(entry.net) + (int(a.paid) - Slots.bet_total(bets))
		kinds[id] = entry
		total += span
		staked += int(a.stake)
		paid += int(a.paid)
		if span > slowest:
			slowest = span
			slowest_id = id
	view.skip_fruit_win()
	var minutes := total / 60.0
	var summary := {
		"rounds": ROUNDS,
		"average_round_seconds": snappedf(total / ROUNDS, .001),
		"average_show_seconds": snappedf((total - ROUNDS * View.SPIN_TIME) / ROUNDS, .001),
		"slowest_round": snappedf(slowest, .001),
		"slowest_award": slowest_id,
		"net_per_minute": roundi(float(paid - staked) / maxf(minutes, .0001)),
		"stake_per_minute": roundi(float(staked) / maxf(minutes, .0001)),
		"rtp": snappedf(float(paid) / maxf(1.0, float(staked)), .000001),
		"rounds_per_minute": snappedf(ROUNDS / maxf(minutes, .0001), .01),
		"awards": {},
	}
	for id in kinds:
		var entry: Dictionary = kinds[id]
		summary.awards[id] = {"rounds": int(entry.count),
			"average_seconds": snappedf(float(entry.seconds) / maxf(1.0, float(entry.count)), .001),
			"net": int(entry.net)}
	return summary
