extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
## 弹球消砖 board catalogue: five handcrafted farms, then endless procedural ones.
##
## A board is an eight-column grid of at most seven rows plus one guaranteed
## power drop. The rules layer only ever reads `rows`, so a generated board and
## an authored one run through exactly the same physics, scoring and validation.
##
## Generated boards are grown from twelve farm motifs, then dressed with the
## difficulty budget shared by every cabinet (`s5_procedural_levels.gd`). Each
## board is verified before it is handed out: grid bounds, paddle clearance,
## overlap (impossible on a grid), a guaranteed lucky crate, at least one way in,
## and no breakable crate sealed behind granite. Failing attempts retry with a
## fresh seed a bounded number of times, then fall back to a verified shape, so
## the endless ladder can never stall.
##
## Nothing here touches rendering.

const Proto = preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const Data = preload("res://scripts/garden_guard/breakout_catalog.gd")

const GEN_VERSION := 1
const COLS := 8
const MAX_ROWS := 7
const MAX_BRICKS := 40
const MIN_BRICKS := 10
const MAX_HP := 96
const MAX_GRANITE := 3
const MAX_TRIES := 8

## Geometry mirrors `breakout_rules.gd`; the level test asserts they agree.
const FIELD := Rect2(22, 69, 436, 268)
const ORIGIN := Vector2(58, 91)
const CELL := Vector2(52, 25)
const BRICK := Vector2(46, 18)
const PADDLE_Y := 310.0
const CLEARANCE := 24.0

## Five handcrafted boards. Rows are eight cells wide.
const HANDMADE := [
	{
		"name": "初次丰收", "drop": "triple",
		"rows": ["..FFFF..", ".FFLFFF.", "..FFFF.."],
		"hint": "移动挡板，把弹球送回果畦"
	},
	{
		"name": "水果小径", "drop": "wide",
		"rows": ["FFF.....", ".FFF....", "..FFW...", "...FFF..", "..WFLF.."],
		"hint": "木箱要两下，试试斜着弹"
	},
	{
		"name": "木箱宝藏", "drop": "gold",
		"rows": ["..WWWW..", ".WGGGGW.", "..GLGW..", "...WW..."],
		"hint": "黄金砖值双倍分"
	},
	{
		"name": "连锁丰收", "drop": "blast",
		"rows": [".FX..XF.", "..XXXX..", ".F.XX.F.", "..L..L.."],
		"hint": "爆炸砖会把邻居一起带走"
	},
	{
		"name": "丰收挑战", "drop": "magnet",
		"rows": ["..FGGF..", ".FSWWF..", "F.XFFX.F", ".W#FF#W.", "..LFFL.."],
		"hint": "石墙挡路，绕开它找反弹角度"
	},
]

const TEMPLATES := {
	"strip": {"names": ["篱边果畦", "田间横垄", "平畦三步"], "granite": 0, "rows": [4, 6]},
	"stairs": {"names": ["坡地果梯", "层层上坡", "梯田小径"], "granite": 0, "rows": [4, 6]},
	"diamond": {"names": ["菱格花窗", "斜阳果阵", "四方菱田"], "granite": 1, "rows": [4, 7]},
	"ring": {"names": ["草木花环", "环形篱笆", "花环回廊"], "granite": 0, "rows": [4, 6]},
	"heart": {"names": ["心形果圃", "满满心意", "甜心果篮"], "granite": 0, "rows": [4, 6]},
	"flower": {"names": ["五瓣花田", "向阳花开", "花瓣果盘"], "granite": 0, "rows": [5, 7]},
	"mirror": {"names": ["对开果架", "左右逢源", "双面果墙"], "granite": 1, "rows": [4, 6]},
	"checker": {"names": ["交错棋盘", "格子果田", "错落有致"], "granite": 0, "rows": [4, 6]},
	"fortress": {"names": ["双侧堡垒", "双塔果寨", "左右碉堡"], "granite": 2, "rows": [4, 6]},
	"vault": {"names": ["中央宝库", "果仓深处", "藏宝小屋"], "granite": 2, "rows": [4, 6]},
	"islands": {"names": ["分离小岛", "果洲浅滩", "三岛之间"], "granite": 0, "rows": [4, 6]},
	"chain": {"names": ["爆栗谷地", "连锁回廊", "火线果垄"], "granite": 0, "rows": [4, 6]},
}

