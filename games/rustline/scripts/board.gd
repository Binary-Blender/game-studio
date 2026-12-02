extends Control
## The battlefield: the map as isometric blocks at their heights (turned a quarter at a
## time with turn_view()), the buildings, the units (Blender-rendered robots from
## art/units/, facing the way they last moved or attacked), the lit tiles for moves and attacks, the path, and the effects
## (moves glide along their path, hits flash and pop their damage, wrecks smoke, and on
## frost maps a light snowfall).
##
## Mouse: left-click a tile or unit (emits `clicked`), hover (emits `hovered`), right-click
## (emits `cancelled`), drag empty ground to pan, wheel to zoom. The game decides what a
## click means; the board only says where it landed.

signal clicked(cell: Vector2i)
signal hovered(cell: Vector2i)
signal cancelled

const Battle := preload("res://scripts/rules/battle.gd")
const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/art.gd")
## Board directions, in the order the robot sprites are rendered (art_src/robots.py).
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
## Robots are drawn a little larger than modelled, so they read at the widest zoom.
const UNIT_SCALE := 1.3

const MIN_ZOOM := 1.0
const MAX_ZOOM := 3.0
## Seconds a unit takes per tile of a move.
const STEP_TIME := 0.09
const NO_CELL := Vector2i(-1, -1)

var battle: Battle
var interactive := true
## Quarter turns of the view (0-3).
var rotation_steps := 0
var zoom := 1.0
var pan := Vector2.ZERO
## Half a tile's width on screen, and where the map's view-origin lands.
var half := 32.0
var origin := Vector2.ZERO

## What the game wants lit: cells a unit can reach (blue), cells it can attack (red), the
## path it would take, the selected unit's cell, and the hovered cell.
var lit_move := {}
var lit_attack := {}
var path: Array = []
var selected := NO_CELL
var hover := NO_CELL
## Speeds every animation up (the enemy's turn on Fast).
var speed := 1.0

## unit id -> the board direction (an index into DIRS) it faces; units not in it face
## the enemy's side of the map.
var facing := {}
## unit id -> its facing before its last move (-1: none), so Undo can turn it back.
var _facing_before := {}

var _area := Rect2()
## unit id -> {path, t}: units gliding along a move.
var _moves := {}
## unit id -> {toward: Vector2i, t}: a lunge at a target.
var _lunges := {}
## {cell, text, colour, t}
var _popups: Array = []
## {cell, t, ghost}: smoke where a unit was destroyed. While t < 0 (a shell still in the
## air) the unit it was is still drawn: `ghost` is a copy of it.
var _wrecks: Array = []
## {cell, t}: a flash and sparks where a hit landed.
var _flashes: Array = []
## {from, to, t, ranged}: a muzzle flash at the shooter; for artillery, a shell's arc too.
var _shots: Array = []
var _dragging := false
var _press_at := Vector2.ZERO
var _moved := 0.0
var _time := 0.0
## The board draws in layers, each redrawn only when it must (stack/05): the board's own
## drawing is the ground (when the view changes); `_marks` the lit tiles, path and hover
## (when they change); `_live` the buildings and units (when the battle changes, or while
## a unit moves); `_fx` the effects (while any play). Drawing calls go to `_cv`, whichever
## is being drawn.
var _marks: Control
var _live: Control
var _fx: Control
var _units_dirty := true
## A move or lunge played last frame (its final position still needs drawing).
var _animating := false
var _cv: CanvasItem
## The cells back to front, for the current view turn.
var _order: Array = []
var _order_turn := -1
## The ground palette of the map's theme (Style.theme_colours), set as each layer draws.
var _pal: Dictionary = Style.theme_colours("rust")
## Under the dark hover outline and path on snow: a light edge, for the black water.
const MARK_UNDER := Color(1, 1, 1, 0.6)
## The theme the palette and scenery were worked out for (once per draw, not per cell).
var _theme := ""
var _city := false
var _frost := false
var _scenery := {}
## How much rock shows on the block faces (the frost's cliffs; alpha 0: none).
var _face := Color(0, 0, 0, 0)
## The board's four steps on screen (in Battle.DIRS order), worked out once per ground draw.
var _steps: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
## For each of Battle.DIRS, the index of the direction a quarter turn from it.
const _PERP := [2, 3, 1, 0]
## The snowfall: whether it fell last frame (so one more redraw clears it), and each
## flake's [x, y, size, sway phase], made once.
var _snowed := false
var _flakes: PackedVector4Array = PackedVector4Array()
## Flakes per million square pixels of board (about 40 on a 1280 x 720 board).
const SNOW_DENSITY := 44.0


## Ground and water tops are drawn with these alphas (invisible), which the ground shader
## looks for: it textures them and leaves the sprites and marks drawn in the same pass alone.
const GROUND_TAG := 0.996
const WATER_TAG := 0.993
const GROUND_SHADER := preload("res://art/shaders/ground.gdshader")


func _ready() -> void:
	var look := ShaderMaterial.new()
	look.shader = GROUND_SHADER
	material = look
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	_marks = _layer(_draw_marks)
	_live = _layer(_draw_live)
	_fx = _layer(_draw_effects_layer)


func _layer(painter: Callable) -> Control:
	var layer := Control.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(PRESET_FULL_RECT)
	layer.draw.connect(painter)
	add_child(layer)
	return layer


## Fills `area` with the map (fitted, then zoomed and panned).
func fit(area: Rect2) -> void:
	_area = area
	position = area.position
	size = area.size
	_place()


func _place() -> void:
	if battle == null or size.x <= 0.0:
		return
	var dims := _view_dims()
	# The map's extent at a half-width of 1: x from -(rows) to +(cols), y over the sum,
	# plus the tallest block and the blocks' thickness.
	var w := float(dims.x + dims.y)
	var h := float(dims.x + dims.y) * 0.5 + 3.0 * 0.375 + 0.6
	var fit_half := minf((size.x - 40.0) / w, (size.y - 40.0) / h)
	half = maxf(8.0, fit_half * zoom)
	var centre := size / 2.0 + pan
	# The view's middle cell sits at the centre.
	origin = centre - Vector2(float(dims.x - dims.y) * 0.5 * half, float(dims.x + dims.y - 2) * 0.25 * half + 0.375 * half * 0.5)
	(material as ShaderMaterial).set_shader_parameter("origin", origin)
	(material as ShaderMaterial).set_shader_parameter("half", half)
	queue_redraw()
	refresh()


func _view_dims() -> Vector2i:
	return Vector2i(battle.width, battle.height) if rotation_steps % 2 == 0 else Vector2i(battle.height, battle.width)


## Turns the view a quarter (dir +1 clockwise, -1 back).
func turn_view(dir: int) -> void:
	rotation_steps = posmod(rotation_steps + dir, 4)
	_place()


func set_zoom(value: float, at := Vector2.INF) -> void:
	var before := zoom
	zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
	if at != Vector2.INF and before != zoom:
		# Keep the point under the mouse where it is.
		var centre := size / 2.0 + pan
		pan += (at - centre) * (1.0 - zoom / before)
	_clamp_pan()
	_place()


func _clamp_pan() -> void:
	var limit := size * 0.5 * zoom
	pan = pan.clamp(-limit, limit)


# --- where things are --------------------------------------------------------------------

## A cell's position in the turned view.
func view_cell(cell: Vector2i) -> Vector2i:
	match rotation_steps:
		1:
			return Vector2i(battle.height - 1 - cell.y, cell.x)
		2:
			return Vector2i(battle.width - 1 - cell.x, battle.height - 1 - cell.y)
		3:
			return Vector2i(cell.y, battle.width - 1 - cell.x)
	return cell


## Screen point at the centre of a cell's top face.
func cell_top(cell: Vector2i) -> Vector2:
	var v := view_cell(cell)
	return origin + Vector2(float(v.x - v.y) * half, float(v.x + v.y) * half * 0.5 - float(battle.level(cell)) * lift())


## How far a level of height raises a block, on screen.
func lift() -> float:
	return half * 0.375


func _depth(cell: Vector2i) -> int:
	var v := view_cell(cell)
	return (v.x + v.y) * 1000 + v.x


