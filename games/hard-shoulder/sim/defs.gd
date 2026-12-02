extends RefCounted
## All the game's numbers: chassis, guns, raiders, the convoy rig, prices.
## Every name here is original. Units are metres, seconds, kilograms.

enum { FRONT, RIGHT, BACK, LEFT }
const SIDE_NAME: Array[String] = ["FRONT", "RIGHT", "BACK", "LEFT"]
const SIDE_SHORT: Array[String] = ["F", "R", "B", "L"]
## Direction each side faces, in the car's own frame (x forward, y to the right).
const SIDE_ANGLE: Array[float] = [0.0, PI / 2.0, PI, -PI / 2.0]

enum { TEAM_PLAYER, TEAM_CONVOY, TEAM_RAIDER }

# The road runs along +x. Four lanes, then a gravel shoulder, then open desert.
const LANE := 3.6
const ROAD_HALF := 7.2
const SHOULDER := 10.0
const LIMIT_Y := 26.0
const TRUCK_LANE_Y := 1.8
const CONVOY_SPEED := 15.0
const TRUCK_GAP := 24.0

const ARMOR_MASS := 8.0      # kg per armor point
const ARMOR_PRICE := 12      # $ per new armor point
const ARMOR_REFUND := 5      # $ back per point removed
const REPAIR_PRICE := 5      # $ per armor point patched
const STRUCT_PRICE := 14     # $ per structure point repaired
const SELL_RATE := 0.5       # parts sell for half

const CHASSIS := {
	"kestrel": {
		"name": "Kestrel", "kind": "Hatchback",
		"desc": "Light and quick to turn. Carries the least.",
		"mass": 900.0, "load": 720.0, "structure": 95.0, "power": 165.0, "grip": 1.08,
		"length": 4.2, "width": 1.9, "slots": [1, 1, 1, 1], "price": 5000,
	},
	"marauder": {
		"name": "Marauder", "kind": "Sedan",
		"desc": "Two guns up front, room for real armor.",
		"mass": 1150.0, "load": 1050.0, "structure": 125.0, "power": 215.0, "grip": 0.98,
		"length": 4.8, "width": 2.0, "slots": [2, 1, 1, 1], "price": 9000,
	},
	"brute": {
		"name": "Brute", "kind": "Pickup",
		"desc": "Heavy and slow to swing round, but bristling with mounts.",
		"mass": 1450.0, "load": 1500.0, "structure": 165.0, "power": 270.0, "grip": 0.9,
		"length": 5.3, "width": 2.2, "slots": [2, 2, 1, 2], "price": 14000,
	},
}
const CHASSIS_ORDER: Array[String] = ["kestrel", "marauder", "brute"]

## arc: half-angle of the firing cone around the side's direction.
## sides: where it may be mounted.
const WEAPONS := {
	"mg": {
		"name": "Chaingun", "desc": "Cheap, fast, deep magazine. Chews through light armor.",
		"mass": 55.0, "price": 1400, "dmg": 2.6, "rate": 8.0, "range": 34.0, "speed": 95.0,
		"spread": 0.045, "ammo": 360, "shot_mass": 0.13, "shot_price": 2, "splash": 0.0,
		"arc": 0.85, "kind": "bullet", "sides": [0, 1, 2, 3],
	},
	"cannon": {
		"name": "Autocannon", "desc": "Heavy shells with a little blast. Cracks plating.",
		"mass": 140.0, "price": 4200, "dmg": 12.0, "rate": 1.8, "range": 44.0, "speed": 75.0,
		"spread": 0.03, "ammo": 70, "shot_mass": 0.8, "shot_price": 12, "splash": 1.8,
		"arc": 0.8, "kind": "shell", "sides": [0, 1, 2, 3],
	},
	"rocket": {
		"name": "Rocket Pod", "desc": "Few shots, big blasts, long reach.",
		"mass": 90.0, "price": 3400, "dmg": 30.0, "rate": 0.9, "range": 58.0, "speed": 48.0,
		"spread": 0.05, "ammo": 14, "shot_mass": 3.0, "shot_price": 45, "splash": 3.6,
		"arc": 0.75, "kind": "rocket", "sides": [0, 1, 2, 3],
	},
	"flamer": {
		"name": "Scorcher", "desc": "Short range. Sets cars alight; fire ignores armor.",
		"mass": 75.0, "price": 2600, "dmg": 1.0, "rate": 12.0, "range": 14.0, "speed": 28.0,
		"spread": 0.22, "ammo": 220, "shot_mass": 0.32, "shot_price": 3, "splash": 0.0,
		"arc": 1.0, "kind": "flame", "sides": [0, 1, 2, 3],
	},
	"mines": {
		"name": "Mine Layer", "desc": "Rear only. Drops mines in the path of chasers.",
		"mass": 50.0, "price": 2200, "dmg": 26.0, "rate": 0.9, "range": 26.0, "speed": 0.0,
		"spread": 0.0, "ammo": 14, "shot_mass": 2.2, "shot_price": 40, "splash": 2.5,
		"arc": 0.45, "kind": "mine", "sides": [2],
	},
}
## Raider-only weapons (never sold in the garage).
const RAIDER_WEAPONS := {
	"launcher": {
		"name": "Siege Launcher", "desc": "Heavy rocket rack. Fires only at what it has locked onto.",
		"mass": 400.0, "price": 0, "dmg": 26.0, "rate": 2.5, "range": 80.0, "speed": 36.0,
		"spread": 0.025, "ammo": 999, "shot_mass": 0.0, "shot_price": 0, "splash": 3.8,
		"arc": 1.7, "kind": "rocket", "sides": [0], "locked": true,
	},
}
const WEAPON_ORDER: Array[String] = ["mg", "cannon", "rocket", "flamer", "mines"]