const ORDER := ["strip", "stairs", "diamond", "ring", "heart", "flower", "mirror",
	"checker", "fortress", "vault", "islands", "chain"]

const SPECIAL_NAMES := {"gold": "金穗丰收", "blast": "爆栗狂欢", "multiball": "多球盛宴"}

## Verified last resort: three plain rows with a lucky crate in the middle.
const SAFE_ROWS := ["..FFFF..", ".FFLFFF.", "..FFFF.."]

static var _cache: Dictionary = {}

# ---------------------------------------------------------------- catalogue

## The single entry point used by rules, saves and tests.
static func config_for(stage: int, world: int) -> Dictionary:
	stage = clampi(stage, 1, Limits.STAGE)
	if world == 0:
		world = 0x51ed270
	var key := "%d|%d|%d" % [world, stage, GEN_VERSION]
	var cached: Variant = _cache.get(key)
	if cached is Dictionary:
		return cached
	var cfg: Dictionary = handmade(stage, world) if stage <= HANDMADE.size() \
		else generate(stage, world)
	_cache[key] = cfg
	if _cache.size() > 48:
		_cache.clear()
		_cache[key] = cfg
	return cfg

static func handmade(stage: int, world: int) -> Dictionary:
	var source: Dictionary = HANDMADE[clampi(stage - 1, 0, HANDMADE.size() - 1)]
	var cfg := {
		"stage": stage,
		"name": source.name,
		"rows": (source.rows as Array).duplicate(),
		"drop": source.drop,
		"hint": source.hint,
		"special": "",
		"template": "handmade",
		"attempts": 1,
		"fallback": false,
		"seed": Proto.stream(world, "play_ball", stage, GEN_VERSION, 3),
	}
	return _finish(cfg)

## Deterministic per stage: the same world seed and stage always rebuild the
## same board, across sessions and platforms.
static func generate(stage: int, world: int) -> Dictionary:
	var budget := Proto.budget(stage)
	var special := special_for(stage)
	var order := template_order(stage, world)
	var last_bad := ""
	for attempt in range(MAX_TRIES):
		var template: String = order[attempt % order.size()]
		var rng := RandomNumberGenerator.new()
		rng.seed = Proto.stream(world, "play_ball", stage, GEN_VERSION, 11 + attempt)
		var cfg := compose(stage, world, budget, special, template, rng, attempt)
		var verdict := validate(cfg)
		if bool(verdict.ok):
			cfg.attempts = attempt + 1
			cfg.fallback = false
			return cfg
		last_bad = str(verdict.reasons)
	var safe := safe_board(stage, world, special)
	safe.attempts = MAX_TRIES + 1
	safe.fallback = true
	safe.note = last_bad
	push_warning("breakout: stage %d fell back to the safe board (%s)" % [stage, last_bad])
	return safe

## A reward board every five stages once the handcrafted set is done.
static func special_for(stage: int) -> String:
	if stage < 10 or stage % 5 != 0:
		return ""
	match int(stage / 5) % 3:
		0:
			return "multiball"
		1:
			return "gold"
		_:
			return "blast"

## Neighbouring stages never open with the same motif.
static func template_order(stage: int, world: int) -> Array:
	var order := ORDER.duplicate()
	var index := Proto.mix(world, 0x7c, stage, 9) % order.size()
	if special_for(stage) == "blast" and order.has("chain"):
		index = order.find("chain")
	var head: String = order[index]
	order.remove_at(index)
	order.push_front(head)
	if stage > 6:
		var previous := template_for(stage - 1, world)
		if order[0] == previous and order.size() > 1:
			var moved: String = order.pop_front()
			order.push_back(moved)
	return order