## The cells, back to front (made once per view turn).
func _cells_in_order() -> Array:
	if _order_turn != rotation_steps or _order.size() != battle.width * battle.height:
		_order = []
		for y in battle.height:
			for x in battle.width:
				_order.append(Vector2i(x, y))
		_order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _depth(a) < _depth(b))
		_order_turn = rotation_steps
	return _order


func _diamond(top: Vector2, k := 1.0) -> PackedVector2Array:
	var hx := half * k
	var hy := half * 0.5 * k
	return PackedVector2Array([top + Vector2(0, -hy), top + Vector2(hx, 0), top + Vector2(0, hy), top + Vector2(-hx, 0)])


## The cell under a screen point: a unit's body first, then the top faces, front to back.
func cell_at(p: Vector2) -> Vector2i:
	if battle == null:
		return NO_CELL
	var order := battle.units.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _depth(a.cell) > _depth(b.cell))
	for u: Dictionary in order:
		var at := unit_point(u)
		var tall := unit_height(u)
		var wide := maxf(half * 0.84, 32.0)
		if Rect2(at + Vector2(-wide * 0.5, -tall), Vector2(wide, tall + half * 0.15)).has_point(p):
			return u.cell
	var cells := _cells_in_order()
	for k in range(cells.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(p, _diamond(cell_top(cells[k]))):
			return cells[k]
	return NO_CELL


## How far above its tile a unit's drawing reaches (its click box), in pixels.
func unit_height(u: Dictionary) -> float:
	var sprite := unit_sprite(u)
	if sprite.is_empty():
		return half * 1.05
	return maxf(half * 0.7, float(sprite.top) * half / float(sprite.half_tile_px) * UNIT_SCALE)


## A unit's sprite as it faces now (a commander's own model when it has one), or {}.
func unit_sprite(u: Dictionary) -> Dictionary:
	var side := int(u.side)
	var type := Art.unit_type(str(u.type), str(battle.commanders[side]) if battle != null else "")
	return Art.unit(type, side, posmod(facing_of(u) + rotation_steps, 4))


## Where a unit is drawn: its cell's top, or along its move while it glides.
func unit_point(u: Dictionary) -> Vector2:
	var id := int(u.id)
	if _moves.has(id):
		var m: Dictionary = _moves[id]
		var steps: Array = m.path
		var along := clampf(float(m.t) / STEP_TIME, 0.0, float(steps.size() - 1))
		var i := mini(floori(along), steps.size() - 2)
		if steps.size() < 2:
			return cell_top(u.cell)
		return cell_top(steps[i]).lerp(cell_top(steps[i + 1]), along - float(i))
	var at := cell_top(u.cell)
	if _lunges.has(id):
		var l: Dictionary = _lunges[id]
		var k := sin(clampf(float(l.t) / 0.3, 0.0, 1.0) * PI) * 0.35
		at = at.lerp(cell_top(l.toward), k)
	return at


# --- animations ----------------------------------------------------------------------------

## True while a move or a lunge is still playing (the game waits for it; popups don't
## hold anything up).
func busy() -> bool:
	return not _moves.is_empty() or not _lunges.is_empty() or _shots.any(func(shot: Dictionary) -> bool: return bool(shot.ranged))


func animate_move(id: int, steps: Array) -> void:
	if steps.size() >= 2:
		_facing_before[id] = facing.get(id, -1)
		facing[id] = dir_index(steps[steps.size() - 1] - steps[steps.size() - 2])
		_moves[id] = {"path": steps, "t": 0.0}
		_animating = true


## Seconds an artillery shell takes to land.
const SHELL_TIME := 0.5


func animate_attack(attacker_id: int, toward: Vector2i, target_cell: Vector2i, damage: int, counter: int, from: Vector2i, ranged := false) -> void:
	# They turn to face each other.
	facing[attacker_id] = dir_index(target_cell - from)
	var defender := battle.unit_at(target_cell)
	if defender >= 0:
		facing[int(battle.units[defender].id)] = dir_index(from - target_cell)
	_shots.append({"from": from, "to": target_cell, "t": 0.0, "ranged": ranged})
	# The shell is in the air before it lands; a melee hit lands with the lunge.
	var lands := -SHELL_TIME if ranged else 0.0
	if not ranged:
		_lunges[attacker_id] = {"toward": toward, "t": 0.0}
		_animating = true
	_flashes.append({"cell": target_cell, "t": lands})
	_popups.append({"cell": target_cell, "text": "-%d" % damage if damage > 0 else "0", "colour": Style.BAD, "t": lands})
	if counter > 0:
		_flashes.append({"cell": from, "t": -0.25})
		_popups.append({"cell": from, "text": "-%d" % counter, "colour": Style.BAD, "t": -0.25})


## Undo: the unit faces the way it did before its move.
func undo_facing(id: int) -> void:
	if int(_facing_before.get(id, -1)) >= 0:
		facing[id] = _facing_before[id]
	else:
		facing.erase(id)


## A new battle on this board: nobody faces anywhere yet, nothing is playing.
func reset_battle() -> void:
	facing.clear()
	_facing_before.clear()
	_wrecks.clear()
	skip_animations()


## The board direction nearest to `d` (the longer axis wins; a tie goes to x).
static func dir_index(d: Vector2i) -> int:
	if absi(d.x) >= absi(d.y):
		return 0 if d.x >= 0 else 2
	return 1 if d.y > 0 else 3


## Which way a unit faces: its last move or attack, else toward the enemy's HQ.
func facing_of(u: Dictionary) -> int:
	var id := int(u.id)
	if _moves.has(id):
		var m: Dictionary = _moves[id]
		var steps: Array = m.path
		var i := clampi(floori(float(m.t) / STEP_TIME), 0, steps.size() - 2)
		return dir_index(steps[i + 1] - steps[i])
	if facing.has(id):
		return int(facing[id])
	for b: Dictionary in battle.buildings:
		if str(b.kind) == "hq" and int(b.owner) != int(u.side) and int(b.owner) >= 0:
			return dir_index(b.cell - u.cell)
	return 0 if int(u.side) == 0 else 2


func animate_wreck(cell: Vector2i, ghost := {}) -> void:
	# Hit by a shell still in the air: it stays standing until the shell lands.
	var t := 0.0
	for shot: Dictionary in _shots:
		if bool(shot.ranged) and shot.to == cell:
			t = minf(t, float(shot.t) - SHELL_TIME)
	_wrecks.append({"cell": cell, "t": t, "ghost": ghost if t < 0.0 else {}})
	if t < 0.0 and not ghost.is_empty():
		_animating = true


func popup(cell: Vector2i, text: String, colour: Color) -> void:
	_popups.append({"cell": cell, "text": text, "colour": colour, "t": 0.0})


## Redraws what's lit, the units and the effects (not the ground).
func refresh() -> void:
	if _live != null:
		_live.queue_redraw()
		_marks.queue_redraw()
		_fx.queue_redraw()


## Finishes every animation at once.
func skip_animations() -> void:
	_moves.clear()
	_lunges.clear()
	_popups.clear()
	_flashes.clear()
	_shots.clear()
	refresh()


func _process(delta: float) -> void:
	_time += delta
	var dt := delta * speed
	for id: int in _moves.keys():
		_moves[id].t = float(_moves[id].t) + dt
		if float(_moves[id].t) >= STEP_TIME * float(_moves[id].path.size() - 1):
			_moves.erase(id)
	for id: int in _lunges.keys():
		_lunges[id].t = float(_lunges[id].t) + dt
		if float(_lunges[id].t) >= 0.3:
			_lunges.erase(id)
	for list: Array in [_popups, _flashes, _wrecks, _shots]:
		for item: Dictionary in list:
			item.t = float(item.t) + dt
	var had_fx := not (_popups.is_empty() and _flashes.is_empty() and _wrecks.is_empty() and _shots.is_empty())
	_popups = _popups.filter(func(p: Dictionary) -> bool: return float(p.t) < 1.1)
	_flashes = _flashes.filter(func(p: Dictionary) -> bool: return float(p.t) < 0.35)
	_shots = _shots.filter(func(p: Dictionary) -> bool: return float(p.t) < (SHELL_TIME if bool(p.ranged) else 0.15))
	_wrecks = _wrecks.filter(func(p: Dictionary) -> bool: return float(p.t) < 1.4)
	# Snow keeps the effects layer redrawing; once more after it stops, to clear it.
	var snow := snowing()
	if had_fx or snow or _snowed:
		_fx.queue_redraw()   # once more after the last one ends, to clear it
	_snowed = snow
	if _animating:
		_live.queue_redraw()
	_animating = not _moves.is_empty() or not _lunges.is_empty() or _wrecks.any(func(w: Dictionary) -> bool: return float(w.t) < 0.0 and not w.ghost.is_empty())


# --- input ---------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not interactive or battle == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(zoom * 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(zoom / 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			cancelled.emit()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_press_at = mb.position
				_moved = 0.0
			else:
				_dragging = false
				if _moved < 8.0:
					press(mb.position)
		accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_moved += mm.relative.length()
			if _moved >= 8.0:
				pan += mm.relative
				_clamp_pan()
				_place()
		move_to(mm.position)


## A click at a point on the board (local coordinates).
func press(p: Vector2) -> void:
	var cell := cell_at(p)
	if cell != NO_CELL:
		clicked.emit(cell)


func move_to(p: Vector2) -> void:
	var cell := cell_at(p)
	if cell != hover:
		hover = cell
		hovered.emit(cell)
		_marks.queue_redraw()


# --- drawing -------------------------------------------------------------------------------

## The ground: every block, road, rock and ruin. Kept until the view changes.
func _draw() -> void:
	if battle == null:
		return
	_cv = self
	_use_theme()
	for i in Battle.DIRS.size():
		_steps[i] = _screen_step(Battle.DIRS[i])
	for cell: Vector2i in _cells_in_order():
		_draw_block(cell)


## The lit tiles, the picked unit, the hovered tile and the path.
func _draw_marks() -> void:
	if battle == null:
		return
	_cv = _marks
	_use_theme()
	for cell: Vector2i in lit_move:
		_draw_lit(cell, Style.MOVE, 0.32, 0.8, 0.04)
	for cell: Vector2i in lit_attack:
		_draw_lit(cell, Style.ATTACK, 0.3, 0.9, 0.05)
		_draw_reticle(cell_top(cell))
	if selected != NO_CELL:
		var ring := _closed(_diamond(cell_top(selected), 0.98))
		if _frost:
			# Gold barely shows on snow: a dark edge under it.
			_cv.draw_polyline(ring, Color(0.05, 0.08, 0.12, 0.7), maxf(4.0, half * 0.13))
		_cv.draw_polyline(ring, Style.GOLD, maxf(2.0, half * 0.07))
	if hover != NO_CELL and interactive:
		var outline := _closed(_diamond(cell_top(hover), 0.98))
		if _frost:
			# A light edge under the dark mark, so it shows over black water too.
			_cv.draw_polyline(outline, MARK_UNDER, maxf(3.5, half * 0.1))
		_cv.draw_polyline(outline, _c("mark"), maxf(1.5, half * 0.05))
	_draw_path()


## The buildings and units, back to front.
func _draw_live() -> void:
	if battle == null:
		return
	_cv = _live
	_use_theme()
	var order := []
	for i in battle.buildings.size():
		order.append([cell_top(battle.buildings[i].cell).y - 0.5, i, true])
	for u: Dictionary in battle.units:
		order.append([unit_point(u).y, u, false])
	for w: Dictionary in _wrecks:
		if float(w.t) < 0.0 and not w.ghost.is_empty():
			order.append([cell_top(w.cell).y, w.ghost, false])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for item: Array in order:
		if item[2]:
			_draw_building(item[1])
		else:
			_draw_unit(item[1])


func _draw_effects_layer() -> void:
	if battle == null:
		return
	_cv = _fx
	_draw_effects()


func _shade(c: Color, k: float) -> Color:
	return c.darkened(k)


## The map's theme ("rust", "city", "frost"; docs/campaign.md): the ground's palette and
## scenery.
func theme() -> String:
	return str(battle.map.get("theme", "rust")) if battle != null else "rust"


## Works out the map's theme once per draw: its palette, and its scenery afresh when it
## changed (a new battle on the same board).
func _use_theme() -> void:
	var t := theme()
	if t == _theme:
		return
	_theme = t
	_city = t == "city"
	_frost = t == "frost"
	_pal = Style.theme_colours(t)
	_face = _c("face")
	_scenery.clear()


## A colour from the theme's palette (every key is in each of Style.THEMES; a test checks).
func _c(key: String) -> Color:
	return _pal[key]


## A block of ground: its top at its height, its two front faces down to the table.
func _draw_block(cell: Vector2i) -> void:
	var ch := battle.tile(cell)
	var city := _city
	var top := cell_top(cell)
	var hy := half * 0.5
	var base := hy * 0.6
	var colour := _c("ground") if (cell.x + cell.y) % 2 == 0 else _c("ground_alt")
	if ch == "~":
		top += Vector2(0, hy * 0.25)
		colour = _c("water") if (cell.x + cell.y) % 2 == 0 else _c("water_alt")
		base = hy * 0.35
	var drop := float(battle.level(cell)) * lift() + base
	var left := PackedVector2Array([top + Vector2(-half, 0), top + Vector2(0, hy), top + Vector2(0, hy + drop), top + Vector2(-half, drop)])
	var right := PackedVector2Array([top + Vector2(0, hy), top + Vector2(half, 0), top + Vector2(half, drop), top + Vector2(0, hy + drop)])
	# The faces: the top's colour in shade, or (frost) mostly bare rock under the snow.
	var face := colour if _face.a <= 0.0 or ch == "~" else colour.lerp(Color(_face, 1.0), _face.a)
	_cv.draw_colored_polygon(left, _shade(face, 0.3))
	_cv.draw_colored_polygon(right, _shade(face, 0.45))
	# Tagged by its alpha, so art/shaders/ground.gdshader textures this top and nothing else.
	_cv.draw_colored_polygon(_diamond(top), Color(colour, WATER_TAG if ch == "~" else GROUND_TAG))
	# Thin edges so heights read clearly.
	_cv.draw_polyline(PackedVector2Array([top + Vector2(-half, 0), top + Vector2(0, hy), top + Vector2(half, 0)]), _c("edge"), 1.0)
	if battle.level(cell) > 0:
		_cv.draw_line(top + Vector2(0, hy), top + Vector2(0, hy + drop), _c("cliff_edge"), 1.0)
		if city:
			_draw_city_cliff(cell, top, drop)
		elif _frost:
			_draw_frost_cliff(cell, top, drop)
		else:
			# Rock layers in the cliff faces, one per level.
			for level in battle.level(cell):
				var y := hy * 0.6 + lift() * (float(level) + 0.5)
				_cv.draw_line(top + Vector2(-half, y), top + Vector2(0, hy + y), _c("layer"), maxf(1.0, half * 0.03))
				_cv.draw_line(top + Vector2(0, hy + y), top + Vector2(half, y), _c("layer"), maxf(1.0, half * 0.03))
	elif _frost and ch != "~":
		# A snow lip over the edge of a ground-level block.
		_draw_snow_lip(top, 0)
	if ch == ".":
		if city:
			_draw_pavement(cell, top)
		elif _frost:
			_draw_snow(cell, top)
		else:
			_draw_dirt(cell, top)
	match ch:
		"=", "b", "H", "F", "Y":
			_draw_road(cell, top, ch)
		":":
			_draw_rubble(cell, top)
		"#":
			_draw_ruins(cell, top)
		"~":
			if _frost:
				_draw_open_water(cell, top)
				return
			var shimmer := (_rand(cell, 1) - 0.5) * 0.3
			_cv.draw_line(top + Vector2(-half * 0.3, -hy * 0.1), top + Vector2(half * 0.1, hy * (0.1 + shimmer)), _c("shimmer"), maxf(1.0, half * 0.04))
			if city:
				# An oily sheen: a short violet and green smear.
				var at := top + Vector2((_rand(cell, 2) - 0.5) * half * 0.6, (_rand(cell, 3) - 0.2) * hy * 0.5)
				_cv.draw_line(at, at + Vector2(half * 0.3, hy * 0.12), _c("sheen"), maxf(1.0, half * 0.06))
				_cv.draw_line(at + Vector2(half * 0.04, hy * 0.1), at + Vector2(half * 0.3, hy * 0.2), Color(_c("weed"), _c("sheen").a), maxf(1.0, half * 0.04))


## A city block's face: a floor slab per level, rebar stubs where the concrete broke, and
## rust bleeding down from the top.
func _draw_city_cliff(cell: Vector2i, top: Vector2, drop: float) -> void:
	var hy := half * 0.5
	var thick := maxf(1.0, half * 0.035)
	for level in battle.level(cell):
		var y := lift() * (float(level) + 1.0)
		_cv.draw_line(top + Vector2(-half, y), top + Vector2(0, hy + y), _c("layer"), thick)
		_cv.draw_line(top + Vector2(0, hy + y), top + Vector2(half, y), _c("layer"), thick)
	# One face of two gets a rust streak and a few bars poking out of a broken slab.
	for face in 2:
		var way := -1.0 if face == 0 else 1.0
		var r := _rand(cell, 60 + face)
		var along := 0.2 + 0.6 * _rand(cell, 62 + face)
		var at := top + Vector2(way * half * along, hy * (1.0 - along))
		if r < 0.5:
			var streak := minf(drop * 0.8, lift() * 1.3)
			_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-half * 0.05, 1), at + Vector2(half * 0.05, 1), at + Vector2(half * 0.02, streak), at + Vector2(-half * 0.02, streak)]), _c("stain"))
		if r > 0.35:
			var y := lift() * (1.0 + floorf(_rand(cell, 64 + face) * float(battle.level(cell)))) - lift() * 0.15
			for bar in 3:
				var p := at + Vector2(way * half * 0.06 * float(bar), y - hy * 0.06 * float(bar))
				_cv.draw_line(p, p + Vector2(way * half * 0.03, half * 0.09), _c("rebar"), maxf(1.0, half * 0.022))


