extends Node
## Runs the game by itself for pictures and frame rates (docs/design.md, "Targets"):
##   --bench=SECONDS   time every frame of a set job, then print and quit
##   --shots=DIR       take the set pictures
##   --at=x,z,away,turned,tilt   where the camera looks   --skip=SECONDS   sim time to run first
##   --job=wreck|ram (the bulldozer does it)|dig|busy|stack (the cannery's chimney)
##   --play=keen|canny|lazy|brute   a whole site at --speed=N, falling pieces and all
##   --site=high_water|soft_ground   --road=1   the road already built, --convoy=1 and the convoy on it

const Play := preload("res://game/play.gd")

static func arg(name: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return fallback


static func wanted() -> bool:
	return arg("play") != "" or arg("bench") != "" or arg("shots") != "" or arg("costs") != ""


func start(main: Node) -> void:
	var play
	if arg("hud") != "":                # the real game, buttons and all
		if arg("hud") == "title":
			await main.show_title()
		else:
			await main.start_site(arg("timed", "1") == "1", arg("site", "high_water"))
		play = main.play
	else:
		play = Play.new()
		main.add_child(play)
		play.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s.json" % arg("site", "high_water"))), arg("timed", "1") == "1")
	if arg("picture") != "":
		Settings.picture = int(arg("picture"))
		Settings.apply()
	var s = play.site
	if arg("play") != "":                # a whole site, played by the bot in the real game
		await _whole_site(main, play)
		return
	var job := arg("job", "busy")
	if job == "none" or arg("hud") == "title":
		pass
	elif job == "wreck":
		s.order_wreck(0, Vector2(112, 62))
	elif job == "ram":                  # the bulldozer knocks it down
		s.dozer().pos = Vector2(s.buildings[0].at.x - 6.0, s.buildings[0].at.y + 13.0)
		s.order_wreck(0, s.dozer().pos, s.dozer())
	elif job == "stack":
		s.digger().pos = Vector2(150, 58)
		s.order_wreck(0, Vector2(146, 57))
	elif s.levee == null:
		s.order_dig(Vector2(90, 76))
	else:
		s.order_dig(Vector2(30, 66))
	if job != "none" and arg("hud") != "title":
		for t in s.trucks():
			if s.crusher() != null and t.index > s.trucks()[0].index:
				s.order_source(t, "crusher")
			s.order_haul(t, s.goal.id)
		if s.crusher() != null:
			s.order_crush()
		if job != "ram":
			s.order_build()
	if arg("road") != "":
		_lay_road(s)
	if arg("convoy") != "":
		s.goal.measure()
		s.call_it()
		s.convoy.gone = float(arg("convoy"))
	if arg("at", "118,64,34,0.5,0.5") != "keep":
		var at := arg("at", "118,64,34,0.5,0.5").split_floats(",")
		var rig = play.world.rig
		rig.focus = Vector2(at[0], at[1])
		rig.away = at[2]
		rig.turned = at[3]
		rig.tilt = at[4]
		rig.jump()
	if arg("menu") != "":
		match arg("menu"):
			"how": main.menus.how("title")
			"settings": main.menus.settings("title")
			"briefing": main.menus.briefing(arg("site", "high_water"))
			"result":
				s.held = true
				main.menus.result(s)
	if arg("choose") != "" and main.orders != null:
		main.orders.choose(int(arg("choose")))
	play.speed = 8 if float(arg("skip", "0")) > 0.0 else 1
	while s.time < float(arg("skip", "0")):
		await get_tree().process_frame
	play.speed = 1
	if arg("skip") != "" and job in ["ram", "wreck"]:
		_strewn(play)
	if arg("shots") != "":
		var every := float(arg("every", "3"))
		for k in int(arg("many", "4")):
			await get_tree().create_timer(every if k > 0 else 0.5).timeout
			if arg("mouse") != "" and main.orders != null:
				var p := arg("mouse").split_floats(",")
				main._mouse = Vector2(p[0], p[1])
				main._look = 0.0
				await get_tree().process_frame
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s%d.jpg" % [arg("shots"), arg("name", "shot"), k], 0.9)
	if arg("costs") != "":
		await _costs(play)
	if arg("bench") != "":
		await _bench(float(arg("bench")))
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()


## The whole road at once, for pictures.
func _lay_road(s) -> void:
	var g = s.ground
	for z in range(int(s.goal.a.y - s.goal.length) * 2, int(s.goal.a.y) * 2):
		for x in range(int((s.goal.a.x - s.goal.half) * 2), int((s.goal.a.x + s.goal.half) * 2) + 1):
			var i: int = z * g.NX + x
			var up: float = maxf(s.goal.height - g.base[i], 0.12)
			g.add((x + 0.5) * 0.5, (z + 0.5) * 0.5, Vector3(0, 0, up * 0.25), 0.3)
	s.goal.measure()


func _bench(seconds: float) -> void:
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	await get_tree().create_timer(1.0).timeout
	var frames: Array[float] = []
	var cpu := 0.0
	var gpu := 0.0
	var script := 0.0
	var physics := 0.0
	var last := Time.get_ticks_usec()
	var until := last + int(seconds * 1e6)
	while last < until:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	frames.sort()
	var sum := 0.0
	for f in frames:
		sum += f
	var n := float(frames.size())
	print("BENCH %s: %.1f fps, frame avg %.1f p95 %.1f p99 %.1f worst %.1f ms | gpu %.1f render-cpu %.1f process %.1f physics %.1f | draws %d prims %dk" % [arg("job", "busy"), 1000.0 * n / sum, sum / n, frames[int(n * 0.95)], frames[int(n * 0.99)], frames[-1], gpu / n, cpu / n, script / n, physics / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


## What each part of the picture costs the graphics card: --costs=1
func _costs(play: Node) -> void:
	var w = play.world
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var land: Array = w.land.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	var tests := {
		"all": func(_on: bool) -> void: pass,
		"shadows": func(on: bool) -> void: w.sun.shadow_enabled = on,
		"soft shadows": func(on: bool) -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if on else RenderingServer.SHADOW_QUALITY_HARD),
		"scenery": func(on: bool) -> void: w.get_node("Scenery").visible = on,
		"land casts": func(on: bool) -> void: for n: MeshInstance3D in land: n.cast_shadow = 1 if on else 0,
		"land": func(on: bool) -> void: w.land.visible = on,
		"site land": func(on: bool) -> void: for n: MeshInstance3D in land: n.visible = on or n.material_override != w.land.mat,
		"far land": func(on: bool) -> void: for n: MeshInstance3D in land: n.visible = on or n.material_override == w.land.mat or n == w.land.flood,
		"land shading": func(on: bool) -> void: _plain(land, on),
		"water": func(on: bool) -> void: w.land.water.visible = on,
		"motel": func(on: bool) -> void: w.pieces.visible = on,
		"crew": func(on: bool) -> void: for v: Node3D in w.crew: v.visible = on,
		"fxaa": func(on: bool) -> void: get_viewport().screen_space_aa = 1 if on else 0,
		"upscaling": func(on: bool) -> void: get_viewport().scaling_3d_mode = 1 if on else 0,
	}
	play.running = false
	for name: String in tests:
		var took := [0.0, 0.0]
		for turn in 6:                     # with, without, with, without: the clock speed drifts
			tests[name].call(turn % 2 == 0)
			for k in 8:
				await get_tree().process_frame
			for k in 14:
				await get_tree().process_frame
				took[turn % 2] += RenderingServer.viewport_get_measured_render_time_gpu(view) / 42.0
		var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000
		tests[name].call(true)
		print("COST %s: %.2f ms of %.2f; without it %d draws, %dk" % [name, took[0] - took[1], took[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), prims])


## Swaps the land's shading for flat grey, keeping its shape.
var _kept := {}

func _plain(land: Array, on: bool) -> void:
	for n: MeshInstance3D in land:
		if on:
			n.material_override = _kept.get(n, n.material_override)
			continue
		_kept[n] = n.material_override
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = """shader_type spatial;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform bool beyond = false;
void vertex() { if (!beyond) { VERTEX.y = textureLod(height_map, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / vec2(160.0, 112.0), 0.0).r; } NORMAL = vec3(0.0, 1.0, 0.0); }
void fragment() { ALBEDO = vec3(0.3); ROUGHNESS = 0.9; }"""
		m.set_shader_parameter("height_map", _kept[n].get_shader_parameter("height_map"))
		m.set_shader_parameter("beyond", n.position.y != 0.0 or _kept[n].get_shader_parameter("beyond") == true)
		n.material_override = m


## How far from the walls the wreckage has come to rest.
func _strewn(play) -> void:
	var far := 0
	var most := 0.0
	var all: Array = play.world.pieces._rest
	for r: Dictionary in all:
		var b = play.site.buildings[r.b]
		var off: Vector2 = (Vector2(r.at.origin.x, r.at.origin.z) - b.at).abs() - b.wide
		var d := Vector2(maxf(off.x, 0.0), maxf(off.y, 0.0)).length()
		most = maxf(most, d)
		if d > 5.0:
			far += 1
	print("STREWN %d of %d pieces lie over 5 m from the building, the furthest %.0f m" % [far, all.size(), most])


func _whole_site(main: Node, play) -> void:
	var s = play.site
	var bot := preload("res://sim/bot.gd").new()
	bot.setup(s, arg("play"))
	play.set_speed(int(arg("speed", "4")))
	var t := s.time as float
	var next := 60.0
	while not s.over:
		await get_tree().process_frame
		bot.step(s.time - t)
		t = s.time
		if t > next:
			next += 60.0
			print("PLAY %4.0f %s %3.0f%% river %.2f standing %d rubble %.0f %s" % [t, s.goal.id, s.goal.share() * 100.0, s.river, s.buildings[0].standing, s.ground.total().y, s.machines.map(func(m) -> String: return m.doing)])
	print("PLAY %s at %.0f, %s %.0f%%" % ["HELD" if s.held else "LOST", s.time, s.goal.id, s.goal.share() * 100.0])
	for k in 60:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(arg("shots", "user://") + "/end.jpg", 0.92)
	Audio.quit_game()
