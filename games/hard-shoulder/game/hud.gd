extends Control
## Everything on screen during a haul. Mouse only: the buttons here eat their own
## clicks, everything else falls through to the road.

const Brains := preload("res://sim/brains.gd")
const CarDiagram := preload("res://game/car_diagram.gd")
const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")
const Sfx := preload("res://game/sfx.gd")
const Sim := preload("res://sim/sim.gd")
const Ui := preload("res://game/ui.gd")
const Vehicle := preload("res://sim/vehicle.gd")
const WorldView := preload("res://game/world_view.gd")

signal pause_toggled(paused: bool)
signal abandon
signal result_chosen(action: String)   # "garage" or "retry"

var sim: Sim
var world: WorldView
var sfx: Sfx
var diagram: CarDiagram
var truck_diagrams: Array = []
var trucks_box: VBoxContainer
var title_l: Label
var dist_l: Label
var progress: Control
var bounty_l: Label
var kills_l: Label
var banner: Label
var banner_t := 0.0
var alerts: VBoxContainer
var tip: PanelContainer
var tip_name: Label
var tip_desc: Label
var tip_diag: CarDiagram
var pause_btn: Button
var sound_btn: Button
var pause_panel: Control
var result_panel: Control
var arrows: Control
var help_l: Label
var paused := false
var help_t := 0.0
var chain_l: Label
var boss_bar: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	arrows = Control.new()
	arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrows.draw.connect(_draw_arrows)
	add_child(arrows)

	# Top: route and progress.
	var top := Ui.panel(Ui.BG_SOFT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.place(top, Control.PRESET_CENTER_TOP, 0, 10)
	top.custom_minimum_size = Vector2(660, 0)
	add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	top.add_child(tv)
	var th := HBoxContainer.new()
	tv.add_child(th)
	title_l = Ui.label("", 22, Ui.TEXT, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(title_l)
	dist_l = Ui.label("", 20, Ui.AMBER)
	th.add_child(dist_l)
	progress = Control.new()
	progress.custom_minimum_size = Vector2(620, 22)
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.draw.connect(_draw_progress)
	tv.add_child(progress)

	# Top-left: the convoy.
	var cp := Ui.panel(Ui.BG_SOFT)
	Ui.place(cp, Control.PRESET_TOP_LEFT, 12, 12)
	cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cp)
	trucks_box = VBoxContainer.new()
	cp.add_child(trucks_box)
	trucks_box.add_child(Ui.label("CONVOY", 16, Ui.DIM, true))

	# Bottom-left: your car.
	var dp := Ui.panel()
	Ui.place(dp, Control.PRESET_BOTTOM_LEFT, 12, -12)
	dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dp)
	var dv := VBoxContainer.new()
	dp.add_child(dv)
	dv.add_child(Ui.label("YOUR CAR", 16, Ui.DIM, true))
	diagram = CarDiagram.new()
	diagram.custom_minimum_size = Vector2(230, 270)
	dv.add_child(diagram)

	# Bottom-right: takings.
	var bp := Ui.panel(Ui.BG_SOFT)
	Ui.place(bp, Control.PRESET_BOTTOM_RIGHT, -12, -12)
	bp.custom_minimum_size = Vector2(200, 0)
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bp)
	var bv := VBoxContainer.new()
	bp.add_child(bv)
	bounty_l = Ui.label("$0", 32, Ui.AMBER, true)
	bv.add_child(bounty_l)
	kills_l = Ui.label("BOUNTIES  0 raiders", 16, Ui.DIM)
	bv.add_child(kills_l)

	# Above the takings: the kill chain, big while it's alive.
	chain_l = Ui.label("", 44, Ui.AMBER, true)
	Ui.place(chain_l, Control.PRESET_BOTTOM_RIGHT, -16, -100)
	chain_l.custom_minimum_size = Vector2(300, 0)
	chain_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chain_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	chain_l.add_theme_constant_override("outline_size", 10)
	chain_l.pivot_offset = Vector2(300, 50)
	add_child(chain_l)

	# Under the route: health bars for the big ones (rocket trucks, war rigs).
	boss_bar = Control.new()
	Ui.place(boss_bar, Control.PRESET_CENTER_TOP, 0, 96)
	boss_bar.custom_minimum_size = Vector2(520, 0)
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.draw.connect(_draw_boss_bar)
	add_child(boss_bar)

	# Top-right: pause and sound.
	var tr := HBoxContainer.new()
	Ui.place(tr, Control.PRESET_TOP_RIGHT, -12, 12)
	add_child(tr)
	sound_btn = Ui.button("SOUND ON", 16, 96)
	sound_btn.pressed.connect(_toggle_sound)
	tr.add_child(sound_btn)
	pause_btn = Ui.button("PAUSE", 16, 90)
	pause_btn.pressed.connect(func() -> void: set_paused(not paused))
	tr.add_child(pause_btn)

	banner = Ui.label("", 40, Ui.BAD, true)
	Ui.place(banner, Control.PRESET_CENTER_TOP, 0, 170)
	banner.custom_minimum_size = Vector2(800, 0)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	banner.add_theme_constant_override("outline_size", 10)
	add_child(banner)

	alerts = VBoxContainer.new()
	Ui.place(alerts, Control.PRESET_BOTTOM_RIGHT, -16, -160)
	alerts.alignment = BoxContainer.ALIGNMENT_END
	alerts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(alerts)

	help_l = Ui.label("Left-click the road to take up a position beside the convoy (hold to steer).  Click a raider to ride its tail.\nYour guns aim and fire on their own: turn the side with armor and ammo toward the threat.  Drive over crates to patch up.", 18, Ui.TEXT)
	Ui.place(help_l, Control.PRESET_CENTER_BOTTOM, 0, -24)
	help_l.custom_minimum_size = Vector2(920, 0)
	help_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	help_l.add_theme_constant_override("outline_size", 8)
	add_child(help_l)

	# Hover card for raiders.
	tip = Ui.panel(Color(0.06, 0.05, 0.04, 0.92), Ui.BAD)
	tip.visible = false
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tip)
	var tvb := VBoxContainer.new()
	tip.add_child(tvb)
	tip_name = Ui.label("", 22, Ui.BAD, true)
	tvb.add_child(tip_name)
	tip_desc = Ui.label("", 16, Ui.DIM)
	tip_desc.custom_minimum_size = Vector2(200, 0)
	tip_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	tvb.add_child(tip_desc)
	tip_diag = CarDiagram.new()
	tip_diag.compact = true
	tip_diag.custom_minimum_size = Vector2(200, 100)
	tvb.add_child(tip_diag)

	_build_pause()