## The frost's rock faces: a layer line per level, a lip of snow over the top edge, ice
## glazing down some faces and icicles hanging from it.
func _draw_frost_cliff(cell: Vector2i, top: Vector2, drop: float) -> void:
	var hy := half * 0.5
	var thick := maxf(1.0, half * 0.03)
	var layer := _c("layer")
	for level in battle.level(cell):
		var y := hy * 0.6 + lift() * (float(level) + 0.5)
		_cv.draw_line(top + Vector2(-half, y), top + Vector2(0, hy + y), layer, thick)
		_cv.draw_line(top + Vector2(0, hy + y), top + Vector2(half, y), layer, thick)
	var ice := _c("ice")
	for face in 2:
		var way := -1.0 if face == 0 else 1.0
		var r := _rand(cell, 60 + face)
		if r < 0.4:
			# A glaze of ice run down the rock.
			var along := 0.2 + 0.6 * _rand(cell, 62 + face)
			var at := top + Vector2(way * half * along, hy * (1.0 - along))
			var streak := minf(drop * 0.85, lift() * 1.6)
			var w := half * (0.06 + 0.05 * _rand(cell, 64 + face))
			_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-w, 1), at + Vector2(w, 1), at + Vector2(w * 0.4, streak), at + Vector2(-w * 0.5, streak * 0.8)]), Color(ice, ice.a * 0.6))
		if r > 0.25:
			# Icicles under the snow's edge.
			for n in 3:
				var along := 0.15 + 0.25 * float(n) + 0.15 * _rand(cell, 66 + face * 3 + n)
				var at := top + Vector2(way * half * along, hy * (1.0 - along) + 1.0)
				var length := lift() * (0.25 + 0.45 * _rand(cell, 70 + face * 3 + n))
				var w := maxf(1.0, half * 0.025)
				_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-w, 0), at + Vector2(w, 0), at + Vector2(0, length)]), ice)
	_draw_snow_lip(top, 1)


