extends Node2D
## The tabletop: draws the railroad's world isometrically (felt-green land, hills, painted
## water, toy towns, track with sleepers, little trains) and turns the mouse into calls on
## the world: drag from a city to another to build a line, click a city to see its trade,
## click track to pick a line, click a broken-down train to fix it, drag empty ground to
## look around, scroll to zoom. All rules live in scripts/rail/world.gd.
##
## Drawing is split into layers that redraw only when their inputs change (stack/05):
## ground (the map; on opening a region or moving the view), track and towns (on
## building), cargo (crates on the platforms; when a count changes), labels, and the
## moving parts (trains with their loads, the drag preview) every frame.

## A line was built, a train fixed, etc.: the game screen plays sounds and updates.
signal acted(what: String, detail: Dictionary)
## Something can't be done; the reason, for the info line.
signal refused(reason: String)
## The selected line changed (-1: none).
signal line_selected(index: int)
## The selected city changed (-1: none).
signal city_selected(index: int)

const World := preload("res://scripts/rail/world.gd")
const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/art.gd")
const RollingStock := preload("res://scripts/rolling_stock.gd")
const NO_CELL := Vector2i(-99, -99)
const MIN_ZOOM := 1.0
const MAX_ZOOM := 5.0
## How far toward a corner of its tile a station house stands (in tiles).
const STATION_OFFSET := 0.3
## The station house is modelled small (it shares its tile with the platform); drawn this
## much bigger it stands up beside the town's houses.
const STATION_SCALE := 1.5
## Town labels are full size once a tile's half-width is at least this many pixels
## (zoomed in); zoomed out, they shrink with the map.
const LABEL_FULL_HALF := 32.0
## Where a city's buildings stand, around its station (nearest first).
const TOWN_CELLS := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const TOWN_COUNT := [0, 2, 4, 6]
const LOCO_COLOUR := {"grasshopper": Color("3f8f4a"), "pioneer": Color("c8453a"), "american": Color("2f5f9e"), "ten_wheeler": Color("2a8c8c")}
## Goods that put a works (Boomtown's factory) among a town's buildings.
const WORKS := ["coal", "iron", "cloth"]
## Crates drawn on a platform at most (the label gives the count).
const PLATFORM_CRATES := 8

var world: World
var interactive := true
var selected_line := -1
var selected_city := -1
## The city under the mouse (or -1), and the city a drag started from.
var hover_city := -1
var drag_from := -1
var hover_cell := NO_CELL
## Floating "+$1,200" texts: {at (world cell), text, colour, age}.
var popups: Array = []

## The view: the size of half a tile at zoom 1 fits the whole map in the area; zoom
## multiplies it; `pan` moves the map (screen pixels).
var zoom := 1.0
var pan := Vector2.ZERO
var half := Vector2(32, 16)
var origin := Vector2.ZERO
var _area := Rect2()
var _fit_half := 32.0
var _panning := false
var _pan_moved := 0.0
var _press_at := Vector2.ZERO
var _time := 0.0
var _plan_key := ""
var _plan := {}
var _layers := {}
var _keys := {}
var _town_cache_version := -1
var _towns: Array = []   # [cell, zone, stage] for every town building, back to front
var _path_points := {}   # line index -> [PackedVector2Array of cell centres in tiles, cumulative lengths]
## How long the board spent drawing in the last frame, in microseconds (for --bench).
var draw_usec := 0
var _draw_accum := 0
## Microseconds spent drawing each layer since the bench started (for --bench).
var layer_usec := {}
## The triangles of what's being drawn (trains, smoke, crates), sent in one call by
## _flush(): one draw call per shape cost 18 ms a frame for fifty trains (stack/12).
var _tris := PackedVector2Array()
var _tri_colours := PackedColorArray()
var _indices := PackedInt32Array()


## Grass texture and moving light on the water, drawn over the flat ground.
const GROUND_SHADER := preload("res://art/shaders/ground.gdshader")


class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Art.warm()
	RollingStock.warm()
	for name: String in ["ground", "track", "towns", "cargo", "moving", "labels", "top"]:
		var layer := Layer.new()
		layer.name = name
		layer.paint = Callable(self, "_paint_" + name)
		if name == "ground":
			var look := ShaderMaterial.new()
			look.shader = GROUND_SHADER
			layer.material = look
		add_child(layer)
		_layers[name] = layer


## Snow on the land and ice at the water's edge in a hard winter (the ground layer only:
## the towns and trains stay bright).
var winter := false


func set_winter(on: bool) -> void:
	winter = on


# --- the view ---------------------------------------------------------------------------

## Fits the map to `area` (screen pixels) at zoom 1, keeping the current zoom and pan.
func fit(area: Rect2) -> void:
	_area = area
	var n := float(world.width + world.height)
	_fit_half = minf(area.size.x / n, (area.size.y - 30.0) / (n * 0.5))
	_place()


func _place() -> void:
	var hx := _fit_half * zoom
	half = Vector2(hx, hx * 0.5)
	var n := float(world.width + world.height)
	var centre := _area.position + _area.size / 2.0
	# Centre the map, then pan.
	origin = centre - Vector2((world.width - world.height) * half.x / 2.0, n * half.y / 2.0 - half.y) + pan
	_clamp_pan()


## Keeps some of the map on screen whatever the pan.
func _clamp_pan() -> void:
	var n := float(world.width + world.height)
	var map_size := Vector2(n * half.x, n * half.y)
	var limit := (map_size / 2.0).max(Vector2.ZERO)
	var clamped := pan.clamp(-limit, limit)
	if clamped != pan:
		origin += clamped - pan
		pan = clamped


## Zooms by `factor`, keeping the point under `at` (screen) still.
func zoom_at(at: Vector2, factor: float) -> void:
	var before := pos_to_tile(at)
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	_place()
	pan += at - tile_to_pos(before)
	_place()


## Zooms and pans so every open city is in view, with room around them.
func frame_open_cities() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in world.cities.size():
		if world.city_open(i):
			var c := Vector2(world.city_cell(i))
			var iso := Vector2(c.x - c.y, c.x + c.y)
			lo = lo.min(iso)
			hi = hi.max(iso)
	# Width (x - y) is in half-tile widths, height (x + y) in half-tile heights; leave a
	# margin for towns, labels and the panels over the map's corners.
	var hx := minf(_area.size.x / (hi.x - lo.x + 6.0), (_area.size.y - 120.0) * 2.0 / (hi.y - lo.y + 6.0))
	zoom = clampf(hx / _fit_half, MIN_ZOOM, 2.2)
	pan = Vector2.ZERO
	_place()
	var mid := (lo + hi) / 2.0
	look_at_cell(Vector2((mid.y + mid.x) / 2.0, (mid.y - mid.x) / 2.0) + Vector2(0, 0.6))