func _build_pause() -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(0, 0, 0, 0.45)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	add_child(pause_panel)
	var p := Ui.panel()
	Ui.place(p, Control.PRESET_CENTER, 0, 0)
	p.custom_minimum_size = Vector2(340, 0)
	pause_panel.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var t := Ui.label("PAUSED", 40, Ui.AMBER, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var r := Ui.button("RESUME", 24)
	r.pressed.connect(func() -> void: set_paused(false))
	v.add_child(r)
	var a := Ui.button("ABANDON THE HAUL", 20)
	a.pressed.connect(func() -> void:
		set_paused(false)
		abandon.emit())
	v.add_child(a)
	var n := Ui.label("Abandoning counts as a failed haul.\nYour car goes back to how it left the garage.", 15, Ui.DIM)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)


func begin(s: Sim, w: WorldView, snd: Sfx) -> void:
	sim = s
	world = w
	sfx = snd
	diagram.set_vehicle(sim.player)
	title_l.text = "HAUL %d   %s" % [sim.haul.index, sim.haul.name.to_upper()]
	for d in truck_diagrams:
		d.get_parent().queue_free()
	truck_diagrams.clear()
	for t: Vehicle in sim.trucks:
		var row := HBoxContainer.new()
		trucks_box.add_child(row)
		var d := CarDiagram.new()
		d.compact = true
		d.custom_minimum_size = Vector2(70, 92)
		d.set_vehicle(t)
		row.add_child(d)
		var l := Ui.label(t.name, 16, Ui.TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		truck_diagrams.append(d)
	for c in alerts.get_children():
		c.queue_free()
	if result_panel != null:
		result_panel.queue_free()
		result_panel = null
	help_t = 0.0
	help_l.visible = true
	banner.text = ""
	set_paused(false)
	_show_banner("ESCORT THE CONVOY TO %s" % sim.haul.name.get_slice(" to ", 1).to_upper(), Ui.AMBER, 3.0)


func set_paused(p: bool) -> void:
	paused = p
	pause_panel.visible = p
	pause_btn.text = "RESUME" if p else "PAUSE"
	pause_toggled.emit(p)


func _toggle_sound() -> void:
	sfx.muted = not sfx.muted
	sound_btn.text = "SOUND OFF" if sfx.muted else "SOUND ON"


func _show_banner(t: String, c: Color, secs := 2.5) -> void:
	banner.text = t
	banner.add_theme_color_override("font_color", c)
	banner_t = secs


func alert(t: String, c := Ui.WARN) -> void:
	var l := Ui.label(t, 20, c, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	alerts.add_child(l)
	l.set_meta("t", 3.5)
	if alerts.get_child_count() > 5:
		alerts.get_child(0).queue_free()


func handle(events: Array) -> void:
	for e in events:
		match e["t"]:
			"hit":
				if e["id"] == sim.player.id:
					diagram.hit(e["side"])
				else:
					for d in truck_diagrams:
						if d.v.id == e["id"]:
							d.hit(e["side"])
			"armor_gone":
				var v := sim.get_v(e["id"])
				if v == sim.player:
					alert("%s ARMOR GONE" % Defs.SIDE_NAME[e["side"]], Ui.BAD)
				elif v != null and v.team == Defs.TEAM_CONVOY:
					alert("%s: %s ARMOR GONE" % [v.name.to_upper(), Defs.SIDE_NAME[e["side"]]], Ui.WARN)
			"weapon_lost":
				var v2 := sim.get_v(e["id"])
				if v2 == sim.player:
					var m: Vehicle.Mount = v2.mounts[e["mount"]]
					alert("%s KNOCKED OUT" % String(Defs.weapon(m.weapon)["name"]).to_upper(), Ui.BAD)
			"wave":
				var where := {"behind": "RAIDERS BEHIND", "ahead": "RAIDERS AHEAD", "desert": "RAIDERS OFF THE DUNES"}
				if e.get("boss", false):
					_show_banner("WAR RIG INCOMING", Ui.BAD, 3.5)
				elif "longshot" in e.get("kinds", []):
					_show_banner("ROCKET TRUCK!  KILL IT BEFORE IT HITS THE RIGS", Ui.BAD, 4.0)
				else:
					_show_banner(where.get(e["from"], "RAIDERS"), Ui.BAD, 2.0)
			"lock":
				var tv := sim.get_v(e["target"])
				if tv != null:
					alert("LONGSHOT LOCKING ON %s" % tv.name.to_upper(), Ui.BAD)
			"truck_lost":
				var v3 := sim.get_v(e["id"])
				_show_banner("%s DESTROYED" % (v3.name.to_upper() if v3 else "A RIG"), Ui.BAD, 3.0)
			"wreck":
				if e["id"] == sim.player.id:
					_show_banner("YOU'RE WRECKED", Ui.BAD, 5.0)


func _process(dt: float) -> void:
	if sim == null:
		return
	var live := sim.chain >= 3 and sim.time - sim.chain_at < Sim.CHAIN_WINDOW
	chain_l.visible = live
	if live:
		chain_l.text = "x%d CHAIN" % sim.chain
		var age := sim.time - sim.chain_at
		chain_l.scale = Vector2.ONE * (1.0 + 0.35 * clampf(1.0 - age * 5.0, 0.0, 1.0))
		chain_l.modulate.a = clampf((Sim.CHAIN_WINDOW - age) * 2.0, 0.0, 1.0)
	boss_bar.queue_redraw()
	bounty_l.text = Ui.money(sim.bounty)
	kills_l.text = "BOUNTIES   %d raider%s" % [sim.kills, "" if sim.kills == 1 else "s"]
	var left := maxf(0.0, sim.haul.length - sim.anchor_x)
	dist_l.text = "%.1f km to go" % (left / 1000.0)
	progress.queue_redraw()
	arrows.queue_redraw()
	if banner_t > 0.0:
		banner_t -= dt
		banner.modulate.a = clampf(banner_t * 2.0, 0.0, 1.0)
	for l in alerts.get_children():
		var t: float = l.get_meta("t") - dt
		l.set_meta("t", t)
		l.modulate.a = clampf(t, 0.0, 1.0)
		if t <= 0.0:
			l.queue_free()
	help_t += dt
	if help_t > 14.0:
		help_l.modulate.a = clampf(1.0 - (help_t - 14.0) / 2.0, 0.0, 1.0)
		help_l.visible = help_l.modulate.a > 0.0
	# Hover card.
	var hv := sim.get_v(world.hover_id) if world != null else null
	tip.visible = hv != null and not hv.dead and not paused and result_panel == null
	if tip.visible:
		var d: Dictionary = Defs.RAIDERS.get(hv.kind, {})
		tip_name.text = hv.name.to_upper()
		var tgt := sim.get_v(hv.brain.target) if hv.brain != null else null
		var aim := ""
		if tgt != null:
			aim = "\nAfter: " + ("YOU" if tgt == sim.player else tgt.name)
		tip_desc.text = String(d.get("desc", "")) + aim + "\nBounty " + Ui.money(hv.bounty)
		tip_diag.set_vehicle(hv)
		var mp := get_viewport().get_mouse_position()
		tip.position = mp + Vector2(22, 18)
		var vs := get_viewport_rect().size
		if tip.position.x + tip.size.x > vs.x - 8:
			tip.position.x = mp.x - tip.size.x - 16
		if tip.position.y + tip.size.y > vs.y - 8:
			tip.position.y = mp.y - tip.size.y - 12


func _draw_progress() -> void:
	if sim == null:
		return
	var w := progress.size.x
	var y := progress.size.y * 0.5
	progress.draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.25), 4.0)
	var pr := sim.progress()
	progress.draw_line(Vector2(0, y), Vector2(w * pr, y), Ui.AMBER, 4.0)
	for i in sim.haul.waves.size():
		var wv: Dictionary = sim.haul.waves[i]
		var x := w * clampf(float(wv["at"]) / sim.haul.length, 0.0, 1.0)
		var done := i < sim.wave_i
		var big := false
		for s in wv["spawns"]:
			if s["kind"] == "ironclad":
				big = true
		var c := Color(1, 0.35, 0.25, 0.35 if done else 0.95)
		progress.draw_rect(Rect2(x - (4.0 if big else 2.0), y - (9.0 if big else 6.0), 8.0 if big else 4.0, 18.0 if big else 12.0), c)
	progress.draw_circle(Vector2(w * pr, y), 7.0, Ui.AMBER)
	progress.draw_circle(Vector2(w * pr, y), 3.5, Color(0.1, 0.08, 0.06))
	progress.draw_rect(Rect2(w - 3, y - 10, 3, 20), Ui.GOOD)


