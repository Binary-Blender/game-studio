extends RefCounted
## One robot in a fight, crew or enemy: plain data the simulation (scripts/sim/sim.gd)
## changes each tick and the view reads. Positions are metres on the floor: x across,
## y deep (the view puts y on its z axis).

const CREW := 0
const ENEMY := 1

enum Stance { AGGRESSIVE, DEFENSIVE, HOLD, FOLLOW }
const STANCE_NAMES := ["Aggressive", "Defensive", "Hold", "Follow"]

var id := 0
var side := CREW
## chassis id (crew) or enemy id
var kind := ""
var name := ""
var role := ""
var pos := Vector2.ZERO
var facing := Vector2.RIGHT
var radius := 0.45
var hp := 100.0
var max_hp := 100.0
var armour := 0.0
var speed := 3.0
var damage := 10.0
var attack_range := 1.5
var attack_cooldown := 1.0
## seconds until the next basic attack
var attack_wait := 0.0
## a ranged enemy's preferred distance
var keep := 0.0

## ability id -> seconds left on its cooldown
var cooldowns := {}
var abilities: Array = []

var stance := Stance.DEFENSIVE
## Hold's spot
var hold_at := Vector2.ZERO
## true while the player drives this robot
var controlled := false
## the player's order for a controlled robot: {} (none), {"move": Vector2} or {"attack": id}
var order := {}

## the unit it's fighting (id), or -1
var target := -1
## where it's walking to this tick (set by the AI)
var goal := Vector2.ZERO
var has_goal := false
## seconds of taunt left, and who taunted
var taunted_by := -1
var taunt_left := 0.0
var brace_left := 0.0
var brace_factor := 1.0
## seconds since it was last hit, and by whom (Follow fights back)
var since_hit := 99.0
var last_hit_by := -1
## A short reason for what it's doing, shown on hover ("guarding Gunner").
var doing := ""
## seconds since it last moved, for the view's walk cycle
var moving := false


func alive() -> bool:
	return hp > 0.0


func is_ranged() -> bool:
	return attack_range > 2.5


func hp_frac() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0
