extends RefCounted
## Level catalogue for the garden bubble shooter.
##
## Levels 1-5 are handcrafted: each one teaches a different way to read the
## board — clean triples, cut a hanger, bank off a wall, pick a lane through an
## arch, then mix all three. Every later level comes from a bounded generator:
## a shape template, region-grown colour areas, a difficulty budget, a legality
## pass, and a short solve check that advances with the same placement rule the
## player meets. A failed roll falls back to a verified honeycomb.
##
## Nothing here renders, scores, grants coins, owns the clock or touches the
## save. `s5_bubble_rules.gd` reads `config_for()` and copies the cells into its
## own grid; everything in this file is a pure function of (level, world seed).

const Grid = preload("res://scripts/garden_guard/s5_bubble_grid.gd")
const Match = preload("res://scripts/garden_guard/s5_bubble_match.gd")
const Levels = preload("res://scripts/garden_guard/s5_procedural_levels.gd")

## Bumped whenever the generator would emit a different board for the same
## level and world seed. Never bump for a pure presentation change.
const VERSION := 1
## Rows 0..5 only. Row 7 is the danger line, so a fresh board always keeps two
## rows of breathing room below its lowest bubble.
const SAFE_ROWS := 6
const MAX_TRIES := 8
const MIN_PIECES := 14
const MAX_PIECES := 63
const CACHE_LIMIT := 24
## Aim sampling for the legality check and the solve simulation. Bounded so a
## pathological board can never stall a frame.
const AIM_STEPS := 17
const SIM_STEPS := 11
const SOLVE_STEPS := 18
const SOLVE_QUOTA := 0.62

const SHAPES := ["honeycomb", "triangle", "diamond", "twin", "arch", "hanging", "asymmetric", "branches"]
const LABELS := {
	"honeycomb": "蜂窝花圃",
	"triangle": "倒垂藤",
	"diamond": "菱形花窗",
	"twin": "双生花岛",
	"arch": "藤蔓拱门",
	"hanging": "悬空花篮",
	"asymmetric": "斜坡花田",
	"branches": "多枝花架",
}
const FALLBACK_LABEL := "稳妥花圃"

static var _cache: Dictionary = {}

# ------------------------------------------------------------------ handmade
#
# One string per row, one character per column, '.' for an empty cell.
# Characters 0-5 are palette slots, not fixed colours: the same layout is
# re-tinted per level so a handcrafted board keeps its teaching role without
# repeating the exact colours of the level before it.
#
# Row widths follow the hex grid: 11, 10, 11, 10, 11, 10.
const HANDMADE := [
	{ # 1 · clean triples in balanced patches; teaches aiming & dropping without 3-shot wipe
		"name": "初入花园", "shape": "honeycomb", "colors": 3, "aim": [240.0, 168.0],
		"blob": 4.8,
		"rows": [
			"###########",
			"##########",
			"###########",
			"##########",
			".#########.",
		],
	},
	{ # 2 · the whole lower cone hangs from three bubbles on row 1
		"name": "花园倒影", "shape": "hanging", "colors": 4, "aim": [240.0, 150.0],
		"blob": 4.2,
		"rows": [
			"###########",
			"....###...",
			"....####..",
			"....###...",
			"...#####..",
			"...####...",
		],
	},
	{ # 3 · two islands; the inner faces only answer to a bank shot
		"name": "双生花岛", "shape": "twin", "colors": 4, "aim": [240.0, 176.0],
		"blob": 3.8,
		"rows": [
			"#####.#####",
			"####..####",
			"####..####",
			"###....###",
			"####..####",
			"###....###",
		],
	},
	{ # 4 · a ring: open a lane, then choose which side collapses first
		"name": "藤蔓拱门", "shape": "arch", "colors": 5, "aim": [240.0, 186.0],
		"blob": 3.6,
		"rows": [
			"###########",
			"##########",
			"####...####",
			"###....###",
			"###.....###",
			"##......##",
		],
	},
	{ # 5 · a fat middle column on five thin links, flanked by bank-only wings
		"name": "丰收花园", "shape": "asymmetric", "colors": 5, "aim": [240.0, 158.0],
		"blob": 3.5,
		"rows": [
			"###########",
			"##.#####.#",
			"##.#####.##",
			"#..#####.#",
			"#..#####.##",
			"...#####..",
		],
	},
]

# ---------------------------------------------------------------- public API

## The one entry point. Handcrafted for 1-5, generated from 6 on. Results are
## cached per (world, level, generator version) so a retry, a reload or a
## framebuffer hiccup never re-rolls the board.
static func config_for(level: int, world: int = 0) -> Dictionary:
	level = maxi(1, level)
	var key := "%d|%d|%d" % [world, level, VERSION]
	var cached: Variant = _cache.get(key)
	if cached is Dictionary:
		return cached
	var cfg: Dictionary = handmade(level, world) if level <= HANDMADE.size() else generate(level, world)
	_cache[key] = cfg
	if _cache.size() > CACHE_LIMIT:
		_cache.clear()
		_cache[key] = cfg
	return cfg

static func level_name(cfg: Dictionary) -> String:
	return str(cfg.get("name", FALLBACK_LABEL))

static func shape_of(cfg: Dictionary) -> String:
	return str(cfg.get("shape", "honeycomb"))

