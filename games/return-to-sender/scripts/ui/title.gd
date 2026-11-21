extends Control
## Title screen (Game.TITLE_SCENE): a slow, living diorama at dusk (the city,
## the Halo, drifting ash, Stamp on one wheel looking up), the stamped logo,
## and New Game / Continue / Load / Settings / Quit.
##
## For screenshots: run this scene with `-- --ui-demo <what>`, where <what> is
## title, settings, controls, load, pause:<party|items|parts|chips|log|save|settings|quit>
## (add a 4, e.g. pause:party4, for the four-robot Chapter 3 party with Pick),
## shop[:sell|confirm|bought|poor], or flash (the HUD's red damage flash).
## Add +large for the large-text setting.

const UI := preload("res://scripts/ui/theme.gd")
const Logo := preload("res://scripts/ui/logo.gd")
const SaveMenu := preload("res://scripts/ui/save_menu.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const PAUSE_SCENE := "res://scenes/ui/pause_menu.tscn"
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const CREDITS_SCENE := "res://scenes/ui/credits.tscn"
const SHOP_SCENE := "res://scenes/ui/shop.tscn"

var menu_buttons: Array = []
var overlay: Control

var _layers: Array = []     # [control, drift px, speed]
var _stamp: TextureRect
var _menu: VBoxContainer
var _time := 0.0
var _demo_save_written := false


func _ready() -> void:
	theme = UI.build()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_diorama()
	_build_front()
	Audio.music("title")
	var demo := _demo_arg()
	if demo != "":
		_run_demo.call_deferred(demo)
	else:
		_focus_menu.call_deferred()


# --- the diorama -------------------------------------------------------------------

func _build_diorama() -> void:
	var sky := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("27313c"))
	grad.set_color(1, Color("d79a63"))
	grad.add_point(0.55, Color("9a6a4c"))
	var sky_tex := GradientTexture2D.new()
	sky_tex.gradient = grad
	sky_tex.fill_to = Vector2(0, 1)
	sky_tex.width = 8
	sky_tex.height = 256
	sky.texture = sky_tex
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sky)

	_layer("sun", "res://art/sun.svg", Rect2(0.60, 0.16, 0.22, 0.40), 6.0, 0.05, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, Color(1, 1, 1, 0.95))
	_layer("halo", "res://art/halo.svg", Rect2(-0.1, 0.02, 1.2, 0.55), 10.0, 0.03, TextureRect.STRETCH_SCALE, Color(1, 1, 1, 0.9))
	_layer("skyline_far", "res://art/skyline_far.svg", Rect2(-0.1, 0.44, 1.2, 0.34), 22.0, 0.04, TextureRect.STRETCH_SCALE, Color(0.86, 0.8, 0.8, 0.92))
	_layer("skyline_near", "res://art/skyline_near.svg", Rect2(-0.12, 0.60, 1.24, 0.26), 34.0, 0.05, TextureRect.STRETCH_SCALE, Color(0.78, 0.68, 0.62))
	_layer("titan_head", "res://art/titan_head.svg", Rect2(0.36, 0.60, 0.26, 0.28), 44.0, 0.05, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, Color(0.72, 0.62, 0.56))
	_layer("scrap_heaps", "res://art/scrap_heaps.svg", Rect2(-0.12, 0.70, 1.24, 0.26), 50.0, 0.06, TextureRect.STRETCH_SCALE, Color(0.62, 0.54, 0.5))

	var ground := ColorRect.new()
	ground.color = Color("3b302a")
	_anchor(ground, Rect2(0, 0.9, 1, 0.1))
	add_child(ground)

	_stamp = _layer("stamp", "res://art/stamp.svg", Rect2(0.70, 0.50, 0.17, 0.42), 0.0, 0.0, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, Color(1, 1, 1))
	if _stamp:
		_stamp.flip_h = true   # facing the logo and the Halo

	var ash := CPUParticles2D.new()
	ash.amount = 140
	ash.lifetime = 14.0
	ash.preprocess = 14.0
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(900, 30)
	ash.position = Vector2(640, -40)
	ash.direction = Vector2(0.4, 1)
	ash.spread = 20.0
	ash.initial_velocity_min = 18.0
	ash.initial_velocity_max = 40.0
	ash.gravity = Vector2(6, 8)
	ash.scale_amount_min = 1.5
	ash.scale_amount_max = 3.5
	ash.color = Color(0.92, 0.88, 0.8, 0.65)
	add_child(ash)

	var vignette := TextureRect.new()
	var vg := Gradient.new()
	vg.set_color(0, Color(0, 0, 0, 0))
	vg.set_color(1, Color(0.05, 0.03, 0.02, 0.6))
	var vt := GradientTexture2D.new()
	vt.gradient = vg
	vt.fill = GradientTexture2D.FILL_RADIAL
	vt.fill_from = Vector2(0.5, 0.45)
	vt.fill_to = Vector2(1.05, 1.05)
	vignette.texture = vt
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vignette.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(vignette)


