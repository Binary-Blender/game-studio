extends Node3D
## Between hauls: the car on a turntable in a lamp-lit workshop, and the panels to
## change it. Everything is a click.

const CarDiagram := preload("res://game/car_diagram.gd")
const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Fx := preload("res://game/fx.gd")
const Look := preload("res://game/look.gd")
const Sfx := preload("res://game/sfx.gd")
const Ui := preload("res://game/ui.gd")
const Vehicle := preload("res://sim/vehicle.gd")
const VehicleView := preload("res://game/vehicle_view.gd")

signal roll_out
signal to_title

const PAINTS: Array[Color] = [
	Color(0.16, 0.5, 0.55), Color(0.62, 0.16, 0.12), Color(0.85, 0.6, 0.15), Color(0.2, 0.32, 0.6),
	Color(0.28, 0.42, 0.2), Color(0.85, 0.83, 0.78), Color(0.12, 0.12, 0.13), Color(0.55, 0.3, 0.6),
]

var career: Career
var sfx: Sfx
var cam: Camera3D
var turntable: Node3D
var car_view: VehicleView
var car_v: Vehicle
var fx: Fx
var ui: CanvasLayer
var root: Control
var money_l: Label
var status_l: Label
var chassis_box: VBoxContainer
var loadout_box: VBoxContainer
var stats_box: VBoxContainer
var haul_box: VBoxContainer
var diag: CarDiagram
var picker: Control
var _status_t := 0.0
var _spin := 0.6


func _ready() -> void:
	_build_room()
	fx = Fx.new()
	add_child(fx)
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Ui.theme()
	ui.add_child(root)
	_build_ui()
	close()


# ---------------------------------------------------------------- the room

