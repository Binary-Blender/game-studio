extends RefCounted
## One job: a route, the trucks to bring through, and the raid waves along the way.

const Defs := preload("res://sim/defs.gd")
const Haul := preload("res://sim/haul.gd")
const Road := preload("res://sim/road.gd")

const PLACES: Array[String] = [
	"Saltpan", "Cinder Wells", "Gravel Bend", "Rustwater", "Halfway Hollow", "Dry Fork",
	"Copperjack", "Mesa Verge", "Last Light", "Broken Spoke", "Sandhill Junction", "Tinroof",
	"Redcliff", "Vulture Gap", "Low Ember", "Ironsides", "Chalk Flats", "Mirage Point",
]
const CARGO: Array[String] = [
	"water purifiers", "seed stock", "medicine", "fuel cells", "spare parts", "canned food",
	"radio gear", "solar panels", "tyres", "batteries", "school books", "well pumps",
]

var index := 1
var seed := 1
var name := ""
var cargo := ""
var length := 2400.0
var trucks := 1
var pay := 2500
var scale := 1.0
var waves: Array = []   # [{at, spawns: [{kind, from, side, i}]}]
var boss := false
var trickle_every := 4.0   # seconds between trickle spawns
var cap := 7               # the trickle tops the pack up to this many raiders
var road: Road


static func make(idx: int, seed_: int) -> Haul:
	var hl := Haul.new()
	hl.index = idx
	hl.seed = seed_
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 7919 + idx * 104729
	var a := PLACES[r.randi_range(0, PLACES.size() - 1)]
	var b := a
	while b == a:
		b = PLACES[r.randi_range(0, PLACES.size() - 1)]
	hl.name = "%s to %s" % [a, b]
	hl.cargo = CARGO[r.randi_range(0, CARGO.size() - 1)]
	hl.length = 2400.0 + 250.0 * float(mini(idx - 1, 8))
	hl.trucks = 1 if idx < 3 else (2 if idx < 6 else 3)
	hl.pay = 2400 + 900 * idx + 700 * (hl.trucks - 1)
	hl.scale = 1.0 + 0.08 * float(idx - 1)
	hl.boss = idx > 1 and (idx - 1) % 3 == 0
	hl.road = Road.make(idx, seed_, hl.length)
	# Between surges a steady trickle keeps a pack on the convoy (see Sim._trickle).
	hl.trickle_every = maxf(1.6, 4.0 - 0.2 * float(idx - 1))
	hl.cap = mini(7 + (idx - 1) / 2, 14)
	# Surges: big packs from behind, ahead or out of the desert.
	var n := 4 + mini(idx, 4)
	var first := 200.0
	var last := hl.length - 380.0
	for w in n:
		var at := lerpf(first, last, float(w) / float(maxi(1, n - 1))) + r.randf_range(-50.0, 50.0)
		var budget := (5.5 + float(idx) * 1.0 + float(w) * 0.5) * minf(1.0, 0.6 + 0.1 * float(idx))
		var spawns: Array = []
		var roll := r.randf()
		var from := "behind" if roll < 0.45 else ("desert" if roll < 0.75 else "ahead")
		while budget >= 1.0:
			var pool: Array[String] = ["scrapper", "scrapper", "scrapper", "hothead", "buzzard"]
			if idx >= 2:
				pool.append("lobber")
				pool.append("hothead")
			if idx >= 5 or (idx >= 3 and w >= n - 2):
				pool.append("rambler")
			var k := pool[r.randi_range(0, pool.size() - 1)]
			var cost := float(Defs.RAIDERS[k]["cost"])
			if cost > budget:
				k = "scrapper"
				cost = 1.0
			budget -= cost
			spawns.append({"kind": k, "from": from, "side": -1 if r.randf() < 0.5 else 1})
		hl.waves.append({"at": at, "spawns": spawns})
	# The Longshot: a rocket truck the player has to break off and hunt down.
	var shots: Array = [0.5] if idx < 4 else [0.35, 0.7]
	for f in shots:
		hl.waves.append({"at": hl.length * f + r.randf_range(-80.0, 80.0), "spawns": [
			{"kind": "longshot", "from": "behind", "side": -1 if r.randf() < 0.5 else 1},
			{"kind": "scrapper", "from": "behind", "side": 1},
			{"kind": "scrapper", "from": "behind", "side": -1},
			{"kind": "hothead", "from": "behind", "side": 1},
		]})
	hl.waves.sort_custom(func(x, y): return float(x["at"]) < float(y["at"]))
	if hl.boss:
		hl.waves.append({"at": hl.length - 260.0, "spawns": [
			{"kind": "ironclad", "from": "behind", "side": -1},
			{"kind": "scrapper", "from": "behind", "side": 1},
			{"kind": "scrapper", "from": "behind", "side": -1},
			{"kind": "scrapper", "from": "behind", "side": 1},
			{"kind": "hothead", "from": "behind", "side": -1},
			{"kind": "hothead", "from": "behind", "side": 1},
			{"kind": "buzzard", "from": "behind", "side": 1},
		]})
	return hl


func threat() -> String:
	var n := 0.0
	for w in waves:
		for s in w["spawns"]:
			n += maxf(1.0, float(Defs.RAIDERS[s["kind"]]["cost"]))
	n += length / Defs.CONVOY_SPEED / trickle_every * 1.2
	n *= scale
	if n < 60.0:
		return "Light"
	if n < 95.0:
		return "Moderate"
	if n < 140.0:
		return "Heavy"
	return "Brutal"
