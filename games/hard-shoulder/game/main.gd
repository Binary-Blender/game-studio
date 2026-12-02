extends Node
## Screens and flow: title (with a live convoy fight behind it), garage, haul, results.
## Mouse only.

const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Garage := preload("res://game/garage.gd")
const Haul := preload("res://sim/haul.gd")
const Hud := preload("res://game/hud.gd")
const Look := preload("res://game/look.gd")
const Sfx := preload("res://game/sfx.gd")
const Sim := preload("res://sim/sim.gd")
const Ui := preload("res://game/ui.gd")
const WorldView := preload("res://game/world_view.gd")

var career: Career
var world: WorldView
var hud: Hud
var garage: Garage
var sfx: Sfx
var ui: CanvasLayer
var title: Control
var cont_btn: Button
var mode := ""
var snapshot := {}
var holding := false
var settled := false


func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	world = WorldView.new()
	add_child(world)
	world.sim_events.connect(_on_events)
	garage = Garage.new()
	add_child(garage)
	garage.roll_out.connect(start_haul)
	garage.to_title.connect(show_title)
	ui = CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	hud.pause_toggled.connect(func(p: bool) -> void: world.paused = p)
	hud.abandon.connect(_abandon)
	hud.result_chosen.connect(_on_result)
	_build_title()
	show_title()


# ---------------------------------------------------------------- title

func _build_title() -> void:
	title = Control.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.theme = Ui.theme()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Look.grad([Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.0)])
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(1, 0)
	shade.texture = g
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 900
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(shade)
	var v := VBoxContainer.new()
	Ui.place(v, Control.PRESET_CENTER_LEFT, 80, 0)
	v.add_theme_constant_override("separation", 10)
	title.add_child(v)
	var logo := Ui.label("HARD SHOULDER", 96, Ui.AMBER, true)
	logo.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.0, 0.9))
	logo.add_theme_constant_override("outline_size", 12)
	v.add_child(logo)
	v.add_child(Ui.label("Build the car. Ride shotgun for the convoy. Bring the rigs home.", 26, Ui.TEXT))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	v.add_child(gap)
	cont_btn = Ui.button("CONTINUE", 30, 340)
	cont_btn.add_theme_font_override("font", Look.font("oswald-600"))
	cont_btn.pressed.connect(func() -> void:
		var c := Career.load_saved()
		if c == null:
			c = Career.fresh(randi() % 100000)
		career = c
		show_garage())
	v.add_child(cont_btn)
	var nb := Ui.button("NEW CAREER", 30, 340)
	nb.add_theme_font_override("font", Look.font("oswald-600"))
	nb.pressed.connect(func() -> void:
		career = Career.fresh(randi() % 100000)
		career.save()
		show_garage())
	v.add_child(nb)
	var qb := Ui.button("QUIT", 22, 340)
	qb.pressed.connect(func() -> void: get_tree().quit())
	v.add_child(qb)
	var how := Ui.label("Mouse only.  Left-click the road to take a position beside the convoy; hold to keep steering.\nClick a raider to ride its tail.  The guns aim and fire on their own: your job is to\nturn the side with armor and ammo toward the threat and keep the battered side away.", 19, Ui.DIM)
	v.add_child(how)


func show_title() -> void:
	mode = "title"
	garage.close()
	hud.visible = false
	title.visible = true
	cont_btn.visible = Career.has_save()
	world.visible = true
	world.cam.current = true
	_start_attract()
	sfx.engine(false, 0.0)


func _start_attract() -> void:
	var c := Career.fresh(7)
	c.chassis = "marauder"
	c.paint = Color(0.62, 0.16, 0.12)
	c.mounts = [
		{"weapon": "mg", "side": Defs.FRONT, "ammo": Defs.WEAPONS["mg"]["ammo"], "broken": false},
		{"weapon": "cannon", "side": Defs.FRONT, "ammo": Defs.WEAPONS["cannon"]["ammo"], "broken": false},
		{"weapon": "mg", "side": Defs.RIGHT, "ammo": Defs.WEAPONS["mg"]["ammo"], "broken": false},
		{"weapon": "flamer", "side": Defs.LEFT, "ammo": Defs.WEAPONS["flamer"]["ammo"], "broken": false},
		{"weapon": "mines", "side": Defs.BACK, "ammo": Defs.WEAPONS["mines"]["ammo"], "broken": false},
	]
	c.armor_max = [30, 26, 20, 26]
	c.armor_now = c.armor_max.duplicate()
	var h := Haul.make(4, randi() % 1000)
	for w in h.waves:
		w["at"] = float(w["at"]) * 0.35
	var s := Sim.new(h, c.build_vehicle(), randi())
	world.start(s, true)