## Centres the view on a cell (for showing a newly opened region).
func look_at_cell(cell: Vector2) -> void:
	pan += _area.get_center() - tile_to_pos(cell)
	_place()


func tile_to_pos(c: Vector2) -> Vector2:
	return origin + Vector2((c.x - c.y) * half.x, (c.x + c.y) * half.y)


func pos_to_tile(p: Vector2) -> Vector2:
	var a := (p.x - origin.x) / half.x
	var b := (p.y - origin.y) / half.y
	return Vector2((a + b) / 2.0, (b - a) / 2.0)


func pos_to_cell(p: Vector2) -> Vector2i:
	var t := pos_to_tile(p)
	return Vector2i(roundi(t.x), roundi(t.y))


## The city at (or right next to) a screen point, or -1: towns are generous targets.
## `reach` (tiles): 1.3 by default; 0.6 is the station itself.
func city_at(p: Vector2, reach := 1.3) -> int:
	var t := pos_to_tile(p)
	var best := -1
	var best_d := reach
	for i in world.cities.size():
		var d := t.distance_to(Vector2(world.city_cell(i)))
		if d < best_d:
			best_d = d
			best = i
	return best


## The train at a screen point (within a little of its locomotive), or -1. A broken-down
## train in reach wins over a working one passing it, so the click fixes it.
func train_at(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	var reach := maxf(18.0, half.x * 0.6)
	# A broken train's badge sits above the labels, so it can be clicked when a town's
	# label hides the train itself.
	var badge_reach := maxf(14.0, half.x * 0.36)
	for i: int in _train_badges:
		if i < world.trains.size() and world.trains[i].broken > 0.0 and p.distance_to(_train_badges[i]) <= badge_reach:
			return i
	for i in world.trains.size():
		var d := p.distance_to(tile_to_pos(train_tile(i)) + Vector2(0, -half.y * 0.3))
		if d > reach:
			continue
		if world.trains[i].broken <= 0.0:
			d += reach   # behind every broken train in reach
		if d < best_d:
			best_d = d
			best = i
	return best


## Where a washed-out line's badge goes: over the middle of its bridges.
func washout_badge(index: int) -> Vector2:
	var cells: Array = world.bridges(index)
	if cells.is_empty():
		return Vector2.INF
	return tile_to_pos(Vector2(cells[cells.size() / 2])) + Vector2(0, -half.y * 0.9)


## The washed-out line whose badge is under a screen point, or -1.
func washout_at(p: Vector2) -> int:
	var reach := maxf(20.0, half.x * 0.5)
	for i in world.lines.size():
		if world.washed_out(i) and p.distance_to(washout_badge(i)) <= reach:
			return i
	return -1


## The line whose track is under a screen point, or -1 (the newest, where lines share).
func line_at(p: Vector2) -> int:
	var t := pos_to_tile(p)
	var best := -1
	var best_d := 0.45
	for i in world.lines.size():
		var points: PackedVector2Array = _points(i)[0]
		for j in range(1, points.size()):
			var d := Geometry2D.get_closest_point_to_segment(t, points[j - 1], points[j]).distance_to(t)
			if d <= best_d:
				best_d = d
				best = i
	return best


# --- input --------------------------------------------------------------------------------

## Letting go ends a drag even over a panel (the bottom bar, a report card), which would
## otherwise swallow the release and leave the drag stuck.
func _input(event: InputEvent) -> void:
	if interactive and world != null and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and (drag_from >= 0 or _panning):
		release(event.position)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not interactive or world == null:
		return
	if event is InputEventMouseMotion:
		move_to(event.position)
		if _panning:
			_pan_moved += event.relative.length()
			pan += event.relative
			_place()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_at(event.position, 1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_at(event.position, 1.0 / 1.15)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press(event.position)
			else:
				release(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed


func move_to(p: Vector2) -> void:
	hover_city = city_at(p)
	hover_cell = pos_to_cell(p)


## A left press: on a broken train, fix it; on a station, start a line (or, let go there,
## pick the town); on a train or track, pick that line, even close to a town; near a
## town, start a line from it; anywhere else, start dragging the view.
func press(p: Vector2) -> void:
	move_to(p)
	_press_at = p
	var washed := washout_at(p)
	if washed >= 0:
		var cost := float(world.lines[washed].washed)
		var result := world.rebuild_line(washed)
		if result == "rebuilt":
			acted.emit("rebuilt", {"line": washed, "cost": cost})
		else:
			refused.emit(result)
		return
	var train := train_at(p)
	if train >= 0 and world.trains[train].broken > 0.0:
		if world.click_train(train) == "fixed":
			acted.emit("fixed", {"train": train, "cost": float(world.events[-1].cost)})
		return
	var city := city_at(p, 0.6)
	if city < 0:
		var line := line_at(p) if train < 0 else int(world.trains[train].line)
		if line >= 0:
			select_line(line)
			return
		city = city_at(p)
	if city >= 0:
		if not world.city_open(city):
			refused.emit("%s opens with the %s region" % [world.cities[city].name, world.map.regions[world.cities[city].region].name])
			return
		drag_from = city
		return
	_panning = true
	_pan_moved = 0.0


## A left release: finishes a line drag, or ends a pan (a click that didn't move
## deselects).
func release(p: Vector2) -> void:
	move_to(p)
	if _panning:
		_panning = false
		if _pan_moved < 6.0:
			select_line(-1)
			select_city(-1)
		return
	if drag_from < 0:
		return
	var from := drag_from
	drag_from = -1
	var to := city_at(p)
	if to < 0:
		return
	if to == from:
		select_city(from)   # a click on a city: what it makes and wants
		return
	var result := world.build_line(from, to)
	if result == "built":
		select_line(world.lines.size() - 1)
		acted.emit("built", {"line": world.lines.size() - 1})
	else:
		refused.emit(result)


## Right-click: drop a drag in progress, or the selection.
func cancel() -> void:
	if drag_from >= 0:
		drag_from = -1
	else:
		select_line(-1)
		select_city(-1)


## Picks a line (-1: none); a line and a city are never both selected.
func select_line(index: int) -> void:
	if index >= 0 and selected_city >= 0:
		selected_city = -1
		city_selected.emit(-1)
	if index == selected_line:
		return
	selected_line = index
	line_selected.emit(index)


## Picks a city (-1: none), to show its trade.
func select_city(index: int) -> void:
	if index >= 0 and selected_line >= 0:
		selected_line = -1
		line_selected.emit(-1)
	if index == selected_city:
		return
	selected_city = index
	city_selected.emit(index)


## The plan for the line being dragged (to the hovered city), cached until it changes.
func current_plan() -> Dictionary:
	if drag_from < 0 or hover_city < 0 or hover_city == drag_from:
		return {}
	var key := "%d|%d|%d|%d|%.1f" % [drag_from, hover_city, world.version, world.unlocked, world.cash]
	if key != _plan_key:
		_plan_key = key
		_plan = world.plan_line(drag_from, hover_city)
	return _plan


# --- every frame ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null:
		return
	_time += delta
	for popup: Dictionary in popups:
		popup.age += delta
	popups = popups.filter(func(p: Dictionary) -> bool: return p.age < 1.4)
	draw_usec = _draw_accum
	_draw_accum = 0
	var placed := "%s|%s" % [origin, half]
	var look := _layers.ground.material as ShaderMaterial
	look.set_shader_parameter("origin", origin)
	look.set_shader_parameter("half", half)
	var wanted := {
		"ground": "%s|%d|%s" % [placed, world.unlocked, winter],
		"track": "%s|%d|%d" % [placed, world.version, selected_line],
		"towns": "%s|%d|%d" % [placed, world.version, world.unlocked],
		"cargo": "%s|%s" % [placed, _cargo_signature()],
		"labels": "%s|%s" % [placed, _throttled_labels(delta)],
	}
	for name: String in wanted:
		if _keys.get(name) != wanted[name]:
			_keys[name] = wanted[name]
			_layers[name].queue_redraw()
	_layers.moving.queue_redraw()
	_layers.top.queue_redraw()


func popup(cell: Vector2, text: String, colour: Color) -> void:
	popups.append({"at": cell, "text": text, "colour": colour, "age": 0.0})


func _timed(cv: CanvasItem, body: Callable) -> void:
	if world == null:
		return
	var started := Time.get_ticks_usec()
	body.call(cv)
	var spent := Time.get_ticks_usec() - started
	_draw_accum += spent
	layer_usec[cv.name] = layer_usec.get(cv.name, 0) + spent


# --- the ground -----------------------------------------------------------------------------

func _paint_ground(cv: CanvasItem) -> void:
	_timed(cv, _draw_ground)


## The table's edge, then every tile in one triangle list: land, hills, water; regions not
## yet open are dimmed under a dust sheet.
func _draw_ground(cv: CanvasItem) -> void:
	var depth := half.y * 0.9
	var left := tile_to_pos(Vector2(-0.5, world.height - 0.5))
	var bottom := tile_to_pos(Vector2(world.width - 0.5, world.height - 0.5))
	var right := tile_to_pos(Vector2(world.width - 0.5, -0.5))
	var down := Vector2(0, depth)
	cv.draw_colored_polygon(PackedVector2Array([left, bottom, bottom + down, left + down]), Style.SOIL)
	cv.draw_colored_polygon(PackedVector2Array([bottom, right, right + down, bottom + down]), Style.SOIL_DARK)
	var tris := PackedVector2Array()
	var colours := PackedColorArray()
	var lines := PackedVector2Array()
	var line_colours := PackedColorArray()
	for y in world.height:
		for x in world.width:
			var cell := Vector2i(x, y)
			var c := tile_to_pos(Vector2(cell))
			var g := world.ground(cell)
			var colour: Color
			match g:
				"~":
					colour = Style.WATER if (x + y) % 2 == 0 else Style.WATER_ALT
				"^":
					colour = Style.HILL if (x + y) % 2 == 0 else Style.HILL_ALT
				_:
					colour = Style.GRASS if (x + y) % 2 == 0 else Style.GRASS_ALT
			if winter:
				colour = colour.lerp(Style.SNOW, 0.28 if g == "~" else 0.62)
			if not world.is_open(cell):
				colour = colour.lerp(Style.SHEET, 0.62)
			_diamond(tris, colours, c, colour)
			if g == "^":
				var peak := c + Vector2(0, -half.y * 0.35)
				var hill_line := Style.HILL.darkened(0.3) if world.is_open(cell) else Style.SHEET.darkened(0.15)
				_segment(lines, line_colours, peak + Vector2(-half.x * 0.35, half.y * 0.35), peak, hill_line)
				_segment(lines, line_colours, peak, peak + Vector2(half.x * 0.35, half.y * 0.35), hill_line)
			elif g == "~" and (x * 7 + y * 3) % 4 == 0 and world.is_open(cell):
				var w := Vector2(half.x * 0.22, 0)
				_segment(lines, line_colours, c - w + Vector2(0, -half.y * 0.1), c, Style.WAVE)
				_segment(lines, line_colours, c, c + w + Vector2(0, -half.y * 0.1), Style.WAVE)
	var indices := PackedInt32Array()
	indices.resize(tris.size())
	for i in tris.size():
		indices[i] = i
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), indices, tris, colours)
	if not lines.is_empty():
		cv.draw_multiline_colors(lines, line_colours, maxf(1.0, half.x * 0.05))
	# Each closed region's name and what opens it, on the dust sheet.
	for i in range(world.unlocked, world.map.regions.size()):
		var r: Array = world.map.regions[i].rect
		var mid := tile_to_pos(Vector2(float(r[0]) + float(r[2]) / 2.0 - 0.5, float(r[1]) + float(r[3]) / 2.0 - 0.5))
		var text := str(world.map.regions[i].name)
		var font := Style.font(true)
		var size := Style.px(22)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		cv.draw_string(font, mid + Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Style.SHEET.darkened(0.45))
		var sub := "Opens when the railroad is doing well" if i == world.unlocked else "Opens later"
		var sub_size := Style.px(18)
		var sub_w := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size).x
		cv.draw_string(Style.font(), mid + Vector2(-sub_w / 2.0, sub_size * 1.2), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, Style.SHEET.darkened(0.4))


