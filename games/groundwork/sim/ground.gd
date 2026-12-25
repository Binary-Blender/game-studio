extends RefCounted
## The land as a grid of half-metre cells. Under everything is `base`, which nobody digs;
## on it lie loose dirt, rubble and gravel, each a depth in metres. Machines take from one
## place and add to another, and nothing is ever made or lost (tests/test_ground.gd).
## Heaps that stand too steep slide, a few hundred cells a tick.

const Defs := preload("res://sim/defs.gd")

const CELL := 0.5
const AREA := CELL * CELL
const NX := 320
const NZ := 224
const FIRM := 0.22               # metres of rubble or gravel that carry a truck over a bog
const SLIDES := 260              # cells looked at each tick
const TILE := 8                  # cells along a tile
const TX := NX / TILE
const TZ := NZ / TILE

var base := PackedFloat32Array()
var dirt := PackedFloat32Array()
var rub := PackedFloat32Array()
var grav := PackedFloat32Array()
## 0 firm .. 1 bog, until enough hard stuff lies on it (sinks()).
var soft := PackedFloat32Array()
var kind := PackedByteArray()
## The 4 m tiles that changed since the view, and the paths, last looked: {tile number: true}.
var changed := {}
var route_changed := {}

var _queue := PackedInt32Array()
var _head := 0
var _queued := PackedByteArray()


func _init() -> void:
	base.resize(NX * NZ)
	dirt.resize(NX * NZ)
	rub.resize(NX * NZ)
	grav.resize(NX * NZ)
	soft.resize(NX * NZ)
	kind.resize(NX * NZ)
	_queued.resize(NX * NZ)


static func index(x: float, z: float) -> int:
	return clampi(int(z / CELL), 0, NZ - 1) * NX + clampi(int(x / CELL), 0, NX - 1)


static func inside(x: float, z: float, edge := 0.0) -> bool:
	return x >= edge and z >= edge and x < NX * CELL - edge and z < NZ * CELL - edge