# ---------------------------------------------------------------- garage and hauls

func show_garage() -> void:
	mode = "garage"
	world.clear()
	world.visible = false
	hud.visible = false
	title.visible = false
	sfx.engine(false, 0.0)
	garage.open(career, sfx)


func start_haul() -> void:
	snapshot = career.to_dict()
	settled = false
	garage.close()
	title.visible = false
	world.visible = true
	world.cam.current = true
	var s := Sim.new(career.haul(), career.build_vehicle(), randi())
	world.start(s, false)
	hud.visible = true
	hud.begin(s, world, sfx)
	mode = "haul"
	sfx.play("horn", -8.0)


func _abandon() -> void:
	var failed := career.failed + 1
	career = Career.from_dict(snapshot)
	career.failed = failed
	career.save()
	show_garage()


func _on_result(action: String) -> void:
	if action == "retry":
		start_haul()
	else:
		show_garage()


# ---------------------------------------------------------------- events: sound, HUD, endings

func _on_events(ev: Array) -> void:
	if mode == "title":
		if world.sim.finished or (world.sim.player.dead and world.sim.time - world.sim.player.died_at > 3.0):
			_start_attract()
		return
	if mode != "haul":
		return
	hud.handle(ev)
	var f := Vector2(world.focus.x, world.focus.z)
	for e in ev:
		var vol := 0.0
		if e.has("pos"):
			vol = -clampf((f.distance_to(e["pos"]) - 10.0) * 0.25, 0.0, 30.0)
		match e["t"]:
			"shot":
				match e["kind"]:
					"bullet":
						sfx.play("mg", vol - 9.0)
					"shell":
						sfx.play("cannon", vol - 4.0)
					"rocket":
						sfx.play("rocket", vol - 4.0)
					"flame":
						sfx.play("flame", vol - 12.0)
			"hit":
				if e["id"] == world.sim.player.id:
					sfx.play("crunch" if float(e["pierced"]) > 0.0 else "ping", -6.0)
				elif e["kind"] != "flame":
					sfx.play("ping", vol - 14.0)
			"boom":
				sfx.play("boom", vol - 2.0, 1.3 if float(e["radius"]) < 3.0 else 0.9)
			"crash":
				sfx.play("thud", vol - 3.0)
			"armor_gone":
				if e["id"] == world.sim.player.id:
					sfx.play("clang", -3.0)
			"bounty":
				sfx.play("coin", -8.0)
			"wave":
				sfx.play("horn", -6.0)
			"telegraph":
				sfx.play("warn", -8.0)
			"lock":
				sfx.play("warn", -3.0, 0.7)
			"crate_gone":
				if e["taken"]:
					sfx.play("buy", -4.0)
			"mine_drop":
				sfx.play("clunk", -8.0)
			"end":
				_end_haul()


func _end_haul() -> void:
	if settled:
		return
	settled = true
	var s := world.sim
	var res: Dictionary
	if s.result == "delivered":
		res = career.settle(s)
	else:
		var failed := career.failed + 1
		career = Career.from_dict(snapshot)
		career.failed = failed
		res = {"pay": 0, "bounty": 0, "arrived": s.trucks_alive(), "trucks": s.haul.trucks}
	career.save()
	hud.show_result(res, career)
	sfx.engine(false, 0.0)


# ---------------------------------------------------------------- mouse

func _unhandled_input(e: InputEvent) -> void:
	if mode != "haul" or world.sim == null or world.paused or world.sim.finished:
		return
	if e is InputEventMouseMotion:
		world.hover_id = world.raider_at(e.position)
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var id := world.raider_at(mb.position)
				if id >= 0:
					world.sim.tail(id)
					sfx.play("click", -6.0)
					holding = false
				else:
					world.sim.set_station(world.ground_point(mb.position))
					holding = true
			else:
				holding = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			world.zoom = clampf(world.zoom - 3.0, 30.0, 80.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			world.zoom = clampf(world.zoom + 3.0, 30.0, 80.0)


func _process(_dt: float) -> void:
	if mode == "haul" and world.sim != null and not world.sim.finished:
		if holding and not world.paused:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				holding = false
			else:
				world.sim.set_station(world.ground_point(get_viewport().get_mouse_position()))
		var p := world.sim.player
		sfx.engine(not p.dead and not world.paused, p.vel.length())
	if mode == "haul" and world.sim != null:
		hud.visible = true