func _diamond(tris: PackedVector2Array, colours: PackedColorArray, c: Vector2, colour: Color) -> void:
	var top := c + Vector2(0, -half.y)
	var r := c + Vector2(half.x, 0)
	var b := c + Vector2(0, half.y)
	var l := c + Vector2(-half.x, 0)
	tris.append_array([top, r, b, top, b, l])
	for i in 6:
		colours.append(colour)


func _segment(points: PackedVector2Array, colours: PackedColorArray, a: Vector2, b: Vector2, colour: Color) -> void:
	points.append(a)
	points.append(b)
	colours.append(colour)


# --- track ------------------------------------------------------------------------------------

func _paint_track(cv: CanvasItem) -> void:
	_timed(cv, _draw_track)


## Every stretch of track once: bridge decks over water, sleepers, then two rails; the
## selected line glows underneath.
func _draw_track(cv: CanvasItem) -> void:
	if selected_line >= 0 and selected_line < world.lines.size():
		var glow := PackedVector2Array()
		for cell: Vector2i in world.lines[selected_line].path:
			glow.append(tile_to_pos(Vector2(cell)))
		cv.draw_polyline(glow, Color(Style.GOLD, 0.55), maxf(6.0, half.x * 0.55), true)
	var decks := PackedVector2Array()
	var deck_colours := PackedColorArray()
	var ties := PackedVector2Array()
	var tie_colours := PackedColorArray()
	var rails := PackedVector2Array()
	var rail_colours := PackedColorArray()
	for key: int in world.links:
		var ends := world.link_cells(key)
		var a: Vector2i = ends[0]
		var b: Vector2i = ends[1]
		var pa := tile_to_pos(Vector2(a))
		var pb := tile_to_pos(Vector2(b))
		var along := pb - pa
		var across := Vector2(-along.y, along.x).normalized() * half.x * 0.13
		if world.ground(a) == "~" or world.ground(b) == "~":
			var w := across * 1.9
			_segment(decks, deck_colours, pa, pb, Style.BRIDGE)
			for k in [0.25, 0.75]:
				var m := pa.lerp(pb, k)
				_segment(decks, deck_colours, m - w, m + w, Style.BRIDGE.darkened(0.25))
		var count := maxi(2, roundi(along.length() / maxf(4.0, half.x * 0.22)))
		for i in count:
			var m := pa.lerp(pb, (i + 0.5) / count)
			_segment(ties, tie_colours, m - across * 1.5, m + across * 1.5, Style.TIE)
		for side in [-1.0, 1.0]:
			_segment(rails, rail_colours, pa + across * side, pb + across * side, Style.RAIL)
	if not decks.is_empty():
		cv.draw_multiline_colors(decks, deck_colours, maxf(4.0, half.x * 0.5))
	if not ties.is_empty():
		cv.draw_multiline_colors(ties, tie_colours, maxf(1.5, half.x * 0.08))
	if not rails.is_empty():
		cv.draw_multiline_colors(rails, rail_colours, maxf(1.0, half.x * 0.05))


