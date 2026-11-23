extends RefCounted
## The cheapest path for new track between two cells (A* over the map grid, eight
## directions). Land, hills and water (a bridge) cost different amounts per tile; a step
## along existing track costs only `shared` (a fee for running on it), so new lines share
## old ones; cells outside the opened
## regions can't be used, nor `blocked` ones (other cities' stations: a line joins two
## cities and never runs through a third). Diagonal steps cost 1.41 of a straight one.

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]


## The path as cells from `from` to `to` inclusive, or [] when there's none.
## costs[y * width + x]: what a new tile costs there (INF: impassable); links: track
## already laid, keyed by link(a, b, ...) (a step along it costs `shared`); blocked:
## cell indices never entered, even along track (the goal always may be).
static func find(from: Vector2i, to: Vector2i, costs: PackedFloat32Array, links: Dictionary, width: int, height: int, blocked: Dictionary = {}, shared := 0.0) -> Array:
	# A binary heap of [priority, cell index]; stale entries (a cheaper way was found
	# since) are skipped when popped. Everything is integers: scanning a plain list and
	# string keys made a busy map's routes take seconds (stack/12).
	var cells := width * height
	var start := from.y * width + from.x
	var goal := to.y * width + to.x
	var heap: Array = [[0.0, start]]
	var came := PackedInt32Array()
	came.resize(cells)
	came.fill(-1)
	var cost := PackedFloat32Array()
	cost.resize(cells)
	cost.fill(INF)
	cost[start] = 0.0
	var done := PackedByteArray()
	done.resize(cells)
	while not heap.is_empty():
		var current: int = _pop(heap)[1]
		if done[current]:
			continue
		done[current] = 1
		if current == goal:
			var path := []
			var at := goal
			while at != -1:
				path.push_front(Vector2i(at % width, at / width))
				at = came[at] if at != start else -1
			return path
		var cx := current % width
		var cy := current / width
		for d: Vector2i in DIRS:
			var nx := cx + d.x
			var ny := cy + d.y
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var next := ny * width + nx
			if done[next] or (next != goal and blocked.has(next)):
				continue
			var length := 1.41421356 if d.x != 0 and d.y != 0 else 1.0
			var step := shared * length if links.has(link(current, next, cells)) else costs[next] * length
			if step == INF:
				continue
			var total := cost[current] + step + 0.001 * length   # a hair of length, so shorter wins ties
			if total < cost[next]:
				cost[next] = total
				came[next] = current
				_push(heap, [total + _estimate(nx - to.x, ny - to.y), next])
	return []


## The key for track between two cells (by index y * width + x; either order).
static func link(a: int, b: int, cells: int) -> int:
	return mini(a, b) * cells + maxi(a, b)


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if heap[parent][0] <= item[0]:
			break
		heap[i] = heap[parent]
		i = parent
	heap[i] = item


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	var i := 0
	var n := heap.size()
	while true:
		var child := i * 2 + 1
		if child >= n:
			break
		if child + 1 < n and heap[child + 1][0] < heap[child][0]:
			child += 1
		if heap[child][0] >= last[0]:
			break
		heap[i] = heap[child]
		i = child
	heap[i] = last
	return top


## A lower bound on the remaining cost (free track makes any positive bound unsafe, so
## only the tie-breaking length term).
static func _estimate(dx: int, dy: int) -> float:
	dx = absi(dx)
	dy = absi(dy)
	return 0.001 * (maxi(dx, dy) + 0.41421356 * mini(dx, dy))


## A path's length in tiles (diagonal steps count 1.41).
static func length_of(path: Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		var d: Vector2i = path[i] - path[i - 1]
		total += 1.41421356 if d.x != 0 and d.y != 0 else 1.0
	return total