## Colour slots the board actually uses, sorted. This is what the ammo draws
## from, so a colour that is not on the board can never be loaded.
static func palette(cfg: Dictionary) -> Array:
	var out: Array = []
	for color in cfg.get("theme", []):
		if not out.has(color):
			out.append(color)
	out.sort()
	return out

## A verified first shot: one aim point that clears at least three bubbles with
## the colour it reports. The rules use it to arm the first bubble so the
## opening beat is always a clean pop.
static func opening(cfg: Dictionary) -> Dictionary:
	var list: Array = cfg.get("openings", [])
	return list[0] if not list.is_empty() else {}

## Board dictionary in the shape `Match` expects. Cells are ordered by row then
## column so two reads of the same config always produce the same iteration.
static func board_of(cfg: Dictionary) -> Dictionary:
	var board := {}
	for item in cfg.get("cells", []):
		var cell := Vector2i(int(item.col), int(item.row))
		board[cell] = {"id": 0, "row": cell.y, "col": cell.x, "color": int(item.color), "gold": false}
	return board

## How many bubbles carry each colour. Used by the balance report and tests.
static func colour_counts(cfg: Dictionary) -> Array:
	var counts := [0, 0, 0, 0, 0, 0]
	for item in cfg.get("cells", []):
		var index: int = int(item.color)
		if index >= 0 and index < counts.size():
			counts[index] += 1
	return counts

# ------------------------------------------------------------------- design

## Everything the generator needs for one level number. Values are clamped to
## what the board can actually hold: six rows, six colours, no compression of
## the playfield and no new palette entries. Level 10000 lands on the same
## ceiling as level 60.
static func design(level: int) -> Dictionary:
	var c := Levels.curve(level)
	var wobble := sin(float(level) * 0.83)
	var harvest := level >= 6 and level % 6 == 0
	var rows := 5
	if level >= 14:
		rows = 6
	if wobble > 0.72 and rows < 6:
		rows += 1
	var colors := 4
	if level >= 8:
		colors = 5
	if level >= 18:
		colors = 6
	if wobble > 0.55 and colors < 6 and level >= 7:
		colors += 1
	elif wobble < -0.78 and colors > 4 and level >= 12:
		colors -= 1
	return {
		"level": level,
		"band": Levels.band(level),
		"curve": c,
		"rows": clampi(rows, 3, SAFE_ROWS),
		"colors": clampi(colors, 3, 6),
		"blob": lerpf(4.6, 2.8, c) * (1.18 if harvest else 1.0),
		"holes": maxi(0, int(c * 3.0)) - int(harvest),
		"harvest": harvest,
		"density": clampf(0.86 + c * 0.13 + wobble * 0.03, 0.82, 1.0),
		"fill": 0,
	}

## How many bubbles a shape should end up with. Thin silhouettes stay thin on
## purpose; solid ones fill out to the board.
static func fill_target(shape: String, rows: int) -> int:
	var factor := 8.4
	if shape == "hanging":
		factor = 6.2
	elif shape == "twin":
		factor = 7.2
	elif shape in ["triangle", "asymmetric", "branches"]:
		factor = 7.6
	return clampi(int(round(rows * factor)), MIN_PIECES, MAX_PIECES)

## Which shape this level asks for. Neighbouring levels never repeat a shape,
## and the first endless stretch avoids the busiest templates.
static func shape_for(level: int, world: int) -> String:
	if level <= HANDMADE.size():
		return str(HANDMADE[level - 1].get("shape", "honeycomb"))
	var index: int = Levels.mix(world, 0x51b7, level, 7) % SHAPES.size()
	var previous: int = Levels.mix(world, 0x51b7, level - 1, 7) % SHAPES.size()
	if index == previous:
		index = (index + 1) % SHAPES.size()
	if level <= 9 and index in [3, 5, 7]:
		index = [0, 1, 2][level % 3]
	return SHAPES[index]

## The order the generator tries shapes in. The first entry is preferred; the
## rest are increasingly conservative fallbacks.
static func shape_order(level: int, world: int) -> Array:
	var order := SHAPES.duplicate()
	var want := shape_for(level, world)
	if order.has(want):
		order.erase(want)
		order.push_front(want)
	var previous := shape_for(maxi(6, level - 1), world) if level > 6 else ""
	if order[0] == previous and order.size() > 1:
		order.push_back(order.pop_front())
	return order

static func variant_for(level: int, world: int, attempt: int) -> int:
	return Levels.mix(world, 0x2c19, level * 71 + attempt, 13) & 0xffff

# ------------------------------------------------------------------ handmade

static func handmade(level: int, world: int) -> Dictionary:
	var source: Dictionary = HANDMADE[clampi(level - 1, 0, HANDMADE.size() - 1)]
	var shape := str(source.get("shape", "honeycomb"))
	var size := clampi(int(source.get("colors", 4)), 3, 6)
	# Handcrafted boards must look identical for every player, so their palette
	# and their colour walk ignore the world seed entirely.
	var theme := _theme_for(size, level, 0)
	var cells := _shape_of(source.get("rows", []))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + level * 37
	var colors := paint(cells, theme, rng, float(source.get("blob", 9.0)))
	var cfg := {
		"kind": "play_bubble",
		"level": level,
		"name": str(source.get("name", "花园")),
		"shape": shape,
		"template": maxi(0, SHAPES.find(shape)),
		"rows": int(source.get("rows", []).size()),
		"colors": theme.size(),
		"theme": theme,
		"cells": _flatten(cells, colors),
		"seed": 9001 + level * 37,
		"gen": VERSION,
		"handmade": true,
		"harvest": false,
		"attempts": 1,
		"fallback": false,
		"aim": source.get("aim", [240.0, 160.0]),
	}
	cfg.openings = _openings(cfg)
	cfg.solve = _solve(cfg)
	return cfg

