extends "res://sim/lay.gd"
## High Water's land: a river bank, the old levee with the hole in it, and a drainage ditch.

var levee                        # sim/levee.gd


func lie(x: float, z: float) -> Vector2:
	var l: Dictionary = spec.levee
	var r: Dictionary = spec.river
	var d: Dictionary = spec.ditch
	var wob := _noise.get_noise_2d(x, z)
	var h := wob * 0.16
	var kind := Defs.GRASS if wob > -0.3 or z < 26.0 else Defs.SOIL
	if x > 60.0 and x < 97.0 and z > 34.0 and z < 62.0 + wob * 12.0:
		kind = Defs.SOIL
	var made := paving(x, z, wob, kind)
	kind = made[0]
	h *= 1.0 - float(made[1])
	# The river, its bank, and the old levee with the hole in it.
	var bank := float(r.bank) + wob * 3.0
	if z < bank + 3.0:
		h = lerpf(float(r.bed), h, smoothstep(bank - 11.0, bank + 3.0, z))
		if z < bank + 1.0:
			kind = Defs.SOIL
	var up: float = levee.profile(Vector2(x, z + wob * 0.6))
	var out := maxf(float(l.gap[0]) - x, x - float(l.gap[1]))
	up *= smoothstep(-0.6, 2.4, out + wob * 1.2)
	if up > 0.02 and up > h:
		h = up + wob * 0.05
		kind = Defs.GRASS if out > 3.0 else Defs.SOIL
	# A drainage ditch, too steep for wheels.
	var across := absf(x - float(d.x) - wob * 1.0)
	if z > float(d.from) - 3.0 and z < float(d.to) + 3.0:
		var ends := smoothstep(float(d.from) - 3.0, float(d.from), z) * (1.0 - smoothstep(float(d.to), float(d.to) + 3.0, z))
		var cut := (1.0 - smoothstep(float(d.width) * 0.18, float(d.width) * 0.5, across)) * float(d.depth) * ends
		h -= cut
		if cut > 0.3:
			kind = Defs.SOIL
	return Vector2(h, kind)


func beyond(x: float, z: float, away: float) -> Vector2:
	var here := lie(x, z)
	var h := here.x
	# Low hills a long way back, over the river and behind the town.
	h += smoothstep(120.0, 400.0, away) * (16.0 + 14.0 * sin(x * 0.011 + z * 0.004) + 8.0 * sin(x * 0.027 + 1.0)) * (1.0 if z > 20.0 or z < -70.0 else 0.0)
	if z < -40.0:
		h = maxf(h, lerpf(-3.0, 1.2, smoothstep(-42.0, -56.0, z + 6.0 * sin(x * 0.03))) + smoothstep(120.0, 260.0, -z) * (14.0 + 10.0 * sin(x * 0.012)))
	return Vector2(h, here.y if z > -20.0 else 0.0)