## Snow over a block's front edges: a thick lip (`k` 1 on a cliff, 0 a thin one at ground
## level).
func _draw_snow_lip(top: Vector2, k: int) -> void:
	var hy := half * 0.5
	var w := maxf(1.0, half * (0.05 if k == 1 else 0.03))
	_cv.draw_polyline(PackedVector2Array([top + Vector2(-half, w * 0.4), top + Vector2(0, hy + w * 0.4), top + Vector2(half, w * 0.4)]), _c("snow"), w)


## The frost's open ground: snow with patches of blue-grey ice, wind ripples, dead grass
## and stones showing through.
func _draw_snow(cell: Vector2i, top: Vector2) -> void:
	var hy := half * 0.5
	var r := _rand(cell, 40)
	if r < 0.3:
		var at := top + Vector2((_rand(cell, 41) - 0.5) * half * 0.7, (_rand(cell, 42) - 0.5) * hy * 0.6)
		var size := half * (0.16 + 0.14 * _rand(cell, 43))
		var patch := PackedVector2Array()
		patch.resize(6)
		for i in 6:
			var a := TAU * float(i) / 6.0
			var k := 0.75 + 0.45 * _rand(cell, 55 + i)
			patch[i] = at + Vector2(cos(a) * size * k, sin(a) * size * k * 0.5)
		_cv.draw_colored_polygon(patch, _c("ice"))
		_cv.draw_line(at + Vector2(-size * 0.45, -size * 0.02), at + Vector2(size * 0.05, -size * 0.2), _c("rim"), maxf(1.0, half * 0.025))
	elif r < 0.55:
		# Ripples the wind left.
		var crack := _c("crack")
		for k in 2:
			var a := top + Vector2((_rand(cell, 44 + k) - 0.5) * half * 0.8, (_rand(cell, 46 + k) - 0.5) * hy * 0.7)
			_cv.draw_polyline(PackedVector2Array([a, a + Vector2(half * 0.12, -half * 0.035), a + Vector2(half * 0.26, 0)]), crack, maxf(1.0, half * 0.022))
	elif r < 0.68:
		var at := top + Vector2((_rand(cell, 43) - 0.5) * half * 0.7, (_rand(cell, 44) - 0.5) * half * 0.3)
		for blade in 4:
			var lean := (float(blade) - 1.5) * half * 0.05
			_cv.draw_line(at, at + Vector2(lean, -half * (0.08 + 0.05 * float(blade % 2))), _c("weed"), maxf(1.0, half * 0.025))
	for k in 2:
		var at := top + Vector2((_rand(cell, k + 20) - 0.5) * half * 1.1, (_rand(cell, k + 30) - 0.5) * hy)
		_cv.draw_circle(at, maxf(1.0, half * 0.025), _c("speck"))


## The frost's open water: black, with a white rim of ice where it meets land and a floe
## or two afloat.
func _draw_open_water(cell: Vector2i, top: Vector2) -> void:
	var rim := _c("rim")
	var w := maxf(1.5, half * 0.07)
	for di in Battle.DIRS.size():
		var next: Vector2i = cell + Battle.DIRS[di]
		if battle.in_bounds(next) and battle.tile(next) != "~":
			var out: Vector2 = _steps[di] * 0.5
			var side: Vector2 = _steps[_PERP[di]] * 0.5
			_cv.draw_line(top + out + side, top + out - side, rim, w)
	var r := _rand(cell, 90)
	if r < 0.65:
		var floe := _c("floe")
		for n in (2 if r < 0.2 else 1):
			var at := top + Vector2((_rand(cell, 91 + n) - 0.5) * half * 0.8, (_rand(cell, 93 + n) - 0.5) * half * 0.35)
			var size := half * (0.08 + 0.1 * _rand(cell, 95 + n))
			var tilt := (_rand(cell, 97 + n) - 0.5) * size
			_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-size, tilt * 0.3), at + Vector2(-size * 0.3, -size * 0.45), at + Vector2(size * 0.8, -size * 0.3 - tilt * 0.2), at + Vector2(size, size * 0.15), at + Vector2(0, size * 0.45)]), floe)
	var shimmer := (_rand(cell, 1) - 0.5) * 0.3
	var hy := half * 0.5
	_cv.draw_line(top + Vector2(-half * 0.3, -hy * 0.1), top + Vector2(half * 0.1, hy * (0.1 + shimmer)), _c("shimmer"), maxf(1.0, half * 0.04))