## Raiders have fixed performance. Stats grow with the haul number (see Haul.scale).
const RAIDERS := {
	"scrapper": {
		"name": "Scrapper", "desc": "Bike. Rides up your tail and sprays.",
		"model": "raider_bike", "mass": 260.0, "structure": 10.0, "armor": [4, 2, 2, 2],
		"top": 34.0, "accel": 12.0, "turn": 3.6, "grip": 1.15, "length": 2.2, "width": 0.9,
		"mounts": [["mg", 0]], "brain": "tail", "bounty": 45, "aggro": 0.25, "cost": 1.0, "dmg_mul": 0.08,
	},
	"hothead": {
		"name": "Hothead", "desc": "Bike packed with explosives. Flashes, then charges and blows up. Shoot it early.",
		"model": "raider_hothead", "mass": 280.0, "structure": 7.0, "armor": [3, 1, 1, 1],
		"top": 36.0, "accel": 13.0, "turn": 3.6, "grip": 1.15, "length": 2.2, "width": 0.9,
		"mounts": [], "brain": "bomber", "bounty": 40, "aggro": 0.55, "cost": 1.0,
		"bomb": 12.0, "bomb_r": 4.2,
	},
	"buzzard": {
		"name": "Buzzard", "desc": "Dune buggy with a side gun. Pulls alongside.",
		"model": "raider_buggy", "mass": 850.0, "structure": 22.0, "armor": [10, 8, 6, 8],
		"top": 31.0, "accel": 9.0, "turn": 2.9, "grip": 1.0, "length": 3.8, "width": 1.9,
		"mounts": [["mg", 1]], "brain": "flank", "bounty": 100, "aggro": 0.3, "cost": 2.0, "dmg_mul": 0.12,
	},
	"lobber": {
		"name": "Lobber", "desc": "Hangs back and fires rockets.",
		"model": "raider_lobber", "mass": 950.0, "structure": 20.0, "armor": [8, 6, 6, 6],
		"top": 29.0, "accel": 8.0, "turn": 2.6, "grip": 1.0, "length": 4.0, "width": 2.0,
		"mounts": [["rocket", 0]], "brain": "standoff", "bounty": 140, "aggro": 0.2, "cost": 3.0, "dmg_mul": 0.24,
	},
	"rambler": {
		"name": "Rambler", "desc": "Plated pickup. Lines up, flashes its lights, then rams.",
		"model": "raider_rambler", "mass": 1700.0, "structure": 34.0, "armor": [32, 12, 8, 12],
		"top": 30.0, "accel": 9.0, "turn": 2.3, "grip": 0.9, "length": 5.0, "width": 2.2,
		"mounts": [], "brain": "ram", "bounty": 260, "aggro": 0.3, "cost": 3.0, "ram": 1.9,
	},
	"longshot": {
		"name": "Longshot", "desc": "Rocket truck. Hangs back, locks onto a rig, then fires a heavy salvo. Kill it first.",
		"model": "raider_longshot", "mass": 2600.0, "structure": 60.0, "armor": [26, 20, 14, 20],
		"top": 27.0, "accel": 6.0, "turn": 1.8, "grip": 0.85, "length": 6.2, "width": 2.4,
		"mounts": [["launcher", 0]], "brain": "siege", "bounty": 650, "aggro": 0.0, "cost": 6.0,
		"dmg_mul": 0.75, "elite": true,
	},
	"ironclad": {
		"name": "Ironclad", "desc": "Armored war rig. Cannons on both flanks.",
		"model": "warrig", "mass": 9000.0, "structure": 150.0, "armor": [70, 45, 35, 45],
		"top": 19.0, "accel": 3.5, "turn": 1.1, "grip": 0.7, "length": 11.0, "width": 2.8,
		"mounts": [["cannon", 1], ["cannon", 3], ["mg", 2], ["mg", 0]], "brain": "boss",
		"bounty": 1500, "aggro": 0.0, "cost": 0.0, "ram": 1.5, "dmg_mul": 0.6,
	},
}

const RIG := {
	"name": "Cargo Rig", "mass": 14000.0, "structure": 240.0, "armor": [45, 50, 40, 50],
	"top": 17.0, "accel": 3.0, "turn": 0.9, "grip": 0.7, "length": 16.5, "width": 2.6,
}


static func chassis(id: String) -> Dictionary:
	return CHASSIS[id]


static func weapon(id: String) -> Dictionary:
	return WEAPONS[id] if WEAPONS.has(id) else RAIDER_WEAPONS[id]


## Performance from power-to-weight. Heavier cars are slower and turn worse.
static func perf(ch: Dictionary, mass: float) -> Dictionary:
	var pw: float = float(ch["power"]) * 1000.0 / mass
	return {
		"top": clampf(14.0 + pw * 0.17, 18.0, 38.0),
		"accel": clampf(pw * 0.09, 3.0, 14.0),
		"turn": float(ch["grip"]) * 2.6 * clampf(sqrt(1400.0 / mass), 0.6, 1.2),
	}