## Expands the '#' silhouette of a handcrafted level. Short rows are padded and
## long rows clipped, then anything that cannot reach the ceiling is dropped, so
## a typo can never leak an illegal board into play.
static func _shape_of(rows: Array) -> Dictionary:
	var cells: Dictionary = {}
	for row in range(mini(rows.size(), SAFE_ROWS)):
		var text := str(rows[row])
		var width := Grid.columns(row, 0)
		for col in range(width):
			if col >= text.length():
				continue
			var symbol := text[col]
			if symbol == "." or symbol == " ":
				continue
			cells[Vector2i(col, row)] = true
	return reachable(cells)

## Handcrafted boards keep their layout but rotate which palette slot is which,
## so level 3 is not a recolour of level 1. A single virtual stream keeps the
## choice stable for a given world seed.
static func _theme_for(size: int, level: int, world: int) -> Array:
	var slots := [0, 1, 2, 3, 4, 5]
	var shift: int = Levels.mix(world, 0x71c3, level, 3) % 6
	var theme: Array = []
	for i in range(clampi(size, 3, 6)):
		theme.append(slots[(i + shift) % 6])
	return theme

# ----------------------------------------------------------------- generator

static func generate(level: int, world: int) -> Dictionary:
	var plan := design(level)
	var order := shape_order(level, world)
	var last_bad := ""
	var partial := {}
	var started := Time.get_ticks_usec()
	for attempt in range(MAX_TRIES):
		var shape: String = order[attempt % order.size()]
		var rng := RandomNumberGenerator.new()
		rng.seed = Levels.stream(world, "play_bubble", level, VERSION, 11 + attempt)
		var cfg := compose(level, world, plan, shape, rng, attempt)
		var verdict := inspect(cfg)
		if bool(verdict.ok):
			cfg.openings = _openings(cfg)
			if cfg.openings.is_empty():
				last_bad = "no opening"
				continue
			cfg.solve = _solve(cfg)
			if int(cfg.solve.removed) < int(cfg.solve.pieces * SOLVE_QUOTA):
				last_bad = "solve %d/%d" % [cfg.solve.removed, cfg.solve.pieces]
				continue
			cfg.attempts = attempt + 1
			cfg.fallback = false
			if cfg.solve.cleared:
				cfg.usec = Time.get_ticks_usec() - started
				return cfg
			if partial.is_empty() or cfg.solve.removed * partial.solve.pieces > partial.solve.removed * cfg.solve.pieces:
				partial = cfg
			continue
		last_bad = str(verdict.reasons)
	if not partial.is_empty():
		partial.attempts = MAX_TRIES
		partial.usec = Time.get_ticks_usec() - started
		return partial
	var safe := fallback(level, world, plan)
	safe.note = last_bad
	safe.usec = Time.get_ticks_usec() - started
	safe.attempts = MAX_TRIES + 1
	push_warning("bubble: level %d fell back to a honeycomb (%s)" % [level, last_bad])
	return safe

static func compose(level: int, world: int, plan: Dictionary, shape: String, rng: RandomNumberGenerator,
		attempt: int) -> Dictionary:
	var variant := variant_for(level, world, attempt)
	var cells := shape_cells(shape, int(plan.rows), variant, rng, int(plan.holes))
	cells = reachable(cells)
	cells = thin(cells, plan.density, rng)
	cells = reachable(cells)
	cells = thicken(cells, fill_target(shape, int(plan.rows)), rng, int(plan.rows))
	cells = reachable(cells)
	var theme := _theme_for(int(plan.colors), level, world)
	var colors := paint(cells, theme, rng, float(plan.blob))
	return {
		"kind": "play_bubble",
		"level": level,
		"name": _name_for(shape, level, world, bool(plan.harvest)),
		"shape": shape,
		"template": maxi(0, SHAPES.find(shape)),
		"rows": int(plan.rows),
		"colors": theme.size(),
		"theme": theme,
		"cells": _flatten(cells, colors),
		"seed": Levels.stream(world, "play_bubble", level, VERSION, 5),
		"gen": VERSION,
		"handmade": false,
		"harvest": bool(plan.harvest),
		"variant": variant,
		"attempts": attempt + 1,
		"fallback": false,
	}

## The last line of defence. A plain honeycomb with four colours always passes
## legality, always exposes an opening and always solves in the simulation,
## because every colour band is a straight run of at least three.
static func fallback(level: int, world: int, plan: Dictionary) -> Dictionary:
	var rows := clampi(int(plan.rows), 4, 5)
	var theme := _theme_for(4, level, world)
	var cells: Dictionary = {}
	for row in range(rows):
		for col in range(Grid.columns(row, 0)):
			cells[Vector2i(col, row)] = true
	var list := ordered(cells)
	var colors := {}
	for i in range(list.size()):
		colors[list[i]] = theme[(i / 3) % theme.size()]
	var cfg := {
		"kind": "play_bubble",
		"level": level,
		"name": FALLBACK_LABEL,
		"shape": "honeycomb",
		"template": 0,
		"rows": rows,
		"colors": theme.size(),
		"theme": theme,
		"cells": _flatten(cells, colors),
		"seed": Levels.stream(world, "play_bubble", level, VERSION, 991),
		"gen": VERSION,
		"handmade": false,
		"harvest": false,
		"attempts": MAX_TRIES + 1,
		"fallback": true,
		"note": "",
	}
	cfg.openings = _openings(cfg)
	cfg.solve = _solve(cfg)
	return cfg