## Concrete strips from the middle toward each neighbouring road, bridge or building (in
## the city, dark asphalt with faded lane marks; in the frost, packed snow with ruts).
func _draw_road(cell: Vector2i, top: Vector2, ch: String) -> void:
	var width := maxf(2.0, half * 0.34)
	var colour := _c("bridge") if ch == "b" else _c("road")
	var city := _city
	# The city and the frost lay their roads as flat strips cut square to the tiles.
	var flat := _city or _frost
	var any := false
	var ends: Array = []
	for di in Battle.DIRS.size():
		var d: Vector2i = Battle.DIRS[di]
		var next := cell + d
		if not battle.in_bounds(next) or not ("=bHFY".contains(battle.tile(next))):
			continue
		if ch in ["H", "F", "Y"] and battle.tile(next) in ["H", "F", "Y"]:
			continue
		any = true
		var mid := (top + cell_top(next)) / 2.0
		ends.append([mid, di])
		if flat:
			# A strip cut square to the tiles' edges, so neighbouring strips meet flush
			# (the dark asphalt shows any notch).
			var across: Vector2 = _steps[_PERP[di]] * 0.19
			_cv.draw_colored_polygon(PackedVector2Array([top - across, mid - across, mid + across, top + across]), colour)
			if ch == "b":
				# The bridge's kerbs.
				var kerb := colour.darkened(0.45)
				_cv.draw_line(top + across, mid + across, kerb, maxf(1.0, half * 0.04))
				_cv.draw_line(top - across, mid - across, kerb, maxf(1.0, half * 0.04))
			elif _frost:
				# Two tyre ruts pressed into the packed snow.
				var rut := _c("rut")
				var w := maxf(1.0, half * 0.03)
				_cv.draw_line(top + across * 0.5, mid + across * 0.5, rut, w)
				_cv.draw_line(top - across * 0.5, mid - across * 0.5, rut, w)
		else:
			_cv.draw_line(top, mid, colour, width)
	if ch == "b" and not flat:
		_cv.draw_colored_polygon(_diamond(top, 0.55), _c("bridge"))
	elif flat and (ch == "=" or any):
		_cv.draw_colored_polygon(_diamond(top, 0.38), colour)
	elif ch == "=" or any:
		_cv.draw_circle(top, width * 0.5, colour)
	if city and ch != "b":
		# A faded dash down the middle of each strip (only some survive).
		# Keyed on the board direction, not the screen, so panning doesn't reshuffle them.
		for end: Array in ends:
			var mid: Vector2 = end[0]
			if _rand(cell, 80 + int(end[1])) < 0.8:
				_cv.draw_line(top.lerp(mid, 0.25), top.lerp(mid, 0.8), _c("lane"), maxf(1.0, half * 0.035))
		if _rand(cell, 72) < 0.35:
			_draw_crack(cell, top, 73, half * 0.4)


## A board step `d` on screen, on the flat (the view turned).
func _screen_step(d: Vector2i) -> Vector2:
	var v := view_cell(Vector2i(1, 1) + d) - view_cell(Vector2i(1, 1))
	return Vector2(float(v.x - v.y) * half, float(v.x + v.y) * half * 0.5)


func _rand(cell: Vector2i, k: int) -> float:
	return fposmod(sin(float(cell.x * 127 + cell.y * 311 + k * 74)) * 43758.5453, 1.0)


## Open ground: a few pebbles and, on some tiles, a dry crack or a tuft of scrub.
func _draw_dirt(cell: Vector2i, top: Vector2) -> void:
	for k in 4:
		var at := top + Vector2((_rand(cell, k + 20) - 0.5) * half * 1.1, (_rand(cell, k + 30) - 0.5) * half * 0.5)
		_cv.draw_circle(at, maxf(1.0, half * 0.025), _c("speck"))
	var r := _rand(cell, 40)
	if r < 0.3:
		var a := top + Vector2((_rand(cell, 41) - 0.5) * half * 0.6, (_rand(cell, 42) - 0.5) * half * 0.25)
		var b := a + Vector2(half * 0.22, half * 0.06)
		var c := b + Vector2(half * 0.12, -half * 0.1)
		_cv.draw_polyline(PackedVector2Array([a, b, c]), _c("crack"), maxf(1.0, half * 0.025))
	elif r < 0.45:
		var at := top + Vector2((_rand(cell, 43) - 0.5) * half * 0.7, (_rand(cell, 44) - 0.5) * half * 0.3)
		for blade in 4:
			var lean := (float(blade) - 1.5) * half * 0.05
			_cv.draw_line(at, at + Vector2(lean, -half * 0.12), _c("weed"), maxf(1.0, half * 0.025))


## A crack across a slab: a jagged line with a short branch.
func _draw_crack(cell: Vector2i, top: Vector2, k: int, length: float) -> Vector2:
	var a := top + Vector2((_rand(cell, k) - 0.5) * half * 0.7, (_rand(cell, k + 1) - 0.5) * half * 0.3)
	var dir := 1.0 if _rand(cell, k + 2) < 0.5 else -1.0
	var b := a + Vector2(length * 0.4, dir * length * 0.12)
	var c := b + Vector2(length * 0.25, -dir * length * 0.14)
	var d := c + Vector2(length * 0.35, dir * length * 0.06)
	var w := maxf(1.0, half * 0.025)
	_cv.draw_polyline(PackedVector2Array([a, b, c, d]), _c("crack"), w)
	_cv.draw_line(b, b + Vector2(length * 0.1, length * 0.2 * dir), _c("crack"), w)
	return b


## The city's open ground: concrete slabs with their seams, rust stains, cracks with weeds
## in them, gravel and litter.
func _draw_pavement(cell: Vector2i, top: Vector2) -> void:
	var hx := half
	var hy := half * 0.5
	# The seam between two slabs, across the tile.
	var s := _rand(cell, 50)
	if s < 0.5:
		_cv.draw_line(top + Vector2(hx * 0.5, -hy * 0.5), top + Vector2(-hx * 0.5, hy * 0.5), _c("seam"), maxf(1.0, half * 0.025))
	elif s < 0.8:
		_cv.draw_line(top + Vector2(-hx * 0.5, -hy * 0.5), top + Vector2(hx * 0.5, hy * 0.5), _c("seam"), maxf(1.0, half * 0.025))
	# A rust stain, bled from something long gone.
	if _rand(cell, 51) < 0.3:
		var at := top + Vector2((_rand(cell, 52) - 0.5) * hx * 0.8, (_rand(cell, 53) - 0.5) * hy * 0.6)
		var size := half * (0.12 + 0.1 * _rand(cell, 54))
		var blot := PackedVector2Array()
		for i in 8:
			var a := TAU * float(i) / 8.0
			var k := 0.75 + 0.5 * _rand(cell, 55 + i)
			blot.append(at + Vector2(cos(a) * size * k, sin(a) * size * k * 0.5))
		_cv.draw_colored_polygon(blot, _c("stain"))
	for k in 3:
		var at := top + Vector2((_rand(cell, k + 20) - 0.5) * hx * 1.1, (_rand(cell, k + 30) - 0.5) * hy)
		_cv.draw_circle(at, maxf(1.0, half * 0.022), _c("speck"))
	var r := _rand(cell, 40)
	if r < 0.45:
		var b := _draw_crack(cell, top, 41, half * 0.55)
		if r < 0.2:
			# Weeds where the crack opens.
			for blade in 4:
				var lean := (float(blade) - 1.5) * half * 0.045
				_cv.draw_line(b, b + Vector2(lean, -half * (0.08 + 0.04 * float(blade % 2))), _c("weed"), maxf(1.0, half * 0.025))
	if _rand(cell, 45) < 0.3:
		# Litter: a scrap of paper or a can.
		var at := top + Vector2((_rand(cell, 46) - 0.5) * hx * 0.9, (_rand(cell, 47) - 0.5) * hy * 0.7)
		var w := half * 0.06
		_cv.draw_colored_polygon(PackedVector2Array([at, at + Vector2(w, -w * 0.3), at + Vector2(w * 1.4, w * 0.2), at + Vector2(w * 0.4, w * 0.5)]), _c("litter"))


