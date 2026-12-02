extends SceneTree
## Real-GPU screenshots of every screen, for checking the look.
## Not headless: godot --path <project> --script res://tests/capture.gd
## Shots land in .shots/ in the project folder.

const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Sim := preload("res://sim/sim.gd")

const OUT := "res://../../builds/shots/hard-shoulder/"


func _initialize() -> void:
	_run()


func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame


func _snap(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("shot ", name, " fps ", Engine.get_frames_per_second())


func _run() -> void:
	Career.save_path = "user://tests/capture.json"
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _wait(9.0)
	await _snap("01_title")

	var c := Career.fresh(5)
	c.money = 9000
	c.buy_weapon("cannon", Defs.FRONT)
	c.buy_weapon("mg", Defs.LEFT)
	c.armor_now[Defs.RIGHT] = 3
	c.structure_now = 40.0
	main.career = c
	main.show_garage()
	await _wait(1.5)
	await _snap("02_garage")
	main.garage._open_picker(Defs.LEFT, 2)
	await _wait(0.3)
	await _snap("03_picker")
	main.garage._close_picker()
	c.repair()
	c.reload()

	main.start_haul()
	await _wait(2.0)
	await _snap("04_haul_start")
	var sim: Sim = main.world.sim
	# Real mouse: click a spot ahead of the rig on the far side, then hold and drag.
	var want := sim.at(12.0, 6.0)
	var sp: Vector2 = main.world.screen_of(want)
	Input.warp_mouse(sp)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = sp
	down.global_position = sp
	Input.parse_input_event(down)
	await _wait(0.1)
	var off: Vector2 = sim.order.get("offset", Vector2.INF)
	print("CLICK station offset %s (wanted about (12, 6)) kind %s" % [str(off), sim.order["kind"]])
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = sp
	Input.parse_input_event(up)
	await _wait(4.0)
	print("CAR now at road offset (%.1f, %.1f)" % [sim.player.rs - sim.anchor_x, sim.player.rd])
	# Bring a fight to the convoy.
	var kinds := ["scrapper", "buzzard", "buzzard", "lobber", "rambler", "scrapper"]
	for i in kinds.size():
		var v := sim.spawn_raider(kinds[i], "behind", -1 if i % 2 == 0 else 1, i)
		sim._place(v, sim.anchor_x - 14.0 - i * 6.0, (-1 if i % 2 == 0 else 1) * (4.0 + i), 0.0, sim.convoy_speed + 3.0)
	sim.set_station(sim.at(-6.0, -6.0))
	await _wait(3.5)
	await _snap("05_fight")
	var r := sim.raiders()
	if r.size() > 0:
		main.world.hover_id = r[0].id
		Input.warp_mouse(main.world.screen_of(r[0].pos))
	await _wait(1.5)
	await _snap("06_fight_hover")
	sim.player.armor[Defs.LEFT] = 0.0
	sim.player.structure = 30.0
	await _wait(2.5)
	await _snap("07_damaged")
	# The swarm: a pack off the dunes, a rocket truck locking on, crates on the road.
	sim.player.structure = sim.player.structure_max
	for i in 10:
		sim.spawn_raider(["scrapper", "hothead", "scrapper", "buzzard"][i % 4], "desert", -1 if i < 5 else 1, i)
	var ls := sim.spawn_raider("longshot", "behind", 1, 0)
	sim._place(ls, sim.anchor_x - 30.0, 10.0, 0.0, sim.convoy_speed)
	for k in ["armor", "ammo", "repair"]:
		sim.drop_crate(sim.at(20.0 + 4.0 * float(["armor", "ammo", "repair"].find(k)), -14.0), k)
	await _wait(3.0)
	await _snap("07b_swarm")
	await _wait(3.6)
	await _snap("07c_lock")
	# The boss.
	var b := sim.spawn_raider("ironclad", "behind", 1, 0)
	sim._place(b, sim.anchor_x - 20.0, 9.0, 0.0, sim.convoy_speed + 2.0)
	await _wait(4.0)
	await _snap("08_boss")
	for v in sim.raiders():
		sim.kill(v, sim.player.id)
	await _wait(0.5)
	await _snap("09_explosions")
	# A bend: jump the convoy to the run-in of the next one and ride through it.
	var bend := sim.road.next_bend(sim.anchor_x + 60.0)
	_jump(sim, bend - 120.0)
	for i in 6:
		sim.spawn_raider(["scrapper", "hothead", "buzzard"][i % 3], "behind", -1 if i % 2 == 0 else 1, i)
	await _wait(5.0)
	await _snap("09b_bend_in")
	await _wait(4.0)
	await _snap("09c_bend_mid")
	_jump(sim, sim.haul.length - 1.0)
	await _wait(1.5)
	await _snap("10_result")
	main._on_result("garage")
	await _wait(1.0)
	quit(0)


## Move the convoy (and everyone with it) to a new spot on the road.
func _jump(sim: Sim, s: float) -> void:
	var ds := s - sim.anchor_x
	sim.anchor_x = s
	for v: Sim.Vehicle in sim.vehicles:
		var sp := v.vel.length()
		sim._place(v, v.rs + ds, v.rd, 0.0, sp)
	sim.crates.clear()
