extends Control
## The map, drawn in code: one plan for each floor, side by side, with a box for every
## room you've visited (rooms' "map" cells and "floor" in data/story.json) and lines for
## the ways between them that you know. Stairs are marked. You are the gold box. Clicking
## a visited room asks to walk there (room_clicked).

signal room_clicked(id: String)

const Style := preload("res://scripts/ui/style.gd")
const FLOORS := [["ground", "Ground floor"], ["upper", "Upstairs"]]
const CELL := Vector2(124, 64)
const GAP := Vector2(26, 26)

var world: RefCounted
## Room id -> its box, from layout_boxes().
var boxes := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP


func _plan_width() -> float:
	return (size.x - 40.0) / FLOORS.size()


## Works out every room's box for the current size (each floor's plan centred in its half).
func layout_boxes() -> void:
	boxes = {}
	var rooms: Dictionary = world.data.rooms
	var plan_w := _plan_width()
	for f in FLOORS.size():
		var origin := Vector2(f * (plan_w + 40.0), 0)
		var min_cell := Vector2i(99, 99)
		var max_cell := Vector2i(-99, -99)
		for id: String in rooms:
			if rooms[id].floor == FLOORS[f][0]:
				var c := Vector2i(int(rooms[id].map[0]), int(rooms[id].map[1]))
				min_cell = Vector2i(mini(min_cell.x, c.x), mini(min_cell.y, c.y))
				max_cell = Vector2i(maxi(max_cell.x, c.x), maxi(max_cell.y, c.y))
		var span := Vector2(max_cell - min_cell + Vector2i.ONE) * (CELL + GAP) - GAP
		var top_left := origin + Vector2((plan_w - span.x) / 2.0, 40.0)
		for id: String in rooms:
			if rooms[id].floor == FLOORS[f][0]:
				var c := Vector2(int(rooms[id].map[0]), int(rooms[id].map[1])) - Vector2(min_cell)
				boxes[id] = Rect2(top_left + c * (CELL + GAP), CELL)


func _draw() -> void:
	layout_boxes()
	var rooms: Dictionary = world.data.rooms
	var font := Style.font()
	var bold := Style.font("bold")
	for f in FLOORS.size():
		draw_string(bold, Vector2(f * (_plan_width() + 40.0), 22), FLOORS[f][1], HORIZONTAL_ALIGNMENT_LEFT, -1, Style.px(19), Style.MUTED)
	# Ways between visited rooms on the same floor, in any moment.
	for id: String in boxes:
		if not world.visited.has(id):
			continue
		for lay: String in ["now", "then"]:
			var exits: Dictionary = rooms[id].get(lay, {}).get("exits", {})
			for dir: String in exits:
				var to := str(exits[dir])
				if world.visited.has(to) and boxes.has(to) and rooms[to].floor == rooms[id].floor:
					draw_line(boxes[id].get_center(), boxes[to].get_center(), Style.MUTED.darkened(0.3), 3.0)
	for id: String in boxes:
		if not world.visited.has(id):
			continue
		var r: Rect2 = boxes[id]
		var here: bool = id == world.room
		draw_rect(r, Style.ACCENT.darkened(0.55) if here else Style.PANEL_LIGHT)
		draw_rect(r, Style.GOLD if here else Style.MUTED.darkened(0.3), false, 3.0 if here else 1.5)
		var name := str(rooms[id].name).trim_prefix("The ")
		draw_string(font, r.position + Vector2(0, 28), name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Style.px(17), Style.TEXT)
		if here:
			draw_string(font, r.position + Vector2(0, 50), "you are here", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Style.px(14), Style.GOLD)
		elif _has_stair(id):
			draw_string(font, r.position + Vector2(0, 50), "stairs", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Style.px(14), Style.MUTED)


func _has_stair(id: String) -> bool:
	for lay: String in ["now", "then"]:
		var exits: Dictionary = world.data.rooms[id].get(lay, {}).get("exits", {})
		if exits.has("up") or exits.has("down"):
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := room_at(event.position)
		if id != "":
			accept_event()
			room_clicked.emit(id)


## The visited room under a point, or "".
func room_at(point: Vector2) -> String:
	layout_boxes()
	for id: String in boxes:
		if world.visited.has(id) and boxes[id].has_point(point):
			return id
	return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
