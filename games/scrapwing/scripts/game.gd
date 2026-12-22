extends Control
## The play screen: the playfield in the middle of the screen (scripts/field.gd drawing a
## scripts/sim/world.gd), the side panels (score, lives, bombs, weapons), and the cards
## over it: pause, continue and the stage results.
##
## Mouse: while flying the pointer is captured (hidden, and only its movement counts), so
## the ship can't run off the window; moving the mouse moves the ship's aim point, and
## the ship chases it. Left click: bomb. Right click, Esc or the Pause button: pause,
## which frees the pointer. Losing the window's focus pauses too.

signal leave(where: String)

const World := preload("res://scripts/sim/world.gd")
const Bot := preload("res://scripts/sim/bot.gd")
const Field := preload("res://scripts/field.gd")
const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/art.gd")
const DB := preload("res://scripts/db.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

const FIELD := Vector2(540, 720)

var world: World
var field: Field
## Set for the title's attract mode and demo runs: the bot flies.
var bot: Bot
var stage_id := "scrap_coast"
var difficulty := "normal"
## The ship's aim point, in playfield units (moved by the mouse).
var aim := Vector2(270, 620)
var paused := false
## Attract mode (behind the title): no panels, no cards, no sound.
var attract := false
var card: Control = null
var _frame: Control
var _clip: Control
var _overlay: Control
var _hud: Control
var _pause_button: Button
var _acc := 0.0
var _scale := 1.0
var _banners: Array = []   # {text, sub, age, life, colour}
var _pops: Array = []      # {pos, text, age, colour}
var _shake := 0.0
var _recorded := false
var _rank := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Style.theme()
	_frame = Control.new()
	_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.size = FIELD
	_clip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_clip)
	field = Field.new()
	_clip.add_child(field)
	_overlay = Control.new()
	_overlay.size = FIELD
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_clip.add_child(_overlay)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.mouse_filter = MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_pause_button = Style.button("Pause", Vector2(150, 52))
	_pause_button.set_meta("shortcut", "back")
	_pause_button.pressed.connect(func() -> void: set_paused(true))
	add_child(_pause_button)
	resized.connect(_layout)
	_layout()


## Starts the stage. `options`: attract (bool), bot (bool), invincible (bool).
func start(stage: String, diff: String, options := {}) -> void:
	stage_id = stage
	difficulty = diff
	attract = bool(options.get("attract", false))
	world = World.new(stage, diff, int(options.get("seed", Time.get_ticks_msec() % 100000)))
	world.invincible = bool(options.get("invincible", false))
	if attract or options.get("bot", false):
		bot = Bot.new(world)
	field.set_world(world)
	aim = world.player
	_hud.visible = not attract
	_pause_button.visible = not attract
	_recorded = false
	if not attract:
		_banner("STAGE %d" % int(world.stage.number), str(world.stage.name).to_upper(), 3.2, Style.TEXT)
		_audio("play_music", str(world.stage.music))
		_capture(true)


## Runs the world `seconds` ahead at once (demo runs and tests), with the bot flying.
func fast_forward(seconds: float, invincible := true) -> void:
	var was := world.invincible
	world.invincible = invincible
	var pilot := bot if bot != null else Bot.new(world)
	for i in int(seconds * 60.0):
		if world.state in ["over", "done"]:
			break
		world.step(pilot.aim())
		_take_events(true)
	world.invincible = was
	aim = world.player
	# Nothing from the skipped stretch lingers on screen (banners, score pop-ups).
	_pops.clear()
	_banners.clear()


func _process(delta: float) -> void:
	if world == null:
		return
	if not paused and card == null:
		_acc += delta
		var steps := 0
		while _acc >= World.STEP and steps < 4:
			world.step(bot.aim() if bot != null else aim)
			_take_events(false)
			_acc -= World.STEP
			steps += 1
			if card != null:
				break
		if steps >= 4:
			_acc = 0.0
		if attract and world.state in ["over", "done"]:
			start(stage_id, difficulty, {"attract": true, "seed": randi() % 1000})
	field.refresh(delta if not paused else 0.0)
	_shake = maxf(0.0, _shake - delta * 2.5)
	var jolt := Vector2.ZERO if Style.calm() or _shake <= 0.0 else Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 8.0
	field.position = jolt
	for b: Dictionary in _banners:
		b.age += delta
	_banners = _banners.filter(func(b: Dictionary) -> bool: return b.age < b.life)
	for p: Dictionary in _pops:
		p.age += delta
		p.pos.y -= 30.0 * delta
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p.age < 1.0)
	_overlay.queue_redraw()
	_hud.queue_redraw()