func _build_room() -> void:
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.position = Vector3(6.2, 4.4, 7.4)
	add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(-1.2, 0.6, 0.4), Vector3.UP)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.025, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.36, 0.3)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.25, 0.2, 0.15)
	env.fog_density = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	cam.environment = env
	var floor_m := (Look.mat("Concrete") as StandardMaterial3D).duplicate() as StandardMaterial3D
	floor_m.albedo_color = Color(0.5, 0.48, 0.45)
	floor_m.normal_enabled = true
	floor_m.normal_texture = Look.noise_tex(201, 0.05, 256, true)
	floor_m.normal_scale = 0.3
	floor_m.roughness = 0.75
	_slab(Vector3(30, 0.2, 30), Vector3(0, -0.1, 0), floor_m)
	var wall := (Look.mat("Concrete") as StandardMaterial3D).duplicate() as StandardMaterial3D
	wall.albedo_color = Color(0.45, 0.42, 0.38)
	_slab(Vector3(30, 8, 0.4), Vector3(0, 4, -7), wall)
	_slab(Vector3(0.4, 8, 30), Vector3(-9, 4, 0), wall)
	# Roll-up door with ribs.
	_slab(Vector3(7, 4.6, 0.15), Vector3(-2.5, 2.3, -6.75), Look.mat("Metal"))
	for i in 14:
		_slab(Vector3(7, 0.06, 0.08), Vector3(-2.5, 0.2 + i * 0.32, -6.65), Look.mat("Trim"))
	_slab(Vector3(7.6, 0.4, 0.4), Vector3(-2.5, 4.8, -6.6), Look.mat("Sign"))
	# Workbench and clutter.
	_slab(Vector3(3.6, 0.12, 1.0), Vector3(4.2, 1.0, -6.2), Look.mat("Wood"))
	_slab(Vector3(3.4, 0.9, 0.9), Vector3(4.2, 0.45, -6.2), Look.mat("Trim"))
	_slab(Vector3(3.6, 1.8, 0.05), Vector3(4.2, 2.2, -6.75), Look.mat("Plate"))
	for i in 6:
		_slab(Vector3(0.08, 0.5, 0.08), Vector3(2.8 + i * 0.5, 2.3, -6.68), Look.mat("Chrome"))
	for p in [["tyres", Vector3(-7.6, 0, -5.4)], ["tyres", Vector3(-7.0, 0, -4.6)], ["barrel", Vector3(-7.8, 0, -3.2)],
			["barrel", Vector3(-7.2, 0, -2.7)], ["barrel", Vector3(7.2, 0, -5.6)]]:
		var m := Look.model(p[0])
		add_child(m)
		m.position = p[1]
		m.rotation.y = randf() * TAU
	# A spare gun on the bench.
	var g := Look.model("gun_cannon")
	add_child(g)
	g.position = Vector3(4.0, 1.06, -6.1)
	g.rotation.y = 0.4
	# Hanging lamps: warm pools of light.
	for lp in [Vector3(0, 5.2, 0), Vector3(-4.5, 5.2, -3.5), Vector3(4.5, 5.2, -3.5)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 3.2 if lp.x == 0.0 else 1.6
		l.omni_range = 11.0
		l.shadow_enabled = false
		l.position = lp
		add_child(l)
		var shade := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 0.5
		cm.height = 0.35
		shade.mesh = cm
		shade.material_override = Look.mat("Trim")
		shade.position = lp + Vector3(0, 0.25, 0)
		add_child(shade)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		bulb.mesh = sm
		bulb.material_override = Look.glow_mat(Color(1.0, 0.85, 0.6), 8.0)
		bulb.position = lp + Vector3(0, 0.05, 0)
		add_child(bulb)
		var cord := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.015
		cy.bottom_radius = 0.015
		cy.height = 3.0
		cord.mesh = cy
		cord.material_override = Look.mat("Trim")
		cord.position = lp + Vector3(0, 1.9, 0)
		add_child(cord)
	var key := SpotLight3D.new()
	key.light_color = Color(0.75, 0.85, 1.0)
	key.light_energy = 2.5
	key.spot_range = 20.0
	key.spot_angle = 30.0
	key.shadow_enabled = true
	key.position = Vector3(5, 7, 6)
	add_child(key)
	key.look_at(Vector3(0, 0.5, 0), Vector3.UP)
	turntable = Node3D.new()
	add_child(turntable)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 3.6
	dm.bottom_radius = 3.7
	dm.height = 0.12
	disc.mesh = dm
	disc.material_override = Look.mat("Plate")
	disc.position.y = 0.06
	turntable.add_child(disc)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.6
	tm.outer_radius = 3.75
	rim.mesh = tm
	rim.material_override = Look.glow_mat(Color(1.0, 0.6, 0.2), 2.0)
	rim.position.y = 0.08
	rim.scale = Vector3(1, 0.3, 1)
	add_child(rim)


func _slab(size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	add_child(mi)


func _refresh_car() -> void:
	if car_view != null:
		car_view.queue_free()
	car_v = career.build_vehicle()
	car_v.pos = Vector2.ZERO
	car_v.h = 0.0
	car_view = VehicleView.new()
	turntable.add_child(car_view)
	car_view.setup(car_v, fx)
	car_view.position = Vector3(0, 0.12, 0)
	car_view.update(1.0, 0.0, 0.0)
	car_view.position.y = 0.12
	if car_view.lamp != null:
		car_view.lamp.light_energy = 0.0
	diag.set_vehicle(car_v)


# ---------------------------------------------------------------- open / close

func open(c: Career, snd: Sfx) -> void:
	career = c
	sfx = snd
	visible = true
	ui.visible = true
	cam.current = true
	_close_picker()
	_refresh()


func close() -> void:
	visible = false
	if ui != null:
		ui.visible = false


func _process(dt: float) -> void:
	if not visible:
		return
	turntable.rotation.y += dt * 0.18 * _spin
	if car_view != null:
		car_view.position = Vector3(0, 0.12, 0)
	if _status_t > 0.0:
		_status_t -= dt
		status_l.modulate.a = clampf(_status_t, 0.0, 1.0)


func _say(t: String, bad := true) -> void:
	status_l.text = t
	status_l.add_theme_color_override("font_color", Ui.BAD if bad else Ui.GOOD)
	_status_t = 3.0
	if bad and sfx != null:
		sfx.play("warn", -10.0)


# ---------------------------------------------------------------- panels

func _build_ui() -> void:
	var head := VBoxContainer.new()
	Ui.place(head, Control.PRESET_TOP_LEFT, 24, 16)
	root.add_child(head)
	head.add_child(Ui.label("THE GARAGE", 44, Ui.AMBER, true))
	money_l = Ui.label("", 30, Ui.TEXT, true)
	head.add_child(money_l)

	var left := Ui.panel()
	Ui.place(left, Control.PRESET_TOP_LEFT, 20, 128)
	left.custom_minimum_size = Vector2(330, 0)
	root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left.add_child(lv)
	lv.add_child(Ui.label("CHASSIS", 18, Ui.DIM, true))
	chassis_box = VBoxContainer.new()
	chassis_box.add_theme_constant_override("separation", 6)
	lv.add_child(chassis_box)
	lv.add_child(Ui.label("PAINT", 18, Ui.DIM, true))
	var pr := HBoxContainer.new()
	lv.add_child(pr)
	for c in PAINTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(32, 28)
		var sb := Ui.box(c, Color(1, 1, 1, 0.3), 4, 1, 4)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", Ui.box(c.lightened(0.15), Ui.AMBER, 4, 2, 4))
		b.add_theme_stylebox_override("pressed", Ui.box(c, Ui.AMBER, 4, 2, 4))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void:
			career.paint = c
			career.save()
			_refresh())
		pr.add_child(b)
	lv.add_child(Ui.label("CONDITION", 18, Ui.DIM, true))
	diag = CarDiagram.new()
	diag.custom_minimum_size = Vector2(300, 250)
	lv.add_child(diag)

	var right := Ui.panel()
	Ui.place(right, Control.PRESET_TOP_RIGHT, -20, 16)
	right.custom_minimum_size = Vector2(470, 0)
	root.add_child(right)
	var rv := VBoxContainer.new()
	right.add_child(rv)
	rv.add_child(Ui.label("LOADOUT", 18, Ui.DIM, true))
	loadout_box = VBoxContainer.new()
	loadout_box.add_theme_constant_override("separation", 4)
	rv.add_child(loadout_box)

	var bottom := Ui.panel()
	Ui.place(bottom, Control.PRESET_CENTER_BOTTOM, -120, -16)
	bottom.custom_minimum_size = Vector2(560, 0)
	root.add_child(bottom)
	stats_box = VBoxContainer.new()
	bottom.add_child(stats_box)

	var hp := Ui.panel(Ui.BG, Ui.AMBER)
	Ui.place(hp, Control.PRESET_BOTTOM_RIGHT, -20, -16)
	hp.custom_minimum_size = Vector2(380, 0)
	root.add_child(hp)
	haul_box = VBoxContainer.new()
	haul_box.add_theme_constant_override("separation", 4)
	hp.add_child(haul_box)

	status_l = Ui.label("", 22, Ui.BAD, true)
	Ui.place(status_l, Control.PRESET_CENTER_TOP, 0, 24)
	status_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	status_l.add_theme_constant_override("outline_size", 8)
	root.add_child(status_l)

	var back := Ui.button("MENU", 16, 80)
	Ui.place(back, Control.PRESET_BOTTOM_LEFT, 20, -16)
	back.pressed.connect(func() -> void: to_title.emit())
	root.add_child(back)


func _clear(c: Node) -> void:
	for k in c.get_children():
		c.remove_child(k)
		k.queue_free()


func _refresh() -> void:
	_refresh_car()
	money_l.text = Ui.money(career.money)
	_fill_chassis()
	_fill_loadout()
	_fill_stats()
	_fill_haul()


func _fill_chassis() -> void:
	_clear(chassis_box)
	for id in Defs.CHASSIS_ORDER:
		var d: Dictionary = Defs.CHASSIS[id]
		var mine := id == career.chassis
		var b := Button.new()
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var slots: Array = d["slots"]
		var cost := career.chassis_cost(id)
		var price := "YOURS" if mine else ("Trade up " + Ui.money(cost) if cost > 0 else "Trade down, get " + Ui.money(-cost))
		b.text = "%s  %s\n%s\nMounts F%d R%d B%d L%d · carries %d kg · %s" % [d["name"].to_upper(), d["kind"], d["desc"],
			slots[0], slots[1], slots[2], slots[3], int(d["load"]), price]
		b.add_theme_font_size_override("font_size", 16)
		b.custom_minimum_size = Vector2(300, 0)
		if mine:
			b.add_theme_stylebox_override("normal", Ui.box(Color(0.25, 0.17, 0.08, 0.95), Ui.AMBER, 6, 2))
		b.disabled = not mine and career.money < cost
		b.pressed.connect(func() -> void:
			if mine:
				return
			var err := career.change_chassis(id)
			if err != "":
				_say(err)
			else:
				sfx.play("buy")
				_say("Moved everything onto the %s. Guns that didn't fit are in the stash." % d["name"], false)
				career.save()
				_refresh())
		chassis_box.add_child(b)


func _fill_loadout() -> void:
	_clear(loadout_box)
	var per_side := [[], [], [], []]
	for i in career.mounts.size():
		per_side[career.mounts[i]["side"]].append(i)
	for s in [Defs.FRONT, Defs.LEFT, Defs.RIGHT, Defs.BACK]:
		var row := VBoxContainer.new()
		loadout_box.add_child(row)
		var hd := HBoxContainer.new()
		row.add_child(hd)
		var nm := Ui.label(Defs.SIDE_NAME[s], 20, Ui.AMBER, true)
		nm.custom_minimum_size = Vector2(70, 0)
		hd.add_child(nm)
		var al := Ui.label("Armor %d" % int(career.armor_max[s]), 18, Ui.TEXT)
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if int(career.armor_now[s]) < int(career.armor_max[s]):
			al.text += "  (%d left)" % int(career.armor_now[s])
			al.add_theme_color_override("font_color", Ui.WARN)
		hd.add_child(al)
		for step in [-5, -1, 1, 5]:
			var b := Ui.button(("+%d" % step) if step > 0 else str(step), 16, 40)
			b.tooltip_text = "%s armor: %+d points (%d kg, %s each)" % [Defs.SIDE_NAME[s].to_lower(), step, int(Defs.ARMOR_MASS), Ui.money(Defs.ARMOR_PRICE)] if step > 0 else "Strip %d points (refund %s each)" % [-step, Ui.money(Defs.ARMOR_REFUND)]
			b.pressed.connect(func() -> void:
				if step > 0:
					var err := career.add_armor(s, step)
					if err != "":
						_say(err)
						return
					sfx.play("clunk")
				else:
					career.remove_armor(s, -step)
					sfx.play("click")
				career.save()
				_refresh())
			hd.add_child(b)
		var slots := career.slots(s)
		var list: Array = per_side[s]
		for k in slots:
			var b2 := Button.new()
			b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b2.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b2.add_theme_font_size_override("font_size", 17)
			if k < list.size():
				var mi: int = list[k]
				var m: Dictionary = career.mounts[mi]
				var d: Dictionary = Defs.WEAPONS[m["weapon"]]
				b2.text = "   %s   %d/%d rounds%s" % [d["name"], int(m["ammo"]), int(d["ammo"]), "   KNOCKED OUT" if m["broken"] else ""]
				if m["broken"]:
					b2.add_theme_color_override("font_color", Ui.BAD)
				b2.pressed.connect(func() -> void: _open_picker(s, mi))
			else:
				b2.text = "   + empty mount"
				b2.add_theme_color_override("font_color", Ui.DIM)
				b2.pressed.connect(func() -> void: _open_picker(s, -1))
			row.add_child(b2)
		if slots == 0:
			row.add_child(Ui.label("   no gun mounts on this side", 15, Ui.DIM))


func _fill_stats() -> void:
	_clear(stats_box)
	var p := career.perf()
	var used := career.load_used()
	var cap := career.load_cap()
	var over := career.overloaded()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	stats_box.add_child(h)
	h.add_child(_stat("TOP SPEED", "%d km/h" % int(float(p["top"]) * 3.6)))
	h.add_child(_stat("ACCEL", "%.1f" % float(p["accel"])))
	h.add_child(_stat("TURNING", "%.2f" % float(p["turn"])))
	h.add_child(_stat("LOAD", "%d / %d kg" % [int(used), int(cap)], Ui.BAD if over else Ui.TEXT))
	var bar := ProgressBar.new()
	bar.max_value = cap
	bar.value = minf(used, cap)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(520, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Ui.BAD if over else (Ui.WARN if used > cap * 0.9 else Ui.TEAL)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bar.add_theme_stylebox_override("background", bg)
	stats_box.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	stats_box.add_child(hb)
	var rc := career.repair_cost()
	var rb := Ui.button("REPAIR  %s" % Ui.money(rc) if rc > 0 else "NO DAMAGE", 18, 200)
	rb.disabled = rc == 0 or career.money <= 0
	rb.pressed.connect(func() -> void:
		var spent := career.repair()
		sfx.play("buy")
		_say("Repaired for %s." % Ui.money(spent) if spent >= rc else "Patched what you could afford (%s)." % Ui.money(spent), spent < rc)
		career.save()
		_refresh())
	hb.add_child(rb)
	var ac := career.reload_cost()
	var ab := Ui.button("REARM  %s" % Ui.money(ac) if ac > 0 else "FULLY ARMED", 18, 200)
	ab.disabled = ac == 0 or career.money <= 0
	ab.pressed.connect(func() -> void:
		var spent := career.reload()
		sfx.play("buy")
		_say("Rearmed for %s." % Ui.money(spent), false)
		career.save()
		_refresh())
	hb.add_child(ab)


func _stat(a: String, b: String, c := Ui.TEXT) -> Control:
	var v := VBoxContainer.new()
	v.add_child(Ui.label(a, 14, Ui.DIM))
	v.add_child(Ui.label(b, 22, c, true))
	return v


func _fill_haul() -> void:
	_clear(haul_box)
	var h := career.haul()
	haul_box.add_child(Ui.label("NEXT HAUL  #%d" % h.index, 16, Ui.DIM, true))
	var n := Ui.label(h.name.to_upper(), 28, Ui.AMBER, true)
	haul_box.add_child(n)
	var d := Ui.label("%d rig%s of %s · %.1f km\nThreat: %s%s\nPays %s for every rig delivered, plus bounties." % [
		h.trucks, "" if h.trucks == 1 else "s", h.cargo, h.length / 1000.0, h.threat(),
		" · war rig sighted" if h.boss else "", Ui.money(h.pay / h.trucks)], 18, Ui.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(340, 0)
	haul_box.add_child(d)
	var go := Ui.button("ROLL OUT", 30, 340)
	go.add_theme_font_override("font", Look.font("oswald-600"))
	go.disabled = career.overloaded()
	if career.overloaded():
		haul_box.add_child(Ui.label("Too heavy to drive: strip armor or guns.", 16, Ui.BAD))
	go.pressed.connect(func() -> void:
		career.save()
		roll_out.emit())
	haul_box.add_child(go)
	var dn := Ui.label("Delivered %d · failed %d · raiders %d" % [career.delivered, career.failed, career.kills], 15, Ui.DIM)
	haul_box.add_child(dn)


# ---------------------------------------------------------------- the gun picker

func _open_picker(side: int, mount_i: int) -> void:
	_close_picker()
	sfx.play("click")
	picker = ColorRect.new()
	(picker as ColorRect).color = Color(0, 0, 0, 0.45)
	picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_picker())
	root.add_child(picker)
	var p := Ui.panel(Ui.BG, Ui.AMBER)
	Ui.place(p, Control.PRESET_CENTER, 0, 0)
	p.custom_minimum_size = Vector2(620, 0)
	picker.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(Ui.label("%s MOUNT" % Defs.SIDE_NAME[side], 28, Ui.AMBER, true))
	if mount_i >= 0:
		var m: Dictionary = career.mounts[mount_i]
		var d: Dictionary = Defs.WEAPONS[m["weapon"]]
		v.add_child(Ui.label("Fitted: %s" % d["name"], 20, Ui.TEXT))
		var off := Ui.button("Take it off and keep it in the stash", 18)
		off.pressed.connect(func() -> void:
			career.unmount(mount_i)
			sfx.play("clunk")
			career.save()
			_close_picker()
			_refresh())
		v.add_child(off)
		var sell := Ui.button("Sell it for %s" % Ui.money(int(float(d["price"]) * Defs.SELL_RATE)), 18)
		sell.pressed.connect(func() -> void:
			career.unmount(mount_i)
			career.sell_stash(career.stash.size() - 1)
			sfx.play("coin")
			career.save()
			_close_picker()
			_refresh())
		v.add_child(sell)
		v.add_child(Ui.label("Swapping in another gun puts this one in the stash.", 15, Ui.DIM))
	if career.stash.size() > 0:
		v.add_child(Ui.label("FROM THE STASH", 16, Ui.DIM, true))
		for i in career.stash.size():
			var w: String = career.stash[i]
			var d2: Dictionary = Defs.WEAPONS[w]
			var row := HBoxContainer.new()
			v.add_child(row)
			var fit := Ui.button("Fit %s (free, arrives empty: rearm it)" % d2["name"], 17)
			fit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fit.disabled = not d2["sides"].has(side)
			fit.pressed.connect(func() -> void:
				if mount_i >= 0:
					career.unmount(mount_i)
				var err := career.fit_from_stash(i, side)
				if err != "":
					_say(err)
				else:
					sfx.play("clunk")
				career.save()
				_close_picker()
				_refresh())
			row.add_child(fit)
			var sl := Ui.button("Sell %s" % Ui.money(int(float(d2["price"]) * Defs.SELL_RATE)), 17)
			sl.pressed.connect(func() -> void:
				career.sell_stash(i)
				sfx.play("coin")
				career.save()
				_close_picker()
				_refresh())
			row.add_child(sl)
	v.add_child(Ui.label("BUY NEW", 16, Ui.DIM, true))
	for w in Defs.WEAPON_ORDER:
		var d3: Dictionary = Defs.WEAPONS[w]
		var ok_side: bool = d3["sides"].has(side)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 17)
		b.text = "%s   %s   %d kg loaded\n%s  Damage %s × %s/s, range %d m, %d rounds." % [
			d3["name"], Ui.money(d3["price"]), int(float(d3["mass"]) + float(d3["ammo"]) * float(d3["shot_mass"])),
			d3["desc"], str(d3["dmg"]), str(d3["rate"]), int(d3["range"]), int(d3["ammo"])]
		b.disabled = not ok_side or career.money < int(d3["price"])
		b.pressed.connect(func() -> void:
			var removed := ""
			if mount_i >= 0:
				removed = career.mounts[mount_i]["weapon"]
				career.unmount(mount_i)
			var err := career.buy_weapon(w, side)
			if err != "":
				if removed != "":
					career.fit_from_stash(career.stash.size() - 1, side)
				_say(err)
			else:
				sfx.play("buy")
				if career.overloaded():
					_say("Fitted, but the car is now too heavy to drive.")
			career.save()
			_close_picker()
			_refresh())
		v.add_child(b)
	var cancel := Ui.button("CANCEL", 18)
	cancel.pressed.connect(_close_picker)
	v.add_child(cancel)


func _close_picker() -> void:
	if picker != null:
		picker.queue_free()
		picker = null