## One cut-paper layer: anchored by a rect in screen fractions, drifting
## sideways by `drift` px. Prefers final art from the manifests.
func _layer(art: String, fallback: String, rect: Rect2, drift: float, speed: float, stretch: int, tint: Color) -> TextureRect:
	var tex := UI.art_texture(art, fallback)
	if tex == null:
		return null
	var layer := TextureRect.new()
	layer.texture = tex
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = stretch
	layer.modulate = tint
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	_anchor(layer, rect)
	add_child(layer)
	if drift > 0.0:
		_layers.append([layer, drift, speed, layer.offset_left])
	return layer


func _anchor(c: Control, r: Rect2) -> void:
	c.anchor_left = r.position.x
	c.anchor_top = r.position.y
	c.anchor_right = r.end.x
	c.anchor_bottom = r.end.y
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


func _process(delta: float) -> void:
	_time += delta
	for entry in _layers:
		var c: Control = entry[0]
		var x: float = sin(_time * TAU * entry[2]) * entry[1]
		c.offset_left = x
		c.offset_right = x
	if _stamp:
		var bob := absf(sin(_time * 1.6)) * -6.0
		_stamp.offset_top = bob
		_stamp.offset_bottom = bob
		_stamp.rotation_degrees = sin(_time * 0.8) * 1.2


# --- logo and menu ---------------------------------------------------------------------

func _build_front() -> void:
	var logo: Control = Logo.new()
	logo.position = Vector2(64, 46)
	add_child(logo)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 9)
	_menu.anchor_top = 1.0
	_menu.anchor_bottom = 1.0
	_menu.offset_left = 92
	_menu.offset_top = -356
	_menu.offset_bottom = -40
	add_child(_menu)
	var tilts := [-1.4, 0.9, -0.6, 1.2, -0.8, 1.0]
	var entries := [["New Game", _new_game], ["Continue", _continue], ["Load", _open_load],
		["Settings", _open_settings], ["Credits", _credits], ["Quit", _quit]]
	if OS.has_feature("web"):
		entries.pop_back()   # a browser tab can't quit; the player just closes it
	for i in entries.size():
		var b := UI.button(entries[i][0], 22, 300)
		b.custom_minimum_size.y = 44
		b.pressed.connect(entries[i][1])
		_menu.add_child(UI.tilted(b, tilts[i]))
		menu_buttons.append(b)
	refresh_saves()

	var footer := UI.label("Binary Blender  ·  v%s" % ProjectSettings.get_setting("application/config/version", "0.1"), 14, UI.PAPER)
	footer.add_theme_color_override("font_outline_color", UI.INK)
	footer.add_theme_constant_override("outline_size", 5)
	footer.anchor_left = 1.0
	footer.anchor_right = 1.0
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_left = -260
	footer.offset_right = -24
	footer.offset_top = -36
	footer.offset_bottom = -12
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(footer)


## Continue and Load only when there is something to load.
func refresh_saves() -> void:
	var any_save := UI.newest_slot() > 0
	menu_buttons[1].disabled = not any_save
	menu_buttons[2].disabled = not any_save


## Focus Continue when there's a save, else New Game. Disabled entries can't
## take focus at all, so the cursor skips them.
func _focus_menu() -> void:
	for b in menu_buttons:
		b.focus_mode = FOCUS_NONE if b.disabled else FOCUS_ALL
	var target: Button = menu_buttons[1] if not menu_buttons[1].disabled else menu_buttons[0]
	target.grab_focus()


func _new_game() -> void:
	Audio.sfx("confirm")
	Audio.music("none", 1.5)
	Game.new_game()


func _continue() -> void:
	var slot := UI.newest_slot()
	if slot > 0:
		Audio.sfx("confirm")
		Game.load_game(slot)


func _open_load() -> void:
	var menu: Control = SaveMenu.new()
	menu.mode = "load"
	_open_overlay(menu)
	menu.focus_first()


func _open_settings() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = UI.DIM
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.add_child(center)
	var panel: PanelContainer = SettingsPanel.new()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.add_theme_stylebox_override("panel", UI.card(UI.PAPER, UI.INK, 9, 28))
	center.add_child(UI.tilted(panel, 0.6))
	panel.closed.connect(_close_overlay)
	_open_overlay(holder, false)


