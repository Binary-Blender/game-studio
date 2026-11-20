extends Node3D
## Return to Sender, first playable: Depot Seven. Walk the yard, read the sign,
## meet Howie. The diorama is built in code for now; it moves into hand-placed
## scenes once the art is final.
##
## Run with `-- --demo` to have Stamp walk to Howie and start talking on its
## own (used for screenshots and smoke tests).

const Cutout := preload("res://scripts/cutout.gd")
const Player := preload("res://scripts/player.gd")
const DialogueBox := preload("res://scripts/dialogue_box.gd")

const HORIZON := Color("b98a68")
const INK := Color("201a15")
const PAPER := Color("ece2cb")

var player: Node3D
var camera: Camera3D
var dialogue: CanvasLayer
var party: Array = ["STAMP"]
## Things Stamp can walk up to: {name, pos, radius, verb, lines, height, after}
var interactables: Array = []
var player_blockers: Array = []   # spots Stamp walks around, not through

var _nearest: Dictionary = {}
var _prompt: Label3D
var _ash: CPUParticles3D
var _party_label: Label
var _toast: Label
var _font := SystemFont.new()
var _demo := false
var _demo_time := 0.0


func _ready() -> void:
	_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	_font.font_weight = 600
	_demo = OS.get_cmdline_user_args().has("--demo")
	_setup_input()
	_build_environment()
	_build_ground()
	_build_backdrop()
	_build_yard()
	_build_player()
	_build_ui()


func _setup_input() -> void:
	# Defaults live in code so a fresh checkout plays; the editor's Input Map can override.
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_ENTER, KEY_SPACE], "quit": [KEY_ESCAPE],
	}
	var pads := {
		"move_left": [JOY_BUTTON_DPAD_LEFT], "move_right": [JOY_BUTTON_DPAD_RIGHT],
		"move_up": [JOY_BUTTON_DPAD_UP], "move_down": [JOY_BUTTON_DPAD_DOWN],
		"interact": [JOY_BUTTON_A], "quit": [JOY_BUTTON_BACK],
	}
	var sticks := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		for key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for button in pads[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
		if sticks.has(action):
			var event := InputEventJoypadMotion.new()
			event.axis = sticks[action][0]
			event.axis_value = sticks[action][1]
			InputMap.action_add_event(action, event)


# --- the world ----------------------------------------------------------------

func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("27313c")
	sky_material.sky_horizon_color = HORIZON
	sky_material.ground_horizon_color = HORIZON
	sky_material.ground_bottom_color = Color("3b302a")
	sky_material.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8e8f97")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("9c8b80")
	env.fog_density = 0.011
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	# Low evening sun from the front right, so shadows fall back across the yard.
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe0bd")
	sun.light_energy = 0.95
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 40.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)


func _build_ground() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.015
	noise.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.set_color(0, Color("231f1c"))
	ramp.set_color(1, Color("6a5a4c"))
	ramp.add_point(0.55, Color("3f3630"))
	var texture := NoiseTexture2D.new()
	texture.width = 512
	texture.height = 512
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	texture.generate_mipmaps = true

	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.roughness = 1.0
	material.uv1_scale = Vector3(18, 8, 1)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var plane := PlaneMesh.new()
	plane.size = Vector2(150, 70)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = material
	ground.position = Vector3(5, 0, -20)
	add_child(ground)


func _build_backdrop() -> void:
	# Far to near: the Halo and the sun (no fog: they're above the haze), then
	# the dead city and the scrap heaps fading into it.
	_place("halo.svg", 26.0, Vector3(5, -7, -95), false, true, false)
	_place("sun.svg", 13.0, Vector3(19, 2, -82), false, true, false)
	_place("skyline_far.svg", 9.0, Vector3(-18, 0, -45), false)
	Cutout.set_mirrored(_place("skyline_far.svg", 9.0, Vector3(27, 0, -45), false), true)
	_place("skyline_near.svg", 5.0, Vector3(-12, 0, -26))
	Cutout.set_mirrored(_place("skyline_near.svg", 5.0, Vector3(28, 0, -26)), true)
	_place("scrap_heaps.svg", 4.5, Vector3(-12, 0, -14))
	Cutout.set_mirrored(_place("scrap_heaps.svg", 4.5, Vector3(17, 0, -14)), true)

	_ash = CPUParticles3D.new()
	_ash.amount = 260
	_ash.lifetime = 10.0
	_ash.preprocess = 10.0
	_ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ash.emission_box_extents = Vector3(16, 5, 8)
	_ash.direction = Vector3(1, -0.3, 0)
	_ash.spread = 25.0
	_ash.initial_velocity_min = 0.2
	_ash.initial_velocity_max = 0.6
	_ash.gravity = Vector3(0.15, -0.25, 0)
	var flake := QuadMesh.new()
	flake.size = Vector2(0.035, 0.035)
	var flake_material := StandardMaterial3D.new()
	flake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake_material.albedo_color = Color(0.86, 0.82, 0.76, 0.8)
	flake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake.material = flake_material
	_ash.mesh = flake
	add_child(_ash)


