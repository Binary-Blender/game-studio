extends RefCounted
## The crew wins on its own (pillar 1): with no player input, on its default stances
## and on Aggressive, it clears the prototype room from several seeds, in reasonable
## time, without losing anyone on most of them. Prints each fight's numbers.

const Sim := preload("res://scripts/sim/sim.gd")
const Unit := preload("res://scripts/sim/unit.gd")

const CREW := ["bulwark", "gunner", "mender"]
const SEEDS := [1, 2, 3, 4, 5, 6]


func run(t) -> void:
	stances(t)
	for stance: int in [Unit.Stance.DEFENSIVE, Unit.Stance.AGGRESSIVE]:
		var wins := 0
		var clean := 0
		for seed: int in SEEDS:
			var sim := fight(seed, stance)
			var downs := sim.events_seen_down
			if sim.result == "won":
				wins += 1
			if downs == 0:
				clean += 1
			print("  %s seed %d: %s in %.0f s, crew hp %s, %d downed" % [Unit.STANCE_NAMES[stance], seed, sim.result if sim.result else "unfinished", sim.time,
				sim.crew().map(func(u: Unit) -> int: return int(u.hp)), downs])
		t.check(wins == SEEDS.size(), "%s: the crew wins every seed on its own (%d of %d)" % [Unit.STANCE_NAMES[stance], wins, SEEDS.size()])
		t.check(clean * 2 >= SEEDS.size(), "%s: nobody is wrecked in most fights (%d of %d)" % [Unit.STANCE_NAMES[stance], clean, SEEDS.size()])


## A whole fight with no input; counts the robots wrecked along the way.
static func fight(seed: int, stance: int) -> Sim:
	var sim := Sim.new()
	sim.setup("foundry_hall", CREW, seed)
	for u: Unit in sim.crew():
		sim.set_stance(u, stance)
	var downs := 0
	for i in int(240.0 / Sim.TICK):
		sim.step()
		for e: Dictionary in sim.events:
			if e["type"] == "down" and sim.unit(e["unit"]).side == Unit.CREW:
				downs += 1
		sim.events.clear()
		if sim.result != "":
			break
	sim.events_seen_down = downs
	return sim


## Hold keeps a robot on its spot; Follow keeps it near the robot you drive.
static func stances(t) -> void:
	var sim := Sim.new()
	sim.setup("foundry_hall", CREW, 2)
	var bulwark: Unit = sim.crew()[0]
	sim.set_stance(bulwark, Unit.Stance.HOLD)
	var gunner: Unit = sim.crew()[1]
	sim.set_controlled(gunner, true)
	sim.order_move(gunner, Vector2(6, 4))
	var mender: Unit = sim.crew()[2]
	sim.set_stance(mender, Unit.Stance.FOLLOW)
	var worst_hold := 0.0
	var worst_follow := 0.0
	for i in int(25.0 / Sim.TICK):
		sim.step()
		sim.events.clear()
		if i > 90:
			worst_hold = maxf(worst_hold, bulwark.pos.distance_to(bulwark.hold_at))
			if mender.alive() and gunner.alive():
				worst_follow = maxf(worst_follow, mender.pos.distance_to(gunner.pos))
	t.check(worst_hold < 1.2, "Hold stays on its spot (strayed %.1f m)" % worst_hold)
	t.check(worst_follow < 4.5, "Follow stays near the robot you drive (strayed %.1f m)" % worst_follow)