## The world's events: effects to the field, sounds, music, banners and the cards.
func _take_events(silent: bool) -> void:
	for e: Dictionary in world.events:
		field.show_event(e)
		if attract:
			continue
		match str(e.type):
			"sound":
				if not silent:
					_audio("play", str(e.id))
			"explode":
				if not silent and not e.get("quiet", false):
					_audio("play", "explode_big" if e.get("big", false) else "explode")
			"music":
				_audio("play_music", str(e.id))
			"warning":
				_banner("WARNING", "Something huge is coming", World.WARNING_TIME, Style.BAD)
				if not silent:
					_audio("play", "warning")
			"boss_down":
				_shake = 1.2
				if not silent:
					_audio("play", "explode_boss")
			"die":
				_shake = 0.8
				if not silent:
					_audio("play", "die")
			"spark":
				if not silent:
					_audio("play", "ping")
			"bomb":
				_shake = 0.6
				if not silent:
					_audio("play", "bomb")
			"extend":
				_banner("EXTRA SHIP", "", 2.0, Style.GOOD)
				if not silent:
					_audio("play", "extend")
			"powerup":
				var text := ""
				if e.has("weapon"):
					text = "%s %d" % [Style.WEAPON_NAMES[World.WEAPONS.find(str(e.weapon))], int(e.level)]
				else:
					text = "%s %d" % [Style.SUB_NAMES.get(str(e.sub), ""), int(e.level)]
				_pop(world.player + Vector2(0, -40), text.to_upper(), Style.GOLD)
				if not silent:
					_audio("play", "powerup")
			"pickup":
				_pop(world.player + Vector2(0, -40), "BOMB", Style.GOLD)
				if not silent:
					_audio("play", "powerup")
			"medal":
				_pop(e.pos, Style.thousands(int(e.value)), Style.GOLD)
				if not silent:
					_audio("play", "medal", 1.0 + 0.04 * world.medal_index)
			"score_text":
				_pop(e.pos, Style.thousands(int(e.value)), Style.TEXT)
			"over":
				_show_over()
			"done":
				_show_results()
	world.events.clear()


func _audio(method: String, id: String, pitch := 1.0) -> void:
	if attract:
		return
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio == null or id == "":
		return
	if method == "play":
		audio.play(id, pitch)
	else:
		audio.play_music(id)


func _banner(text: String, sub: String, life: float, colour: Color) -> void:
	_banners.append({"text": text, "sub": sub, "age": 0.0, "life": life, "colour": colour})


func _pop(at: Vector2, text: String, colour: Color) -> void:
	_pops.append({"pos": at, "text": text, "age": 0.0, "colour": colour})


# --- input -----------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if world == null or attract or paused or card != null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var settings := get_tree().root.get_node_or_null("Settings")
		var speed := float(settings.mouse) if settings != null else 1.0
		aim = (aim + event.relative / _scale * speed).clamp(Vector2(16, 24), FIELD - Vector2(16, 16))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
				_capture(true)
			else:
				bomb_pressed()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			set_paused(true)
			get_viewport().set_input_as_handled()


func bomb_pressed() -> bool:
	return world != null and not paused and card == null and world.use_bomb()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and world != null and not attract and card == null:
		set_paused(true)


## Esc (main.gd): closes the pause card's Settings first, then resumes, else pauses.
func back_pressed() -> void:
	if attract:
		return
	if card != null and card.has_meta("pause"):
		set_paused(false)
	elif card == null:
		set_paused(true)


func set_paused(on: bool) -> void:
	if attract or world == null or world.state in ["over", "done"] and on:
		return
	paused = on
	if card != null:
		card.queue_free()
		card = null
	if on:
		_capture(false)
		_show_pause()
	else:
		_capture(true)


func _capture(on: bool) -> void:
	if DisplayServer.get_name() == "headless" or attract:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	if not attract and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- cards -------------------------------------------------------------------------------