# --- towns --------------------------------------------------------------------------------------

func _paint_towns(cv: CanvasItem) -> void:
	_timed(cv, _draw_towns)


## Each city's buildings (Boomtown's toy houses, shops and mills) on the land around its
## station, avoiding track; back to front, so nearer ones cover farther ones.
func _draw_towns(cv: CanvasItem) -> void:
	if _town_cache_version != world.version + 1000 * world.unlocked:
		_town_cache_version = world.version + 1000 * world.unlocked
		_towns = _town_layout()
	for i in world.cities.size():
		_draw_station(cv, i)
	for item: Array in _towns:
		var cell: Vector2i = item[0]
		if item[1] == "station":
			_draw_station_house(cv, cell, item[2])
			continue
		var art := Art.sprite(item[1], item[2], cell, 0)
		if art.is_empty():
			continue
		var k: float = half.x / art.half_tile_px
		var tint := Color.WHITE if world.is_open(cell) else Color(0.75, 0.75, 0.72, 0.55)
		cv.draw_texture_rect(art.texture, Rect2(tile_to_pos(Vector2(cell)) - art.anchor * k, art.canvas * k), false, tint)


func _town_layout() -> Array:
	var out := []
	for i in world.cities.size():
		var city: Dictionary = world.cities[i]
		var centre := world.city_cell(i)
		var wanted: int = TOWN_COUNT[int(city.size)]
		var placed := 0
		for d: Vector2i in TOWN_CELLS:
			if placed >= wanted:
				break
			var cell: Vector2i = centre + d
			if not world.in_bounds(cell) or world.ground(cell) == "~" or world.track.has(cell) or world.city_at.has(cell):
				continue
			var zone := "home"
			var stage := 1 + (Art.pick_for(cell) % 2)
			if placed == 1 and city.makes.any(func(g: String) -> bool: return g in WORKS):
				zone = "factory"
				stage = 1
			elif int(city.size) >= 2 and placed % 2 == 0:
				# Brick shops at most: the tallest of Boomtown's are glass towers, not the 1830s.
				zone = "shop"
				stage = mini(2, int(city.size))
			out.append([cell, zone, stage])
			placed += 1
		if RollingStock.station(0) != null:
			out.append([centre, "station", _station_corner(centre)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return _depth(a) < _depth(b))
	return out


## Where a town-layout item stands, for drawing back to front (a station house sits
## toward a corner of its town's tile).
static func _depth(item: Array) -> float:
	var cell: Vector2i = item[0]
	var d := float(cell.x + cell.y)
	if item[1] == "station":
		var corner: Vector2 = item[2]
		d += (corner.x + corner.y) * STATION_OFFSET
	return d


## The station house goes toward a corner of the town's tile that no track leaves by: the
## back corners first, so the crates on the platform stay in front of it.
func _station_corner(cell: Vector2i) -> Vector2:
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		if not world.has_link(cell, cell + corner) and not (world.has_link(cell, cell + Vector2i(corner.x, 0)) and world.has_link(cell, cell + Vector2i(0, corner.y))):
			return Vector2(corner)
	return Vector2(-1, -1)


func _draw_station_house(cv: CanvasItem, cell: Vector2i, corner: Vector2) -> void:
	var texture := RollingStock.station(Art.pick_for(cell))
	var k := half.x / RollingStock.half_tile_px() * STATION_SCALE
	var at := tile_to_pos(Vector2(cell) + corner * STATION_OFFSET)
	var tint := Color.WHITE if world.is_open(cell) else Color(0.75, 0.75, 0.72, 0.55)
	cv.draw_texture_rect(texture, Rect2(at - RollingStock.anchor() * k, RollingStock.canvas() * k), false, tint)


## The station: a platform with a little roof, in the town's centre.
func _draw_station(cv: CanvasItem, index: int) -> void:
	var cell := world.city_cell(index)
	var c := tile_to_pos(Vector2(cell))
	var open := world.city_open(index)
	var platform := PackedVector2Array([c + Vector2(0, -half.y * 0.55), c + Vector2(half.x * 0.55, 0), c + Vector2(0, half.y * 0.55), c + Vector2(-half.x * 0.55, 0)])
	cv.draw_colored_polygon(platform, Style.PLATFORM if open else Style.PLATFORM.lerp(Style.SHEET, 0.6))


# --- cargo ----------------------------------------------------------------------------------------

func _paint_cargo(cv: CanvasItem) -> void:
	_timed(cv, _draw_cargo)


## What the cargo layer shows: whole crates on hand and waiting, per city.
func _cargo_signature() -> String:
	var parts := PackedStringArray([str(world.unlocked)])
	for i in world.cities.size():
		parts.append("%d,%d" % [world.crates_at(i), world.cities[i].waiting.size()])
	return "|".join(parts)


## Crates stacked on each open city's platform, in their goods' colours: the stock to ship
## first, then crates waiting to change trains.
func _draw_cargo(cv: CanvasItem) -> void:
	for i in world.cities.size():
		if not world.city_open(i):
			continue
		var colours := []
		var city: Dictionary = world.cities[i]
		for good: String in city.stock:
			for k in int(city.stock[good]):
				colours.append(good_colour(good))
		for crate: Dictionary in city.waiting:
			colours.append(good_colour(crate.good))
		var c := tile_to_pos(Vector2(world.city_cell(i)))
		for k in mini(colours.size(), PLATFORM_CRATES):
			# Two rows of four along the platform, the back row first.
			var row := 1 - k / 4
			var col := k % 4
			var at := c + Vector2((col - 1.5) * half.x * 0.2 + row * half.x * 0.12, (row - 0.5) * half.y * 0.32 - (col - 1.5) * half.y * 0.1)
			_cube(at, half.x * 0.085, colours[k])
	_flush(cv)


## A small crate: an isometric cube standing on `at`, `r` half a side (batched).
func _cube(at: Vector2, r: float, colour: Color) -> void:
	var up := Vector2(0, -r * 1.6)
	var left := at + Vector2(-r, 0)
	var right := at + Vector2(r, 0)
	var front := at + Vector2(0, r * 0.5)
	var back := at + Vector2(0, -r * 0.5)
	_quad(left, front, front + up, left + up, colour.darkened(0.25))
	_quad(front, right, right + up, front + up, colour.darkened(0.4))
	_quad(left + up, back + up, right + up, front + up, colour.lightened(0.12))
	var rim := colour.darkened(0.55)
	_line(left + up, back + up, 1.0, rim)
	_line(back + up, right + up, 1.0, rim)


# --- batched drawing ----------------------------------------------------------------------------------

func _quad(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, colour: Color) -> void:
	_tris.append_array([p0, p1, p2, p0, p2, p3])
	for i in 6:
		_tri_colours.append(colour)


## A straight stroke `width` wide, as a thin quad.
func _line(a: Vector2, b: Vector2, width: float, colour: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized() * (width / 2.0)
	_quad(a - n, b - n, b + n, a + n, colour)


## A filled circle, as a fan of eight triangles.
func _disc(c: Vector2, r: float, colour: Color) -> void:
	var last := c + Vector2(r, 0)
	for k in range(1, 9):
		var next := c + Vector2(r, 0).rotated(TAU * k / 8.0)
		_tris.append_array([c, last, next])
		_tri_colours.append_array([colour, colour, colour])
		last = next


## Draws everything batched so far in one call, in the order it was added.
func _flush(cv: CanvasItem) -> void:
	if _tris.is_empty():
		return
	if _indices.size() < _tris.size():
		var from := _indices.size()
		_indices.resize(_tris.size() * 2)
		for i in range(from, _indices.size()):
			_indices[i] = i
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), _indices.slice(0, _tris.size()), _tris, _tri_colours)
	_tris.clear()
	_tri_colours.clear()


