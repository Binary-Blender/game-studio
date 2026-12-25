extends Node
## Demo arguments: jump to a state, take pictures, or measure the frame rate, without
## touching the player's records or settings.
##   --demo-course=<id> --demo-hole=<1..9>   start there, no fly-over
##   --demo-level=<easy|normal|hard|nightmare>   at this level of difficulty
##   --demo-shots=<folder>                   take a set of pictures into it, then quit
##   --demo-screens=<folder>                 a picture of every menu, then quit
##   --demo-bot                              the bot plays, through the real swing
##   --bench=<seconds>                       with --demo-course: the bot plays; print frame times

const Bot := preload("res://sim/bot.gd")
const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Play := preload("res://game/play.gd")

var args := {}
var main: Node
var _thought := false            # the bot worked out a shot this frame: no player waits for that


func wanted(list: PackedStringArray) -> bool:
	for a in list:
		var parts := a.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else "1"
	return args.has("demo-course") or args.has("demo-shots") or args.has("demo-screens") or args.has("bench")


func run(main_: Node) -> void:
	main = main_
	Records.path = "user://demo/records.json"
	Records.reset()
	Settings.level = Levels.find(args.get("demo-level", "easy"))
	if args.has("picture"):
		Settings.path = "user://demo/settings.cfg"
		Settings.picture = int(args.picture)
		if args.has("screen"):
			Settings.fullscreen = args.screen == "full"
		Settings.apply()
	if args.has("demo-shots"):
		await _pictures(args["demo-shots"])
		return
	if args.has("demo-screens"):
		await _screens(args["demo-screens"])
		return
	var id: String = args.get("demo-course", "cloudpine")
	await main.start_course(id, int(args.get("demo-hole", "1")) - 1)
	main.play.rig.skip_intro()
	if args.has("bench"):
		_bench(float(args.bench))
	if args.has("demo-bot") or args.has("bench"):
		_bot_plays()


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


## Swings the way a player does: aims, clicks for power, clicks for accuracy.
func swing(bot: Bot) -> void:
	var play: Play = main.play
	var shot := bot.choose(play.round_)
	_thought = true
	var ball := play.round_.ball.pos
	var d := _reach(play, shot)
	var at := ball + (shot.dir as Vector3) * d
	play.aim_at(play.view.course.on_ground(at.x, at.z))
	play.take_club(shot.club)
	await _wait(0.5)
	play.press()
	while play.phase == Play.POWER and play.meter < shot.power:
		await get_tree().process_frame
	play.set_power(shot.power)
	while play.phase == Play.ACCURACY and play.needle < 0.0:
		await get_tree().process_frame
	if play.phase == Play.ACCURACY:
		play.press()


func _reach(play: Play, shot: Dictionary) -> float:
	return play.Swing.reach(play.view.course, shot.club, play.lie) * float(shot.power)


func _bot_plays() -> void:
	var bot := Bot.new()
	bot.rng.seed = 7
	var play: Play = main.play
	while is_inside_tree():
		await get_tree().process_frame
		if play.phase == Play.AIM:
			await _wait(0.4)
			if play.phase == Play.AIM:
				await swing(bot)
		elif play.phase == Play.OVER and main.menus.is_open():
			await _wait(1.0)
			if main.round_.is_last_hole():
				await main.start_course(main.course.course_id, main.round_.from)
			else:
				await main._next_hole()


