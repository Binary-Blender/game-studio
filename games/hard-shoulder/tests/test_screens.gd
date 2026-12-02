extends RefCounted
## Loads the game and walks every screen: title (with its live fight), garage, gun
## picker, a haul with real mouse clicks, a wreck and the result, and back to the title.

const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Sim := preload("res://sim/sim.gd")


func _frames(t, n: int) -> void:
	for i in n:
		await t.get_tree().process_frame


func run(t) -> void:
	Career.save_path = "user://tests/career.json"
	var main: Node = load("res://game/main.tscn").instantiate()
	t.add_child(main)
	await _frames(t, 30)
	t.check(main.world.sim.time > 0.0, "the title runs a live fight behind it")
	main.career = Career.fresh(5)
	main.show_garage()
	await _frames(t, 10)
	t.check(main.garage.visible and not main.title.visible, "the garage opens")
	main.garage._open_picker(Defs.LEFT, -1)
	await _frames(t, 3)
	main.garage._close_picker()
	main.start_haul()
	await _frames(t, 20)
	var sim: Sim = main.world.sim
	sim.anchor_x = float(sim.haul.waves[0]["at"]) - 1.0
	await _frames(t, 200)
	t.check(sim.vehicles.size() > 2, "a haul starts with the convoy and raiders on the road")
	main._unhandled_input(_click(Vector2(900, 400), true))
	main._unhandled_input(_click(Vector2(900, 400), false))
	await _frames(t, 5)
	t.check(str(sim.order.get("kind", "")) == "station", "a left click on the road sets a station")
	sim.kill(sim.player, -1)
	await _frames(t, 200)
	t.check(sim.result == "wrecked", "losing the car ends the haul")
	main._on_result("garage")
	await _frames(t, 5)
	main.show_title()
	await _frames(t, 5)
	t.check(main.title.visible, "back to the title")
	main.queue_free()
	await _frames(t, 2)


func _click(p: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	return e