## Rubble: rocks (in the city, broken concrete slabs with rebar sticking out; in the
## frost, plates of icy scrap with snow on them and bent bars).
func _draw_rubble(cell: Vector2i, top: Vector2) -> void:
	if _city or _frost:
		for k in 5:
			var at := top + Vector2((_rand(cell, k) - 0.5) * half * 1.0, (_rand(cell, k + 9) - 0.5) * half * 0.5)
			var r := half * (0.08 + 0.08 * _rand(cell, k + 3))
			var tilt := (_rand(cell, k + 14) - 0.5) * r
			var slab := PackedVector2Array([at + Vector2(-r, tilt * 0.3), at + Vector2(-r * 0.2, -r * 0.55 - tilt * 0.3), at + Vector2(r, -r * 0.2), at + Vector2(r * 0.3, r * 0.4)])
			var shade := _c("rubble").lightened(0.18 * _rand(cell, k + 19))
			# Its broken edge, then its top.
			var under := PackedVector2Array()
			for p: Vector2 in slab:
				under.append(p + Vector2(0, r * 0.2))
			_cv.draw_colored_polygon(under, shade.darkened(0.35))
			_cv.draw_colored_polygon(slab, shade)
			if _frost and k % 2 == 1:
				# Snow lying on the plate's top.
				_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.7, -r * 0.05), at + Vector2(-r * 0.2, -r * 0.45), at + Vector2(r * 0.6, -r * 0.2), at + Vector2(r * 0.1, r * 0.1)]), _c("snow"))
			if k % 2 == 0:
				_cv.draw_line(at + Vector2(-r * 0.2, -r * 0.3), at + Vector2(-r * 0.5, -r * 1.1), _c("rebar"), maxf(1.0, half * 0.02))
		return
	for k in 5:
		var at := top + Vector2((_rand(cell, k) - 0.5) * half * 1.0, (_rand(cell, k + 9) - 0.5) * half * 0.5)
		var r := half * (0.06 + 0.06 * _rand(cell, k + 3))
		_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(0, -r * 0.9), at + Vector2(r, 0), at + Vector2(0, r * 0.5)]), _c("rubble").lightened(0.1 * k / 5.0))

## A box on the board: `at` is the middle of its foot, `w` its half-width (of a tile's
## half), `h` its height in pixels.
func prism(at: Vector2, w: float, h: float, colour: Color) -> void:
	var hx := half * w
	var hy := half * 0.5 * w
	var lift_v := Vector2(0, -h)
	_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-hx, 0), at + Vector2(0, hy), at + Vector2(0, hy) + lift_v, at + Vector2(-hx, 0) + lift_v]), colour.darkened(0.25))
	_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(0, hy), at + Vector2(hx, 0), at + Vector2(hx, 0) + lift_v, at + Vector2(0, hy) + lift_v]), colour.darkened(0.4))
	_cv.draw_colored_polygon(_diamond(at + lift_v, w), colour)


## Ruins: broken walls (in the city, the shells of ruined blocks, "ruins_city"; in the
## frost, snow-heaped wrecks of war machines, "ruins_frost").
func _draw_ruins(cell: Vector2i, top: Vector2) -> void:
	if not _draw_structure(scenery("ruins"), cell, top).is_empty():
		return
	for k in 3:
		var at := top + Vector2((_rand(cell, k) - 0.5) * half * 0.8, (_rand(cell, k + 5) - 0.5) * half * 0.35)
		prism(at, 0.16 + 0.08 * _rand(cell, k + 2), half * (0.2 + 0.35 * _rand(cell, k + 7)), _c("ruins"))


## The structure kind the board draws for `kind` in this map's theme: "<kind>_<theme>"
## when that has art (the city's and the frost's ruins and salvage yards), else `kind`.
func scenery(kind: String) -> String:
	if _theme == "":
		_use_theme()
	if not _scenery.has(kind):
		var themed := kind + "_" + _theme
		_scenery[kind] = themed if _theme != "rust" and Art.has_structure(themed) else kind
	return _scenery[kind]


## Draws a structure sprite on its tile; returns it ({} if there's no art).
func _draw_structure(kind: String, cell: Vector2i, top: Vector2) -> Dictionary:
	var sprite := Art.structure(kind, rotation_steps, absi(cell.x * 7 + cell.y * 13))
	if sprite.is_empty():
		return {}
	var k := half / float(sprite.half_tile_px)
	var tex: Texture2D = sprite.texture
	_cv.draw_texture_rect(tex, Rect2(top - sprite.anchor * k, tex.get_size() * k), false)
	sprite["k"] = k
	return sprite


func _draw_building(b: int) -> void:
	var building: Dictionary = battle.buildings[b]
	var top := cell_top(building.cell)
	var owner := int(building.owner)
	var colour: Color = Style.TEAM[owner] if owner >= 0 else Style.NEUTRAL
	var sprite := _draw_structure(scenery(str(building.kind)), building.cell, top)
	if not sprite.is_empty():
		var k: float = sprite.k
		if sprite.flag != Vector2.INF:
			_flag(top + sprite.flag * k, owner, 1.3 if str(building.kind) == "hq" else 1.1)
		if sprite.star != Vector2.INF:
			# The gold star: what wins or loses the battle (as on each commander).
			_cv.draw_colored_polygon(Style.star_points(top + sprite.star * k, half * 0.13), Style.GOLD)
	else:
		_draw_building_shape(building, top, owner, colour)
	# The bar in the capturing side's colour: whose it is becoming, not whose it is.
	var taker := battle.unit_by_id(int(building.capturer))
	_draw_capture_bar(building, top, Style.TEAM[int(battle.units[taker].side)] if taker >= 0 else colour)


func _draw_building_shape(building: Dictionary, top: Vector2, owner: int, colour: Color) -> void:
	match str(building.kind):
		"hq":
			prism(top + Vector2(0, half * 0.08), 0.55, half * 0.45, Style.METAL)
			prism(top + Vector2(0, -half * 0.05), 0.3, half * 1.0, Style.METAL_LIGHT)
			_flag(top + Vector2(0, -half * 1.0), owner, 1.3)
			# The gold star: what wins or loses the battle (as on each commander).
			_cv.draw_colored_polygon(Style.star_points(top + Vector2(0, -half * 0.55), half * 0.13), Style.GOLD)
		"factory":
			prism(top + Vector2(0, half * 0.05), 0.6, half * 0.5, Style.METAL)
			prism(top + Vector2(half * 0.25, -half * 0.05), 0.14, half * 0.95, Style.METAL_LIGHT)
			_cv.draw_rect(Rect2(top + Vector2(-half * 0.35, -half * 0.42), Vector2(half * 0.3, half * 0.14)), colour)
			_flag(top + Vector2(-half * 0.2, -half * 0.5), owner, 1.0)
		"yard":
			for k in 3:
				var at := top + Vector2((float(k) - 1.0) * half * 0.28, (float(k % 2)) * half * 0.12)
				_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-half * 0.22, 0), at + Vector2(0, -half * 0.32), at + Vector2(half * 0.22, 0)]), _c("rubble").lightened(0.15 * k))
			_flag(top + Vector2(half * 0.3, -half * 0.25), owner, 0.9)


## Capture under way: a bar filling with what's been taken so far.
func _draw_capture_bar(building: Dictionary, top: Vector2, colour: Color) -> void:
	if int(building.capture) < int(battle.rules.capture_points):
		var k := 1.0 - float(building.capture) / float(battle.rules.capture_points)
		var bar := Rect2(top + Vector2(-half * 0.45, half * 0.2), Vector2(half * 0.9, maxf(4.0, half * 0.1)))
		_cv.draw_rect(bar, Color(0, 0, 0, 0.7))
		_cv.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), colour)


