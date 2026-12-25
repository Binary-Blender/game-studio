extends "res://game/scenery.gd"
## High Water: a small town behind the site, the woods round it and over the river.


func _place() -> void:
	_town()
	_woods()
	_bits()
	_wires(-52.0, 98.5, 11)


func _town() -> void:
	for row in 3:
		var z := 121.0 + row * 38.0
		var x := -75.0 + row * 9.0
		while x < 245.0:
			var which := "house_a" if _rng.randf() < 0.55 else "house_b"
			var dx := _rng.randf_range(-2.0, 2.0)
			var dz := _rng.randf_range(-1.5, 2.5)
			# The front doors look at the road, which is north of the first row.
			_put(which, _at(x + dx, z + dz), PI, PAINTS[_rng.randi() % PAINTS.size()])
			if _rng.randf() < 0.5:
				_put("pickup", _at(x + dx - 8.0, z + dz - 6.0), PI * 0.5 + _rng.randf_range(-0.1, 0.1), PAINTS[_rng.randi() % PAINTS.size()])
			for k in 3:
				_tree("broad", x + _rng.randf_range(-11, 11), z + 13.0 + _rng.randf_range(-3, 5), 0.85)
			if _rng.randf() < 0.6:
				_tree("broad", x + 11.5, z - _rng.randf_range(4, 9), 0.7)
			x += _rng.randf_range(20.0, 27.0)
	_put("tower", _at(28, 188), 0.0)


func _woods() -> void:
	# Over the river.
	for k in 520:
		var x := _rng.randf_range(-330, 470)
		var z := -58.0 - absf(_rng.randfn(0, 45)) + 6.0 * sin(x * 0.03)
		_tree("pine" if _rng.randf() < 0.3 else "dark", x, z)
	# Either side of the site, thicker away from the road.
	for k in 330:
		var left := _rng.randf() < 0.5
		var off := 8.0 + absf(_rng.randfn(0, 70))
		var x := -off if left else 160.0 + off
		var z := _rng.randf_range(40, 230)
		if absf(z - 92.0) < 9.0 or (z > 104.0 and z < 205.0 and x > -90.0 and x < 255.0):
			continue
		_tree("broad" if _rng.randf() < 0.6 else ("pine" if _rng.randf() < 0.4 else "dark"), x, z)
	for k in 260:
		_tree("dark", _rng.randf_range(-300, 440), 215.0 + absf(_rng.randfn(0, 60)))
	# A few on the site's own edges, out of everyone's way.
	for p: Array in [[3, 60], [5, 78], [8, 47], [157, 47], [156, 72], [154, 82], [146, 44], [12, 106], [152, 108], [92, 110], [104, 109], [30, 110]]:
		_tree("broad", p[0], p[1], 0.8)


func _bits() -> void:
	for f: Dictionary in site.spec.get("fixed", []):
		_put(f.model, _at(f.at[0], f.at[1]), deg_to_rad(f.yaw), PAINTS[int(f.get("tint", 0))])
	for x: float in [-3.5, -1.2, 1.2, 3.5]:
		_put("cone", _at(152.0 + x * 0.4, 92.0 + x), _rng.randf())
		_put("cone", _at(8.0 + x * 0.4, 92.0 + x), _rng.randf())
	_put("sign", _at(155.0, 88.0), 0.0)
	_put("sign", _at(5.0, 96.0), PI)
	for k in 7:
		_put("barrier", _at(63.0 + k * 3.4, 101.0), PI * 0.5)
	for k in 11:
		_put("pole", _at(-52.0 + k * 27.0, 98.5), 0.0)