func _bench(seconds: float) -> void:
	await _wait(3.0)
	if args.has("shots"):
		_film(args.shots, seconds)
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var gpu := 0.0
	var times := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	var end := last + int(seconds * 1e6)
	while last < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if not _thought:
			times.append((now - last) / 1000.0)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		_thought = false
		last = now
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	var over := 0
	for t in times:
		over += 1 if t > 20.0 else 0
	print("BENCH %s %d picture %d %s: %d frames, average %.2f ms (%.1f fps), 95%% under %.2f ms, worst %.1f ms, over 20 ms: %d (%.1f%%)" % [
		main.course.id, main.round_.hole + 1, Settings.picture, get_window().size, times.size(), total / times.size(), 1000.0 * times.size() / total,
		times[int(times.size() * 0.95)], times[times.size() - 1], over, 100.0 * over / times.size()])
	print("BENCH graphics chip %.1f ms a frame" % (gpu / times.size()))
	print("BENCH draw calls %d, primitives %d, video memory %.0f MB" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	Audio.quit_game()


## A picture every few seconds while the bot plays. (Saving one costs a slow frame, so
## don't quote the frame times of a run that did this.)
func _film(folder: String, seconds: float) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	for i in int(seconds / 1.5):
		await _wait(1.4)
		await _snap(folder, "%s_play_%02d" % [main.course.id, i])


# --- pictures -----------------------------------------------------------------------------------------------

func _snap(folder: String, name_: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png"))
	print("shot %s, %d fps" % [name_, Engine.get_frames_per_second()])


func _pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var ids: Array = [args["demo-course"]] if args.has("demo-course") else Course.names()
	var play: Play = main.play
	var quick := args.has("demo-quick")          # only the fly-over and the tee
	for id: String in ids:
		for hole in Course.HOLES:
			if args.has("demo-hole") and not str(hole + 1) in args["demo-hole"].split(","):
				continue
			await main.start_course(id, hole)
			await _wait(1.0)
			await _snap(folder, "%s_%d_fly" % [id, hole + 1])
			play.rig.skip_intro()
			await _wait(1.6)
			await _snap(folder, "%s_%d_tee" % [id, hole + 1])
			if quick:
				await _tour(folder, "%s_%d" % [id, hole + 1])
				continue
			play.toggle_overview()
			await _wait(1.6)
			await _snap(folder, "%s_%d_over" % [id, hole + 1])
			play.toggle_overview()
			# From the sand, from the wild grass beside the green, and from a long putt.
			var cup: Vector3 = main.round_.ball.cup
			var spots := {"rough": Vector2(cup.x - 26.0, cup.z - 20.0), "putt": Vector2(cup.x - 9.0, cup.z - 6.0)}
			for s: Array in main.course.holes[main.round_.spot].get("sand", []).slice(0, 1):
				spots["sand"] = Vector2(s[0], s[1])
			for spot: String in spots:
				main.round_.ball.place(main.course.on_ground(spots[spot].x, spots[spot].y))
				play.begin_aim()
				play.aim_at(cup)
				await _wait(1.8)
				await _snap(folder, "%s_%d_%s" % [id, hole + 1, spot])
	Audio.quit_game()


## Three views from low beside the hole, looking along it: what the land looks like.
func _tour(folder: String, name_: String) -> void:
	var course: Course = main.course
	var way := course.route(main.round_.spot)
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 9000.0
	add_child(cam)
	main.hud.hide()
	main.play.marks.hide()
	main.play.view.show_ring(main.round_.spot, false)
	cam.make_current()
	for i in 3:
		var at: Vector3 = way[0].lerp(way[way.size() - 1], [0.12, 0.55, 1.12][i])
		var to: Vector3 = way[way.size() - 1] if i < 2 else way[0]
		var aside: Vector3 = (to - at).cross(Vector3.UP).normalized() * [26.0, -44.0, 20.0][i]
		at += aside
		at.y = maxf(maxf(course.surface(at.x, at.z), course.height(at.x, at.z)) + 9.0, maxf(to.y, way[0].y) * 0.6 + 14.0)
		cam.look_at_from_position(at, to + Vector3.UP * 4.0)
		await _wait(0.5)
		await _snap(folder, "%s_v%d" % [name_, i])
	cam.queue_free()
	main.hud.show()
	main.play.marks.show()
	main.play.rig.camera.make_current()


func _screens(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.path = "user://demo/settings.cfg"
	Records.round_done("cloudpine", [2, 3, 4, 3, 4, 4, 3, 3, 5])
	Records.round_done("coral", [3, 5, 6, 3, 4, 5, 3, 4, 6])
	Records.round_done("ember", [3, 5, 6, 3, 4, 5, 3, 4, 6], Levels.HARD)
	if args.has("large-text"):
		Settings.text_scale = 1.25
	await main.show_title()
	await _wait(1.0)
	await _snap(folder, "title")
	main.menus.show_help(main.menus.show_title)
	await _wait(0.3)
	await _snap(folder, "help")
	main.menus.show_settings(main.menus.show_title)
	await _wait(0.3)
	await _snap(folder, "settings")
	await main.start_course("coral")
	main.play.rig.skip_intro()
	await _wait(1.6)
	main.pause()
	await _wait(0.3)
	await _snap(folder, "pause")
	main._resume()
	main.play.press()
	await _wait(0.5)
	await _snap(folder, "power")
	main.play.set_power(0.7)
	await _wait(0.4)
	await _snap(folder, "accuracy")
	var cup: Vector3 = main.round_.ball.cup
	main.round_.ball.place(main.course.on_ground(cup.x + 9.0, cup.z + 4.0))
	main.play.begin_aim()
	main.play.aim_at(cup)
	await _wait(1.8)
	await _snap(folder, "putt")
	main.round_.card = [2, 4, 5, 3]
	main.round_.hole = 3
	main.menus.show_card(main.round_, true, false)
	main.hud.visible = false
	await _wait(0.3)
	await _snap(folder, "card")
	main.round_.card = [2, 4, 5, 3, 3, 5, 3, 4, 6]
	main.round_.hole = 8
	main.round_.hole_over = true
	main.menus.show_card(main.round_, false, true)
	await _wait(0.3)
	await _snap(folder, "card_end")
	Audio.quit_game()