func good_colour(id: String) -> Color:
	var info := world.good_info(id)
	return Color(str(info.colour)) if not info.is_empty() else Style.WAGON


# --- moving parts ---------------------------------------------------------------------------------

## The labels' throttle (see _throttled_labels()).
const LABEL_HZ := 4.0
var _label_age := 0.0
var _label_pick := ""
var _label_sig := ""
## Plates' style boxes and text widths, made once (labels redraw often).
var _plate_boxes := {}
var _text_widths := {}


## Where the moving layer put this frame's badges (the top layer draws them), and the
## broken trains' badges by train index (a click on one fixes it).
var _badge_spots := []
var _train_badges := {}


func _paint_moving(cv: CanvasItem) -> void:
	_timed(cv, _draw_moving)


func _draw_moving(cv: CanvasItem) -> void:
	_draw_preview(cv)
	var badges := []
	var train_badges := {}
	_sprite_keys.clear()
	_sprite_textures.clear()
	_sprite_rects.clear()
	if _stock.is_empty() and RollingStock.available(world.rules.locomotives):
		_load_stock()
	var art := not _stock.is_empty()
	var view := get_viewport_rect().grow(half.x * 2.0)
	for i in world.trains.size():
		if not view.has_point(tile_to_pos(train_tile(i))):
			continue   # off screen: nothing to draw (and no badge to click)
		var badge := _draw_train_art(i) if art else _draw_train(i)
		if badge != Vector2.INF:
			badges.append(badge)
			train_badges[i] = badge
	# The Blender trains, back to front (a native sort of depth-and-index keys); then the
	# batch (their smoke and crates) on top.
	_sprite_keys.sort()
	for key: int in _sprite_keys:
		var i := key & 0xFFFF
		cv.draw_texture_rect(_sprite_textures[i], _sprite_rects[i], false)
	# A washed-out bridge: a gap of churning water where it was, and a badge to click.
	for i in world.lines.size():
		if world.washed_out(i):
			for cell: Vector2i in world.bridges(i):
				var at := tile_to_pos(Vector2(cell))
				_disc(at, half.x * 0.28, Color(Style.WATER.darkened(0.25), 0.95))
				if not Style.calm():
					_disc(at + Vector2(sin(_time * 3.0 + cell.x) * half.x * 0.1, 0), half.x * 0.12, Color(1, 1, 1, 0.5))
			badges.append(washout_badge(i))
	_flush(cv)
	_badge_spots = badges
	_train_badges = train_badges


## Above the labels: the badges to click (broken trains, washed-out bridges) and the
## money popping up, so a town's label never hides them.
func _paint_top(cv: CanvasItem) -> void:
	_timed(cv, _draw_top)