## A flag on a pole: a square banner for the player, a pointed pennant for the enemy, a
## plain grey rag for nobody (never colour alone).
func _flag(foot: Vector2, owner: int, k: float) -> void:
	var pole := half * 0.42 * k
	var top := foot + Vector2(0, -pole)
	_cv.draw_line(foot, top, Color("2a2c30"), maxf(1.5, half * 0.04))
	var w := half * 0.3 * k
	var h := half * 0.18 * k
	var colour: Color = Style.TEAM[owner] if owner >= 0 else Style.NEUTRAL
	var wave := h * 0.1
	var points: PackedVector2Array
	if owner == 0:
		points = PackedVector2Array([top, top + Vector2(w, wave), top + Vector2(w, h + wave), top + Vector2(0, h)])
	elif owner == 1:
		points = PackedVector2Array([top, top + Vector2(w * 1.2, h * 0.5 + wave), top + Vector2(0, h)])
	else:
		points = PackedVector2Array([top, top + Vector2(w * 0.7, h * 0.3), top + Vector2(w * 0.5, h * 0.8), top + Vector2(0, h * 0.6)])
	_cv.draw_colored_polygon(points, colour)
	_cv.draw_polyline(points + PackedVector2Array([points[0]]), Color(0, 0, 0, 0.45), 1.0)


func _draw_lit(cell: Vector2i, colour: Color, fill: float, line: float, width: float) -> void:
	var d := _diamond(cell_top(cell), 0.92)
	_cv.draw_colored_polygon(d, Color(colour, fill))
	_cv.draw_polyline(_closed(d), Color(colour, line), maxf(1.0, half * width))


## Corner brackets round an attackable tile: a shape, not only a colour, so a target
## reads the same for every kind of colour vision and on every ground.
func _draw_reticle(top: Vector2) -> void:
	var w := maxf(1.5, half * 0.05)
	var arm := 0.22
	var corners := _diamond(top, 0.78)
	for i in 4:
		var c := corners[i]
		var before := corners[(i + 3) % 4]
		var after := corners[(i + 1) % 4]
		var pts := PackedVector2Array([c.lerp(before, arm), c, c.lerp(after, arm)])
		_cv.draw_polyline(pts, Color(0, 0, 0, 0.55), w + 2.0)
		_cv.draw_polyline(pts, Color(1, 1, 1, 0.95), w)


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	out.append(points[0])
	return out


func _draw_path() -> void:
	if path.size() < 2:
		return
	var points := PackedVector2Array()
	for cell: Vector2i in path:
		points.append(cell_top(cell))
	var mark := _c("mark")
	if _frost:
		_cv.draw_polyline(points, MARK_UNDER, maxf(5.0, half * 0.19))
		_cv.draw_circle(points[points.size() - 1], maxf(6.0, half * 0.18), MARK_UNDER)
	_cv.draw_polyline(points, mark, maxf(3.0, half * 0.12))
	_cv.draw_circle(points[points.size() - 1], maxf(4.0, half * 0.13), Color(mark, 0.95))


## A placeholder robot: its kind by shape, its side by colour and flag, its health as a
## number when hurt, greyed when it has acted.
func _draw_unit(u: Dictionary) -> void:
	var at := unit_point(u)
	var side := int(u.side)
	var spent: bool = u.done and side == battle.side and battle.state == "playing"
	var sprite := unit_sprite(u)
	if sprite.is_empty():
		_draw_unit_shape(u, at, spent)
	else:
		var k := half / float(sprite.half_tile_px) * UNIT_SCALE
		var tex: Texture2D = sprite.texture
		# A unit that has acted is greyed, so what's left to move stands out.
		_cv.draw_texture_rect(tex, Rect2(at - sprite.anchor * k, tex.get_size() * k), false, Color(0.5, 0.5, 0.52) if spent else Color.WHITE)
		var facing_x := 1.0 if side == 0 else -1.0
		_flag(at + Vector2(-half * 0.32 * facing_x, -half * 0.12), side, 0.85)
	if "guarded" in battle and bool(battle.guarded[side]):
		_draw_guard(u, at)
	_draw_hp(u, at)


## Bulwark's shimmer: a faint hexagon of the side's colour over each of its units, until
## its next turn starts (drawn with the units, so it costs nothing per frame).
func _draw_guard(u: Dictionary, at: Vector2) -> void:
	var colour: Color = Style.TEAM[int(u.side)]
	var tall := unit_height(u)
	var centre := at + Vector2(0, -tall * 0.48)
	var r := Vector2(half * 0.5, maxf(half * 0.5, tall * 0.62))
	var points := PackedVector2Array()
	for i in 6:
		var a := PI / 6.0 + PI / 3.0 * i
		points.append(centre + Vector2(cos(a) * r.x, sin(a) * r.y))
	_cv.draw_colored_polygon(points, Color(colour, 0.1))
	_cv.draw_polyline(_closed(points), Color(colour.lightened(0.35), 0.5), maxf(1.0, half * 0.035), true)


func _draw_hp(u: Dictionary, at: Vector2) -> void:
	if int(u.hp) < int(battle.rules.hp):
		# Readable on big maps at zoom 1 too, and growing with the text size setting.
		var size := maxi(roundi(15.0 * Style.text_scale()), roundi(half * 0.34))
		var box := Rect2(at + Vector2(half * 0.12, -half * 0.12), Vector2(size * 1.05, size * 1.05))
		_cv.draw_rect(box, Color(0, 0, 0, 0.8))
		_cv.draw_string(Style.font(true), box.position + Vector2(size * 0.22, size * 0.88), str(int(u.hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, size, Style.TEXT)


## The code-drawn robot, when there's no rendered art.
func _draw_unit_shape(u: Dictionary, at: Vector2, spent: bool) -> void:
	var side := int(u.side)
	var team: Color = Style.TEAM[side]
	var body := Style.METAL_LIGHT
	if spent:
		team = team.lerp(Color(0.35, 0.35, 0.35), 0.6)
		body = body.darkened(0.35)
	var s := half
	# Shadow.
	_cv.draw_colored_polygon(_diamond(at + Vector2(0, s * 0.05), 0.42), Color(0, 0, 0, 0.3))
	var facing := 1.0 if side == 0 else -1.0
	# Without art the later units borrow the nearest of the first four shapes.
	var shape: String = {"lancer": "scavenger", "mender": "scavenger", "flyer": "scout", "siege": "artillery"}.get(str(u.type), str(u.type))
	match shape:
		"scavenger":
			_cv.draw_line(at + Vector2(-s * 0.1, 0), at + Vector2(-s * 0.12, -s * 0.25), Style.METAL, maxf(2.0, s * 0.07))
			_cv.draw_line(at + Vector2(s * 0.1, 0), at + Vector2(s * 0.12, -s * 0.25), Style.METAL, maxf(2.0, s * 0.07))
			prism(at + Vector2(0, -s * 0.22), 0.2, s * 0.28, team)
			_cv.draw_circle(at + Vector2(0, -s * 0.6), s * 0.11, body)
			_cv.draw_rect(Rect2(at + Vector2(-s * 0.02 + facing * s * 0.02, -s * 0.63), Vector2(s * 0.1 * facing, s * 0.04)), Style.GOLD)
			_cv.draw_line(at + Vector2(s * 0.18 * facing, -s * 0.35), at + Vector2(s * 0.34 * facing, -s * 0.18), Style.METAL, maxf(1.5, s * 0.05))
		"scout":
			for k in [-1.0, 1.0]:
				_cv.draw_circle(at + Vector2(k * s * 0.24, -s * 0.02), s * 0.09, Color("1e2024"))
			prism(at + Vector2(0, -s * 0.05), 0.32, s * 0.16, team)
			prism(at + Vector2(-s * 0.04 * facing, -s * 0.2), 0.16, s * 0.12, body)
			_cv.draw_line(at + Vector2(-s * 0.18 * facing, -s * 0.3), at + Vector2(-s * 0.26 * facing, -s * 0.62), Style.METAL, maxf(1.0, s * 0.03))
		"brawler":
			_cv.draw_line(at + Vector2(-s * 0.16, 0), at + Vector2(-s * 0.16, -s * 0.28), Style.METAL, maxf(3.0, s * 0.12))
			_cv.draw_line(at + Vector2(s * 0.16, 0), at + Vector2(s * 0.16, -s * 0.28), Style.METAL, maxf(3.0, s * 0.12))
			prism(at + Vector2(0, -s * 0.26), 0.36, s * 0.38, team)
			prism(at + Vector2(0, -s * 0.64), 0.16, s * 0.12, body)
			_cv.draw_line(at + Vector2(s * 0.34 * facing, -s * 0.48), at + Vector2(s * 0.42 * facing, -s * 0.3), Style.METAL, maxf(3.0, s * 0.11))
		"artillery":
			prism(at + Vector2(0, -s * 0.02), 0.34, s * 0.14, Style.METAL)
			prism(at + Vector2(0, -s * 0.16), 0.24, s * 0.18, team)
			_cv.draw_line(at + Vector2(0, -s * 0.3), at + Vector2(s * 0.5 * facing, -s * 0.62), body, maxf(3.0, s * 0.09))
		"commander":
			_cv.draw_line(at + Vector2(-s * 0.1, 0), at + Vector2(-s * 0.1, -s * 0.3), Style.METAL, maxf(2.0, s * 0.08))
			_cv.draw_line(at + Vector2(s * 0.1, 0), at + Vector2(s * 0.1, -s * 0.3), Style.METAL, maxf(2.0, s * 0.08))
			_cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.24, -s * 0.66), at + Vector2(s * 0.24, -s * 0.66), at + Vector2(s * 0.3, -s * 0.12), at + Vector2(-s * 0.3, -s * 0.12)]), team.darkened(0.3))
			prism(at + Vector2(0, -s * 0.28), 0.22, s * 0.4, team)
			_cv.draw_circle(at + Vector2(0, -s * 0.8), s * 0.12, body)
			_cv.draw_colored_polygon(Style.star_points(at + Vector2(0, -s * 0.45), s * 0.1), Style.GOLD)
	_flag(at + Vector2(-s * 0.3 * facing, -s * 0.45), side, 0.8)


