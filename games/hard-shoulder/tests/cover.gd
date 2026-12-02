extends SceneTree
## Renders Arcade's cover (cover.png, 600 x 900) from a real swarm on the real GPU.
## Not headless: games/hard-shoulder/capture.sh shows how to run Godot from WSL;
## pass --resolution 600x900 and --script res://tests/cover.gd.

const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")
const Sim := preload("res://sim/sim.gd")


func _initialize() -> void:
	_run()


func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame


func _run() -> void:
	Career.save_path = "user://tests/cover.json"
	root.size = Vector2i(600, 900)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _wait(3.0)
	var c := Career.fresh(11)
	c.money = 9000
	c.buy_weapon("cannon", Defs.FRONT)
	c.buy_weapon("mg", Defs.RIGHT)
	main.career = c
	main.start_haul()
	await _wait(1.0)
	var sim: Sim = main.world.sim
	sim.haul.waves.clear()
	sim.set_station(Vector2(sim.anchor_x - 4.0, -6.5))
	await _wait(3.0)
	for i in 14:
		var side := -1 if i % 2 == 0 else 1
		var v := sim.spawn_raider(["scrapper", "hothead", "buzzard"][i % 3], "behind", side, i)
		v.pos = Vector2(sim.anchor_x - 16.0 + i * 3.0, -9.0 - float((i * 7) % 5) * 3.2) if i < 10 else Vector2(sim.anchor_x - 10.0 - i, 5.0)
		v.vel = Vector2(sim.convoy_speed + 4.0, 0)
	var ls := sim.spawn_raider("longshot", "behind", 1, 0)
	ls.pos = Vector2(sim.anchor_x + 6.0, -22.0)
	ls.vel = Vector2(sim.convoy_speed, 0)
	main.world.zoom = 40.0
	await _wait(2.5)
	main.hud.visible = false

	# The UI stretches from a 1600-wide design, so lay the lettering out in that space.
	var view: Vector2 = root.get_visible_rect().size
	var k := view.x / 600.0
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.55)
	shade.position = Vector2(0, view.y - 250.0 * k)
	shade.size = Vector2(view.x, 250.0 * k)
	layer.add_child(shade)
	var title := Label.new()
	title.text = "HARD\nSHOULDER"
	title.add_theme_font_override("font", Look.font("oswald-600"))
	title.add_theme_font_size_override("font_size", int(74 * k))
	title.add_theme_constant_override("line_spacing", int(-22 * k))
	title.add_theme_color_override("font_color", Color("f4c15a"))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	title.add_theme_constant_override("outline_size", int(12 * k))
	title.position = Vector2(32.0 * k, view.y - 232.0 * k)
	layer.add_child(title)
	var tag := Label.new()
	tag.text = "GUARD THE CONVOY"
	tag.add_theme_font_override("font", Look.font("barlow-condensed-700"))
	tag.add_theme_font_size_override("font_size", int(30 * k))
	tag.add_theme_color_override("font_color", Color(0.95, 0.9, 0.82))
	tag.position = Vector2(36.0 * k, view.y - 58.0 * k)
	layer.add_child(tag)
	# main.gd re-shows the HUD every frame of a haul.
	main.set_process(false)
	main.hud.visible = false
	await _wait(0.2)
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://cover.png"))
	print("cover ", img.get_size())
	quit(0)
