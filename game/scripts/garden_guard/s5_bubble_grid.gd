extends RefCounted
## Geometry and swept collision shared by the aim guide and the committed shot.
const PITCH := 28.0
const PASS_PITCH := PITCH * 0.86
const RADIUS := PITCH * 0.5
const ROW_HEIGHT := PITCH * 0.866025404
const LEFT := 100.0
const RIGHT := LEFT + 10 * PITCH
const LANE_LEFT := LEFT - RADIUS
const LANE_RIGHT := RIGHT + RADIUS
const CEILING := 70.0
const ORIGIN := Vector2(240, 329)
const DANGER_ROW := 9
const MAX_AIM := deg_to_rad(75.0)
const INVALID := Vector2i(-1, -1)
const EPS := 0.0001

static func position(cell: Vector2i, parity: int) -> Vector2:
	return Vector2(LEFT + (cell.x + 0.5 * ((cell.y + parity) & 1)) * PITCH, CEILING + cell.y * ROW_HEIGHT)

static func columns(row: int, parity: int) -> int:
	return 11 - ((row + parity) & 1)

static func legal(cell: Vector2i, parity: int) -> bool:
	return cell.y >= 0 and cell.y <= DANGER_ROW and cell.x >= 0 and cell.x < columns(cell.y, parity)

static func neighbors(cell: Vector2i, parity: int) -> Array[Vector2i]:
	var diagonal := ((cell.y + parity) & 1) - 1
	return [
		cell + Vector2i(-1, 0), cell + Vector2i(1, 0),
		cell + Vector2i(diagonal, -1), cell + Vector2i(diagonal + 1, -1),
		cell + Vector2i(diagonal, 1), cell + Vector2i(diagonal + 1, 1),
	]

static func direction(aim: Vector2) -> Vector2:
	var delta := aim - ORIGIN
	return Vector2.UP.rotated(clampf(atan2(delta.x, maxf(0.01, -delta.y)), -MAX_AIM, MAX_AIM))

static func indexed(cells: Array) -> Dictionary:
	var board := {}
	for bubble in cells:
		board[Vector2i(bubble.col, bubble.row)] = bubble
	return board

static func trace(board: Dictionary, parity: int, aim: Vector2) -> Dictionary:
	var points := PackedVector2Array([ORIGIN])
	var start := ORIGIN
	var ray := direction(aim)
	var contact := INVALID
	while true:
		var roof := (CEILING - start.y) / ray.y
		var wall := INF
		if absf(ray.x) > EPS:
			wall = ((RIGHT if ray.x > 0.0 else LEFT) - start.x) / ray.x
		var traveled := minf(roof, wall)
		# Forgiving 0.86x pass-through clearance enables surgical gap shots while sharing exact prediction with flight.
		for cell: Vector2i in board:
			var offset := position(cell, parity) - start
			var along := offset.dot(ray)
			var cross := offset.cross(ray)
			var chord := PASS_PITCH * PASS_PITCH - cross * cross
			if along < 0.0 or chord <= EPS:
				continue
			var entry := maxf(0.0, along - sqrt(chord))
			if entry <= traveled:
				traveled = entry
				contact = cell
		var hit := start + ray * traveled
		points.append(hit)
		if contact != INVALID or roof <= wall:
			return {"points": points, "cell": landing(board, parity, hit, contact), "contact": contact}
		start = hit
		ray.x = -ray.x
	return {}

static func landing(board: Dictionary, parity: int, impact: Vector2, contact: Vector2i) -> Vector2i:
	var candidates: Array[Vector2i] = []
	if contact != INVALID:
		candidates = neighbors(contact, parity)
	else:
		for col in range(columns(0, parity)):
			candidates.append(Vector2i(col, 0))
	var best := INVALID
	var distance := PITCH * PITCH + EPS
	for candidate: Vector2i in candidates:
		if legal(candidate, parity) and not board.has(candidate):
			var center := position(candidate, parity)
			var offset := center.distance_squared_to(impact)
			# An empty slot behind the struck bubble cannot be reached from this impact.
			if contact != INVALID and (center - position(contact, parity)).dot(impact - position(contact, parity)) < -EPS:
				continue
			if offset < distance:
				best = candidate
				distance = offset
	return best

static func connected(board: Dictionary, roots: Array, parity: int, color: int = -1) -> Dictionary:
	var pending := roots.duplicate()
	var visited := {}
	for root in roots:
		visited[root] = true
	var cursor := 0
	while cursor < pending.size():
		for cell in neighbors(pending[cursor], parity):
			if not visited.has(cell) and board.has(cell) and (color < 0 or board[cell].color == color):
				visited[cell] = true
				pending.append(cell)
		cursor += 1
	return visited