static func _name_for(shape: String, level: int, world: int, harvest: bool) -> String:
	if harvest:
		return "丰收回廊"
	var base := str(LABELS.get(shape, "花园"))
	return base

# -------------------------------------------------------------------- shapes

## All shapes are plain sets of cells; correctness comes later from
## `reachable()`, which drops anything that cannot trace a path to the ceiling.
## That way a template can be described loosely and still emit a legal board.
static func shape_cells(shape: String, rows: int, variant: int, rng: RandomNumberGenerator,
		holes: int) -> Dictionary:
	var cells: Dictionary = {}
	match shape:
		"triangle":
			cells = _triangle(rows, variant)
		"diamond":
			cells = _diamond(rows, variant)
		"twin":
			cells = _twin(rows, variant)
		"arch":
			cells = _arch(rows, variant)
		"hanging":
			cells = _hanging(rows, variant, rng)
		"asymmetric":
			cells = _asymmetric(rows, variant)
		"branches":
			cells = _branches(rows, variant, rng)
		_:
			cells = _honeycomb(rows, variant)
	if holes > 0:
		cells = _punch(cells, holes, rng)
	return cells

static func _fill(row: int, lo: int, hi: int, cells: Dictionary) -> void:
	var width := Grid.columns(row, 0)
	for col in range(maxi(0, lo), mini(width - 1, hi) + 1):
		cells[Vector2i(col, row)] = true

static func _honeycomb(rows: int, variant: int) -> Dictionary:
	var cells: Dictionary = {}
	var taper := (variant >> 4) % 3
	for row in range(rows):
		var width := Grid.columns(row, 0)
		var inset := 0
		if taper == 1 and row >= rows - 2:
			inset = 1
		elif taper == 2 and row == rows - 1:
			inset = mini(2, width / 2)
		_fill(row, inset, width - 1 - inset, cells)
	return cells

static func _triangle(rows: int, variant: int) -> Dictionary:
	var cells: Dictionary = {}
	var bite := 0.62 + ((variant >> 3) % 3) * 0.12
	for row in range(rows):
		var width := Grid.columns(row, 0)
		var inset := floori(row * bite)
		_fill(row, inset, width - 1 - inset, cells)
	return cells

static func _diamond(rows: int, variant: int) -> Dictionary:
	var cells: Dictionary = {}
	var peak := (rows - 1) * 0.5
	var pinch := 0.75 + ((variant >> 3) % 3) * 0.15
	for row in range(rows):
		var width := Grid.columns(row, 0)
		var inset := floori(absf(row - peak) * pinch)
		_fill(row, inset, width - 1 - inset, cells)
	return cells

static func _twin(rows: int, variant: int) -> Dictionary:
	var cells: Dictionary = {}
	var gap := 2 + (variant >> 2) % 3
	var lean := ((variant >> 4) % 3) - 1
	for row in range(rows):
		var width := Grid.columns(row, 0)
		var center := (width - 1) / 2 + lean * 0.5
		var lo := maxi(0, floori(center - gap * 0.5))
		var hi := mini(width - 1, ceili(center + gap * 0.5))
		_fill(row, 0, lo - 1, cells)
		_fill(row, hi + 1, width - 1, cells)
	return cells

static func _arch(rows: int, variant: int) -> Dictionary:
	var cells: Dictionary = {}
	var gap := 3 + (variant >> 2) % 3
	var lean := ((variant >> 4) % 3) - 1
	for row in range(rows):
		var width := Grid.columns(row, 0)
		_fill(row, 0, width - 1, cells)
		if row < 2:
			continue
		var center := (width - 1) / 2 + lean * 0.5
		var depth := mini(1.0, float(row - 1) / 3.0)
		var half := floori(gap * 0.5 * depth + 0.4)
		if half <= 0:
			continue
		for col in range(floori(center - half), ceilf(center + half) + 1):
			cells.erase(Vector2i(clampi(col, 0, width - 1), row))
	return cells

static func _hanging(rows: int, variant: int, rng: RandomNumberGenerator) -> Dictionary:
	var cells: Dictionary = {}
	_fill(0, 0, Grid.columns(0, 0) - 1, cells)
	# One to three hooks on row 1 carry everything below them.
	var hooks := 1 + (variant >> 3) % 3
	var width := Grid.columns(1, 0)
	var span := maxi(2, width / (hooks + 1))
	for i in range(hooks):
		var center := span * (i + 1) + ((variant >> 5) % 2)
		var seed: Array[Vector2i] = []
		for col in range(center - 1, center + 1):
			if col >= 0 and col < width:
				seed.append(Vector2i(col, 1))
		cells = _merge(cells, sprout(seed, rows))
	return cells

static func _asymmetric(rows: int, variant: int) -> Dictionary:
	var cells: Dictionary = {}
	var flip := (variant & 1) == 1
	for row in range(rows):
		var width := Grid.columns(row, 0)
		var drop := int(row >= rows - 1)
		var left := maxi(0, row - 1 - drop)
		var right := maxi(0, int(row * 0.4) + drop)
		if flip:
			_fill(row, right, width - 1 - left, cells)
		else:
			_fill(row, left, width - 1 - right, cells)
	return cells