func _build_yard() -> void:
	_place("depot.svg", 5.5, Vector3(-6, 0, -4.6))
	_place("fence.svg", 2.0, Vector3(-13.5, 0, -3.4))
	_place("fence.svg", 2.0, Vector3(2.5, 0, -4.0))
	_place("barrel.svg", 1.1, Vector3(-2.9, 0, -2.7))
	_place("barrel.svg", 1.1, Vector3(-2.2, 0, -3.1))
	_place("tires.svg", 1.3, Vector3(12.5, 0, -2.8))
	_place("barrel.svg", 1.1, Vector3(20.5, 0, 0.8))
	_place("titan_head.svg", 5.0, Vector3(17, 0, -5.8))
	_place("sign.svg", 2.2, Vector3(-1.4, 0, -1.8))
	Cutout.set_mirrored(_place("howie.svg", 2.9, Vector3(7, 0, -1.2)), true)   # facing the depot

	_add_interactable("sign", Vector3(-1.4, 0, -1.8), 1.8, 2.2, "Read", [
		["SIGN", "DEPOT SEVEN · POSTAL SERVICE"],
		["SIGN", "\"Neither rain nor ash nor war shall stay these couriers.\" Someone scratched out the word \"snow\" a long time ago."],
	])
	_add_interactable("depot", Vector3(-6, 0, -3.4), 2.6, 4.0, "Look", [
		["STAMP", "Depot Seven. Home. Fourteen thousand days since the last pickup."],
		["STAMP", "One parcel was left on the shelf. Addressed to Halo-3, Ring Deck Four. That's... up."],
	])
	_add_interactable("howie", Vector3(7, 0, -1.2), 2.7, 3.0, "Talk", [
		["HOWIE", "...Movement. Identify yourself."],
		["STAMP", "Courier Unit 7, Depot Seven. I have a parcel to deliver."],
		["HOWIE", "A courier. I have not seen a courier in thirty-eight years."],
		["HOWIE", "Delivery address?"],
		["STAMP", "Halo-3. Ring Deck Four."],
		["HOWIE", "...That is in the sky, little mailbox."],
		["HOWIE", "My targeting array is broken. I cannot hit what I aim at. So I stopped aiming."],
		["HOWIE", "But I can still walk. I will walk with you."],
	], _howie_joins)
	_add_interactable("titan", Vector3(17, 0, -4.6), 3.4, 5.0, "Look", [
		["STAMP", "A Foundry siege titan. Well, its head."],
		["STAMP", "One eye is still warm. Something inside is humming an anthem for a country that isn't there anymore."],
	])
	for spot in interactables:
		if spot.name in ["howie", "sign"]:
			player_blockers.append({"pos": spot.pos, "radius": 1.3 if spot.name == "howie" else 0.5})



func _build_player() -> void:
	player = Player.new()
	player.setup(Cutout.make(load("res://art/stamp.svg"), 1.55))
	player.position = Vector3(-5, 0, 0.3)
	player.bounds = Rect2(-13, -2.6, 36, 5.0)
	player.blockers = player_blockers
	add_child(player)

	camera = Camera3D.new()
	camera.fov = 40.0
	add_child(camera)
	_follow(1.0)

	_prompt = Label3D.new()
	_prompt.font = _font
	_prompt.font_size = 56
	_prompt.outline_size = 14
	_prompt.outline_modulate = INK
	_prompt.modulate = PAPER
	_prompt.pixel_size = 0.004
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.visible = false
	add_child(_prompt)