## Red chevrons at the edge of the screen for raiders you can't see.
func _draw_arrows() -> void:
	if sim == null or world == null or world.cam == null:
		return
	var vs := get_viewport_rect().size
	var c := vs * 0.5
	for v: Vehicle in sim.vehicles:
		if v.dead or v.team != Defs.TEAM_RAIDER or not v.awake:
			continue
		if world.on_screen(v.pos):
			continue
		var sp := world.screen_of(v.pos)
		var dir := (sp - c).normalized()
		var t := INF
		if absf(dir.x) > 0.001:
			t = minf(t, (vs.x * 0.5 - 30.0) / absf(dir.x))
		if absf(dir.y) > 0.001:
			t = minf(t, (vs.y * 0.5 - 30.0) / absf(dir.y))
		var p := c + dir * t
		var big := v.kind == "ironclad"
		var s := 16.0 if big else 11.0
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([p + dir * s, p - dir * s * 0.6 + perp * s * 0.8, p - dir * s * 0.6 - perp * s * 0.8])
		arrows.draw_colored_polygon(pts, Color(1, 0.3, 0.2, 0.9))
		arrows.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.7), 1.5)


func show_result(res: Dictionary, career: Career) -> void:
	tip.visible = false
	result_panel = ColorRect.new()
	(result_panel as ColorRect).color = Color(0, 0, 0, 0.5)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(result_panel)
	var p := Ui.panel()
	Ui.place(p, Control.PRESET_CENTER, 0, 0)
	p.custom_minimum_size = Vector2(520, 0)
	result_panel.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var ok := sim.result == "delivered"
	var head := "DELIVERED" if ok else ("CONVOY LOST" if sim.result == "convoy_lost" else "WRECKED")
	var t := Ui.label(head, 52, Ui.GOOD if ok else Ui.BAD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if ok:
		var sub := Ui.label("%d of %d rig%s made it to %s with the %s." % [res["arrived"], res["trucks"], "" if res["trucks"] == 1 else "s",
			sim.haul.name.get_slice(" to ", 1), sim.haul.cargo], 20, Ui.TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(sub)
		v.add_child(_row("Haul pay", Ui.money(res["pay"])))
		v.add_child(_row("Bounties (%d raiders)" % sim.kills, Ui.money(res["bounty"])))
		v.add_child(_row("You now have", Ui.money(career.money), true))
	else:
		var why := "Every rig in the convoy was destroyed." if sim.result == "convoy_lost" else "Your car was destroyed."
		var sub2 := Ui.label(why + "\nThe garage's insurance puts your car back the way it left. No pay, no bounties.", 20, Ui.TEXT)
		sub2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub2.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(sub2)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	v.add_child(hb)
	if not ok:
		var r := Ui.button("TRY AGAIN", 24, 180)
		r.pressed.connect(func() -> void: result_chosen.emit("retry"))
		hb.add_child(r)
	var g := Ui.button("TO THE GARAGE", 24, 200)
	g.pressed.connect(func() -> void: result_chosen.emit("garage"))
	hb.add_child(g)


func _row(a: String, b: String, strong := false) -> Control:
	var h := HBoxContainer.new()
	var l := Ui.label(a, 22 if not strong else 24, Ui.DIM if not strong else Ui.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(Ui.label(b, 24, Ui.AMBER, true))
	return h


func _draw_boss_bar() -> void:
	var y := 0.0
	var w := boss_bar.size.x
	for v: Vehicle in sim.vehicles:
		if v.dead or v.team != Defs.TEAM_RAIDER or not Defs.RAIDERS[v.kind].get("elite", v.kind == "ironclad"):
			continue
		var font := Look.font("oswald-600")
		var name := v.name.to_upper()
		if v.brain is Brains.Siege and v.brain.state == "lock":
			name += "  LOCKING ON"
		boss_bar.draw_string_outline(font, Vector2(0, y + 18), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.9))
		boss_bar.draw_string(font, Vector2(0, y + 18), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.45, 0.35))
		var total := v.structure_max
		var have := v.structure
		for s in 4:
			total += float(v.armor_max[s])
			have += float(v.armor[s])
		var r := Rect2(0, y + 24, w, 12)
		boss_bar.draw_rect(r, Color(0, 0, 0, 0.6))
		var f := clampf(have / maxf(1.0, total), 0.0, 1.0)
		boss_bar.draw_rect(Rect2(r.position, Vector2(w * f, 12)), Color(0.9, 0.22, 0.15))
		boss_bar.draw_rect(r, Color(1, 1, 1, 0.3), false, 1.0)
		y += 44.0
