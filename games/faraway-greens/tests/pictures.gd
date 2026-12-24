extends SceneTree
## Dev tool: pictures of the greens with nothing over them, to choose the course cards
## and the cover from. Not headless:
##   godot --path games/faraway-greens --resolution 960x540 --script res://tests/pictures.gd -- <folder>
## With `cover` in place of a folder it writes cover.png (use --resolution 600x900).

func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var records: Node = root.get_node("Records")
	records.path = "user://demo/records.json"
	records.reset()
	var settings: Node = root.get_node("Settings")
	settings.path = "user://demo/settings.cfg"
	settings.picture = 2
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await process_frame
	var folder: String = OS.get_cmdline_user_args()[0]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(600, 900) if folder == "cover" else Vector2i(960, 540)
	for i in 10:
		await process_frame
	if folder == "cover":
		await _cover(main)
		quit()
		return
	DirAccess.make_dir_recursive_absolute(folder)
	for id: String in ["cloudpine", "coral", "ember"]:
		await main.start_course(id)
		for hole in 3:
			main.play.start_hole(hole, false)
			main.hud.visible = false
			main.play.marks.visible = false
			var route: Array = main.course.route(hole)
			var cup: Vector3 = main.play.round_.ball.cup
			main.play.round_.ball.pos = main.course.on_ground(cup.x + 3.0, cup.z + 3.0)
			main.play.paused = true
			main.set_process(false)
			var back := Vector3(route[-2].x - cup.x, 0, route[-2].z - cup.z).normalized()
			for turn in 4:
				var from: Vector3 = cup + back.rotated(Vector3.UP, turn * PI / 2.0 + 0.4) * 24.0
				from.y = maxf(cup.y, main.course.height(from.x, from.z)) + 6.5
				var cam: Camera3D = main.play.rig.camera
				cam.global_transform = Transform3D(Basis(), from).looking_at(cup + Vector3(0, 5.5, 0))
				for i in 5:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%d_%d.png" % [folder, id, hole + 1, turn])
	print("done")
	quit()


func _cover(main: Node) -> void:
	const Look := preload("res://game/look.gd")
	await main.start_course("ember")
	main.play.start_hole(0, false)
	main.hud.visible = false
	main.play.marks.visible = false
	main.set_process(false)
	main.play.set_process(false)
	main.play.rig.set_process(false)
	var course: RefCounted = main.course
	var cup: Vector3 = main.play.round_.ball.cup
	var arch: Vector3 = main.play.round_.ball.toys[0].pos
	var back := Vector3(cup.x - arch.x, 0, cup.z - arch.z).normalized()     # from behind the green
	var side := back.cross(Vector3.UP)
	var ball: Vector3 = cup + back * 4.6 - side * 3.0
	main.play._ball.position = course.on_ground(ball.x, ball.z) + Vector3(0, 0.42, 0)
	main.play._ball.visible = false          # on its way
	var golfer: Node3D = main.play.golfer
	golfer.visible = true
	golfer.take(1)
	golfer.stand(main.play._ball.position, -back, Vector3.UP)
	golfer.to(2.75)
	golfer.thin(1.0, 9.0)
	var from: Vector3 = cup + back * 14.4 - side * 0.9
	from.y = course.height(from.x, from.z) + 1.9
	var cam: Camera3D = main.play.rig.camera
	cam.fov = 62.0
	cam.global_transform = Transform3D(Basis(), from).looking_at(from - back * 10.0 + Vector3(0, 2.3, 0))
	# The UI stretches from a 1600-wide design, so lay the lettering out in that space.
	var view: Vector2 = root.get_visible_rect().size
	var k := view.x / 600.0
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	for line: Array in [["FARAWAY", 122, 26.0, Look.title_font()], ["GREENS", 122, 146.0, Look.title_font()]]:
		var l := Label.new()
		l.text = line[0]
		l.add_theme_font_override("font", line[3])
		l.add_theme_font_size_override("font_size", int(line[1] * k))
		l.add_theme_color_override("font_color", Color(0.97, 0.98, 0.96))
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.12, 0.85))
		l.add_theme_constant_override("outline_size", int(14 * k))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size.x = view.x
		l.position.y = line[2] * k
		layer.add_child(l)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://cover.png"))
	print("cover ", img.get_size())
