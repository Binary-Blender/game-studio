extends Node2D
## The tabletop: draws the railroad's world isometrically (felt-green land, hills, painted
## water, toy towns, track with sleepers, little trains) and turns the mouse into calls on
## the world: drag from a city to another to build a line, click track to pick a line,
## click a broken-down train to fix it, drag empty ground to look around, scroll to zoom.
## All rules live in scripts/rail/world.gd.
##
## Drawing is split into layers that redraw only when their inputs change (stack/05):
## ground (the map; on opening a region or moving the view), track and towns (on
## building), and the moving parts (trains, cargo, the drag preview) every frame.

## A line was built, a train fixed, etc.: the game screen plays sounds and updates.
signal acted(what: String, detail: Dictionary)
## Something can't be done; the reason, for the info line.
signal refused(reason: String)
## The selected line changed (-1: none).
signal line_selected(index: int)

const World := preload("res://scripts/rail/world.gd")
const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/art.gd")
const NO_CELL := Vector2i(-99, -99)
const MIN_ZOOM := 1.0
const MAX_ZOOM := 3.0
## Where a city's buildings stand, around its station (nearest first).
const TOWN_CELLS := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const TOWN_COUNT := [0, 2, 4, 6]
const LOCO_COLOUR := {"grasshopper": Color("3f8f4a"), "pioneer": Color("c8453a")}

var world: World
var interactive := true
var selected_line := -1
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


class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Art.warm()
	for name: String in ["ground", "track", "towns", "moving", "labels"]:
		var layer := Layer.new()
		layer.name = name
		layer.paint = Callable(self, "_paint_" + name)
		add_child(layer)
		_layers[name] = layer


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
func city_at(p: Vector2) -> int:
	var t := pos_to_tile(p)
	var best := -1
	var best_d := 1.3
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


## A left press: on a broken train, fix it; on a city, start a line; on track, pick that
## line; anywhere else, start dragging the view.
func press(p: Vector2) -> void:
	move_to(p)
	_press_at = p
	var train := train_at(p)
	if train >= 0 and world.trains[train].broken > 0.0:
		if world.click_train(train) == "fixed":
			acted.emit("fixed", {"train": train})
		return
	var city := city_at(p)
	if city >= 0:
		if not world.city_open(city):
			refused.emit("%s opens with the %s region" % [world.cities[city].name, world.map.regions[world.cities[city].region].name])
			return
		drag_from = city
		return
	var line := line_at(p) if train < 0 else int(world.trains[train].line)
	if line >= 0:
		select_line(line)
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
		return
	if drag_from < 0:
		return
	var from := drag_from
	drag_from = -1
	var to := city_at(p)
	if to < 0:
		return
	if to == from:
		# A click on a city: pick a line from it, if it has one.
		for i in range(world.lines.size() - 1, -1, -1):
			if int(world.lines[i].a) == from or int(world.lines[i].b) == from:
				select_line(i)
				return
		refused.emit("Drag from %s to another city to lay track" % world.cities[from].name)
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


func select_line(index: int) -> void:
	if index == selected_line:
		return
	selected_line = index
	line_selected.emit(index)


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
	var wanted := {
		"ground": "%s|%d" % [placed, world.unlocked],
		"track": "%s|%d|%d" % [placed, world.version, selected_line],
		"towns": "%s|%d|%d" % [placed, world.version, world.unlocked],
		"labels": "%s|%s" % [placed, _label_signature()],
	}
	for name: String in wanted:
		if _keys.get(name) != wanted[name]:
			_keys[name] = wanted[name]
			_layers[name].queue_redraw()
	_layers.moving.queue_redraw()


func popup(cell: Vector2, text: String, colour: Color) -> void:
	popups.append({"at": cell, "text": text, "colour": colour, "age": 0.0})


func _timed(cv: CanvasItem, body: Callable) -> void:
	if world == null:
		return
	var started := Time.get_ticks_usec()
	body.call(cv)
	_draw_accum += Time.get_ticks_usec() - started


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
			if city.mill and placed == 1:
				zone = "factory"
				stage = 1
			elif int(city.size) >= 2 and placed % 2 == 0:
				# Brick shops at most: the tallest of Boomtown's are glass towers, not the 1830s.
				zone = "shop"
				stage = mini(2, int(city.size))
			out.append([cell, zone, stage])
			placed += 1
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0].x + a[0].y < b[0].x + b[0].y)
	return out


## The station: a platform with a little roof, in the town's centre.
func _draw_station(cv: CanvasItem, index: int) -> void:
	var cell := world.city_cell(index)
	var c := tile_to_pos(Vector2(cell))
	var open := world.city_open(index)
	var platform := PackedVector2Array([c + Vector2(0, -half.y * 0.55), c + Vector2(half.x * 0.55, 0), c + Vector2(0, half.y * 0.55), c + Vector2(-half.x * 0.55, 0)])
	cv.draw_colored_polygon(platform, Style.PLATFORM if open else Style.PLATFORM.lerp(Style.SHEET, 0.6))


