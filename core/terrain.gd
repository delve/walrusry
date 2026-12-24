class_name Terrain
extends RefCounted
## Solid boxes on a flat floor: collision, lines of sight and path finding.

const CELL := 0.5
## Boxes are sorted into squares of this size, so that checks only look nearby.
const BUCKET := 4.0

var size: Vector2
var boxes: Array[AABB] = []
var _buckets: Dictionary = {}
var _grids: Dictionary = {}


func _init(p_size: Vector2, box_data: Array) -> void:
	size = p_size
	for b: Dictionary in box_data:
		var r: Array = b.rect
		add_box(AABB(Vector3(r[0], 0, r[1]), Vector3(r[2], b.height, r[3])))


func add_box(box: AABB) -> void:
	boxes.append(box)
	_grids.clear()
	var low := _bucket(Vector2(box.position.x, box.position.z))
	var high := _bucket(Vector2(box.end.x, box.end.z))
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			_buckets.get_or_add(Vector2i(x, y), []).append(box)


func _bucket(pos: Vector2) -> Vector2i:
	return Vector2i((pos / BUCKET).floor())


## Boxes that may touch the rectangle around a point.
func _near(pos: Vector2, reach: float) -> Array:
	var low := _bucket(pos - Vector2.ONE * reach)
	var high := _bucket(pos + Vector2.ONE * reach)
	if low == high:
		return _buckets.get(low, [])
	var found: Array = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			found.append_array(_buckets.get(Vector2i(x, y), []))
	return found


func hits_circle(pos: Vector2, radius: float) -> bool:
	for b: AABB in _near(pos, radius):
		var nearest := Vector2(
			clampf(pos.x, b.position.x, b.end.x), clampf(pos.y, b.position.z, b.end.z))
		if nearest.distance_squared_to(pos) < radius * radius:
			return true
	return false


## Moves a body out of any wall it overlaps, so that walking into walls and
## corners slides along them.
func push_out(pos: Vector2, radius: float) -> Vector2:
	for attempt in 3:
		var moved := false
		for b: AABB in _near(pos, radius):
			var nearest := Vector2(
				clampf(pos.x, b.position.x, b.end.x), clampf(pos.y, b.position.z, b.end.z))
			var away := pos - nearest
			var distance := away.length()
			if distance < radius and distance > 0.0:
				pos = nearest + away / distance * (radius + 0.0005)
				moved = true
		if not moved:
			break
	return pos


## The point to, or the last free spot on the way there if a wall is between.
func stop_at_walls(from: Vector2, to: Vector2, margin: float) -> Vector2:
	var length := from.distance_to(to)
	if length < 0.001:
		return to
	var dir := (to - from) / length
	var beyond := from + dir * (length + margin)
	var free := length + margin
	for b: AABB in _near((from + to) / 2, length / 2 + margin):
		var hit: Variant = b.intersects_segment(Vector3(from.x, 0.1, from.y), Vector3(beyond.x, 0.1, beyond.y))
		if hit != null:
			free = minf(free, from.distance_to(Vector2(hit.x, hit.z)))
	return from + dir * maxf(0.0, free - margin)


func line_clear(from: Vector3, to: Vector3) -> bool:
	# Walk the squares under the line, one border crossing at a time.
	var start := Vector2(from.x, from.z) / BUCKET
	var end := Vector2(to.x, to.z) / BUCKET
	var cell := Vector2i(start.floor())
	var last := Vector2i(end.floor())
	var along := end - start
	var step := Vector2i(signi(last.x - cell.x), signi(last.y - cell.y))
	var gap := Vector2(INF, INF)
	var next := Vector2(INF, INF)
	if step.x != 0:
		gap.x = absf(1.0 / along.x)
		next.x = (cell.x + maxi(step.x, 0) - start.x) / along.x
	if step.y != 0:
		gap.y = absf(1.0 / along.y)
		next.y = (cell.y + maxi(step.y, 0) - start.y) / along.y
	for i in absi(last.x - cell.x) + absi(last.y - cell.y) + 1:
		for b: AABB in _buckets.get(cell, []):
			if b.intersects_segment(from, to) != null:
				return false
		if next.x < next.y:
			cell.x += step.x
			next.x += gap.x
		else:
			cell.y += step.y
			next.y += gap.y
	return true


## How many of a target's head, chest and legs can be seen from a point.
func visible_points(from: Vector3, target: Vector2, height: float) -> int:
	var count := 0
	for part: float in [0.92, 0.65, 0.22]:
		if line_clear(from, Vector3(target.x, height * part, target.y)):
			count += 1
	return count


## A path for a body of this radius. crowd holds {pos, radius} bodies that are
## worth walking around but don't make a place unreachable.
func find_path(from: Vector2, to: Vector2, radius: float, crowd: Array = []) -> Array[Vector2]:
	var grid := _grid_for(radius)
	var touched: Array[Vector2i] = []
	for body: Dictionary in crowd:
		var reach: float = body.radius + radius
		var low := _cell(body.pos - Vector2.ONE * reach)
		var high := _cell(body.pos + Vector2.ONE * reach)
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				var cell := Vector2i(x, y)
				if _centre(cell).distance_to(body.pos) < reach:
					grid.set_point_weight_scale(cell, 8.0)
					touched.append(cell)
	var start := _free_cell(grid, _cell(from))
	var goal := _free_cell(grid, _cell(to))
	var path: Array[Vector2] = []
	for cell: Vector2i in grid.get_id_path(start, goal, true):
		path.append(_centre(cell))
	for cell in touched:
		grid.set_point_weight_scale(cell, 1.0)
	if not path.is_empty():
		path.pop_front()
		if goal == _cell(to):
			if not path.is_empty():
				path.pop_back()
			path.append(to)
	return path


func _grid_for(radius: float) -> AStarGrid2D:
	if _grids.has(radius):
		return _grids[radius]
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((size / CELL).ceil()))
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var cell := Vector2i(x, y)
			grid.set_point_solid(cell, hits_circle(_centre(cell), radius))
	_grids[radius] = grid
	return grid


func _cell(pos: Vector2) -> Vector2i:
	var limit := Vector2i((size / CELL).ceil()) - Vector2i.ONE
	return Vector2i((pos / CELL).floor()).clamp(Vector2i.ZERO, limit)


func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL


func _free_cell(grid: AStarGrid2D, cell: Vector2i) -> Vector2i:
	if not grid.is_point_solid(cell):
		return cell
	for ring in range(1, 7):
		var best := cell
		var best_distance := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var other := cell + Vector2i(x, y)
				if grid.is_in_boundsv(other) and not grid.is_point_solid(other):
					var d := Vector2(x, y).length()
					if d < best_distance:
						best_distance = d
						best = other
		if best_distance < INF:
			return best
	return cell
