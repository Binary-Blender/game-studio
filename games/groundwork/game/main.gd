extends Node
## The whole game: the title over a site working by itself, then a site of your own, then how it
## went. Mouse and keys come in here.

const Bot := preload("res://sim/bot.gd")
const Defs := preload("res://sim/defs.gd")
const Demo := preload("res://game/demo.gd")
const Hud := preload("res://game/hud.gd")
const Menus := preload("res://game/menus.gd")
const Orders := preload("res://game/orders.gd")
const Play := preload("res://game/play.gd")

const SITES := "res://data/sites/%s.json"
const SAY := {
	"dug_out": "That's all the dirt there. The excavator needs work", "wrecked": "It's down. Now dig the rubble out",
	"push_done": "Nothing left to push there", "breach": "It's coming through!", "convoy": "Here they come. Everybody off the road!",
}

var play: Play
var orders: Orders
var hud: Hud
var menus := Menus.new()
var busy := false                # building a site
var bot: Bot                     # plays the site behind the title

var _press := Vector2.INF
var _dragged := false
var _mouse := Vector2.ZERO
var _look := 0.0


func _ready() -> void:
	add_child(menus)
	menus.start.connect(start_site)
	menus.leave.connect(show_title)
	menus.resume.connect(resume)
	menus.loading()
	if Demo.wanted():
		var demo := Demo.new()
		add_child(demo)
		menus.close()
		demo.start(self)
		return
	show_title()


func _build(timed: bool, which: String) -> void:
	busy = true
	menus.loading()
	# Two frames, so the words are on the screen before the work starts.
	await get_tree().process_frame
	await get_tree().process_frame
	for old: Node in [hud, orders, play]:
		if old != null:
			old.queue_free()
	hud = null
	orders = null
	bot = null
	play = Play.new()
	add_child(play)
	play.setup(JSON.parse_string(FileAccess.get_file_as_string(SITES % which)), timed)
	play.world.rig.calm = Settings.calm
	busy = false


func show_title() -> void:
	if busy:
		return
	await _build(false, "high_water")
	bot = Bot.new()
	bot.setup(play.site, "canny")
	var rig = play.world.rig
	rig.focus = Vector2(104, 60)
	rig.away = 60.0
	rig.turned = 0.5
	rig.tilt = 0.3
	rig.jump()
	Audio.ambience("river")
	Audio.play_music("title")
	menus.title()


func start_site(timed: bool, which := "high_water") -> void:
	if busy:
		return
	await _build(timed, which)
	orders = Orders.new()
	add_child(orders)
	orders.setup(play)
	hud = Hud.new()
	add_child(hud)
	hud.setup(play, orders)
	hud.menu.connect(pause)
	play.world.happened.connect(_happened)
	var rig = play.world.rig
	rig.focus = Vector2(66, 66) if play.site.levee != null else Vector2(80, 70)
	rig.away = 74.0
	rig.turned = 0.0
	rig.tilt = 0.72
	rig.jump()
	Audio.ambience("river" if play.site.levee != null else "bog")
	Audio.play_music("site")
	menus.playing(timed, which)


func pause() -> void:
	if play != null and hud != null and menus.open == "":
		play.running = false
		play.world.quiet(true)
		menus.pause()


func resume() -> void:
	menus.close()
	play.running = true
	play.world.quiet(false)


func _happened(what: String, _who: int, _at: Vector3) -> void:
	if hud == null:
		return
	if what == "built":
		hud.say("The levee is up!" if play.site.levee != null else "The road is ready!")
	if SAY.has(what):
		hud.say(SAY[what], hud.Ui.BAD if what == "breach" else hud.Ui.PAPER)
	match what:
		"built", "held": Audio.play("held")
		"convoy":                                      # stand back and watch them over
			var rig = play.world.rig
			orders.choose(-1)
			rig.follow = null
			rig.focus = Vector2(58, 62)
			rig.away = 46.0
			rig.turned = 0.75
			rig.tilt = 0.3
		"breach":
			Audio.play("breach")
			play.set_speed(1)
			orders.choose(-1)
			play.world.rig.follow = null
			play.world.rig.focus = play.site.breach + Vector2(0, 8)
			play.world.rig.away = 50.0
	if what in ["lost", "held"]:
		play.set_speed(1)
		menus.result(play.site)


func _process(dt: float) -> void:
	if busy or play == null:
		return
	if bot != null and play.running:
		bot.step(dt)
		play.world.rig.turn(Vector2(dt * 0.012, 0))
	if hud == null:
		return
	_look -= dt
	if _look <= 0.0 and menus.open == "" and _press == Vector2.INF:
		_look = 0.06
		var over := get_viewport().gui_get_hovered_control() != null
		if over:
			orders.offer = {}
			play.world.pieces.highlight(-1)
		else:
			orders.look(_mouse)
		hud.point(_mouse, orders.offer)
	orders.mark()


# --- mouse and keys --------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event)
		return
	if hud == null or busy or menus.open != "":
		return
	var rig = play.world.rig
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press = event.position
				_dragged = false
			else:
				if _press != Vector2.INF and not _dragged:
					if orders.click(event.position):
						Audio.play("click")
					_look = 0.0
				_press = Vector2.INF
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_press = event.position
				_dragged = false
			else:
				if _press != Vector2.INF and not _dragged:
					if orders.armed != "" or orders._from != Vector2.INF:
						orders.disarm()
					else:
						orders.choose(-1)
				_press = Vector2.INF
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			rig.zoom(0.88)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rig.zoom(1.14)
	elif event is InputEventMouseMotion and _press != Vector2.INF or event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		if not _dragged and _press != Vector2.INF and event.position.distance_to(_press) < 9.0:
			return
		_dragged = true
		hud.point(_mouse, {})
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			rig.turn(Vector2(-event.relative.x, event.relative.y) * 0.0055)
		else:
			var k: float = rig.away * 0.00092 * 900.0 / get_viewport().get_visible_rect().size.y
			rig.move(Vector2(-event.relative.x, -event.relative.y / maxf(sin(rig.tilt), 0.35)) * k)


func _key(event: InputEventKey) -> void:
	if event.is_action("toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action("back"):
		match menus.open:
			"": pause()
			"pause": resume()
			"how", "settings", "briefing": menus.go_back()
			"result": show_title()
	elif hud != null and menus.open == "":
		if event.is_action("pause"):
			hud.set_speed(0)
		for i in play.site.machines.size():
			if InputMap.has_action("machine_%d" % (i + 1)) and event.is_action("machine_%d" % (i + 1)):
				hud._card(i)