static func template_for(stage: int, world: int) -> String:
	if stage <= HANDMADE.size():
		return "handmade"
	return ORDER[Proto.mix(world, 0x7c, stage, 9) % ORDER.size()]

static func level_name(stage: int, world: int) -> String:
	return str(config_for(stage, world).get("name", "果畦"))

static func rows_of(cfg: Dictionary) -> Array:
	return cfg.get("rows", SAFE_ROWS)

# ---------------------------------------------------------------- composition

static func compose(stage: int, world: int, budget: Dictionary, special: String,
		template: String, rng: RandomNumberGenerator, attempt: int) -> Dictionary:
	var info: Dictionary = TEMPLATES[template]
	var span: Array = info.rows
	var rows := rng.randi_range(int(span[0]), int(span[1]))
	if special == "gold" or special == "multiball":
		rows = maxi(3, rows - 1)
	var grid := _shape(template, rng, rows, budget)
	_carve(grid, rng, budget)
	_doorway(grid, rows, rng)
	var cells := _dress(grid, rng, budget, special, template, stage)
	var cfg := {
		"stage": stage,
		"name": _pick_name(template, stage, world, special),
		"rows": _to_rows(grid, cells, rows),
		"drop": _drop_for(stage, world, special),
		"special": special,
		"template": template,
		"attempts": attempt + 1,
		"fallback": false,
		"seed": Proto.stream(world, "play_ball", stage, GEN_VERSION, 11 + attempt),
	}
	return _finish(cfg)

static func _pick_name(template: String, stage: int, world: int, special: String) -> String:
	if not special.is_empty():
		return str(SPECIAL_NAMES[special])
	var names: Array = TEMPLATES[template].names
	return str(names[Proto.mix(world, 0x31, stage, 5) % names.size()])

static func _drop_for(stage: int, world: int, special: String) -> String:
	var keys: Array = Data.POWERS.keys()
	if special == "multiball":
		return "triple" if stage % 2 == 0 else "storm"
	if special == "blast":
		return "blast"
	var index := Proto.mix(world, 0x5d, stage, 7) % keys.size()
	return str(keys[index])

# ---------------------------------------------------------------- motifs

static func _shape(template: String, rng: RandomNumberGenerator, rows: int,
		b: Dictionary) -> Array:
	match template:
		"stairs":
			return _stairs(rng, rows, b)
		"diamond":
			return _diamond(rng, rows, b)
		"ring":
			return _ring(rng, rows, b)
		"heart":
			return _heart(rng, rows)
		"flower":
			return _flower(rng, rows, b)
		"mirror":
			return _mirror(rng, rows, b)
		"checker":
			return _checker(rng, rows, b)
		"fortress":
			return _fortress(rng, rows, b)
		"vault":
			return _vault(rng, rows)
		"islands":
			return _islands(rng, rows)
		"chain":
			return _chain(rng, rows)
		_:
			return _strip(rng, rows, b)

static func _grid(rows: int) -> Array:
	var grid := []
	for r in range(rows):
		var line := []
		line.resize(COLS)
		line.fill(false)
		grid.append(line)
	return grid