func _card(title: String, colour := Style.TEXT) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.55)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(dim)
	card = dim
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.add_child(centre)
	var panel := Style.panel(Style.PANEL, 16, 28)
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(column)
	var heading := Style.label(title, 40, colour, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	return column


func _row(column: VBoxContainer, buttons: Array) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	for b: Button in buttons:
		row.add_child(b)
	column.add_child(row)


func _show_pause() -> void:
	var column := _card("Paused")
	card.set_meta("pause", true)
	var hint := Style.label("Move the mouse to fly. Left click: bomb.\nRight click or Esc: pause.", 20, Style.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	var resume := Style.primary("Resume")
	resume.pressed.connect(func() -> void: set_paused(false))
	var settings := Style.button("Settings", Vector2(180, 60))
	settings.pressed.connect(_open_settings)
	var quit := Style.button("Quit to title", Vector2(200, 60))
	quit.pressed.connect(func() -> void: _leave("title"))
	_row(column, [resume, settings, quit])


func _open_settings() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)


func _show_over() -> void:
	_capture(false)
	_record(false)
	var column := _card("Game over", Style.BAD)
	column.add_child(_centred(Style.label("Score %s%s" % [Style.thousands(world.score), _rank_text()], 24, Style.GOLD, true)))
	column.add_child(_centred(Style.label("Continue from the last checkpoint?\nYou keep your weapons; your score starts again from zero.", 20, Style.MUTED)))
	var go := Style.primary("Continue")
	go.pressed.connect(continue_pressed)
	var stop := Style.button("Give up", Vector2(180, 60))
	stop.pressed.connect(func() -> void: _leave("title"))
	_row(column, [go, stop])


func continue_pressed() -> void:
	if card != null:
		card.queue_free()
		card = null
	world.continue_from_checkpoint()
	_take_events(false)
	aim = world.player
	_recorded = false
	_capture(true)


func _show_results() -> void:
	_capture(false)
	var base := world.score
	var bonuses := world.bonuses()
	for name: String in bonuses:
		world.score += int(bonuses[name])
	_record(true)
	var column := _card("Stage %d clear!" % int(world.stage.number), Style.GOLD)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 6)
	var lines := [["Stage score", Style.thousands(base)]]
	for name: String in bonuses:
		lines.append([name, "+" + Style.thousands(int(bonuses[name]))])
	lines.append(["Destroyed", "%d of %d" % [world.kills, world.spawned]])
	lines.append(["Medals", str(world.medals)])
	if world.continues > 0:
		lines.append(["Continues", str(world.continues)])
	lines.append(["Total", Style.thousands(world.score)])
	for line: Array in lines:
		grid.add_child(Style.label(line[0], 22, Style.MUTED))
		var value := Style.label(line[1], 22, Style.GOLD if line[0] == "Total" else Style.TEXT, line[0] == "Total")
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value)
	column.add_child(_centred(grid))
	if _rank >= 0:
		column.add_child(_centred(Style.label("New high score!" if _rank == 0 else "Number %d on the high-score table" % (_rank + 1), 22, Style.GOOD, true)))
	column.add_child(_centred(Style.label("Stage 2, Rust Valley, comes in the next update.", 20, Style.MUTED)))
	var again := Style.primary("Play again")
	again.pressed.connect(func() -> void: _leave("again"))
	var title := Style.button("Title", Vector2(160, 60))
	title.pressed.connect(func() -> void: _leave("title"))
	_row(column, [again, title])


func _centred(c: Control) -> Control:
	var box := CenterContainer.new()
	box.add_child(c)
	if c is Label:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return box


func _record(cleared: bool) -> void:
	if _recorded or attract:
		return
	_recorded = true
	var records := get_tree().root.get_node_or_null("Records")
	_rank = records.record(world.score, difficulty, int(world.stage.number), cleared) if records != null else -1


func _rank_text() -> String:
	if _rank == 0:
		return ": a new high score!"
	return " (number %d on the table)" % (_rank + 1) if _rank > 0 else ""


func _leave(where: String) -> void:
	_capture(false)
	leave.emit(where)


# --- drawing: the frame, the side panels, the banners ----------------------------------

