extends RefCounted
## The motel stands by itself, loses what loses its support and nothing else, and ends up as
## rubble of the right amount.

const Building := preload("res://sim/building.gd")
const Defs := preload("res://sim/defs.gd")


func run(t) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/motel.json"))
	var b := Building.new()
	b.setup("Motel", data.meshes, data.pieces, Vector2(50, 50), 0.0, 0.0)
	b._check = true
	b.settle()
	t.check(b.released.is_empty(), "left alone, all of it stands (%d let go)" % b.released.size())
	# Knock out the ground floor at one end: what's over it comes down, the far end stays.
	var end := 1e9                              # the end wall; the stairs stick out past it
	for i in b.pieces.size():
		if b.pieces[i].k == "wall":
			end = minf(end, b.where[i].x)
	for i in b.pieces.size():
		if b.pieces[i].k in ["wall", "steel"] and b.where[i].y < 2.6 and b.where[i].x < end + 7.5:
			b.hit(b.where[i], 0.1, 5.0)
	_settle(b)
	var upstairs := 0
	var fell := 0
	var far := 0
	for i in b.pieces.size():
		if b.pieces[i].k == "base":
			continue
		if b.where[i].x < end + 3.0 and b.where[i].y > 2.8:
			upstairs += 1
			fell += 1 if b.state[i] != Building.STANDING else 0
		if b.where[i].x > end + 12.0 and b.state[i] != Building.STANDING:
			far += 1
	t.check(fell > upstairs * 0.8, "with its walls gone the floor above comes down (%d of %d)" % [fell, upstairs])
	t.check(far == 0, "the far end is still standing (%d pieces lost)" % far)
	# All of it, one blow at a time.
	var blows := 0
	while not b.gone() and blows < 800:
		for i in b.pieces.size():
			if b.state[i] == Building.STANDING and b.pieces[i].k != "base":
				b.hit(b.where[i], 1.15, 1.35)
				break
		_settle(b)
		blows += 1
	t.check(b.gone(), "it can all be brought down (%d blows)" % blows)
	var left := 0
	for i in b.pieces.size():
		if b.pieces[i].k != "base" and b.state[i] == Building.STANDING:
			left += 1
	t.check(left == 0 and b.footprint().is_empty(), "and nothing is left in anyone's way")


func _settle(b: Building) -> void:
	for k in 10:
		b._check = true
		b.settle()
