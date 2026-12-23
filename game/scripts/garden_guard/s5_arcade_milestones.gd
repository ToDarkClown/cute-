extends RefCounted
## 九款小游戏的专属收藏徽章与三档挑战目标（共 27 颗挑战星）。
## 只读既有持久化纪录（水果机与撕卡包严格只读图鉴，不改动任何规则或赔率）。

const SkyProgress = preload("res://scripts/garden_guard/sky_progress.gd")
const Lobby = preload("res://scripts/garden_guard/s7_arcade_lobby.gd")

const TIER_NAMES := ["未点亮", "青铜徽章", "白银徽章", "黄金藏品"]

const SPECS := [
	{
		"id": "play_bubble", "title": "泡泡龙", "crest": "彩泡星冠", "metric": "bubble_cleared",
		"tiers": [3, 8, 15], "labels": ["通关 3 关", "通关 8 关", "通关 15 关"], "unit": "关",
	},
	{
		"id": "play_sky", "title": "萝卜空战", "crest": "雷电翼徽", "metric": "sky_cleared",
		"tiers": [3, 6, 9], "labels": ["通过第 3 关", "通过第 6 关", "通过第 9 关"], "unit": "关",
	},
	{
		"id": "play_fruit", "title": "跑灯水果机", "crest": "彩灯奖杯", "metric": "fruit_awards",
		"tiers": [2, 5, 10], "labels": ["点亮 2 种奖项", "点亮 5 种奖项", "点亮 10 种奖项"], "unit": "种",
	},
	{
		"id": "play_marble", "title": "连珠小径", "crest": "翡翠珠链", "metric": "marble_cleared",
		"tiers": [3, 9, 17], "labels": ["通关 3 关", "通关 9 关", "通关 17 关"], "unit": "关",
	},
	{
		"id": "play_ball", "title": "弹球消砖", "crest": "金砖棱镜", "metric": "breakout_stage",
		"tiers": [4, 8, 15], "labels": ["到达第 4 关", "到达第 8 关", "到达第 15 关"], "unit": "关",
	},
	{
		"id": "play_pea", "title": "接种子", "crest": "金穗竹篮", "metric": "pea_best",
		"tiers": [260, 420, 560], "labels": ["单局 260 分", "单局 420 分", "单局 560 分"], "unit": "分",
	},
	{
		"id": "play_pinball", "title": "田园弹珠台", "crest": "满灯铜铃", "metric": "pinball_best",
		"tiers": [180, 360, 600], "labels": ["单局 180 分", "单局 360 分", "单局 600 分"], "unit": "分",
	},
	{
		"id": "play_pack", "title": "撕卡包", "crest": "闪耀卡册", "metric": "card_dex_cells",
		"tiers": [12, 35, 60], "labels": ["收集 12 格图鉴", "收集 35 格图鉴", "收集 60 格图鉴"], "unit": "格",
	},
	{
		"id": "play_slots", "title": "摇杆老虎机", "crest": "三连拉杆", "metric": "slot_wins",
		"tiers": [3, 12, 30], "labels": ["累计中奖 3 次", "累计中奖 12 次", "累计中奖 30 次"], "unit": "次",
	},
]

const ARCADE_ACHIEVEMENT_IDS := [
	"first_arcade", "all_arcade", "arcade_master",
	"sky_ace", "bubble_climber", "marble_climber",
	"fruit_collector", "pack_collector", "arcade_collector",
]

static func card_dex_cells(profile: Dictionary) -> int:
	var dex: Variant = profile.get("card_dex", {})
	if not dex is Dictionary:
		return 0
	var count := 0
	for id in dex:
		var rec: Variant = dex[id]
		if rec is Dictionary:
			var stars: Variant = rec.get("stars", [])
			if stars is Array and not stars.is_empty():
				count += stars.size()
			elif int(rec.get("best_star", 0)) > 0:
				count += 1
	return count

