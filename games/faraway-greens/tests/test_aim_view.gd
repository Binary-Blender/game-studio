extends RefCounted
## You aim by pointing at the ground, so the ground worth aiming at has to be in sight:
## on every hole, from the tee and each stretch of fairway, a hill hides a third at most
## (a quarter from the tee, where a ledge can hide the ground at its own foot).

const Course := preload("res://sim/course.gd")
const Play := preload("res://game/play.gd")


func run(t) -> void:
	var records: Node = t.get_tree().root.get_node("Records")
	var real: String = records.path
	records.path = "user://tests/aim_view.json"
	records.reset()
	var main: Node = load("res://game/main.tscn").instantiate()
	t.add_child(main)
	await _ready_for(t, func() -> bool: return not main._busy and main.menus.is_open())
	var only := OS.get_environment("LAND")
	for land: String in Course.land_names():
		if only != "" and land != only:
			continue
		var course: Course = Course.load_course(land)
		var id := course.course_id
		for hole: int in range(course.first, course.first + 3):
			await main.start_course(id, hole)
			t.check(await _ready_for(t, func() -> bool: return main.playing and not main._busy), "%s %d opens" % [id, hole + 1])
			var play: Play = main.play
			play.rig.skip_intro()
			var from: PackedVector3Array = main.course.route(main.round_.spot)
			for i in from.size() - 1:
				if from[i].distance_to(main.round_.ball.cup) < 40.0:
					continue
				main.round_.ball.place(from[i])
				play.begin_aim()
				var ball: Vector3 = main.round_.ball.pos
				var spots := play.spots_to_see(ball, play._look_target())
				var low := play.rig.hidden_from(play.rig._aim_pos_at(ball, 0.36, 11.0), spots)
				var now := play.rig.hidden_from(play.rig._aim_pos(ball), spots)
				print("NOTE %s %d from %d: %d spots, hidden %d at the usual height, %d now (tilt %.2f, %.0f m back)" % [id, hole + 1, i, spots.size(), low, now, play.rig.pitch, play.rig.away])
				if i == 0:
					t.check(now * 4 <= spots.size(), "%s %d: most of it from the tee" % [id, hole + 1])
				t.check(now * 3 <= spots.size(), "%s %d from %d: what you'd aim at is in sight (%d of %d hidden)" % [id, hole + 1, i, now, spots.size()])
	main.queue_free()
	await t.get_tree().process_frame
	records.path = real
	records.load_records()


func _ready_for(t, what: Callable) -> bool:
	var end := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false