static func _branches(rows: int, variant: int, rng: RandomNumberGenerator) -> Dictionary:
	var cells: Dictionary = {}
	_fill(0, 0, Grid.columns(0, 0) - 1, cells)
	var count := 3 + (variant >> 2) % 3
	var width := Grid.columns(1, 0)
	var step := maxi(2, width / count)
	for i in range(count):
		var col := mini(width - 1, 1 + i * step + ((variant >> 4) % 2))
		var seed: Array[Vector2i] = [Vector2i(col, 1)]
		if (variant >> 6) % 3 == 0 and col + 1 < width:
			seed.append(Vector2i(col + 1, 1))
		var length := 2 + (rng.randi() % maxi(1, rows - 2))
		cells = _merge(cells, sprout(seed, mini(rows, 1 + length)))
	return cells

## Everything a set of seeds can reach downwards on the hex grid. Growth is one
## row at a time, so the silhouette always widens by at most one column — which
## is exactly what a hex grid allows without breaking the ceiling link.
static func sprout(seeds: Array, rows: int) -> Dictionary:
	var cells: Dictionary = {}
	var frontier: Array[Vector2i] = []
	for cell: Vector2i in seeds:
		if cell.y < rows and not cells.has(cell):
			cells[cell] = true
			frontier.append(cell)
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for cell in frontier:
			for adjacent in Grid.neighbors(cell, 0):
				if adjacent.y != cell.y + 1 or adjacent.y >= rows:
					continue
				if not Grid.legal(adjacent, 0) or cells.has(adjacent):
					continue
				cells[adjacent] = true
				next.append(adjacent)
		frontier = next
	return cells

static func _merge(into: Dictionary, extra: Dictionary) -> Dictionary:
	for cell: Vector2i in extra:
		into[cell] = true
	return into

## Removes a few cells so layouts are not perfectly solid. Only cells that are
## not the sole link between a region and the ceiling survive the follow-up
## `reachable()` pass, so a punch can never orphan a chunk.
static func _punch(cells: Dictionary, holes: int, rng: RandomNumberGenerator) -> Dictionary:
	var keys: Array = []
	for cell: Vector2i in cells:
		if cell.y > 0:
			keys.append(cell)
	if keys.is_empty():
		return cells
	var out := cells.duplicate()
	for i in range(holes):
		var pick: Vector2i = keys[rng.randi() % keys.size()]
		out.erase(pick)
	return out

## Drops the occasional low-value cell so the density knob has a visible effect
## without ever disconnecting anything.
static func thin(cells: Dictionary, density: float, rng: RandomNumberGenerator) -> Dictionary:
	if density >= 0.995 or cells.size() <= MIN_PIECES:
		return cells
	var droppable: Array = []
	for cell: Vector2i in cells:
		if cell.y == 0:
			continue
		droppable.append(cell)
	if droppable.is_empty():
		return cells
	var keep := clampi(int(round(density * 100.0)), 30, 100)
	var out := cells.duplicate()
	for cell: Vector2i in droppable:
		if rng.randi() % 100 >= keep and out.size() > MIN_PIECES:
			out.erase(cell)
	return out

## Tops up a layout that came out too sparse for its row count. Growth always
## happens next to an existing bubble, so the ceiling link is never broken and an
## already-dense shape is left untouched.
static func thicken(cells: Dictionary, target: int, rng: RandomNumberGenerator, max_row: int = SAFE_ROWS) -> Dictionary:
	var guard := 0
	while cells.size() < target and guard < 240:
		guard += 1
		var frontier: Array = []
		for cell: Vector2i in cells:
			for adjacent in Grid.neighbors(cell, 0):
				if adjacent.y >= max_row or not Grid.legal(adjacent, 0):
					continue
				if cells.has(adjacent) or frontier.has(adjacent):
					continue
				frontier.append(adjacent)
		if frontier.is_empty():
			break
		cells[frontier[rng.randi() % frontier.size()]] = true
	return cells