func _build_ui() -> void:
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.finished.connect(_on_dialogue_finished)

	var hud := CanvasLayer.new()
	add_child(hud)
	_party_label = _hud_label(18, PAPER)
	_party_label.position = Vector2(28, 22)
	hud.add_child(_party_label)
	_update_party()

	var help := _hud_label(14, Color(PAPER, 0.7))
	help.text = "Move  WASD / stick      Interact  E / A      Fullscreen  F11      Quit  Esc"
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = 28
	help.offset_top = -34
	hud.add_child(help)

	_toast = _hud_label(22, PAPER)
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_left = -300
	_toast.offset_right = 300
	_toast.offset_top = 90
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	hud.add_child(_toast)

	# Title card, then fade to play.
	var title := CanvasLayer.new()
	title.layer = 5
	add_child(title)
	var card := VBoxContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	card.offset_top = 120
	title.add_child(card)
	var name_label := _hud_label(64, PAPER)
	name_label.text = "RETURN TO SENDER"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(name_label)
	var where := _hud_label(20, PAPER)
	where.text = "Depot Seven.  Thirty-eight years after the evacuation."
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(where)
	var fade := create_tween()
	fade.tween_interval(3.5)
	fade.tween_property(card, "modulate:a", 0.0, 1.5)
	fade.tween_callback(title.queue_free)


# --- play ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_follow(delta)
	_ash.position = Vector3(camera.position.x, 4.0, -2.0)
	if _demo:
		_run_demo(delta)

	_nearest = {}
	if not dialogue.is_open():
		var best := INF
		for spot in interactables:
			var d: float = (player.position - spot.pos).length()
			if d < spot.radius and d < best:
				best = d
				_nearest = spot
	_prompt.visible = not _nearest.is_empty()
	if _prompt.visible:
		_prompt.text = "E  " + _nearest.verb
		_prompt.position = _nearest.pos + Vector3(0, _nearest.height + 0.35, 0.3)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("quit"):
		if dialogue.is_open():
			dialogue.visible = false
			player.frozen = false
		else:
			get_tree().quit()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)


## Talks to / reads whatever Stamp is next to, or moves the open dialogue on.
func interact() -> void:
	if dialogue.is_open():
		dialogue.advance()
	elif not _nearest.is_empty():
		player.frozen = true
		dialogue.set_meta("spot", _nearest)
		dialogue.open(_nearest.lines)


func _on_dialogue_finished() -> void:
	player.frozen = false
	var spot: Dictionary = dialogue.get_meta("spot", {})
	if spot.get("after") is Callable:
		spot.after.call(spot)


func _howie_joins(spot: Dictionary) -> void:
	if "HOWIE" in party:
		return
	party.append("HOWIE")
	_update_party()
	spot.lines = [["HOWIE", "Lead the way. I will try not to step on anything that is still alive."]]
	_show_toast("HOWIE joined the party")


func _follow(delta: float) -> void:
	var target := Vector3(clampf(player.position.x, -9, 19), 2.9, 8.5 + player.position.z * 0.35)
	camera.position = camera.position.lerp(target, clampf(delta * 3.0, 0.0, 1.0))
	camera.look_at(Vector3(camera.position.x, 1.9, player.position.z * 0.5))


## Scripted walk for screenshots and smoke tests: to Howie, talk, then head
## back toward the depot (which shows the paper turn).
func _run_demo(delta: float) -> void:
	_demo_time += delta
	player.auto_input = Vector2.ZERO
	if dialogue.is_open():
		if fmod(_demo_time, 0.9) < delta:
			interact()
	elif party.size() == 1:
		if _nearest.get("name", "") == "howie":
			interact()
		elif _demo_time > 1.0:
			player.auto_input = Vector2(1, -0.25)
	else:
		player.auto_input = Vector2(-1, 0.4)


# --- helpers ------------------------------------------------------------------

func _place(file: String, height: float, pos: Vector3, shaded := true, soft := false, fog := true) -> MeshInstance3D:
	var piece := Cutout.make(load("res://art/" + file), height, shaded, soft, fog)
	piece.position = pos
	add_child(piece)
	return piece


func _add_interactable(id: String, pos: Vector3, radius: float, height: float, verb: String, lines: Array, after = null) -> void:
	interactables.append({"name": id, "pos": pos, "radius": radius, "height": height,
		"verb": verb, "lines": lines, "after": after})


func _update_party() -> void:
	_party_label.text = "PARTY   " + "  ·  ".join(PackedStringArray(party))


func _show_toast(text: String) -> void:
	_toast.text = text
	var tween := create_tween()
	tween.tween_property(_toast, "modulate:a", 1.0, 0.3)
	tween.tween_interval(2.5)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


func _hud_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 8)
	return label
