extends RefCounted
## The real game, played with real clicks: choose a machine on the ground, hover to see what a
## click would do, click to order it, use the buttons, pause, and finish a site.


func run(t) -> void:
	var main: Node = load("res://game/main.tscn").instantiate()
	t.add_child(main)
	while main.busy or main.menus.open != "title":
		await t.get_tree().process_frame
	t.check(main.hud == null and main.bot != null, "the title shows a site working by itself")
	await main.start_site(true)
	await t.get_tree().process_frame
	var s = main.play.site
	main.play.running = false                       # nothing moves while we click
	t.check(main.menus.open == "", "starting a site closes the menu")

	for i in s.machines.size():
		main.orders.choose(-1)
		var v: Node3D = main.play.world.crew[i]
		var at := _screen(main, v.global_transform * (v.box() as AABB).get_center())
		main.orders.look(at)
		t.check(main.orders.offer.get("machine", -1) == i, "hovering over the %s offers it" % s.machines[i].title)
		_click(main, at)
		t.check(main.orders.chosen == i, "clicking the %s chooses it" % s.machines[i].title)

	main.orders.choose(s.digger().index)
	var pit := _ground(main, Vector2(s.spec.pit.at[0], s.spec.pit.at[1]))
	main.orders.look(pit)
	t.check(str(main.orders.offer.get("text", "")).begins_with("Dig"), "hovering over the heap says a click will dig it")
	_click(main, pit)
	t.check(s.digger().job.get("do", "") == "dig", "and it does")

	var truck = s.trucks()[0]
	main.orders.choose(truck.index)
	_click(main, _ground(main, Vector2(80, 38)))
	t.check(truck.job.get("do", "") == "haul" and str(truck.job.get("to", "")) == "levee", "a truck clicked onto the gap hauls to the levee")
	main.hud._order_buttons["stop"].pressed.emit()
	t.check(truck.job.is_empty(), "the Stop button stops it")
	main.hud._order_buttons["levee"].pressed.emit()
	t.check(truck.job.get("do", "") == "haul", "and the button beside it sends it back to work")

	var dozer = s.dozer()
	main.orders.choose(dozer.index)
	main.hud._order_buttons["push"].pressed.emit()
	_click(main, _ground(main, Vector2(70, 62)))
	t.check(dozer.job.is_empty(), "a push waits for its second click")
	_click(main, _ground(main, Vector2(80, 62)))
	t.check(dozer.job.get("do", "") == "push", "and then pushes")
	main.hud._order_buttons["wreck"].pressed.emit()
	var wall: Vector3 = s.buildings[0].where[_wall(s.buildings[0])]
	_click(main, _screen(main, wall))
	t.check(dozer.job.get("do", "") == "wreck" and s.digger().job.get("do", "") != "wreck", "the bulldozer can be sent to knock the motel down")

	main.pause()
	t.check(main.menus.open == "pause" and not main.play.running, "the menu stops the clock")
	main.resume()
	t.check(main.menus.open == "" and main.play.running, "and going back starts it")

	s.held = true
	s.over = true
	main._happened("held", -1, Vector3.ZERO)
	t.check(main.menus.open == "result", "the end of a site says how it went")
	await _soft_ground(t, main)
	main.queue_free()
	await t.get_tree().process_frame
	await t.get_tree().process_frame


## The second site: the crusher's orders, and choosing where a truck loads.
func _soft_ground(t, main: Node) -> void:
	main.menus.title()
	main.menus.briefing("soft_ground")
	t.check(main.menus.open == "briefing", "a site says what the job is before it starts")
	await main.start_site(false, "soft_ground")
	await t.get_tree().process_frame
	main.play.running = false
	var s = main.play.site
	t.check(s.goal.id == "road" and main.hud._cards.size() == 6, "Soft Ground is a road to build, with a crew of six")
	var crusher = s.crusher()
	main.orders.choose(crusher.index)
	main.hud._order_buttons["crush"].pressed.emit()
	t.check(crusher.job.get("do", "") == "crush", "the Crush button starts the crusher")
	var truck = s.trucks()[0]
	main.orders.choose(truck.index)
	main.hud.refresh()
	t.check(main.hud._order_buttons["source"].text.ends_with("excavator"), "a truck loads at the excavator to begin with")
	main.hud._order_buttons["source"].pressed.emit()
	main.hud.refresh()
	t.check(truck.source == "crusher" and main.hud._order_buttons["source"].text.ends_with("crusher"), "its button sends it to the crusher")
	var v: Node3D = main.play.world.crew[s.digger().index]
	var at := _screen(main, v.global_transform * (v.box() as AABB).get_center())
	main.orders.look(at)
	t.check(main.orders.offer.get("text", "") == "Load at the excavator", "with a truck chosen, the excavator is a place to load")
	_click(main, at)
	t.check(truck.source == "digger" and main.orders.chosen == truck.index, "and a click on it does that")
	_click(main, _ground(main, s.goal.place(12.0)))
	t.check(str(truck.job.get("to", "")) == "road", "a truck clicked onto the bog where the road goes hauls to the road")
	main.orders.choose(s.dozer().index)
	main.hud._order_buttons["road"].pressed.emit()
	t.check(s.dozer().job.get("do", "") == "road", "and the bulldozer builds it")
	t.check(not main.hud._rush.visible, "there's no sending the convoy yet")


## A piece of wall on the side the camera sees.
func _wall(b) -> int:
	var best := 0
	for i in b.pieces.size():
		if b.pieces[i].k == "wall" and b.where[i].z > b.where[best].z:
			best = i
	return best


func _screen(main: Node, at: Vector3) -> Vector2:
	return main.play.world.rig.unproject_position(at)


func _ground(main: Node, p: Vector2) -> Vector2:
	return _screen(main, Vector3(p.x, main.play.site.ground.height(p.x, p.y), p.y))


func _click(main: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		main._unhandled_input(e)