## Every cell that can trace a path to row 0 over adjacent occupied cells.
## Values are preserved, so this works on a plain occupancy set and on a
## cell -> colour map alike.
static func reachable(cells: Dictionary) -> Dictionary:
	var keep: Dictionary = {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if cell.y == 0:
			keep[cell] = cells[cell]
			queue.append(cell)
	var cursor := 0
	while cursor < queue.size():
		for adjacent in Grid.neighbors(queue[cursor], 0):
			if cells.has(adjacent) and not keep.has(adjacent):
				keep[adjacent] = cells[adjacent]
				queue.append(adjacent)
		cursor += 1
	return keep

## Row-major order keeps every derived structure deterministic.
static func ordered(cells: Dictionary) -> Array:
	var list: Array = []
	for cell: Vector2i in cells:
		list.append(cell)
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	return list

# -------------------------------------------------------------------- colours

## Splits the board into connected patches, then tints whole patches. Growing
## patches first (rather than scattering colours) is what produces readable
## colour areas instead of noise.
static func paint(cells: Dictionary, theme: Array, rng: RandomNumberGenerator, blob: float) -> Dictionary:
	var list := ordered(cells)
	var colors: Dictionary = {}
	if list.is_empty():
		return colors
	var total := list.size()
	var want := clampi(int(round(float(total) / maxf(2.0, blob))), theme.size(), maxi(theme.size(), total / 3))
	var regions := _regions(cells, list, want, blob, rng)
	var slots: Array = []
	for i in range(regions.size()):
		slots.append(theme[i % theme.size()])
	# A rotation keeps the first patch from always being slot 0 while still
	# giving every colour an equal number of patches.
	var shift := rng.randi() % maxi(1, slots.size())
	if shift > 0:
		slots = slots.slice(shift) + slots.slice(0, shift)
	for pass_index in range(2):
		slots = _deconflict(regions, slots, theme, rng, pass_index == 1)
	slots = _ensure_all(slots, theme)
	for i in range(regions.size()):
		var color: int = slots[i]
		for cell: Vector2i in regions[i]:
			colors[cell] = color
	return _repair(cells, colors, theme, regions)

static func _regions(cells: Dictionary, list: Array, count: int, _blob: float,
		rng: RandomNumberGenerator) -> Array:
	var seeds := _seeds(list, count, rng)
	var taken: Dictionary = {}
	var regions: Array = []
	for seed: Vector2i in seeds:
		if taken.has(seed):
			continue
		taken[seed] = true
		regions.append([seed])
	# Every patch grows one cell per round, so the split is spatial instead of
	# first-come-first-served and no patch can be starved by a greedy neighbour.
	var guard := 0
	while taken.size() < list.size() and guard < list.size() * 6:
		guard += 1
		var grew := false
		for index in range(regions.size()):
			var frontier: Array = []
			for current: Vector2i in regions[index]:
				for adjacent in Grid.neighbors(current, 0):
					if cells.has(adjacent) and not taken.has(adjacent) and not frontier.has(adjacent):
						frontier.append(adjacent)
			if frontier.is_empty():
				continue
			var pick: Vector2i = frontier[rng.randi() % frontier.size()]
			taken[pick] = true
			regions[index].append(pick)
			grew = true
		if not grew:
			break
	# Cells walled off by the walk join the closest patch that touches them.
	for cell: Vector2i in list:
		if taken.has(cell):
			continue
		var best := 0
		var weight := -1
		for index in range(regions.size()):
			var touches := 0
			for current: Vector2i in regions[index]:
				if Grid.neighbors(current, 0).has(cell):
					touches += 1
			if touches > weight:
				weight = touches
				best = index
		regions[best].append(cell)
		taken[cell] = true
	return regions

## Farthest-point seeds: every patch starts as far from the others as the board
## allows, which is what keeps a two-island layout reading as two islands.
static func _seeds(list: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	if list.is_empty():
		return out
	out.append(list[rng.randi() % list.size()])
	while out.size() < mini(count, list.size()):
		var best := -1
		var spread := -1.0
		for cell: Vector2i in list:
			if out.has(cell):
				continue
			var nearest := INF
			for seed: Vector2i in out:
				nearest = minf(nearest, Vector2(cell).distance_squared_to(Vector2(seed)))
			if nearest > spread:
				spread = nearest
				best = list.find(cell)
		if best < 0:
			break
		out.append(list[best])
	return out

## Swaps patch colours so two touching patches rarely share one. A shared colour
## is not illegal (the patches simply merge into a bigger run) but it makes the
## board harder to read, so it is treated as a cost to minimise.
static func _deconflict(regions: Array, slots: Array, theme: Array, rng: RandomNumberGenerator,
		last: bool) -> Array:
	var out := slots.duplicate()
	for i in range(regions.size()):
		var near := _near_slots(regions, out, i)
		var current: int = out[i]
		# No same-colour neighbour means this patch already reads as one run.
		if not near.has(current):
			continue
		var best := current
		var best_cost := int(near.get(current, 0))
		for color in theme:
			if color == current:
				continue
			var cost := int(near.get(color, 0))
			if cost < best_cost:
				best_cost = cost
				best = color
		if best != current:
			out[i] = best
	if last:
		# One random nudge avoids a fixed colour cycle on every level.
		var index := rng.randi() % maxi(1, out.size())
		out[index] = theme[rng.randi() % maxi(1, theme.size())]
	return out

## Every palette colour keeps at least one patch, so a generated board never
## silently loses a colour the difficulty budget paid for.
static func _ensure_all(slots: Array, theme: Array) -> Array:
	for color in theme:
		if slots.has(color):
			continue
		var tally: Dictionary = {}
		for value: int in slots:
			tally[value] = int(tally.get(value, 0)) + 1
		var donor := -1
		var most := 1
		for value: int in tally:
			if int(tally[value]) > most:
				most = tally[value]
				donor = value
		if donor < 0:
			continue
		for i in range(slots.size()):
			if slots[i] == donor:
				slots[i] = color
				break
	return slots

static func _near_slots(regions: Array, slots: Array, index: int) -> Dictionary:
	var near: Dictionary = {}
	var probe: Array = regions[index]
	for cell: Vector2i in probe:
		for adjacent in Grid.neighbors(cell, 0):
			for other in range(regions.size()):
				if other == index:
					continue
				if (regions[other] as Array).has(adjacent):
					var color: int = slots[other]
					near[color] = int(near.get(color, 0)) + 1
	return near

## Guarantees the invariants the solver and the player rely on: every palette
## colour is present with at least three bubbles, and stray singletons are
## absorbed by their largest neighbour. Boards that cannot keep every colour
## alive are rejected later by `inspect()`.
static func _repair(_cells: Dictionary, colors: Dictionary, theme: Array, _regions: Array) -> Dictionary:
	for color in theme:
		var group := _largest_run(colors, color)
		if group >= 3:
			continue
		# Too small to ever clear: hand the cells to the strongest neighbour.
		var orphans: Array = []
		for cell: Vector2i in colors:
			if colors[cell] == color:
				orphans.append(cell)
		if orphans.is_empty():
			continue
		var target := _dominant_neighbour(colors, orphans, color)
		if target < 0:
			continue
		for cell: Vector2i in orphans:
			colors[cell] = target
	# Single bubbles with no same-colour neighbour read as noise. Recolouring
	# them into their busiest neighbour never changes connectivity.
	var tally := {}
	for cell: Vector2i in colors:
		tally[colors[cell]] = int(tally.get(colors[cell], 0)) + 1
	for cell: Vector2i in colors:
		var near := {}
		var same := 0
		for adjacent in Grid.neighbors(cell, 0):
			if not colors.has(adjacent):
				continue
			if colors[adjacent] == colors[cell]:
				same += 1
				continue
			near[colors[adjacent]] = int(near.get(colors[adjacent], 0)) + 1
		if same > 0 or near.is_empty():
			continue
		if int(tally.get(colors[cell], 0)) <= 3:
			continue
		var pick := -1
		var weight := 0
		for color: int in near:
			if int(near[color]) > weight:
				weight = near[color]
				pick = color
		if pick < 0:
			continue
		tally[colors[cell]] = int(tally[colors[cell]]) - 1
		tally[pick] = int(tally.get(pick, 0)) + 1
		colors[cell] = pick
	return colors

## `painted` is either cell -> colour slot or cell -> bubble record.
## `Grid.connected` reads `.color` off the values, so slots get a tiny adapter.
static func _largest_run(painted: Dictionary, color: int) -> int:
	var board := _as_board(painted)
	var seen: Dictionary = {}
	var best := 0
	for cell: Vector2i in board:
		if int(board[cell].color) != color or seen.has(cell):
			continue
		var group := Grid.connected(board, [cell], 0, color)
		for member: Vector2i in group:
			seen[member] = true
		best = maxi(best, group.size())
	return best

static func _as_board(painted: Dictionary) -> Dictionary:
	var board: Dictionary = {}
	for cell: Vector2i in painted:
		var value: Variant = painted[cell]
		board[cell] = value if value is Dictionary else {"color": int(value)}
	return board

static func _dominant_neighbour(colors: Dictionary, orphans: Array, skip: int) -> int:
	var tally: Dictionary = {}
	for cell: Vector2i in orphans:
		for adjacent in Grid.neighbors(cell, 0):
			if not colors.has(adjacent):
				continue
			var color: int = colors[adjacent]
			if color == skip:
				continue
			tally[color] = int(tally.get(color, 0)) + 1
	var best := -1
	var weight := 0
	for color: int in tally:
		if int(tally[color]) > weight:
			weight = tally[color]
			best = color
	return best

static func _flatten(cells: Dictionary, colors: Dictionary) -> Array:
	var out: Array = []
	for cell: Vector2i in ordered(cells):
		if not colors.has(cell):
			continue
		out.append({"col": cell.x, "row": cell.y, "color": int(colors[cell])})
	return out

# ---------------------------------------------------------------- inspection

## Structural legality. Cheap enough to run on every attempt. Anything that
## fails here never reaches the player.
static func inspect(cfg: Dictionary) -> Dictionary:
	var reasons: Array = []
	var cells: Array = cfg.get("cells", [])
	if cells.size() < MIN_PIECES or cells.size() > MAX_PIECES:
		reasons.append("piece count %d" % cells.size())
	var theme := _used_colours(cells)
	if theme.size() < 3 or theme.size() > 6:
		reasons.append("palette %d" % theme.size())
	var board: Dictionary = {}
	for item in cells:
		var cell := Vector2i(int(item.col), int(item.row))
		if not Grid.legal(cell, 0):
			reasons.append("illegal cell %s" % str(cell))
			break
		if cell.y >= SAFE_ROWS:
			reasons.append("too low %s" % str(cell))
			break
		if board.has(cell):
			reasons.append("duplicate %s" % str(cell))
			break
		var color: int = int(item.color)
		if color < 0 or color > 5 or not theme.has(color):
			reasons.append("bad colour %d" % color)
			break
		board[cell] = item
	if reachable(board).size() != board.size():
		reasons.append("unanchored pieces")
	var counts := colour_counts(cfg)
	var runs := 0
	for color in theme:
		var size := _largest_run(board, color)
		if size < 3:
			reasons.append("colour %d run %d" % [color, size])
		if size >= 3:
			runs += 1
		if counts[color] < 3:
			reasons.append("colour %d count %d" % [color, counts[color]])
	if runs < mini(2, theme.size()):
		reasons.append("too few runs")
	# The ceiling row must carry at least two bubbles, otherwise the board reads
	# as floating even though every cell is technically anchored.
	var roof := 0
	for cell: Vector2i in board:
		if cell.y == 0:
			roof += 1
	if roof < 3:
		reasons.append("thin ceiling %d" % roof)
	return {"ok": reasons.is_empty(), "reasons": reasons}

static func _used_colours(cells: Array) -> Array:
	var out: Array = []
	for item in cells:
		var color: int = int(item.color)
		if not out.has(color):
			out.append(color)
	out.sort()
	return out

# -------------------------------------------------------------- shot sampling

## Even spread of legal launch angles. The aim point is only a direction carrier:
## `Grid.trace` re-derives the angle and clamps it exactly like the real input.
static func aim_points(steps: int) -> Array:
	var out: Array = []
	var count := maxi(2, steps)
	for i in range(count):
		var angle := lerpf(-Grid.MAX_AIM, Grid.MAX_AIM, float(i) / float(count - 1))
		out.append(Grid.ORIGIN + Vector2.UP.rotated(angle) * 200.0)
	return out

## Every sampled shot that would clear at least three bubbles, best first.
## Ordering prefers shots near straight up so the first one a player tries also
## happens to be a clean pop.
static func _openings(cfg: Dictionary) -> Array:
	var board := board_of(cfg)
	var theme := palette(cfg)
	var out: Array = []
	for aim: Vector2 in aim_points(AIM_STEPS):
		var route := Grid.trace(board, 0, aim)
		if route.cell == Grid.INVALID:
			continue
		var best := {}
		for color in theme:
			var outcome := Match.plan(board, 0, route.cell, route.contact, color)
			if int(outcome.direct.size()) < 3:
				continue
			var gain: int = int(outcome.direct.size()) + int(outcome.loose.size())
			if best.is_empty() or gain > int(best.gain):
				best = {"aim": [aim.x, aim.y], "color": color, "gain": gain,
					"cell": [route.cell.x, route.cell.y]}
		if not best.is_empty():
			out.append(best)
	if out.size() > 1:
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var da: float = absf(float(a.aim[0]) - Grid.ORIGIN.x)
			var db: float = absf(float(b.aim[0]) - Grid.ORIGIN.x)
			return da < db)
	return out

## Bounded multi-step solve. Each step picks the single best sampled shot, so
## this proves "a short, clearly readable line of play exists" — not that every
## random ammo sequence wins. Colours are assumed available, which is the same
## optimism the real ammo draw gives (it only ever loads a colour on the board).
static func _solve(cfg: Dictionary) -> Dictionary:
	var board := board_of(cfg)
	var pieces := board.size()
	var steps := 0
	var removed := 0
	var aims := aim_points(SIM_STEPS)
	while not board.is_empty() and steps < SOLVE_STEPS:
		var best := {}
		var gain_best := 2
		for aim: Vector2 in aims:
			var route := Grid.trace(board, 0, aim)
			if route.cell == Grid.INVALID:
				continue
			for color in _nearby_colours(board, route.cell):
				var outcome := Match.plan(board, 0, route.cell, route.contact, color)
				var gain: int = int(outcome.direct.size()) + int(outcome.loose.size())
				if gain > gain_best:
					gain_best = gain
					best = {"direct": outcome.direct, "loose": outcome.loose}
		if best.is_empty():
			break
		board = Match.apply(board, best.direct, best.loose)
		removed += gain_best
		steps += 1
	return {"steps": steps, "removed": removed, "pieces": pieces,
		"left": board.size(), "cleared": board.is_empty()}

## Colours worth trying at a landing slot: the ones already around it. Trying
## all six would triple the cost of the check for no extra signal.
static func _nearby_colours(board: Dictionary, cell: Vector2i) -> Array:
	var out: Array = []
	for adjacent in Grid.neighbors(cell, 0):
		if not board.has(adjacent):
			continue
		var color: int = board[adjacent].color
		if not out.has(color):
			out.append(color)
	if out.is_empty():
		for adjacent in Grid.neighbors(cell, 0):
			for second in Grid.neighbors(adjacent, 0):
				if adjacent == cell or not board.has(second):
					continue
				var color: int = board[second].color
				if not out.has(color):
					out.append(color)
	return out

# ---------------------------------------------------------------- diagnostics

## Pure measurement for the batch test: how many sampled shots open up, how big
## the biggest fall is, and how a level would play out under the solve check.
static func audit(cfg: Dictionary) -> Dictionary:
	var board := board_of(cfg)
	var theme := palette(cfg)
	var direct := 0
	var banks := 0
	var best_fall := 0
	for aim: Vector2 in aim_points(AIM_STEPS):
		var route := Grid.trace(board, 0, aim)
		if route.cell == Grid.INVALID:
			continue
		if absf(float(aim.x) - Grid.ORIGIN.x) > 60.0:
			banks += 1
		var best := 0
		for color in theme:
			var outcome := Match.plan(board, 0, route.cell, route.contact, color)
			if int(outcome.direct.size()) >= 3:
				best = maxi(best, int(outcome.direct.size()) + int(outcome.loose.size()))
		if best > 0:
			direct += 1
			best_fall = maxi(best_fall, best)
	return {"cells": board.size(), "colours": theme.size(), "openings": direct,
		"share": float(direct) / float(AIM_STEPS), "banks": banks, "best_gain": best_fall,
		"runs": _run_histogram(cfg), "largest_run": _largest(cfg)}

static func _run_histogram(cfg: Dictionary) -> Array:
	var board := board_of(cfg)
	var seen: Dictionary = {}
	var sizes: Array = []
	for cell: Vector2i in board:
		if seen.has(cell):
			continue
		var group := Grid.connected(board, [cell], 0, int(board[cell].color))
		for member: Vector2i in group:
			seen[member] = true
		sizes.append(group.size())
	return sizes

static func _largest(cfg: Dictionary) -> int:
	var sizes := _run_histogram(cfg)
	var best := 0
	for size in sizes:
		best = maxi(best, int(size))
	return best