## Horizontal bands with a channel that wanders down the field.
static func _strip(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var gap := rng.randi_range(0, COLS - 1)
	var width := 1 + int(round(float(b.complexity) * 1.6))
	for r in range(rows):
		for c in range(COLS):
			var local := (c - gap + COLS) % COLS
			if local < width:
				continue
			if r % 3 == 1 and local == width:
				continue
			grid[r][c] = true
		gap = (gap + 1 + rng.randi_range(0, 1)) % COLS
	return grid

static func _stairs(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var flip := rng.randi_range(0, 1) == 1
	var run := clampi(4 + int(round(float(b.scale) * 2.0)), 4, 6)
	for r in range(rows):
		var start := clampi(r - 1 + rng.randi_range(0, 1), 0, COLS - 2)
		for i in range(run):
			var c := start + i
			if c >= COLS:
				continue
			grid[r][(COLS - 1 - c) if flip else c] = true
	return grid

static func _diamond(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var cy := (rows - 1) * .5
	var hollow := float(b.complexity) > .45
	for r in range(rows):
		for c in range(COLS):
			var d := absf(c - 3.5) / 3.7 + absf(r - cy) / maxf(1.0, cy + .7)
			if d <= 1.0 and (not hollow or d >= .42):
				grid[r][c] = true
	for i in range(rng.randi_range(1, 2)):
		grid[rng.randi_range(rows / 2, rows - 1)][3 if rng.randi_range(0, 1) == 0 else 4] = false
	return grid

static func _ring(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var cy := (rows - 1) * .5
	var thickness: float = .46 - float(b.pressure) * .08
	for r in range(rows):
		for c in range(COLS):
			var d := Vector2((c - 3.5) / 3.9, (r - cy) / maxf(1.0, cy + .55)).length()
			if d <= 1.0 and d >= thickness:
				grid[r][c] = true
	# Open the bottom centre so the ball can reach the inside.
	grid[rows - 1][3] = false
	grid[rows - 1][4] = false
	if rows > 1:
		grid[rows - 2][3 + rng.randi_range(0, 1)] = false
	return grid

static func _heart(rng: RandomNumberGenerator, rows: int) -> Array:
	var grid := _grid(rows)
	var sway := rng.randi_range(0, 1)
	for r in range(rows):
		for c in range(COLS):
			var x := (c - 3.5 + sway * .35) / 3.5
			var y := 1.05 - (r + .5) / rows * 2.15
			var a := x * x + y * y - .82
			if a * a * a - x * x * y * y * y <= 0.0:
				grid[r][c] = true
	grid[rows - 1][3] = false
	grid[rows - 1][4] = false
	return grid

static func _flower(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var cy := (rows - 1) * .5
	var petals := 5
	var reach := 2.0 + float(b.scale) * .55
	for r in range(rows):
		for c in range(COLS):
			var d := Vector2((c - 3.5) * .92, (r - cy) * 1.7)
			var filled := d.length() <= 1.05
			for k in range(petals):
				var centre := Vector2.from_angle(TAU * k / petals - PI * .5) * reach
				if d.distance_to(centre) <= 1.15:
					filled = true
			if filled:
				grid[r][c] = true
	return grid

static func _mirror(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var density := .48 + float(b.pressure) * .3
	for r in range(rows):
		for c in range(4):
			if rng.randf() < density:
				grid[r][c] = true
			grid[r][COLS - 1 - c] = grid[r][c]
	grid[rows - 1][3] = false
	grid[rows - 1][4] = false
	return grid

static func _checker(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var shift := rng.randi_range(0, 1)
	var stride := 2 if float(b.complexity) < .6 else 1
	for r in range(rows):
		for c in range(COLS):
			if (r + c * stride + shift) % 2 == 0:
				grid[r][c] = true
	var channel := rng.randi_range(2, 5)
	for r in range(rows):
		grid[r][channel] = false
	return grid

static func _fortress(rng: RandomNumberGenerator, rows: int, b: Dictionary) -> Array:
	var grid := _grid(rows)
	var tower := 2 + int(round(float(b.pressure) * .6))
	for r in range(rows):
		for c in range(tower):
			grid[r][c] = true
			grid[r][COLS - 1 - c] = true
	var bridge := 1 + rows / 2
	if bridge < rows:
		for c in range(COLS):
			if absf(c - 3.5) > .6:
				grid[bridge][c] = true
	grid[rows - 1][3] = false
	grid[rows - 1][4] = false
	return grid

static func _vault(rng: RandomNumberGenerator, rows: int) -> Array:
	var grid := _grid(rows)
	var top := 0
	var bottom := mini(rows - 1, 2)
	for r in range(top, bottom + 1):
		for c in range(2, 6):
			grid[r][c] = true
	for r in range(rows):
		grid[r][1] = true
		grid[r][6] = true
	# A doorway under the vault keeps the core reachable.
	grid[bottom][3] = false
	grid[bottom][4] = false
	grid[rows - 1][2 + rng.randi_range(0, 3)] = false
	return grid

static func _islands(rng: RandomNumberGenerator, rows: int) -> Array:
	var grid := _grid(rows)
	var blocks := [
		Vector4i(0, 1, 1, 2), Vector4i(5, 7, 0, 2),
		Vector4i(2, 4, 3, 4), Vector4i(0, 1, 4, 5), Vector4i(5, 6, 3, 5)
	]
	var start := rng.randi_range(0, 2)
	for i in range(start, mini(start + 3, blocks.size())):
		var cell: Vector4i = blocks[i]
		for r in range(cell.z, mini(cell.w, rows - 1) + 1):
			for c in range(cell.x, cell.y + 1):
				grid[r][c] = true
	if rng.randi_range(0, 1) == 0:
		for r in range(mini(2, rows - 1)):
			grid[r][3] = true
			grid[r][4] = true
	return grid

static func _chain(rng: RandomNumberGenerator, rows: int) -> Array:
	var grid := _grid(rows)
	for r in range(rows):
		if r % 2 == 1 and rng.randf() < .35:
			continue
		var start := rng.randi_range(0, 2) + (2 if r % 2 else 0)
		var count := rng.randi_range(3, 5)
		for i in range(count):
			var c := start + i
			if c >= COLS:
				break
			grid[r][c] = true
	return grid

## Single-cell gaps give the felt room to breathe and give the ball an inside.
static func _carve(grid: Array, rng: RandomNumberGenerator, b: Dictionary) -> void:
	var rows := grid.size()
	var holes := 2 + int(round(float(b.complexity) * 6.0))
	for i in range(holes):
		var r := rng.randi_range(0, rows - 1)
		var c := rng.randi_range(0, COLS - 1)
		grid[r][c] = false

## The lowest occupied row keeps a doorway, so no board is a sealed wall.
static func _doorway(grid: Array, rows: int, rng: RandomNumberGenerator) -> void:
	var low := -1
	for r in range(rows - 1, -1, -1):
		if grid[r].any(func(v): return v):
			low = r
			break
	if low < 0:
		return
	if grid[low].all(func(v): return v):
		grid[low][3 if rng.randi_range(0, 1) == 0 else 4] = false

static func _to_rows(grid: Array, cells: Dictionary, rows: int) -> Array:
	var out := []
	for r in range(rows):
		var line := ""
		for c in range(COLS):
			var key := Vector2i(c, r)
			line += str(cells.get(key, "."))
		out.append(line)
	return out

# ---------------------------------------------------------------- dressing

static func _dress(grid: Array, rng: RandomNumberGenerator, b: Dictionary,
		special: String, template: String, stage: int) -> Dictionary:
	var cells := []
	for r in range(grid.size()):
		for c in range(COLS):
			if grid[r][c]:
				cells.append(Vector2i(c, r))
	_shuffle(cells, rng)
	while cells.size() > MAX_BRICKS:
		cells.pop_back()
	# Granite walls only appear once the basics are learned, never near the ball.
	var granite := 0
	if stage >= 18:
		granite = clampi(int(round(float(b.complexity) * 3.0)),
			0, mini(MAX_GRANITE, int(TEMPLATES[template].granite)))
	var types := {}
	for cell in cells:
		types[cell] = "F"
	var cursor := 0
	for i in range(granite):
		while cursor < cells.size() and cells[cursor].y < 2:
			cursor += 1
		if cursor >= cells.size():
			break
		types[cells[cursor]] = "#"
		cursor += 1
	var stone := int(round(cells.size() * (0.08 + float(b.pressure) * 0.20)))
	var wood := int(round(cells.size() * (0.10 + float(b.pressure) * 0.16)))
	var gold := int(round(cells.size() * (0.05 + float(b.special) * 0.16)))
	if special == "gold":
		gold += 4
		stone = maxi(0, stone - 2)
	elif special == "multiball":
		wood = maxi(1, wood - 1)
		stone = maxi(0, stone - 2)
	elif special == "blast":
		stone = maxi(0, stone - 2)
	for pair in [["S", stone], ["W", wood], ["G", gold]]:
		var kind_ch: String = pair[0]
		var target_n: int = int(pair[1])
		var placed := 0
		if template == "vault" and kind_ch == "G":
			for cell in cells:
				if placed >= target_n:
					break
				if types[cell] == "F" and cell.x >= 2 and cell.x <= 5 and cell.y <= 2:
					types[cell] = "G"
					placed += 1
		elif template == "vault" and kind_ch in ["S", "W"]:
			for cell in cells:
				if placed >= target_n:
					break
				if types[cell] == "F" and (cell.x <= 1 or cell.x >= 6 or cell.y >= 3):
					types[cell] = kind_ch
					placed += 1
		elif template == "fortress" and kind_ch in ["S", "W"]:
			for cell in cells:
				if placed >= target_n:
					break
				if types[cell] == "F" and (cell.x <= 1 or cell.x >= 6):
					types[cell] = kind_ch
					placed += 1
		while placed < target_n and cursor < cells.size():
			var cell: Vector2i = cells[cursor]
			cursor += 1
			if types[cell] != "F":
				continue
			types[cell] = kind_ch
			placed += 1
	# Explosives appear from the first generated boards (stage 6+), clustered on chain boards.
	var blasts := 0
	if stage >= 6:
		blasts = clampi(int(round(float(b.pressure) * 1.9 + float(b.special) * 2.3)), 1, 5)
	if special == "blast":
		blasts = clampi(blasts + 2, 2, 6)
	elif template == "chain" and stage >= 6:
		blasts = clampi(maxi(blasts, 3), 3, 6)
	var anchor := Vector2i(-1, -1)
	for i in range(blasts):
		var cell := Vector2i(-1, -1)
		if template == "chain" and anchor.x >= 0:
			for cand in cells:
				if cand.y >= 1 and types[cand] == "F" and (absi(cand.x - anchor.x) + absi(cand.y - anchor.y)) <= 2:
					cell = cand
					break
		if cell.x < 0:
			cell = _free_cell(cells, types, rng, 1)
		if cell.x >= 0:
			types[cell] = "X"
			anchor = cell
	# One guaranteed lucky crate, two on a multiball board.
	var lucky := 2 if special == "multiball" else 1
	for i in range(lucky):
		var cell := Vector2i(-1, -1)
		if template == "vault":
			for cand in cells:
				if types[cand] == "F" and cand.x >= 2 and cand.x <= 5 and cand.y <= 2:
					cell = cand
					break
		if cell.x < 0:
			cell = _free_cell(cells, types, rng, 0)
		if cell.x >= 0:
			types[cell] = "L"
	# The last lucky crate must survive pruning: fall back to any plain crate.
	if not types.values().has("L") and not cells.is_empty():
		for cell in cells:
			if types[cell] == "F" or types[cell] == "W" or types[cell] == "S":
				types[cell] = "L"
				break
	return types

static func _free_cell(cells: Array, types: Dictionary, rng: RandomNumberGenerator,
		min_row: int) -> Vector2i:
	var start := rng.randi_range(0, maxi(0, cells.size() - 1))
	for i in range(cells.size()):
		var cell: Vector2i = cells[(start + i) % cells.size()]
		if cell.y < min_row:
			continue
		if types[cell] == "F":
			return cell
	return Vector2i(-1, -1)

static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held = list[i]
		list[i] = list[j]
		list[j] = held

# ---------------------------------------------------------------- checks

static func stats(cfg: Dictionary) -> Dictionary:
	var rows: Array = cfg.get("rows", [])
	var bricks := 0
	var hp := 0
	var granite := 0
	var tough := 0
	var special_blocks := 0
	for line in rows:
		for i in range(String(line).length()):
			var type: String = String(line)[i]
			if type == ".":
				continue
			bricks += 1
			hp += int(Data.BRICKS[type][0])
			granite += int(type == "#")
			tough += int(type in ["S", "W"])
			special_blocks += int(type in ["X", "G", "L"])
	return {"bricks": bricks - granite, "hp": hp, "granite": granite,
		"tough": tough, "special": special_blocks, "total": bricks}

static func validate(cfg: Dictionary) -> Dictionary:
	var reasons := []
	var rows: Array = cfg.get("rows", [])
	if rows.size() < 2 or rows.size() > MAX_ROWS:
		reasons.append("rows")
	for line in rows:
		if String(line).length() != COLS:
			reasons.append("width")
	var info := stats(cfg)
	if int(info.total) > MAX_BRICKS:
		reasons.append("bricks")
	if int(info.bricks) < MIN_BRICKS:
		reasons.append("sparse")
	if int(info.hp) > MAX_HP:
		reasons.append("hp")
	if int(info.granite) > MAX_GRANITE:
		reasons.append("granite")
	if not _has_lucky(rows):
		reasons.append("lucky")
	if not _inside_paddle_zone(rows):
		reasons.append("clearance")
	if not _reachable(rows):
		reasons.append("sealed")
	var special: String = str(cfg.get("special", ""))
	if not str(cfg.get("drop", "")) in Data.POWERS:
		reasons.append("drop")
	if not special.is_empty() and not SPECIAL_NAMES.has(special):
		reasons.append("special")
	return {"ok": reasons.is_empty(), "reasons": reasons}

static func _has_lucky(rows: Array) -> bool:
	for line in rows:
		if String(line).contains("L"):
			return true
	return false

static func _inside_paddle_zone(rows: Array) -> bool:
	var bottom := ORIGIN.y + (rows.size() - 1) * CELL.y + BRICK.y * .5
	return bottom <= PADDLE_Y - CLEARANCE

## Flood the empty felt from outside the crate mass. Breakable crates conduct
## (they will be cleared), granite does not. Every breakable crate must be
## reachable this way, which rules out pockets sealed by stone.
static func _reachable(rows: Array) -> bool:
	var height := rows.size()
	var open := {}
	var queue := []
	for r in range(-1, height + 1):
		for c in range(-1, COLS + 1):
			if r >= 0 and r < height and c >= 0 and c < COLS and String(rows[r])[c] == "#":
				continue
			if r == -1 or c == -1 or r == height or c == COLS:
				open[Vector2i(c, r)] = true
				queue.append(Vector2i(c, r))
	var cursor := 0
	while cursor < queue.size():
		var cell: Vector2i = queue[cursor]
		cursor += 1
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + step
			if next.x < -1 or next.x > COLS or next.y < -1 or next.y > height:
				continue
			if open.has(next):
				continue
			if next.x >= 0 and next.x < COLS and next.y >= 0 and next.y < height \
					and String(rows[next.y])[next.x] == "#":
				continue
			open[next] = true
			queue.append(next)
	for r in range(height):
		for c in range(COLS):
			if String(rows[r])[c] != "#" and String(rows[r])[c] != "." and not open.has(Vector2i(c, r)):
				return false
	return true

static func _finish(cfg: Dictionary) -> Dictionary:
	var info := stats(cfg)
	cfg["stats"] = info
	cfg["difficulty"] = snappedf(float(info.hp) / 34.0 + float(info.granite) * .25, 0.01)
	return cfg

## Last resort used only if every attempt is rejected. Verified once in tests.
static func safe_board(stage: int, world: int, special: String) -> Dictionary:
	return _finish({
		"stage": stage,
		"name": str(SPECIAL_NAMES.get(special, "篱边果畦")),
		"rows": SAFE_ROWS.duplicate(),
		"drop": "triple",
		"special": "" if special.is_empty() else special,
		"template": "safe",
		"attempts": MAX_TRIES + 1,
		"fallback": true,
		"seed": Proto.stream(world, "play_ball", stage, GEN_VERSION, 991),
	})
