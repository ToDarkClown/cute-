extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
## Lightweight procedural-level framework shared by the cabinets.
##
## This file owns the parts that are not specific to one game: stable seeds,
## the bounded difficulty curve, and the per-save level progress. A cabinet
## supplies its own generator on top of `budget()` and stores the resulting
## configuration in its own round state.
##
## Nothing here touches rendering and nothing here owns gameplay rules.
## 泡泡龙 / 弹球消砖 / 花园弹珠台 can adopt the same entry points later without
## changing this file, and none of them is modified today.

const VERSION := 1
## Everything lives in one camp dictionary so old saves simply gain a new key.
const PROGRESS := "arcade_progress"
const LEVELS := "levels"
const KINDS := ["play_pea", "play_ball", "play_bubble", "play_marble", "play_pinball"]

## 32-bit integer avalanche. The same inputs must always produce the same
## number on every platform, so this never uses `hash()` or a RandomNumberGenerator.
static func mix(a: int, b: int, c: int, d: int) -> int:
	var h := (a & 0xffffffff) ^ ((b * 0x9e3779b1) & 0xffffffff)
	h = (h ^ (h >> 15)) & 0xffffffff
	h = ((h * 0x85ebca6b) & 0xffffffff) ^ ((c * 0xc2b2ae35) & 0xffffffff)
	h = (h ^ (h >> 13)) & 0xffffffff
	h = ((h * 0x27d4eb2f) & 0xffffffff) ^ ((d * 0x165667b1) & 0xffffffff)
	h = (h ^ (h >> 16)) & 0xffffffff
	return h

## One named stream per concern. A decoration seed that changes never moves the
## track, and a generator bump never silently rewrites the current level.
static func stream(world: int, kind: String, level: int, gen: int, salt: int = 0) -> int:
	var tag := 0
	for i in range(kind.length()):
		tag = ((tag * 131) + kind.unicode_at(i)) & 0xffffffff
	return mix(world, tag, level * 2654435761, gen * 40503 + salt * 97 + VERSION) & 0x7fffffff

## The save-level world seed. Created on first use and then persisted with the
## save, so a reloading player keeps exactly the same endless path.
static func world(camp: Dictionary) -> int:
	var value: int = int(camp.get("arcade_seed", 0))
	if value == 0:
		var clock := int(Time.get_unix_time_from_system()) & 0xffffffff
		var stamp := int(Time.get_ticks_usec()) & 0xffffffff
		value = mix(clock, stamp, 0x5a17, 0x2f9d) & 0x7fffffff
		if value == 0:
			value = 0x51ed270
	camp["arcade_seed"] = value
	return value

# ---------------------------------------------------------------- difficulty

## Bounded, asymptotic growth. 0 at the handcrafted levels, ~0.30 at 10,
## ~0.66 at 20, ~0.83 at 30, and effectively flat but still drifting after 100.
static func curve(level: int) -> float:
	if level <= 5:
		return 0.0
	return 1.0 - exp(-float(level - 5) / 14.0)

static func band(level: int) -> String:
	if level <= 10:
		return "climb"
	if level <= 20:
		return "variety"
	if level <= 30:
		return "peak"
	return "endless"

## Four independent budgets instead of one "harder" knob: a fast level spends
## pressure, a long level spends scale, a busy level spends variety. Each one is
## bounded, so no level can max every axis at once.
static func budget(level: int) -> Dictionary:
	var d := curve(level)
	# Periodic wobble keeps late levels from becoming one flat wall of numbers.
	var wobble := sin(float(level) * 0.83)
	var drift := sin(float(level) * 0.41 + 1.7)
	return {
		"level": level,
		"band": band(level),
		"curve": d,
		"pressure": clampf(0.20 + d * 0.74 + wobble * 0.07, 0.0, 1.0),
		"variety": clampf(0.10 + d * 0.84 + drift * 0.06, 0.0, 1.0),
		"scale": clampf(0.16 + d * 0.78 + wobble * 0.05, 0.0, 1.0),
		"complexity": clampf(0.12 + d * 0.82 + drift * 0.08, 0.0, 1.0),
		"special": clampf(0.04 + d * 0.86, 0.0, 1.0)
	}

# ---------------------------------------------------------------- progress

static func table(camp: Dictionary) -> Dictionary:
	var data: Variant = camp.get(PROGRESS)
	if not data is Dictionary:
		data = {}
		camp[PROGRESS] = data
	var levels: Variant = data.get(LEVELS)
	if not levels is Dictionary:
		levels = {}
		data[LEVELS] = levels
	return levels

## Never mutates the save for a game the player has not started.
static func progress(camp: Dictionary, kind: String) -> Dictionary:
	var entry: Variant = table(camp).get(kind)
	if entry is Dictionary:
		return entry
	return {"level": 1, "best": 0, "cleared": 0}

## `level` is the level the player was on. Clearing it queues the next one and
## raises the record; failing keeps the same level and never lowers the record.
static func note(camp: Dictionary, kind: String, level: int, cleared: bool) -> Dictionary:
	var levels := table(camp)
	var entry: Dictionary = levels.get(kind, {"level": 1, "best": 0, "cleared": 0})
	var current := clampi(level, 1, Limits.STAGE)
	entry.level = maxi(int(entry.level), mini(Limits.STAGE, current + int(cleared)))
	entry.reached = maxi(int(entry.get("reached", entry.best)), current)
	if cleared:
		entry.best = maxi(int(entry.get("best", 0)), current)
		entry.cleared = maxi(int(entry.get("cleared", 0)), current)
	levels[kind] = entry
	return entry

## Used by tests and by a future "reset ladder" button; never called in play.
static func forget(camp: Dictionary, kind: String) -> void:
	table(camp).erase(kind)