## Smooth height at a point.
func height(x: float, z: float) -> float:
	var fx := clampf(x / CELL - 0.5, 0.0, NX - 1.001)
	var fz := clampf(z / CELL - 0.5, 0.0, NZ - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var i := iz * NX + ix
	var a := base[i] + dirt[i] + rub[i] + grav[i]
	var b := base[i + 1] + dirt[i + 1] + rub[i + 1] + grav[i + 1]
	i += NX
	var c := base[i] + dirt[i] + rub[i] + grav[i]
	var d := base[i + 1] + dirt[i + 1] + rub[i + 1] + grav[i + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


func loose(x: float, z: float) -> float:
	var i := index(x, z)
	return dirt[i] + rub[i] + grav[i]


func mostly_gravel(x: float, z: float) -> bool:
	var i := index(x, z)
	return grav[i] > dirt[i] + rub[i]


## How badly wheels sink here, 0..1. A layer of rubble or gravel carries them.
func sinks(i: int) -> float:
	return soft[i] * (1.0 - clampf((rub[i] + grav[i]) / FIRM, 0.0, 1.0)) if soft[i] > 0.0 else 0.0


## All the loose material within r metres: Vector3(dirt, rubble, gravel), cubic metres.
func volume(x: float, z: float, r: float) -> Vector3:
	var out := Vector3.ZERO
	for i in _disc(x, z, r):
		out += Vector3(dirt[i], rub[i], grav[i])
	return out * AREA


func total() -> Vector3:
	var out := Vector3.ZERO
	for i in NX * NZ:
		out.x += dirt[i]
		out.y += rub[i]
		out.z += grav[i]
	return out * AREA


func _disc(x: float, z: float, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := maxi(int((x - r) / CELL), 0)
	var x1 := mini(int((x + r) / CELL), NX - 1)
	var z0 := maxi(int((z - r) / CELL), 0)
	var z1 := mini(int((z + r) / CELL), NZ - 1)
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var dx := (ix + 0.5) * CELL - x
			var dz := (iz + 0.5) * CELL - z
			if dx * dx + dz * dz <= r * r:
				out.append(iz * NX + ix)
	return out


## Tips material (dirt, rubble, gravel; cubic metres) in a heap r metres across.
func add(x: float, z: float, what: Vector3, r := 1.0) -> void:
	var cells := _disc(x, z, maxf(r, CELL))
	if cells.is_empty():
		cells.append(index(clampf(x, 0.3, NX * CELL - 0.3), clampf(z, 0.3, NZ * CELL - 0.3)))
	var each := what / (cells.size() * AREA)
	for i in cells:
		dirt[i] += each.x
		rub[i] += each.y
		grav[i] += each.z
		_wake(i)
	_mark(x, z, r)


## Digs up to `most` cubic metres within r, no lower than `floor_y`. Returns what came out.
func take(x: float, z: float, r: float, most: float, floor_y := -99.0) -> Vector3:
	var cells := _disc(x, z, r)
	var there := 0.0
	var deep := PackedFloat32Array()
	for i in cells:
		var d := minf(dirt[i] + rub[i] + grav[i], maxf(base[i] + dirt[i] + rub[i] + grav[i] - floor_y, 0.0))
		deep.append(d)
		there += d * AREA
	var got := Vector3.ZERO
	if there <= 0.0001:
		return got
	var share := minf(1.0, most / there)
	for k in cells.size():
		var i := cells[k]
		var d := deep[k] * share
		if d <= 0.0:
			continue
		got += _lift(i, d)
		_wake(i)
	_mark(x, z, r)
	return got * AREA


## Takes a depth off one cell, everything in the mix it lies in.
func _lift(i: int, d: float) -> Vector3:
	var all := dirt[i] + rub[i] + grav[i]
	if all <= 0.0:
		return Vector3.ZERO
	var f := minf(d / all, 1.0)
	var out := Vector3(dirt[i] * f, rub[i] * f, grav[i] * f)
	dirt[i] = maxf(dirt[i] - out.x, 0.0)
	rub[i] = maxf(rub[i] - out.y, 0.0)
	grav[i] = maxf(grav[i] - out.z, 0.0)
	return out


## One cell shaved down to, or filled up to, a level: what a blade does. `load_` is what the
## blade is pushing; returns what it's pushing afterwards.
func grade(i: int, level: float, load_: Vector3, room: float) -> Vector3:
	var h := base[i] + dirt[i] + rub[i] + grav[i]
	if h > level + 0.01:
		var d := minf(h - level, minf(dirt[i] + rub[i] + grav[i], maxf(room - load_.x - load_.y - load_.z, 0.0) / AREA))
		if d > 0.0:
			load_ += _lift(i, d) * AREA
			_touch(i)
	elif h < level - 0.02 and load_.x + load_.y + load_.z > 0.001:
		var all := load_.x + load_.y + load_.z
		var v := minf((level - h) * AREA, all)
		var part := load_ * (v / all)
		dirt[i] += part.x / AREA
		rub[i] += part.y / AREA
		grav[i] += part.z / AREA
		load_ -= part
		_touch(i)
	return load_


## Presses material out of a cell, from underneath: what's on top stays on top.
func squash(i: int, d: float) -> Vector3:
	var out := Vector3.ZERO
	out.x = minf(d, dirt[i])
	out.y = minf(d - out.x, rub[i])
	out.z = minf(d - out.x - out.y, grav[i])
	dirt[i] -= out.x
	rub[i] -= out.y
	grav[i] -= out.z
	_touch(i)
	return out * AREA


func _touch(i: int) -> void:
	_wake(i)
	_mark((i % NX + 0.5) * CELL, (i / NX + 0.5) * CELL, 0.3)


func _mark(x: float, z: float, r: float) -> void:
	mark_tiles(x - r, z - r, x + r, z + r)


func mark_tiles(x0: float, z0: float, x1: float, z1: float, view := true) -> void:
	var size := TILE * CELL
	for tz in range(clampi(int(z0 / size), 0, TZ - 1), clampi(int(z1 / size), 0, TZ - 1) + 1):
		for tx in range(clampi(int(x0 / size), 0, TX - 1), clampi(int(x1 / size), 0, TX - 1) + 1):
			if view:
				changed[tz * TX + tx] = true
			route_changed[tz * TX + tx] = true


func _wake(i: int) -> void:
	if _queued[i] == 0:
		_queued[i] = 1
		_queue.append(i)


func resting() -> bool:
	return _head >= _queue.size()


## Lets what's too steep slide. Eight ways, the steepest first.
func settle(most := SLIDES) -> void:
	for n in most:
		if _head >= _queue.size():
			break
		var i := _queue[_head]
		_head += 1
		_queued[i] = 0
		var ix := i % NX
		var iz := i / NX
		if ix < 1 or iz < 1 or ix > NX - 2 or iz > NZ - 2:
			continue
		var loose_ := dirt[i] + rub[i] + grav[i]
		if loose_ < 0.01:
			continue
		var h := base[i] + loose_
		var steep := lerpf(Defs.REPOSE_DIRT, Defs.REPOSE_RUBBLE, rub[i] / loose_) * CELL
		var worst := 0.0
		var to := -1
		var d := h - (base[i - 1] + dirt[i - 1] + rub[i - 1] + grav[i - 1]) - steep
		if d > worst:
			worst = d
			to = i - 1
		d = h - (base[i + 1] + dirt[i + 1] + rub[i + 1] + grav[i + 1]) - steep
		if d > worst:
			worst = d
			to = i + 1
		d = h - (base[i - NX] + dirt[i - NX] + rub[i - NX] + grav[i - NX]) - steep
		if d > worst:
			worst = d
			to = i - NX
		d = h - (base[i + NX] + dirt[i + NX] + rub[i + NX] + grav[i + NX]) - steep
		if d > worst:
			worst = d
			to = i + NX
		steep *= 1.414
		for j: int in [i - NX - 1, i - NX + 1, i + NX - 1, i + NX + 1]:
			d = (h - (base[j] + dirt[j] + rub[j] + grav[j]) - steep) * 0.9
			if d > worst:
				worst = d
				to = j
		if to < 0 or worst < 0.015:
			continue
		var part := _lift(i, minf(worst * 0.5, loose_))
		dirt[to] += part.x
		rub[to] += part.y
		grav[to] += part.z
		_wake(i)
		_wake(to)
		for j: int in [i - 1, i + 1, i - NX, i + NX]:
			if dirt[j] + rub[j] + grav[j] > 0.01:
				_wake(j)
		for j: int in [i, to]:
			var tile := j / NX / TILE * TX + j % NX / TILE
			changed[tile] = true
			route_changed[tile] = true
	if _head > 4096:
		_queue = _queue.slice(_head)
		_head = 0