func _draw_top(cv: CanvasItem) -> void:
	for at: Vector2 in _badge_spots:
		_badge(cv, at, "!")
	for popup_item: Dictionary in popups:
		var t: float = popup_item.age / 1.4
		var at := tile_to_pos(popup_item.at) + Vector2(0, -half.y * 1.2 - 30.0 * t)
		var size := Style.px(18)
		var width := Style.font(true).get_string_size(popup_item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var colour: Color = popup_item.colour
		colour.a = 1.0 - t * t
		cv.draw_string_outline(Style.font(true), at - Vector2(width / 2.0, 0), popup_item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, colour.a * 0.6))
		cv.draw_string(Style.font(true), at - Vector2(width / 2.0, 0), popup_item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


## While dragging: the route the track would take (dashed), and what it costs.
func _draw_preview(cv: CanvasItem) -> void:
	if drag_from < 0:
		return
	var from := tile_to_pos(Vector2(world.city_cell(drag_from)))
	var plan := current_plan()
	if plan.is_empty() or plan.path.is_empty():
		var to := tile_to_pos(Vector2(world.city_cell(hover_city))) if hover_city >= 0 else get_local_mouse_position()
		cv.draw_dashed_line(from, to, Color(Style.TEXT, 0.7), maxf(2.0, half.x * 0.08), 10.0)
		return
	var points := PackedVector2Array()
	for cell: Vector2i in plan.path:
		points.append(tile_to_pos(Vector2(cell)))
	var colour := Style.GOOD if plan.ok else Style.BAD
	for i in range(1, points.size()):
		cv.draw_dashed_line(points[i - 1], points[i], colour, maxf(3.0, half.x * 0.12), 8.0)
	var end := points[points.size() - 1]
	var text := "$%s" % Style.thousands(roundi(float(plan.cost) * 1000.0))
	if not plan.ok:
		text += " (%s)" % plan.reason
	elif not plan.get("perks", []).is_empty():
		text += " (%s)" % " and ".join(plan.perks.map(func(p: String) -> String: return p.replace("_", " ")))
	_chip(cv, end + Vector2(0, -half.y * 2.2), text, colour)


## Zoomed out past this (a tile's half-width in px), trains draw no smoke: a few pixels of
## it cost a late game, with hundreds of trains, a good part of its frame.
const SMOKE_MIN_HALF := 22.0
## This frame's train sprites, drawn back to front: keys (depth << 16 | index) and, by
## index, each one's texture and rectangle.
var _sprite_keys := PackedInt64Array()
var _sprite_textures: Array[Texture2D] = []
var _sprite_rects: Array[Rect2] = []


## A Blender train: the locomotive at its heading, a coach and a goods wagon behind (the
## wagon's crates stacked on its deck), following the track; smoke from the stack while
## it runs, steam and a "!" when it's broken. Returns where a broken train's badge goes.
## Late games run hundreds of trains, so this keeps to one path lookup a car and reads
## textures from flat arrays (see _stock).
func _draw_train_art(index: int) -> Vector2:
	var train: Dictionary = world.trains[index]
	var dir := float(train.dir)
	var moving: bool = train.state == "moving" and train.broken <= 0.0
	var bob := sin(_time * 18.0 + index) * 0.6 if moving and not Style.calm() else 0.0
	var k: float = half.x / float(_stock.half_tile_px)
	var anchor: Vector2 = _stock.anchor * k
	var size: Vector2 = _stock.canvas * k
	var data := _points(int(train.line))
	var badge := Vector2.INF
	for car in 3:
		var along: float = float(train.pos) - dir * car * 0.48
		var place := _place_along(data, along)
		var mid: Vector2 = place[0]
		var ahead: Vector2 = place[1] * dir
		var heading := posmod(roundi(atan2(ahead.y, ahead.x) / (PI / 4.0)), 8)
		var at := origin + Vector2((mid.x - mid.y) * half.x, (mid.x + mid.y) * half.y + bob)
		var textures: Array = _stock.textures[train.loco] if car == 0 else (_stock.coach if car == 1 else _stock.wagon)
		_sprite_keys.append((int((mid.x + mid.y) * 64.0 + 8.0 * car) + (1 << 20)) << 16 | _sprite_textures.size())
		_sprite_textures.append(textures[heading])
		_sprite_rects.append(Rect2(at - anchor, size))
		if car == 2 and not train.crates.is_empty():
			var goods := []
			for crate: Dictionary in train.crates:
				if not crate.good in goods:
					goods.append(crate.good)
			var deck := Vector2(0, -_stock.deck * half.x)
			var n := mini(goods.size(), 3)
			for g in n:
				var t := (g + 1.0) / (n + 1.0) - 0.5
				_cube(tile_to_pos(mid + ahead * t * 0.3) + Vector2(0, bob) + deck, half.x * 0.07, good_colour(goods[g]))
		elif car == 0:
			var puff: Vector2 = _stock.smoke[train.loco][heading]
			var stack: Vector2 = at + puff * k
			if train.broken > 0.0:
				_steam(stack, index)
				badge = stack + Vector2(0, -half.y * 1.2)
			elif moving and not Style.calm() and half.x > SMOKE_MIN_HALF:
				for p in 2:
					var phase := fmod(_time * 1.6 + p / 2.0 + index * 0.13, 1.0)
					_disc(stack + Vector2(-dir * phase * half.x * 0.3, -half.y * (0.1 + phase * 0.9)), half.x * (0.06 + phase * 0.08), Color(1, 1, 1, 0.55 * (1.0 - phase)))
	return badge


## A point `along` a line and the direction of the track there (both in tiles), from
## _points() data.
static func _place_along(data: Array, along: float) -> Array:
	var points: PackedVector2Array = data[0]
	var dist: PackedFloat32Array = data[1]
	var last := points.size() - 1
	if along <= 0.0:
		var out := (points[0] - points[1]).normalized()
		return [points[0] + out * -along, -out]
	if along >= dist[last]:
		var on := (points[last] - points[last - 1]).normalized()
		return [points[last] + on * (along - dist[last]), on]
	var i := dist.bsearch(along)
	var span := dist[i] - dist[i - 1]
	return [points[i - 1].lerp(points[i], (along - dist[i - 1]) / span if span > 0.0 else 0.0), (points[i] - points[i - 1]).normalized()]


## The Blender trains, read once: textures per vehicle per heading, smoke points, and the
## sizes to place them ({} without the art).
var _stock := {}


func _load_stock() -> void:
	_stock = {}
	if not RollingStock.available(world.rules.locomotives):
		return
	var textures := {}
	var smoke := {}
	for loco: Dictionary in world.rules.locomotives:
		var id := str(loco.id)
		textures[id] = range(8).map(func(h: int) -> Texture2D: return RollingStock.vehicle(id, h))
		smoke[id] = range(8).map(func(h: int) -> Vector2:
			var at := RollingStock.smoke(id, h)
			return at if at != Vector2.INF else Vector2(0, -60))
	_stock = {"textures": textures, "smoke": smoke,
		"coach": range(8).map(func(h: int) -> Texture2D: return RollingStock.vehicle("coach", h)),
		"wagon": range(8).map(func(h: int) -> Texture2D: return RollingStock.vehicle("wagon", h)),
		"anchor": RollingStock.anchor(), "canvas": RollingStock.canvas(), "half_tile_px": RollingStock.half_tile_px(),
		"deck": RollingStock.deck_z() * RollingStock.Z_PER_HALF}


## A little toy train (when there's no Blender art): locomotive (its colour by type) and two cars behind, following
## the track; smoke when it runs; a breakdown shows steam and a "!" to click. Batched;
## returns where a broken train's badge goes (Vector2.INF when it runs).
func _draw_train(index: int) -> Vector2:
	var train: Dictionary = world.trains[index]
	var colour: Color = LOCO_COLOUR.get(train.loco, Style.ACCENT)
	var dir := float(train.dir)
	var bob := 0.0 if Style.calm() or train.state != "moving" or train.broken > 0.0 else sin(_time * 18.0 + index) * 0.6
	var length := 0.42
	var badge := Vector2.INF
	for car in [2, 1, 0]:
		var along: float = float(train.pos) - dir * car * (length + 0.06)
		var a := tile_to_pos(_tile_along(int(train.line), along - dir * length / 2.0))
		var b := tile_to_pos(_tile_along(int(train.line), along + dir * length / 2.0))
		var lift := Vector2(0, -half.y * 0.32 + bob)
		var fill: Color = colour if car == 0 else (Style.COACH if car == 1 else Style.WAGON)
		_box(a + lift, b + lift, half.x * 0.17, half.y * 0.38, fill)
		if car == 2:
			# The goods wagon's load: a crate per good on board, in its colour.
			var goods := []
			for crate: Dictionary in train.crates:
				if not crate.good in goods:
					goods.append(crate.good)
			for k in mini(goods.size(), 3):
				var spot := a.lerp(b, (k + 1.0) / (mini(goods.size(), 3) + 1.0)) + lift + Vector2(0, -half.y * 0.38)
				_cube(spot, half.x * 0.07, good_colour(goods[k]))
		if car == 0:
			var front := b + lift + Vector2(0, -half.y * 0.38)
			var stack := front.lerp(a + lift + Vector2(0, -half.y * 0.38), 0.25)
			_line(stack, stack + Vector2(0, -half.y * 0.35), maxf(2.0, half.x * 0.09), Style.RAIL)
			if train.broken > 0.0:
				_steam(stack + Vector2(0, -half.y * 0.4), index)
				badge = stack + Vector2(0, -half.y * 1.6)
			elif train.state == "moving" and not Style.calm():
				for p in 3:
					var phase := fmod(_time * 1.6 + p / 3.0 + index * 0.13, 1.0)
					_disc(stack + Vector2(-dir * phase * half.x * 0.3, -half.y * (0.4 + phase * 0.9)), half.x * (0.06 + phase * 0.08), Color(1, 1, 1, 0.55 * (1.0 - phase)))
	return badge


## An oriented box seen from above at an angle: the sides facing the viewer, then the top
## (batched).
func _box(a: Vector2, b: Vector2, width: float, height: float, fill: Color) -> void:
	var along := (b - a)
	if along.length() < 1.0:
		return
	var across := Vector2(-along.y, along.x).normalized() * width
	var up := Vector2(0, -height)
	var base := PackedVector2Array([a - across, b - across, b + across, a + across])
	var centre := (a + b) / 2.0
	for k in 4:
		var p: Vector2 = base[k]
		var q: Vector2 = base[(k + 1) % 4]
		var outward := ((p + q) / 2.0 - centre)
		# A face shows when it faces down the screen (toward the viewer); one edge-on is skipped.
		if outward.y > 0.5:
			_quad(p, q, q + up, p + up, fill.darkened(0.2 if absf(outward.x) > absf(outward.y) else 0.35))
	var top := [base[0] + up, base[1] + up, base[2] + up, base[3] + up]
	_quad(top[0], top[1], top[2], top[3], fill)
	var rim := fill.darkened(0.4)
	for k in 4:
		_line(top[k], top[(k + 1) % 4], 1.0, rim)


func _steam(at: Vector2, index: int) -> void:
	for p in 4:
		var phase := 0.5 if Style.calm() else fmod(_time * 1.1 + p / 4.0 + index * 0.21, 1.0)
		_disc(at + Vector2(sin(p * 2.1) * half.x * 0.2 * phase, -half.y * phase * 1.2), half.x * (0.08 + phase * 0.12), Color(0.85, 0.85, 0.85, 0.7 * (1.0 - phase)))


## A round gold badge with a mark in it: something to click.
func _badge(cv: CanvasItem, at: Vector2, mark: String) -> void:
	var pulse := 1.0 if Style.calm() else 1.0 + 0.08 * sin(_time * 6.0)
	var r := maxf(11.0, half.x * 0.3) * pulse
	cv.draw_circle(at, r + 2.0, Color(0, 0, 0, 0.5))
	cv.draw_circle(at, r, Style.GOLD)
	var size := Style.px(18)
	var w := Style.font(true).get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	cv.draw_string(Style.font(true), at + Vector2(-w / 2.0, size * 0.36), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Style.PANEL)


func _paint_labels(cv: CanvasItem) -> void:
	_timed(cv, func(c: CanvasItem) -> void:
		for i in world.cities.size():
			_draw_city_label(c, i))


## The labels' signature, re-read at most LABEL_HZ times a second (at 3x the passenger
## counts change nearly every frame), but at once when the highlight changes.
func _throttled_labels(delta: float) -> String:
	_label_age += delta
	var pick := "%d|%d|%d|%s" % [hover_city, drag_from, selected_city, interactive]
	if _label_age >= 1.0 / LABEL_HZ or pick != _label_pick or _label_sig == "":
		_label_age = 0.0
		_label_pick = pick
		_label_sig = _label_signature()
	return _label_sig


## What the labels show: they redraw only when a number on them (or the highlight) changes.
func _label_signature() -> String:
	var parts := PackedStringArray([str(hover_city), str(drag_from), str(selected_city), str(world.unlocked), str(world.lines.size()), str(world.version), str(interactive)])
	for i in world.cities.size():
		parts.append("%d,%d" % [int(world.cities[i].passengers), world.crates_at(i)])
	return "|".join(parts)


## A city's label: its name on one plate and, just below, its trade on another: a filled
## crate and count for each good it makes (on hand), an outline for each good it wants, and
## (on a line) a figure and the passengers waiting. Pointed at, picked or dragged from, it
## spells "wants" out too. Labels scale with the map (see label_scale()), so zooming out
## doesn't bury the map under them.
func _draw_city_label(cv: CanvasItem, index: int) -> void:
	if not interactive:
		return
	var city: Dictionary = world.cities[index]
	var open := world.city_open(index)
	var c := tile_to_pos(Vector2(world.city_cell(index))) + Vector2(0, half.y * 0.9)
	var highlight := index == hover_city or index == drag_from or index == selected_city
	var k := label_scale()
	var alpha := 0.85 if open else 0.6
	var top := _plate(cv, c, [["name", Style.TEXT if open else Style.MUTED, str(city.name)]], alpha, highlight, k)
	var trade := []
	for good: String in city.makes:
		trade.append(["made", good_colour(good), str(int(city.stock.get(good, 0.0)))])
	if highlight:
		trade.append(["word", Style.MUTED, "wants"])
	for good: String in city.wants:
		trade.append(["wanted", good_colour(good), ""])
	if open and served(index):
		trade.append(["people", Style.MUTED if city.passengers < 25.0 else Style.GOLD, str(int(city.passengers))])
	var size := float(Style.px(15)) * k
	_plate(cv, Vector2(c.x, top.end.y + 2.0 * k + (size + 6.0 * k) / 2.0), trade, alpha, false, k)


## How big the towns' labels are drawn: full size when zoomed in (a tile at least
## LABEL_FULL_HALF pixels across, per half), smaller as the map shrinks, so the labels
## keep their size against the map.
func label_scale() -> float:
	return clampf(half.x / LABEL_FULL_HALF, 0.4, 1.0)


## Draws `pieces` ([kind, colour, text]; kind "name", "made", "word", "wanted" or
## "people") in a row on a dark plate with rounded ends, centred on `at`, at scale `k`.
## Returns the plate's rectangle.
func _plate(cv: CanvasItem, at: Vector2, pieces: Array, alpha: float, highlight: bool, k: float) -> Rect2:
	var size := maxi(1, roundi(Style.px(15) * k))
	var name_size := maxi(1, roundi(Style.px(18) * k))
	var font := Style.font(true)
	var box := float(size) * 0.8
	var gap := 5.0 * k
	var pad := 7.0 * k
	var width := 0.0
	var tallest := 0
	for piece: Array in pieces:
		width += _piece_width(piece, font, size, name_size, box) + gap
		tallest = maxi(tallest, name_size if piece[0] == "name" else size)
	width -= gap
	var height := float(tallest) + 6.0 * k
	var rect := Rect2(at + Vector2(-width / 2.0 - pad, -height / 2.0), Vector2(width + pad * 2.0, height))
	if pieces.is_empty():
		return rect
	var box_key := "%.2f|%d|%s" % [alpha, int(height / 2.0), highlight]
	if not _plate_boxes.has(box_key):
		_plate_boxes[box_key] = Style.box(Color(Style.PANEL, alpha), int(height / 2.0), Style.GOLD if highlight else Color.TRANSPARENT, 2 if highlight else 0, 0)
	_plate_boxes[box_key].draw(cv.get_canvas_item(), rect)
	var x := rect.position.x + pad
	var mid := rect.position.y + height / 2.0
	var thin := maxf(1.0, k)
	for piece: Array in pieces:
		var colour: Color = piece[1]
		match piece[0]:
			"name":
				cv.draw_string(font, Vector2(x, mid + name_size * 0.35), piece[2], HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, colour)
			"made":
				cv.draw_rect(Rect2(x, mid - box / 2.0, box, box), colour)
				cv.draw_rect(Rect2(x, mid - box / 2.0, box, box), Style.TEXT, false, thin)
				cv.draw_string(font, Vector2(x + box + 3.0 * k, mid + size * 0.35), piece[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Style.TEXT)
			"word":
				cv.draw_string(font, Vector2(x, mid + size * 0.35), piece[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
			"wanted":
				# A light rim inside and out, so a dark good (coal) shows on the dark plate.
				var b := box
				cv.draw_rect(Rect2(x, mid - b / 2.0, b, b), Style.MUTED, false, thin)
				cv.draw_rect(Rect2(x + 1.5 * k, mid - b / 2.0 + 1.5 * k, b - 3.0 * k, b - 3.0 * k), colour, false, 3.0 * k)
				cv.draw_rect(Rect2(x + 4.0 * k, mid - b / 2.0 + 4.0 * k, b - 8.0 * k, b - 8.0 * k), Style.MUTED, false, thin)
			"people":
				# A little figure: a head over shoulders, then the count.
				cv.draw_circle(Vector2(x + box / 2.0, mid - box * 0.22), box * 0.2, colour)
				cv.draw_rect(Rect2(x + box * 0.18, mid + box * 0.02, box * 0.64, box * 0.4), colour)
				cv.draw_string(font, Vector2(x + box + 2.0 * k, mid + size * 0.35), piece[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
		x += _piece_width(piece, font, size, name_size, box) + gap
	return rect


func _piece_width(piece: Array, font: Font, size: int, name_size: int, box: float) -> float:
	match piece[0]:
		"name":
			return _text_width(font, piece[2], name_size)
		"made", "people":
			return box * 1.2 + _text_width(font, piece[2], size)
		"word":
			return _text_width(font, piece[2], size)
	return box


func _text_width(font: Font, text: String, size: int) -> float:
	var key := "%d|%s" % [size, text]
	if not _text_widths.has(key):
		if _text_widths.size() > 4000:
			_text_widths.clear()
		_text_widths[key] = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return _text_widths[key]


## True when a line runs from this city.
func served(index: int) -> bool:
	for line: Dictionary in world.lines:
		if int(line.a) == index or int(line.b) == index:
			return true
	return false


## A small dark label with rounded ends, centred on `at`.
func _chip(cv: CanvasItem, at: Vector2, text: String, colour: Color, highlight := false, alpha := 0.85) -> void:
	var size := Style.px(18)
	var font := Style.font(true)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var rect := Rect2(at + Vector2(-w / 2.0 - 8.0, -size * 0.5 - 4.0), Vector2(w + 16.0, size + 8.0))
	var box := Style.box(Color(Style.PANEL, alpha), int(rect.size.y / 2.0), Style.GOLD if highlight else Color.TRANSPARENT, 2 if highlight else 0, 0)
	box.draw(cv.get_canvas_item(), rect)
	cv.draw_string(font, Vector2(rect.position.x + 8.0, rect.position.y + 4.0 + size * 0.82), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


# --- where a train is ---------------------------------------------------------------------------

## The line's cell centres and the distance along it to each, cached per line.
func _points(line: int) -> Array:
	# The same path array, not an equal one: comparing whole paths every call cost a
	# late game most of its frame.
	if not _path_points.has(line) or not is_same(_path_points[line][2], world.lines[line].path):
		var path: Array = world.lines[line].path
		var points := PackedVector2Array()
		var dist := PackedFloat32Array()
		var total := 0.0
		for i in path.size():
			points.append(Vector2(path[i]))
			if i > 0:
				total += points[i].distance_to(points[i - 1])
			dist.append(total)
		_path_points[line] = [points, dist, path]
	return _path_points[line]


## The point (in tiles) `along` tiles from the line's first city.
func _tile_along(line: int, along: float) -> Vector2:
	var data := _points(line)
	var points: PackedVector2Array = data[0]
	var dist: PackedFloat32Array = data[1]
	# Past either end, carry on in the end segment's direction: a train's cars stand
	# along the platform instead of piling into one point.
	var last := points.size() - 1
	if along <= 0.0:
		return points[0] + (points[0] - points[1]).normalized() * -along
	if along >= dist[last]:
		return points[last] + (points[last] - points[last - 1]).normalized() * (along - dist[last])
	var i := dist.bsearch(along)
	var span := dist[i] - dist[i - 1]
	return points[i - 1].lerp(points[i], (along - dist[i - 1]) / span if span > 0.0 else 0.0)


func train_tile(index: int) -> Vector2:
	var train: Dictionary = world.trains[index]
	return _tile_along(int(train.line), float(train.pos))