func _open_overlay(node: Control, connect_closed := true) -> void:
	_close_overlay(false)
	for b in menu_buttons:
		b.focus_mode = FOCUS_NONE   # keep keyboard focus inside the overlay
	overlay = node
	if connect_closed:
		node.closed.connect(_close_overlay)
	add_child(node)


func _close_overlay(refocus := true) -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	if refocus:
		_focus_menu()


func _credits() -> void:
	Audio.sfx("confirm")
	get_tree().change_scene_to_file.call_deferred(CREDITS_SCENE)


func _quit() -> void:
	get_tree().quit()


# --- screenshot demos ------------------------------------------------------------------------

func _demo_arg() -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--ui-demo")
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""


func _run_demo(what: String) -> void:
	const Settings := preload("res://scripts/ui/settings.gd")
	if what.ends_with("+large"):
		Settings.set_value("text_size", "large")   # in memory only, never saved
		what = what.trim_suffix("+large")
	if what.begins_with("pause") or what == "load":
		_seed_demo_state()
	if what.ends_with("4") or what.begins_with("shop"):
		seed_chapter3_demo()
		what = what.trim_suffix("4")
	match what.get_slice(":", 0):
		"settings":
			_open_settings()
		"controls":
			_open_settings()
			await get_tree().process_frame
			overlay.find_children("*", "PanelContainer", true, false)[0].show_controls()
		"load":
			_open_load()
		"pause":
			var menu: CanvasLayer = load(PAUSE_SCENE).instantiate()
			add_child(menu)
			var tab := what.get_slice(":", 1).to_upper()
			if tab == "LOG":
				seed_log_demo()
			await get_tree().process_frame
			if tab in PauseMenu.TABS:
				menu.tab_buttons[PauseMenu.TABS.find(tab)].grab_focus()
			if tab == "LOG":   # into the list, then down to the first delivered one (stamped)
				await get_tree().create_timer(0.7).timeout
				menu._focus_content()
				var page: Control = menu._content.get_child(menu._content.get_child_count() - 1)
				var done: Array = page.entries.filter(func(e): return e.done)
				if not done.is_empty():
					await get_tree().create_timer(0.5).timeout
					page.rows[page.entries.find(done[0])].grab_focus()
		"shop":
			_demo_shop(what.get_slice(":", 1) if what.contains(":") else "")
		"flash":   # the field HUD's red damage flash, over and over
			var hud: CanvasLayer = load("res://scripts/world/hud.gd").new()
			add_child(hud)
			hud.fade_in(0.01)
			while is_inside_tree():
				await get_tree().create_timer(0.3).timeout
				Audio.sfx("mine_blast")
				hud.flash_damage()
				await get_tree().create_timer(1.5).timeout
		_:
			_focus_menu()


## A believable mid-game state for screenshots. Writes a save to an empty slot 1
## only, and removes it again when the demo ends.
func _seed_demo_state() -> void:
	seed_demo_state()
	if not Game.has_save(1):
		Game.save_game(1)
		_demo_save_written = true
	refresh_saves()


## Chapter 2 party with a damaged Stamp, a fitted part, chips and spare kit.
static func seed_demo_state() -> void:
	Game.party = ["stamp", "howie", "mercy"]
	Game.robots = {
		"stamp": {"integrity": 9, "heat": 0, "parts": {"tool": "magnet_hand"}},
		"howie": {"integrity": -1, "heat": 0, "parts": {"chassis": "reinforced_chassis"}},
		"mercy": {"integrity": -1, "heat": 0, "parts": {}},
	}
	Game.items = {"oil_can": 3, "grease_tin": 1, "spare_cell": 2, "coolant": 2, "patch_kit": 1, "scrap_bomb": 2,
		"steel_knuckle": 1, "scope_lens": 1, "med_sensor": 1, "deep_cell": 1,
		"chip_first_strike": 1, "chip_counter": 1, "chip_gnaw": 1, "chip_thick_plating": 1, "chip_triage_protocol": 1}
	Game.chips_installed = ["chip_first_strike"]
	Game.scrap = 140
	Game.progress = {"level": 4, "xp": 9, "memory_bonus": 1}
	Game.charge = 6
	Game.playtime = 3120.0
	Game.area_id = "maple_lane"
	var rules := UI.rules()
	if rules and rules.has_method("ensure_full"):
		rules.ensure_full()
	Game.robots["stamp"]["integrity"] = 9
	Game.charge = 6