func _draw_effects() -> void:
	var calm := Style.calm()
	for shot: Dictionary in _shots:
		var t := float(shot.t)
		var from := cell_top(shot.from) + Vector2(0, -half * 0.45)
		var to := cell_top(shot.to) + Vector2(0, -half * 0.3)
		# The muzzle flash: a burst toward the target.
		if t < 0.12 and not calm:
			var k := 1.0 - t / 0.12
			var dir := (to - from).normalized()
			var tip := from + dir * half * 0.45
			_cv.draw_colored_polygon(PackedVector2Array([from + dir.orthogonal() * half * 0.12, tip, from - dir.orthogonal() * half * 0.12]), Color(1, 0.9, 0.5, 0.9 * k))
			_cv.draw_circle(from, half * 0.14 * (0.6 + k * 0.4), Color(1, 0.95, 0.7, k))
		# The shell: a high arc, with a short trail.
		if bool(shot.ranged):
			for trail in 4:
				var a := clampf(t / SHELL_TIME - trail * 0.04, 0.0, 1.0)
				var p := from.lerp(to, a) + Vector2(0, -sin(a * PI) * half * 2.2)
				_cv.draw_circle(p, maxf(2.0, half * (0.07 - trail * 0.012)), Color(0.15, 0.14, 0.13, 1.0 - trail * 0.22) if trail == 0 else Color(0.8, 0.78, 0.72, 0.5 - trail * 0.1))
	for f: Dictionary in _flashes:
		if float(f.t) < 0.0:
			continue
		var at := cell_top(f.cell) + Vector2(0, -half * 0.35)
		if float(f.t) < 0.25 and not calm:
			var k := 1.0 - float(f.t) / 0.25
			_cv.draw_circle(at, half * (0.25 + 0.3 * (1.0 - k)), Color(1, 0.85, 0.45, 0.8 * k))
		# Sparks flying out and falling (fewer with calm effects).
		var st := float(f.t) / 0.35
		for n in (3 if calm else 7):
			var ang := TAU * float(n) / 7.0 + float(f.cell.x * 3 + f.cell.y)
			var dir := Vector2(cos(ang), sin(ang) * 0.6 - 0.5)
			var p := at + dir * half * 0.7 * st + Vector2(0, half * 0.6 * st * st)
			_cv.draw_line(p, p - dir * half * 0.12, Color(1, 0.8, 0.35, 1.0 - st), maxf(1.5, half * 0.035))
	for w: Dictionary in _wrecks:
		var t := float(w.t)
		if t < 0.0:
			continue
		var at := cell_top(w.cell)
		for k in 4:
			var rise := t * half * (0.5 + k * 0.15)
			_cv.draw_circle(at + Vector2((k - 1.5) * half * 0.15, -rise), half * (0.12 + t * 0.15), Color(0.15, 0.14, 0.13, 0.7 * (1.0 - t / 1.4)))
		if t < 0.3 and not Style.calm():
			_cv.draw_circle(at + Vector2(0, -half * 0.2), half * 0.45 * (1.0 - t / 0.3), Color(1, 0.6, 0.2, 0.8))
	for p: Dictionary in _popups:
		var t := float(p.t)
		if t < 0.0:
			continue
		var size := Style.px(22)
		var text := str(p.text)
		var at := cell_top(p.cell) + Vector2(0, -half * 0.9 - t * half * 0.6)
		var width := Style.font(true).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var colour: Color = p.colour
		colour.a = clampf(1.6 - t * 1.5, 0.0, 1.0)
		_cv.draw_string_outline(Style.font(true), at - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, colour.a * 0.8))
		_cv.draw_string(Style.font(true), at - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
	if snowing():
		_draw_snowfall()


## True while snow falls on the board: on a frost map, unless the player asked for calm
## effects.
func snowing() -> bool:
	return _frost and battle != null and not Style.calm()


## A light snowfall over the board: a few dozen flakes drifting down and sideways, the
## bigger (nearer) ones faster, wrapping round the board. Each flake is one small circle,
## so it costs next to nothing.
func _draw_snowfall() -> void:
	var area := _fx.size
	var count := clampi(roundi(area.x * area.y / 1000000.0 * SNOW_DENSITY), 8, 120)
	if _flakes.size() != count:
		_flakes.resize(count)
		for i in count:
			var h := Vector2i(i * 17 + 3, i * 31 + 7)
			_flakes[i] = Vector4(_rand(h, 1), _rand(h, 2), _rand(h, 3), _rand(h, 4) * TAU)
	var t := _time
	var tall := area.y + 20.0
	# Only over the board (its outline a little wider and taller), not the empty table
	# around it, where still white dots read as stars.
	# The corner tiles' middles at height 0, pushed out to the board's true corners: the
	# back one up past the tallest blocks, the front one down past the front faces.
	var last := Vector2i(battle.width - 1, battle.height - 1)
	var outline := PackedVector2Array()
	for corner: Vector2i in [Vector2i.ZERO, Vector2i(last.x, 0), last, Vector2i(0, last.y)]:
		outline.append(cell_top(corner) + Vector2(0, float(battle.level(corner)) * lift()))
	var middle := (outline[0] + outline[2]) / 2.0
	for i in 4:
		var d := outline[i] - middle
		if absf(d.x) > absf(d.y) * 2.0:
			outline[i].x += signf(d.x) * half
		elif d.y < 0.0:
			outline[i].y -= half * 0.5 + 3.0 * lift()
		else:
			outline[i].y += half * 0.5 + half * 0.6
	for f: Vector4 in _flakes:
		var y := fposmod(f.y * tall + t * (16.0 + 24.0 * f.z), tall) - 10.0
		var x := fposmod(f.x * area.x + t * 6.0 + sin(t * 0.8 + f.w) * 10.0, area.x)
		if Geometry2D.is_point_in_polygon(Vector2(x, y), outline):
			# A faint blue-grey edge, so a flake shows over white snow as well as dark water.
			var r := 1.1 + 1.5 * f.z
			_cv.draw_circle(Vector2(x, y), r + 1.0, Color(0.42, 0.5, 0.6, 0.35 + 0.2 * f.z))
			_cv.draw_circle(Vector2(x, y), r, Color(1, 1, 1, 0.6 + 0.3 * f.z))
