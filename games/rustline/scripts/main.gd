extends Node2D
## The starting scene of a new Binary Blender game: a placeholder card that glides to
## wherever you click, and on-screen Fullscreen and Quit buttons (F11 and Esc are
## shortcuts for them). Everything works with the mouse alone. Replace it with the game.
##
## Demo arguments put the scene in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line:
##   --demo-at=640,360   place the hero

const SPEED := 480.0
const HERO_SIZE := Vector2(72, 96)

@onready var hero: ColorRect = $Hero
@onready var title: Label = $Title

## Where the hero is gliding to (its top-left corner).
var target := Vector2.ZERO


func _ready() -> void:
	title.text = ProjectSettings.get_setting("application/config/name", "My Game")
	hero.size = HERO_SIZE
	hero.position = (get_viewport_rect().size - HERO_SIZE) / 2.0
	target = hero.position
	_add_buttons()
	apply_args(OS.get_cmdline_user_args())


func _process(delta: float) -> void:
	hero.position = hero.position.move_toward(target, SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_at(event.position)
	elif event.is_action_pressed("toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed("back"):
		get_tree().quit()


## Sends the hero to a clicked point (its centre lands there), kept on the screen.
func click_at(point: Vector2) -> void:
	target = _clamped(point - HERO_SIZE / 2.0)


func _clamped(top_left: Vector2) -> Vector2:
	return top_left.clamp(Vector2.ZERO, get_viewport_rect().size - HERO_SIZE)


## Applies demo arguments; unknown ones are ignored so the launcher's own can pass through.
func apply_args(args: PackedStringArray) -> void:
	for arg in args:
		if arg.begins_with("--demo-at="):
			var xy := arg.trim_prefix("--demo-at=").split(",")
			if xy.size() == 2 and xy[0].is_valid_float() and xy[1].is_valid_float():
				hero.position = _clamped(Vector2(xy[0].to_float(), xy[1].to_float()))
				target = hero.position


func _add_buttons() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(get_viewport_rect().size.x - 300, 32)
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)
	var fullscreen := Button.new()
	fullscreen.text = "Fullscreen"
	fullscreen.custom_minimum_size = Vector2(130, 48)
	fullscreen.set_meta("shortcut", "toggle_fullscreen")
	fullscreen.pressed.connect(Settings.toggle_fullscreen)
	bar.add_child(fullscreen)
	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(130, 48)
	quit.set_meta("shortcut", "back")
	quit.pressed.connect(get_tree().quit)
	bar.add_child(quit)