## The Chapter 3 party: Pick joins, Howie learns to wade. Pick's data is made
## up here until battle's party.json has it (tests use this too).
static func seed_chapter3_demo() -> void:
	seed_demo_state()
	if not DB.party.has("pick"):
		DB.party["pick"] = {"name": "PICK", "title": "Salvage Crab S-5", "class": "Rogue", "art": "pick",
			"color": "#b8643a", "blurb": "A salvage crab. Haggles over everything and pockets the rest.",
			"base": {"integrity": 18, "power": 3, "plating": 1, "speed": 9, "heat_cap": 9},
			"growth": {"integrity": 2.5, "power": 0.5, "plating": 0.2, "speed": 0.6, "heat_cap": 0.4},
			"skills": [], "field": "dig", "slots": ["chassis", "tool", "sensor", "cell"]}
	if DB.party.has("howie") and !(DB.party.howie.get("field") is Array):
		DB.party.howie["field"] = ["smash", "wade"]
	Game.party = ["stamp", "howie", "mercy", "pick"]
	Game.robots["pick"] = {"integrity": -1, "heat": 0, "parts": {"chassis": "rubber_tread", "tool": "magnet_hand", "sensor": "scope_lens", "cell": "deep_cell"}}
	Game.robots["mercy"]["parts"] = {"sensor": "med_sensor"}
	Game.items["gift_card"] = 2
	Game.scrap = 186
	Game.area_id = "mall_atrium"
	var rules := UI.rules()
	if rules and rules.has_method("ensure_full"):
		rules.ensure_full()
	Game.robots["stamp"]["integrity"] = 9


## A Courier's Log to look at: story's deliveries.json with every delivery
## started and every other one done, or the built-in stand-in if there's no file
## yet. Also puts any key items in the satchel. In memory only.
static func seed_log_demo() -> void:
	const CourierLog := preload("res://scripts/ui/courier_log.gd")
	var data := CourierLog.data()
	if data.is_empty():
		CourierLog.fixture = CourierLog.demo_data()
		CourierLog.seed_demo_flags()
	else:
		var i := 0
		for id in data:
			var entry: Dictionary = data[id]
			for key in ["start_flag", "done_flag"]:
				var flag := str(entry.get(key, ""))
				if flag != "" and not flag.begins_with("!") and (key == "start_flag" or i % 2 == 1):
					Game.flags[flag] = true
			i += 1
	if not DB.items.has("sealed_orders"):   # a stand-in until battle's items.json has it
		DB.items["sealed_orders"] = {"name": "Sealed Orders", "description": "Orders for the Other Line.", "price": 0, "key": true}
	for id in DB.items:
		if DB.items[id] is Dictionary and DB.items[id].get("key", false):
			Game.items[id] = 1


## A demo shop: data/shops.json's customer_service if there is one, else a
## made-up counter of Chapter 1-2 stock.
static func demo_shop_data() -> Dictionary:
	const Shop := preload("res://scripts/ui/shop.gd")
	var info := Shop.shop_info("customer_service")
	if info.stock.is_empty():
		info = {"name": "Valued Customer Service", "keeper": "valued_customer_portrait",
			"greeting": "Welcome back, Valued Customer! We missed you. We have always been watching... for your return!",
			"stock": ["oil_can", "mega_oil", "spare_cell", "coolant", "patch_kit", "scrap_bomb", "smoke_flare",
				"rubber_tread", "steel_knuckle", "cooling_fins", "mall_soda", "foam_patch", "cart_wheel"]}
	return info


func _demo_shop(step: String) -> void:
	var shop: CanvasLayer = load(SHOP_SCENE).instantiate()
	shop.shop_id = "customer_service"
	shop.shop_data = demo_shop_data()
	if step == "poor":
		Game.scrap = 8
	add_child(shop)
	await get_tree().process_frame
	await get_tree().process_frame
	match step:
		"sell":
			shop.set_mode("sell")
		"confirm", "bought":
			var id := "mega_oil" if step == "confirm" else "oil_can"
			shop.list_buttons[shop.listed().find(id)].grab_focus()
			await get_tree().process_frame
			shop.change_qty(1)
			await get_tree().create_timer(0.4).timeout
			shop._on_row_pressed(id)
		"poor":
			shop.list_buttons[1].grab_focus()
			await get_tree().create_timer(0.4).timeout
			shop._on_row_pressed(shop.listed()[1])


func _exit_tree() -> void:
	if _demo_save_written:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game._slot_path(1)))