func _layout() -> void:
	_scale = size.y / FIELD.y
	_clip.scale = Vector2(_scale, _scale)
	_clip.position = Vector2((size.x - FIELD.x * _scale) / 2.0, 0)
	_pause_button.position = Vector2(_clip.position.x + FIELD.x * _scale + 24.0, size.y - 76.0)


func _panel_rects() -> Array:
	var left := _clip.position.x
	return [Rect2(0, 0, left, size.y), Rect2(left + FIELD.x * _scale, 0, size.x - left - FIELD.x * _scale, size.y)]


func _draw_frame() -> void:
	_frame.draw_rect(Rect2(Vector2.ZERO, size), Style.FRAME)
	for r: Rect2 in _panel_rects():
		if r.size.x <= 4:
			continue
		var inner := r.grow(-10)
		_frame.draw_rect(inner, Style.METAL)
		# Plates with seams and rivets, and a hazard strip along the playfield's edge.
		# Two plates per side, the seam low down out of the text's way, rivets at the corners.
		var seam := inner.position.y + inner.size.y * 0.82
		_frame.draw_line(Vector2(inner.position.x, seam), Vector2(inner.end.x, seam), Style.FRAME, 2.0)
		for y in [inner.position.y + 12, seam - 12, seam + 12, inner.end.y - 12]:
			for x in [inner.position.x + 12, inner.end.x - 12]:
				_frame.draw_circle(Vector2(x, y), 3.0, Style.RIVET)
		var edge_x := r.end.x - 10 if r.position.x == 0 else r.position.x + 2
		_frame.draw_rect(Rect2(edge_x, 0, 8, size.y), Style.HAZARD.darkened(0.35))
		for k in int(size.y / 24.0) + 1:
			_frame.draw_colored_polygon(PackedVector2Array([Vector2(edge_x, k * 24), Vector2(edge_x + 8, k * 24 - 8), Vector2(edge_x + 8, k * 24 + 4), Vector2(edge_x, k * 24 + 12)]), Style.FRAME.lightened(0.05))


