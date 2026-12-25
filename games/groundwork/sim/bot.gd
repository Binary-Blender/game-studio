extends RefCounted
## Plays a site with nothing but the orders a player has, for the tests and for tuning
## (tests/balance.gd). Styles: "keen" gives every machine an order and leaves them to it;
## "canny" also fills the ditch, so the trucks from the motel come straight across; "lazy"
## forgets the bulldozer. On a road site "canny" sends one truck with raw rubble for underneath,
## and "lazy" forgets the crusher. "brute" is "canny" with the bulldozer
## knocking the building down first.

const Ground := preload("res://sim/ground.gd")

var site
var style := "keen"
var plan: Array = []

var _look := 0.0
var _brute := false
var _ditch := 0                  # 0 not started, 1 tipping, 2 pushing, 3 done


func setup(site_, style_ := "keen") -> void:
	site = site_
	style = style_
	if style_ == "brute":
		style = "canny"
		_brute = true
	if site.goal.id == "road":
		_start_road()
		_ram()
		return
	var pit: Array = site.spec.pit.at
	site.order_dig(Vector2(pit[0], pit[1]))
	for t in site.trucks():
		site.order_haul(t, "levee")
	if style == "canny":
		_ditch = 1
		site.order_haul(site.trucks()[0], _bank())
	if style != "lazy":
		site.order_levee()
	_ram()


func _ram() -> void:
	if _brute:
		site.order_wreck(0, site.dozer().pos, site.dozer())


func _start_road() -> void:
	var heap: Array = site.spec.heaps[0].at
	site.order_dig(Vector2(heap[0], heap[1]))
	for t in site.trucks():
		site.order_source(t, "crusher" if style != "lazy" else "digger")
		site.order_haul(t, "road")
	if style == "canny":
		site.order_source(site.trucks()[0], "digger")
	if style != "lazy":
		site.order_crush()
	site.order_build()


func _bank() -> Vector2:
	return Vector2(float(site.spec.ditch.x) - 5.5, 58)


func step(dt: float) -> void:
	_look -= dt
	if _look > 0.0:
		return
	_look = 1.0
	var d = site.digger()
	if d.job.is_empty():
		var b = site.buildings[0]
		if not b.gone() and not _brute:
			site.order_wreck(0, d.pos)
		elif site.nearest_heap(b.at, 17.0, d.pos) != Vector2.INF:
			d.order({"do": "dig", "at": b.at, "r": 17.0})
		elif site.goal.id == "road":
			var far: Vector2 = site.nearest_heap(b.at, 34.0, d.pos)
			if far != Vector2.INF:
				d.order({"do": "dig", "at": far, "r": 9.0})
	if site.goal.id == "road":
		if style == "canny" and site.goal.frontier(true) >= site.goal.length:
			site.order_source(site.trucks()[0], "crusher")
		if site.dozer().job.is_empty() and not site.goal.shaped() and site.convoy == null:
			site.order_build()
		if site.goal.shaped():
			site.call_it()
		return
	if _ditch > 0 and _ditch < 3:
		var at := _bank()
		var ready: float = site.ground.volume(at.x, at.y, 4.0).length()
		if _ditch == 1 and ready > 9.0 and site.dozer().job.get("do", "") != "wreck":
			_ditch = 2
			site.order_haul(site.trucks()[0], "levee")
			site.order_push(at + Vector2(-2, 0), Vector2(float(site.spec.ditch.x) + 1.5, at.y))
		elif _ditch == 2 and site.dozer().job.is_empty():
			_ditch = 3
			site.order_levee()
	if _ditch != 2 and style != "lazy" and site.dozer().job.is_empty() and not site.goal.shaped():
		site.order_levee()
