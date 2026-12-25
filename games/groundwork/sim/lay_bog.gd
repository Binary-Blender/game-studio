extends "res://sim/lay.gd"
## Soft Ground's land: a wet valley bottom with a highway along its south side, firm ground where
## the cannery stands, and the village road climbing away on the north side. The old road across
## has gone.

const POOLS := -0.34             # where the water stands in the bog


func setup(spec_: Dictionary) -> void:
	super(spec_)


## 0 on firm ground .. 1 out in the bog.
func bog(x: float, z: float) -> float:
	var wob := wobble(x, z)
	var south := lerpf(77.0, 38.0, smoothstep(74.0, 98.0, x + wob * 10.0)) + wob * 5.0 + 4.0 * sin(x * 0.045)
	south = lerpf(south, 60.0, smoothstep(165.0, 230.0, x))
	var north := 36.0 + wob * 5.0 + 5.0 * sin(x * 0.05 + 0.6) * smoothstep(12.0, 40.0, absf(x - float(spec.road.from[0])))
	return smoothstep(north - 1.5, north + 3.0, z) * (1.0 - smoothstep(south - 3.0, south + 1.5, z))


func lie(x: float, z: float) -> Vector2:
	var wob := wobble(x, z)
	var fine := wobble(x * 3.7 + 90.0, z * 3.7)
	var h := wob * 0.18
	# Rising ground to the north, and the terrace the village stands on.
	h += 3.4 * smoothstep(24.0, -14.0, z) + 2.6 * smoothstep(-14.0, -60.0, z)
	var kind := Defs.GRASS if wob + fine * 0.4 > -0.85 else Defs.SOIL
	var wet := bog(x, z)
	var made := paving(x, z, wob, kind)
	var flat: float = made[1] * (1.0 - smoothstep(0.1, 0.5, wet))
	if flat > 0.5 or made[0] != kind and wet < 0.3:
		kind = made[0]
	h = lerpf(h, h - wob * 0.18, flat)
	h = lerpf(h, -0.3 + fine * 0.3 + wob * 0.12, wet)
	if wet > 0.45:
		kind = Defs.SOIL if fine < 0.3 else Defs.GRASS
	for m: Dictionary in spec.get("mud", []):
		var k := _in(m, x, z, wob)
		h -= 0.1 * k * (0.6 + fine)
		if k > 0.4:
			kind = Defs.SOIL
	return Vector2(h, kind)


func soft(x: float, z: float) -> float:
	var out := smoothstep(0.35, 0.6, bog(x, z))
	var wob := wobble(x, z)
	for m: Dictionary in spec.get("mud", []):
		out = maxf(out, _in(m, x, z, wob) * float(m.soft))
	return out


func _in(m: Dictionary, x: float, z: float, wob: float) -> float:
	var q: Array = m.rect
	var off := maxf(maxf(q[0] - x, x - q[0] - q[2]), maxf(q[1] - z, z - q[1] - q[3])) + wob * 3.0
	return smoothstep(1.0, -1.0, off)


## The valley's sides.
func beyond(x: float, z: float, away: float) -> Vector2:
	var here := lie(x, z)
	var h := here.x
	var roll := 0.5 + 0.5 * sin(x * 0.013 + 1.0) * cos(z * 0.009) + 0.35 * sin(x * 0.031 + z * 0.017)
	h += smoothstep(-55.0, -230.0, z) * (30.0 + 26.0 * roll)
	h += smoothstep(150.0, 330.0, z) * (16.0 + 18.0 * roll)
	h += smoothstep(60.0, 380.0, maxf(-x, x - 160.0)) * (10.0 + 20.0 * roll) * smoothstep(30.0, 130.0, absf(z - 58.0) + away * 0.12)
	# Off the site the wet ground is under grass and reeds.
	return Vector2(h, Defs.GRASS if here.y == Defs.SOIL else here.y)