func _text(c: CanvasItem, at: Vector2, text: String, size_px: float, colour: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(Style.font(bold), at, text, align, width, Style.px(size_px), colour)


func _draw_hud() -> void:
	if world == null:
		return
	var rects := _panel_rects()
	var l: Rect2 = rects[0].grow(-28)
	var r: Rect2 = rects[1].grow(-28)
	var records := get_tree().root.get_node_or_null("Records")
	var best: int = maxi(records.best() if records != null else 0, world.score)
	var y := l.position.y + 34
	_text(_hud, Vector2(l.position.x, y), "SCRAPWING", 26, Style.ACCENT, true)
	y += 56
	_text(_hud, Vector2(l.position.x, y), "SCORE", 18, Style.MUTED)
	y += 40
	_text(_hud, Vector2(l.position.x, y), Style.thousands(world.score), 34, Style.TEXT, true)
	y += 44
	_text(_hud, Vector2(l.position.x, y), "HIGH SCORE", 18, Style.MUTED)
	y += 30
	_text(_hud, Vector2(l.position.x, y), Style.thousands(best), 24, Style.GOLD, true)
	y += 56
	_text(_hud, Vector2(l.position.x, y), "STAGE %d" % int(world.stage.number), 18, Style.MUTED)
	y += 28
	_text(_hud, Vector2(l.position.x, y), str(world.stage.name), 22, Style.TEXT, true)
	y += 16
	_hud.draw_rect(Rect2(l.position.x, y, l.size.x, 10), Style.FRAME)
	_hud.draw_rect(Rect2(l.position.x, y, l.size.x * world.progress(), 10), Style.ACCENT)
	y += 52
	_text(_hud, Vector2(l.position.x, y), "SHIPS", 18, Style.MUTED)
	y += 14
	for i in mini(world.lives, 8):
		_icon_ship(Vector2(l.position.x + 18 + i * 34, y + 20))
	y += 62
	_text(_hud, Vector2(l.position.x, y), "BOMBS", 18, Style.MUTED)
	y += 14
	for i in world.bombs:
		_icon_bomb(Vector2(l.position.x + 16 + i * 32, y + 18))
	# Right: the weapons.
	var weapon_index := World.WEAPONS.find(world.weapon)
	var colour: Color = Style.WEAPON[weapon_index]
	y = r.position.y + 34
	_text(_hud, Vector2(r.position.x, y), "WEAPON", 18, Style.MUTED)
	y += 34
	_text(_hud, Vector2(r.position.x, y), Style.WEAPON_NAMES[weapon_index].to_upper(), 30, colour, true)
	y += 14
	_pips(Vector2(r.position.x, y), world.level, 8, colour, r.size.x)
	y += 56
	_text(_hud, Vector2(r.position.x, y), "SUB-WEAPON", 18, Style.MUTED)
	y += 32
	if world.sub == "":
		_text(_hud, Vector2(r.position.x, y), "None yet", 22, Style.MUTED)
		y += 14
	else:
		_text(_hud, Vector2(r.position.x, y), str(Style.SUB_NAMES[world.sub]), 22, Style.TEXT, true)
		y += 14
		_pips(Vector2(r.position.x, y), world.sub_level, 4, Style.DART, r.size.x)
	y += 56
	_text(_hud, Vector2(r.position.x, y), "NEXT MEDAL", 18, Style.MUTED)
	y += 32
	_text(_hud, Vector2(r.position.x, y), Style.thousands(world.next_medal()), 24, Style.GOLD, true)
	y += 50
	_text(_hud, Vector2(r.position.x, y), str(DB.difficulty(difficulty).get("name", "")).to_upper(), 18, Style.MUTED)
	if world.continues > 0:
		y += 28
		_text(_hud, Vector2(r.position.x, y), "CONTINUES %d" % world.continues, 18, Style.MUTED)


func _pips(at: Vector2, lit: int, count: int, colour: Color, width: float) -> void:
	var w := minf(26.0, (width - (count - 1) * 4.0) / count)
	for i in count:
		_hud.draw_rect(Rect2(at.x + i * (w + 4.0), at.y, w, 16), colour if i < lit else Style.FRAME)


func _icon_ship(c: Vector2) -> void:
	var t := Art.tex("player")
	if t != null:
		var n := Art.frames("player")
		var fw := t.get_width() / float(n)
		_hud.draw_texture_rect_region(t, Rect2(c - Vector2(15, 15), Vector2(30, 30)), Rect2(fw * (n / 2), 0, fw, t.get_height()))
	else:
		_hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(12, 12), c + Vector2(-12, 12)]), Style.ACCENT)


func _icon_bomb(c: Vector2) -> void:
	var t := Art.tex("pickup_bomb")
	if t != null:
		_hud.draw_texture_rect(t, Rect2(c - Vector2(14, 14), Vector2(28, 28)), false)
	else:
		_hud.draw_circle(c, 11.0, Style.HAZARD)


func _draw_overlay() -> void:
	for b: Dictionary in _banners:
		var a := clampf(minf(b.age * 4.0, (b.life - b.age) * 3.0), 0.0, 1.0)
		var blink: bool = b.text == "WARNING" and not Style.calm() and int(b.age * 4.0) % 2 == 1
		var col: Color = b.colour
		if blink:
			col = col.darkened(0.4)
		_overlay.draw_rect(Rect2(0, 250, FIELD.x, 120 if b.sub != "" else 80), Color(0, 0, 0, 0.45 * a))
		_text(_overlay, Vector2(0, 310), b.text, 48, Color(col, a), true, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x)
		if b.sub != "":
			_text(_overlay, Vector2(0, 352), b.sub, 22, Color(Style.TEXT, a), false, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x)
	for p: Dictionary in _pops:
		var a2 := clampf((1.0 - p.age) * 2.0, 0.0, 1.0)
		_text(_overlay, p.pos + Vector2(-100, 0), p.text, 18, Color(p.colour, a2), true, HORIZONTAL_ALIGNMENT_CENTER, 200)
	# The first seconds: how to fly.
	if world != null and not attract and world.time < 7.0 and world.continues == 0:
		var a3 := clampf((7.0 - world.time) * 1.5, 0.0, 1.0)
		_text(_overlay, Vector2(0, 470), "Move the mouse to fly", 22, Color(Style.TEXT, a3), true, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x)
		_text(_overlay, Vector2(0, 500), "Left click: bomb   ·   Right click: pause", 20, Color(Style.MUTED, a3), false, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x)
