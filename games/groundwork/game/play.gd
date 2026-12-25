extends Node
## Runs a site: moves the sim on in even ticks, however fast the screen draws, and shows it.

const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")
const World := preload("res://game/world.gd")

var site := Site.new()
var world := World.new()
var running := true
var speed := 1

var _over := 0.0


func setup(spec: Dictionary, timed: bool) -> void:
	site.setup(spec, timed)
	add_child(world)
	world.setup(site)


## Seconds of site time for each second on the clock: falling walls keep up with it.
func set_speed(k: int) -> void:
	speed = k
	Engine.physics_ticks_per_second = 60 * mini(k, 4)
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	if running:
		_over += dt * speed
		var n := 0
		while _over >= Defs.TICK:
			_over -= Defs.TICK
			n += 1
			if n > 5:                     # a slow PC runs the site slower, not further behind
				_over = 0.0
				break
			site.step()
			world.tick()
	world.show_at(_over / Defs.TICK, dt * speed if running else 0.0)


func _exit_tree() -> void:
	running = false
	set_process(false)
	site.close.call_deferred()
	Engine.physics_ticks_per_second = 60