# --- moving parts ---------------------------------------------------------------------------------

func _paint_moving(cv: CanvasItem) -> void:
	_timed(cv, _draw_moving)


func _draw_moving(cv: CanvasItem) -> void:
	_draw_preview(cv)
	for i in world.trains.size():
		_draw_train(cv, i)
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
	_chip(cv, end + Vector2(0, -half.y * 2.2), text, colour)


## A little toy train: locomotive (its colour by type) and two cars behind, following
## the track; smoke when it runs; a breakdown shows steam and a "!" to click.
func _draw_train(cv: CanvasItem, index: int) -> void:
	var train: Dictionary = world.trains[index]
	var colour: Color = LOCO_COLOUR.get(train.loco, Style.ACCENT)
	var dir := float(train.dir)
	var bob := 0.0 if Style.calm() or train.state != "moving" or train.broken > 0.0 else sin(_time * 18.0 + index) * 0.6
	var length := 0.42
	for car in [2, 1, 0]:
		var along: float = float(train.pos) - dir * car * (length + 0.06)
		var a := tile_to_pos(_tile_along(int(train.line), along - dir * length / 2.0))
		var b := tile_to_pos(_tile_along(int(train.line), along + dir * length / 2.0))
		var lift := Vector2(0, -half.y * 0.32 + bob)
		var fill: Color = colour if car == 0 else (Style.COACH if car == 1 else Style.WAGON)
		_box(cv, a + lift, b + lift, half.x * 0.17, half.y * 0.38, fill)
		if car == 0:
			var front := b + lift + Vector2(0, -half.y * 0.38)
			var stack := front.lerp(a + lift + Vector2(0, -half.y * 0.38), 0.25)
			cv.draw_line(stack, stack + Vector2(0, -half.y * 0.35), Style.RAIL, maxf(2.0, half.x * 0.09))
			if train.broken > 0.0:
				_steam(cv, stack + Vector2(0, -half.y * 0.4), index)
				_badge(cv, stack + Vector2(0, -half.y * 1.6), "!")
			elif train.state == "moving" and not Style.calm():
				for p in 3:
					var phase := fmod(_time * 1.6 + p / 3.0 + index * 0.13, 1.0)
					cv.draw_circle(stack + Vector2(-dir * phase * half.x * 0.3, -half.y * (0.4 + phase * 0.9)), half.x * (0.06 + phase * 0.08), Color(1, 1, 1, 0.55 * (1.0 - phase)))


## An oriented box seen from above at an angle: the sides facing the viewer, then the top.
func _box(cv: CanvasItem, a: Vector2, b: Vector2, width: float, height: float, fill: Color) -> void:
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
			cv.draw_colored_polygon(PackedVector2Array([p, q, q + up, p + up]), fill.darkened(0.2 if absf(outward.x) > absf(outward.y) else 0.35))
	var top := PackedVector2Array([base[0] + up, base[1] + up, base[2] + up, base[3] + up])
	cv.draw_colored_polygon(top, fill)
	cv.draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3], top[0]]), fill.darkened(0.4), 1.0, true)


func _steam(cv: CanvasItem, at: Vector2, index: int) -> void:
	for p in 4:
		var phase := 0.5 if Style.calm() else fmod(_time * 1.1 + p / 4.0 + index * 0.21, 1.0)
		cv.draw_circle(at + Vector2(sin(p * 2.1) * half.x * 0.2 * phase, -half.y * phase * 1.2), half.x * (0.08 + phase * 0.12), Color(0.85, 0.85, 0.85, 0.7 * (1.0 - phase)))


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


## What the labels show: they redraw only when a number on them (or the highlight) changes.
func _label_signature() -> String:
	var parts := PackedStringArray([str(hover_city), str(drag_from), str(world.unlocked), str(world.lines.size()), str(interactive)])
	for city: Dictionary in world.cities:
		parts.append("%d,%d" % [int(city.passengers), int(city.goods)])
	return "|".join(parts)


## A city's name plate; under a city with a station on a line, what's waiting there
## (passengers, and goods at mill towns), so a crowded platform says "add a train".
func _draw_city_label(cv: CanvasItem, index: int) -> void:
	if not interactive:
		return
	var city: Dictionary = world.cities[index]
	var open := world.city_open(index)
	var c := tile_to_pos(Vector2(world.city_cell(index))) + Vector2(0, half.y * 0.9)
	var colour := Style.TEXT if open else Style.MUTED
	var highlight := index == hover_city or index == drag_from
	_chip(cv, c, city.name, colour, highlight)
	if open and served(index):
		var waiting := "%d waiting" % int(city.passengers)
		if city.mill:
			waiting += ", %d goods" % int(city.goods)
		_chip(cv, c + Vector2(0, Style.px(18) + 10.0), waiting, Style.MUTED if city.passengers < 25.0 else Style.GOLD, false, 0.75)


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
	if not _path_points.has(line) or _path_points[line][2] != world.lines[line].path:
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
