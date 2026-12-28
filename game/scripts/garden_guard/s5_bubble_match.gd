extends RefCounted
## The single placement rule, resolved on a plain board copy.
##
## Both the shot the player commits and the generator's solve check call these
## two functions, so a generated level is only ever judged by the rules the
## player actually meets. Nothing here mutates an activity, scores, grants
## coins or emits events.

const Grid = preload("res://scripts/garden_guard/s5_bubble_grid.gd")

const BOMB := 6
const RAINBOW := 7

## Pure outcome of one placement. `roll` is the colour the shot would take when
## the rules normally draw one at random; a prediction passes -1 so that
## forecasting a shot never touches the activity's random stream.
static func plan(board: Dictionary, parity: int, cell: Vector2i, contact: Vector2i, color: int,
		roll: int = -1) -> Dictionary:
	var direct := {}
	var placed := color if color < BOMB else maxi(0, roll)
	if color == RAINBOW:
		var roots := {}
		for adjacent in Grid.neighbors(cell, parity):
			if board.has(adjacent):
				var tint: int = board[adjacent].color
				if not roots.has(tint):
					roots[tint] = []
				roots[tint].append(adjacent)
		var hit_tint: int = board[contact].color if board.has(contact) else -1
		var best_size := 0
		for tint: int in roots:
			var size_of_group := Grid.connected(board, roots[tint], parity, tint).size()
			if size_of_group > best_size or (size_of_group == best_size and tint == hit_tint):
				best_size = size_of_group
				placed = tint
	elif color == BOMB:
		for adjacent in Grid.neighbors(cell, parity):
			if board.has(adjacent):
				direct[adjacent] = true
	var trial := board.duplicate()
	trial[cell] = {"id": -1, "row": cell.y, "col": cell.x, "color": placed, "gold": false}
	if color == BOMB:
		# The bomb itself exists in the outcome for its independent burst.
		direct[cell] = true
	else:
		var group := Grid.connected(trial, [cell], parity, placed)
		# Rainbow never fizzles when touching an adjacent bubble (pops even a pair of 2).
		if group.size() >= (2 if color == RAINBOW else 3):
			direct = group
	return {"placed": placed, "direct": direct, "loose": loose_of(trial, direct, parity)}

## Everything that loses its path to the ceiling once `direct` is gone.
static func loose_of(board: Dictionary, direct: Dictionary, parity: int) -> Dictionary:
	var loose := {}
	if direct.is_empty():
		return loose
	var remain := {}
	for cell: Vector2i in board:
		if not direct.has(cell):
			remain[cell] = board[cell]
	var roots := []
	for cell: Vector2i in remain:
		if cell.y == 0:
			roots.append(cell)
	var support := Grid.connected(remain, roots, parity)
	for cell in remain:
		if not support.has(cell):
			loose[cell] = true
	return loose

## Board copy with `direct` and `loose` removed. The solve check advances with
## this instead of editing the live grid.
static func apply(board: Dictionary, direct: Dictionary, loose: Dictionary) -> Dictionary:
	var next := {}
	for cell: Vector2i in board:
		if direct.has(cell) or loose.has(cell):
			continue
		next[cell] = board[cell]
	return next