static func metrics(state: Dictionary) -> Dictionary:
	var camp: Dictionary = state.get("camp", {})
	var profile: Dictionary = state.get("profile", {})
	var best: Dictionary = camp.get("arcade_best", {})
	var bubble_rec: Variant = camp.get("bubble_stage", {})
	var bubble_cleared := int(bubble_rec.get("cleared", 0)) if bubble_rec is Dictionary else 0
	var prog_root: Variant = camp.get("arcade_progress", {})
	var prog_levels: Variant = prog_root.get("levels", {}) if prog_root is Dictionary else {}
	var marble_rec: Variant = prog_levels.get("play_marble", {}) if prog_levels is Dictionary else {}
	var marble_cleared := maxi(int(marble_rec.get("cleared", 0)), maxi(0, int(marble_rec.get("level", 1)) - 1)) if marble_rec is Dictionary else 0
	var bo_best: Variant = camp.get("breakout_best", {})
	var bo_stage := int(bo_best.get("stage", 0)) if bo_best is Dictionary else 0
	bo_stage = maxi(bo_stage, maxi(0, int(camp.get("breakout_checkpoint", 1)) - 1))
	var sky_cleared := int(SkyProgress.record(camp).cleared)
	var fruit_v4: Variant = camp.get("fruit_v4", {})
	var fruit_counts: Variant = fruit_v4.get("counts", {}) if fruit_v4 is Dictionary else {}
	var fruit_awards: int = (fruit_counts as Dictionary).size() if fruit_counts is Dictionary else 0
	var slot_stats: Variant = camp.get("slot_stats", {})
	var slot_wins := int(slot_stats.get("wins", 0)) if slot_stats is Dictionary else 0
	return {
		"bubble_cleared": bubble_cleared,
		"sky_cleared": sky_cleared,
		"fruit_awards": fruit_awards,
		"marble_cleared": marble_cleared,
		"breakout_stage": bo_stage,
		"pea_best": int(best.get("play_pea", 0)),
		"pinball_best": int(best.get("play_pinball", 0)),
		"card_dex_cells": card_dex_cells(profile),
		"slot_wins": slot_wins,
	}

static func all(state: Dictionary) -> Array[Dictionary]:
	var values := metrics(state)
	var rows: Array[Dictionary] = []
	for spec in SPECS:
		var current := int(values.get(spec.metric, 0))
		var tiers: Array = spec.tiers
		var labels: Array = spec.labels
		var stars := 0
		for target in tiers:
			if current >= int(target):
				stars += 1
		var next_target := int(tiers[mini(stars, tiers.size() - 1)])
		var next_label := "已全部达成 · 藏品已收齐" if stars >= tiers.size() else ("下一目标：" + str(labels[stars]))
		var ratio := 1.0 if stars >= tiers.size() else clampf(float(current) / maxf(1.0, float(next_target)), 0.0, 1.0)
		var look := Lobby.look(str(spec.id))
		rows.append({
			"id": str(spec.id),
			"title": str(spec.title),
			"crest": str(spec.crest),
			"current": current,
			"unit": str(spec.unit),
			"stars": stars,
			"max_stars": tiers.size(),
			"tier_name": TIER_NAMES[stars],
			"next_target": next_target,
			"next_label": next_label,
			"ratio": ratio,
			"tiers": tiers.duplicate(),
			"labels": labels.duplicate(),
			"accent": Color(str(look.get("accent", "#c2704a"))),
		})
	return rows

static func summary(state: Dictionary) -> Dictionary:
	var rows := all(state)
	var earned := 0
	var total := 0
	var crests := 0
	var per_game := {}
	for row in rows:
		earned += int(row.stars)
		total += int(row.max_stars)
		if int(row.stars) >= int(row.max_stars):
			crests += 1
		per_game[row.id] = row
	return {
		"earned": earned,
		"total": total,
		"crests": crests,
		"games": rows.size(),
		"rows": rows,
		"per_game": per_game,
	}

static func total_stars(state: Dictionary) -> int:
	var values := metrics(state)
	var earned := 0
	for spec in SPECS:
		var current := int(values.get(spec.metric, 0))
		for target in spec.tiers:
			if current >= int(target):
				earned += 1
	return earned
