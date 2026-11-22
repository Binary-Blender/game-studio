extends Node2D
## The starting scene of a new Binary Blender game: a placeholder card you can move
## with WASD, the arrows, the d-pad or the left stick. F11 toggles fullscreen; Esc
## (or B) quits until the game has its own pause menu. Replace it with the game.
##
## Demo arguments put the scene in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line:
##   --demo-at=640,360   place the hero

const SPEED := 360.0
const HERO_SIZE := Vector2(72, 96)

@onready var hero: ColorRect = $Hero
@onready var title: Label = $Title


func _ready() -> void:
	title.text = ProjectSettings.get_setting("application/config/name", "My Game")
	hero.size = HERO_SIZE
	hero.position = (get_viewport_rect().size - HERO_SIZE) / 2.0
	apply_args(OS.get_cmdline_user_args())


func _process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	move_hero(direction * SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed("back"):
		get_tree().quit()


## Moves the hero, keeping it on the screen.
func move_hero(step: Vector2) -> void:
	var limit := get_viewport_rect().size - HERO_SIZE
	hero.position = (hero.position + step).clamp(Vector2.ZERO, limit)


## Applies demo arguments; unknown ones are ignored so the launcher's own can pass through.
func apply_args(args: PackedStringArray) -> void:
	for arg in args:
		if arg.begins_with("--demo-at="):
			var xy := arg.trim_prefix("--demo-at=").split(",")
			if xy.size() == 2 and xy[0].is_valid_float() and xy[1].is_valid_float():
				hero.position = Vector2.ZERO
				move_hero(Vector2(xy[0].to_float(), xy[1].to_float()))
