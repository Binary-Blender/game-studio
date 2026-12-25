extends RefCounted
## The numbers behind the machines and the materials, in metres, seconds and cubic metres.
## Sizes are real; the machines work about twice as fast as real ones, so a site takes
## minutes and not a morning.

const TICK := 1.0 / 30.0
const GRAVITY := 9.8

## Surfaces the ground can have, as painted on the site (sim/ground.gd "kind").
const GRASS := 0
const SOIL := 1
const ASPHALT := 2
const CONCRETE := 3
const GRAVEL := 4
const SURFACES := {"grass": GRASS, "soil": SOIL, "asphalt": ASPHALT, "concrete": CONCRETE, "gravel": GRAVEL}

## How steep a loose heap stands before it slides: rise over run.
const REPOSE_DIRT := 0.72
const REPOSE_RUBBLE := 0.9
## A broken wall takes up more room than a standing one.
const BULK := 1.4

const MACHINES := {
	"excavator": {"name": "Excavator", "speed": 2.2, "back": 1.8, "turn": 0.9, "tracks": true, "length": 5.4, "width": 3.2, "radius": 3.0},
	"truck": {"name": "Dump truck", "speed": 9.0, "back": 3.0, "turn": 1.25, "tracks": false, "length": 9.8, "width": 3.0, "radius": 3.4, "holds": 12.0},
	"dozer": {"name": "Bulldozer", "speed": 4.0, "back": 5.0, "turn": 1.3, "tracks": true, "length": 5.2, "width": 3.9, "radius": 2.8, "holds": 8.0},
	"crusher": {"name": "Crusher", "speed": 1.5, "back": 1.2, "turn": 0.45, "tracks": true, "length": 9.0, "width": 3.0, "radius": 3.0},
}
const TRUCK_TURN := 4.6          # the tightest circle an articulated truck can drive

const TRUCK_TIGHT := 2.4         # and at a crawl, with the joint hard over

const BUCKET := 2.4
const REACH_NEAR := 3.4          # of the bucket's pin, from the middle of the machine
const REACH_FAR := 8.4
const REACH_UP := 7.0
const SLEW := 1.5                # radians a second
const ARM := 4.2                 # metres a second, out and in
const HOIST := 3.8               # metres a second, up and down
const CURL := 3.2                # radians a second

const BLADE := 3.7               # wide


## Is this far enough inside the fence?
static func on_site(p: Vector2, edge: float) -> bool:
	return p.x > edge and p.y > edge and p.x < 160.0 - edge and p.y < 112.0 - edge


static func forward(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


static func yaw_of(d: Vector2) -> float:
	return atan2(-d.y, d.x)
