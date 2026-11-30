extends Node
## One fight (the 0.1 prototype): the simulation (scripts/sim/sim.gd), its 3D view
## (scripts/view/world.gd), the flat overlay (scripts/view/overlay.gd) and the HUD
## (scripts/ui/hud.gd). Turns the player's clicks into orders: take control of a
## robot, move it, attack, aim abilities, set stances, pause.

const Sim := preload("res://scripts/sim/sim.gd")
const Unit := preload("res://scripts/sim/unit.gd")
const Abilities := preload("res://scripts/sim/abilities.gd")
const Data := preload("res://scripts/data.gd")
const World := preload("res://scripts/view/world.gd")
const Overlay := preload("res://scripts/view/overlay.gd")
const Hud := preload("res://scripts/ui/hud.gd")

const CREW := ["bulwark", "gunner", "mender"]
const ROOM := "foundry_hall"
## At most this many simulation steps per drawn frame, so a slow frame can't snowball.
const MAX_STEPS := 6

signal quit_requested
signal restart_requested

var sim: Sim
var world: World
var overlay: Overlay
var hud: Hud
var paused := false
## {"ability": id, "unit": Unit} while the player aims an ability
var aiming := {}
## Tests and demo frames set where the mouse is.
var mouse_override := Vector2.INF
var _acc := 0.0
var _drag_move := 0.0
var _left_down := false


func start(seed: int) -> void:
	sim = Sim.new()
	sim.setup(ROOM, CREW, seed)
	world = World.new()
	add_child(world)
	world.build(sim)
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = Overlay.new()
	overlay.world = world
	overlay.sim = sim
	overlay.game = self
	layer.add_child(overlay)
	hud = Hud.new()
	layer.add_child(hud)
	hud.build(self)


func _process(delta: float) -> void:
	if sim == null:
		return
	if not paused and sim.result == "":
		_acc += delta
		var n := 0
		while _acc >= Sim.TICK and n < MAX_STEPS:
			sim.step()
			_acc -= Sim.TICK
			n += 1
		if n == MAX_STEPS:
			_acc = 0.0
	if _left_down and sim.controlled() and aiming.is_empty():
		_drag_move -= delta
		if _drag_move <= 0.0:
			_drag_move = 0.12
			var p := world.floor_at(mouse())
			if p != Vector2.INF and sim.unit_at(p, Unit.ENEMY, 0.6) == null:
				sim.order_move(sim.controlled(), p)
	world.sync(delta if not paused else 0.0, sim.events)
	overlay.take(sim.events)
	for e: Dictionary in sim.events:
		if e["type"] == "end":
			hud.show_end(sim.result)
		elif e["type"] == "wave":
			hud.toast("Wave %d of %d" % [e["wave"], sim.wave_count])
	sim.events.clear()
	overlay.aiming = aiming
	overlay.tick(delta)
	hud.refresh()


func mouse() -> Vector2:
	return mouse_override if mouse_override != Vector2.INF else get_viewport().get_mouse_position()


func _unhandled_input(event: InputEvent) -> void:
	if sim == null:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_left_down = event.pressed
			if event.pressed:
				_drag_move = 0.25
				click_floor(world.floor_at(event.position))
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			world.set_zoom(world.zoom - 1.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			world.set_zoom(world.zoom + 1.0)
	elif event.is_action_pressed("pause"):
		toggle_pause()
	elif event.is_action_pressed("back"):
		if not aiming.is_empty():
			cancel()
		else:
			hud.toggle_menu()
	elif event.is_action_pressed("toggle_fullscreen"):
		Settings.toggle_fullscreen()
	else:
		for i in 3:
			if event.is_action_pressed("crew_%d" % (i + 1)):
				toggle_control(i)


## A left click on the floor at `p` (simulation metres): finish aiming, attack, take
## control of a robot, or move the one you drive.
func click_floor(p: Vector2) -> void:
	if p == Vector2.INF or sim.result != "":
		return
	if not aiming.is_empty():
		_aim_at(p)
		return
	var c := sim.controlled()
	var enemy := sim.unit_at(p, Unit.ENEMY, 0.7)
	if enemy != null and c != null:
		sim.order_attack(c, enemy)
		return
	var mate := sim.unit_at(p, Unit.CREW, 0.7)
	if mate != null and mate != c:
		toggle_control(sim.crew().find(mate))
		return
	if c != null:
		sim.order_move(c, p)
		overlay.mark(p)
	else:
		hud.toast("Click a robot, or its name below, to take control of it.")


## Takes control of crew robot `i`, or hands it back if it's the one you drive.
func toggle_control(i: int) -> void:
	var u: Unit = sim.crew()[i]
	if u.controlled:
		sim.set_controlled(u, false)
	elif not u.alive():
		hud.toast("%s is wrecked: the Mender's repair field can bring it back." % u.name)
		return
	else:
		sim.set_controlled(u, true)
	cancel()


## An ability button: self abilities fire now; the others start aiming.
func ability_pressed(u: Unit, ability: String) -> void:
	if aiming.get("unit") == u and aiming.get("ability") == ability:
		cancel()
		return
	var why := Abilities.blocked(sim, u, ability)
	if why != "" and not why.begins_with("Pick") and not why == "Out of range" and not why == "Not damaged":
		hud.toast("%s: %s" % [Data.ability(ability)["name"], why])
		return
	if Data.ability(ability)["target"] == "self":
		sim.use_ability(u, ability)
		return
	aiming = {"ability": ability, "unit": u}


func _aim_at(p: Vector2) -> void:
	var u: Unit = aiming["unit"]
	var ability: String = aiming["ability"]
	var ally := -1
	if Data.ability(ability)["target"] == "ally":
		var t := sim.unit_at(p, Unit.CREW, 1.2)
		ally = t.id if t else -1
		var why := Abilities.blocked(sim, u, ability, ally)
		if why != "":
			hud.toast("%s: %s" % [Data.ability(ability)["name"], why])
			return
	sim.use_ability(u, ability, p, ally)
	aiming = {}


func cancel() -> void:
	aiming = {}


func set_stance(i: int, stance: int) -> void:
	var targets: Array = sim.crew() if i < 0 else [sim.crew()[i]]
	for u: Unit in targets:
		sim.set_stance(u, stance)


func toggle_pause() -> void:
	paused = not paused
	hud.refresh(true)
