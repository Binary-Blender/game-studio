extends Node2D
## Draws one World (scripts/sim/world.gd) on the 540 x 720 playfield, in layers: the
## ground slices, drifting cloud shadows, ground units and medals, the shadows of
## everything in the air, the aircraft, the player's fire, explosions, and the enemy
## bullets on top of all of it (pillar 2: bullets are never hidden). Explosions,
## scorch marks and sparks live here, not in the world: they're only for the eye.

const World := preload("res://scripts/sim/world.gd")
const Art := preload("res://scripts/art.gd")
const Style := preload("res://scripts/ui/style.gd")
const CLOUDS := preload("res://art/shaders/clouds.gdshader")

## Where the sun is: shadows fall down and to the right.
const SHADOW_OFFSET := Vector2(16, 24)
const SHADOW := Color(0, 0, 0, 0.32)
## The ground is drawn a touch darker and greyer than rendered, so bullets stand out.
const GROUND_TINT := Color(0.82, 0.84, 0.86)

var world: World
var _layers := {}
var _clouds: ColorRect
var _fx: Array = []       # {pos, age, life, size, kind}
var _scorch: Array = []   # {pos, size, angle}: ground marks that ride the scroll
var _time := 0.0
var _last_scroll := 0.0

static var _glow: Texture2D
static var _bullet: Texture2D
static var _big_bullet: Texture2D
static var _shot: Texture2D


func _ready() -> void:
	_make_textures()
	for name in ["ground", "clouds", "low", "shadows", "air", "fx", "bullets"]:
		if name == "clouds":
			_clouds = ColorRect.new()
			_clouds.size = Vector2(540, 720)
			_clouds.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mat := ShaderMaterial.new()
			mat.shader = CLOUDS
			_clouds.material = mat
			add_child(_clouds)
			continue
		var layer := Node2D.new()
		layer.name = name
		if name == "fx":
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			layer.material = add
		add_child(layer)
		_layers[name] = layer
		layer.draw.connect(Callable(self, "_draw_" + name).bind(layer))


func set_world(w: World) -> void:
	world = w
	_fx.clear()
	_scorch.clear()
	_last_scroll = w.scroll


## Called each frame after the world has stepped: takes its events and redraws.
func refresh(delta: float) -> void:
	if world == null:
		return
	_time += delta
	var moved := world.scroll - _last_scroll
	_last_scroll = world.scroll
	for s: Dictionary in _scorch:
		s.pos.y += moved
	_scorch = _scorch.filter(func(s: Dictionary) -> bool: return s.pos.y < 780.0)
	for f: Dictionary in _fx:
		f.age += delta
		if f.get("ground", false):
			f.pos.y += moved
	_fx = _fx.filter(func(f: Dictionary) -> bool: return f.age < f.life)
	(_clouds.material as ShaderMaterial).set_shader_parameter("offset", Vector2(_time * 4.0, -world.scroll * 1.15))
	for layer: Node2D in _layers.values():
		layer.queue_redraw()


## Effects for one world event (game.gd passes them on).
func show_event(e: Dictionary) -> void:
	match str(e.type):
		"explode":
			var size := float(e.size)
			var calm := Style.calm()
			_fx.append({"pos": e.pos, "age": 0.0, "life": 0.55 if not e.get("big", false) else 1.1, "size": size, "kind": "fire", "ground": e.get("ground", false)})
			if not calm:
				_fx.append({"pos": e.pos, "age": 0.0, "life": 0.18, "size": size * 1.6, "kind": "flash", "ground": e.get("ground", false)})
			for k in (6 if not e.get("big", false) else 14):
				var a := randf() * TAU
				_fx.append({"pos": e.pos, "age": 0.0, "life": randf_range(0.3, 0.6), "size": randf_range(2.0, 4.0), "kind": "spark",
					"vel": Vector2.from_angle(a) * randf_range(80, 260) * (1.6 if e.get("big", false) else 1.0), "ground": e.get("ground", false)})
			if e.get("ground", false) and not e.get("quiet", false):
				_scorch.append({"pos": e.pos, "size": size * 0.9, "angle": randf() * TAU})
		"die":
			show_event({"type": "explode", "pos": e.pos, "size": 40.0, "big": true})
		"boss_down":
			for k in 7:
				var at: Vector2 = e.pos + Vector2(randf_range(-150, 150), randf_range(-70, 70))
				_fx.append({"pos": at, "age": -k * 0.18, "life": 1.0, "size": randf_range(50, 90), "kind": "fire"})
		"bomb":
			_fx.append({"pos": e.pos, "age": 0.0, "life": 1.4, "size": 700.0, "kind": "bomb"})
		"spark":
			_fx.append({"pos": e.pos, "age": 0.0, "life": 0.22, "size": 16.0, "kind": "flash"})
			for k in 4:
				_fx.append({"pos": e.pos, "age": 0.0, "life": randf_range(0.15, 0.3), "size": 2.0, "kind": "spark", "vel": Vector2.from_angle(randf() * TAU) * randf_range(60, 160)})
		"medal":
			_fx.append({"pos": e.pos, "age": 0.0, "life": 0.35, "size": 30.0, "kind": "flash"})


# --- textures made in code (bullets, glows) ------------------------------------------

static func _make_textures() -> void:
	if _glow != null:
		return
	_glow = _radial(64, func(r: float) -> Color: return Color(1, 1, 1, pow(clampf(1.0 - r, 0.0, 1.0), 2.0)))
	_bullet = _radial(24, _bullet_colour)
	_big_bullet = _radial(36, _bullet_colour)
	var img := Image.create(12, 36, false, Image.FORMAT_RGBA8)
	for y in 36:
		for x in 12:
			var dx := (x - 5.5) / 6.0
			var dy := (y - 17.5) / 18.0
			var r := sqrt(dx * dx + dy * dy)
			var c := Style.SHOT.lerp(Color.WHITE, clampf(1.0 - r * 1.8, 0.0, 1.0))
			c.a = clampf((1.0 - r) * 3.0, 0.0, 1.0)
			img.set_pixel(x, y, c)
	_shot = ImageTexture.create_from_image(img)


## A dark outline, a white rim and a hot pink core: readable on any ground.
static func _bullet_colour(r: float) -> Color:
	if r > 1.0:
		return Color(0, 0, 0, 0)
	if r > 0.82:
		return Color(Style.BULLET_EDGE, clampf((1.0 - r) * 8.0, 0.0, 1.0))
	if r > 0.6:
		return Style.BULLET_RIM
	return Style.BULLET_CORE.lerp(Color("ffd0dc"), clampf(1.0 - r * 2.2, 0.0, 1.0))


static func _radial(size: int, colour: Callable) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (size - 1) / 2.0
	for y in size:
		for x in size:
			var r := Vector2(x - half, y - half).length() / (size / 2.0)
			img.set_pixel(x, y, colour.call(r))
	return ImageTexture.create_from_image(img)


# --- layers ------------------------------------------------------------------------------

func _draw_ground(c: Node2D) -> void:
	if world == null:
		return
	var g: Dictionary = world.stage.get("ground", {})
	var slice := float(g.get("slice", 540))
	var count := int(g.get("slices", 0))
	# Slice i covers ground distance [i, i+1) x slice from the start; the screen's bottom
	# edge is at distance `scroll`.
	var first := int(floor(world.scroll / slice))
	for i in range(first, first + 3):
		if i < 0 or i >= count:
			continue
		var top := 720.0 - ((i + 1) * slice - world.scroll)
		var rect := Rect2(0, top, 540, slice)
		var t := Art.ground(str(g.get("art", "")), i)
		if t != null:
			c.draw_texture_rect(t, rect, false, GROUND_TINT)
		else:
			c.draw_rect(rect, Color("37444c") if i % 2 == 0 else Color("3b4850"))
	for s: Dictionary in _scorch:
		c.draw_set_transform(s.pos, s.angle, Vector2(1.0, 0.7))
		c.draw_texture_rect(_glow, Rect2(-Vector2.ONE * s.size, Vector2.ONE * s.size * 2.0), false, Color(0.05, 0.03, 0.02, 0.55))
	c.draw_set_transform(Vector2.ZERO)


## Ground units, ground pick-ups (medals), busters on their way down.
func _draw_low(c: Node2D) -> void:
	if world == null:
		return
	for e in world.enemies:
		if e.ground:
			_draw_enemy(c, e)
	for p in world.pickups:
		if p.rides_ground:
			_draw_pickup(c, p)


func _draw_shadows(c: Node2D) -> void:
	if world == null:
		return
	for e in world.enemies:
		if e.ground:
			continue
		_sprite(c, e.sprite, e.pos + SHADOW_OFFSET * (1.6 if e.big else 1.0), _heading(e), SHADOW, 0.92)
	if world.state != "over":
		_sprite_frame(c, "player", _bank_frame(), world.player + SHADOW_OFFSET, 0.0, SHADOW, 0.9)


func _draw_air(c: Node2D) -> void:
	if world == null:
		return
	for e in world.enemies:
		if not e.ground:
			_draw_enemy(c, e)
	for p in world.pickups:
		if not p.rides_ground:
			_draw_pickup(c, p)
	# The player's fire, under the ship.
	for s in world.shots:
		match s.kind:
			World.ShotKind.SHOT:
				c.draw_set_transform(s.pos, s.vel.angle() + PI / 2.0)
				c.draw_texture(_shot, Vector2(-6, -18))
			World.ShotKind.DART:
				c.draw_set_transform(s.pos, s.vel.angle())
				c.draw_colored_polygon(PackedVector2Array([Vector2(9, 0), Vector2(-6, -4), Vector2(-3, 0), Vector2(-6, 4)]), Style.DART)
				c.draw_texture_rect(_glow, Rect2(-14, -5, 10, 10), false, Color(1.0, 0.6, 0.2, 0.9))
			World.ShotKind.BUSTER:
				c.draw_set_transform(s.pos, 0.0)
				c.draw_circle(Vector2.ZERO, 6.0, Color("3a3f44"))
				c.draw_circle(Vector2(-1.5, -1.5), 3.0, Style.HAZARD)
	c.draw_set_transform(Vector2.ZERO)
	if world.state == "over":
		return
	var blink: bool = world.safe > 0.0 and int(_time * 12.0) % 2 == 0 and not Style.calm()
	if not blink:
		_sprite_frame(c, "player", _bank_frame(), world.player, 0.0, Color.WHITE, 1.0)
	if world.safe > 0.0 and Style.calm():
		c.draw_arc(world.player, 30.0, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 2.0)


func _draw_fx(c: Node2D) -> void:
	if world == null:
		return
	# The lance: a beam of light up the screen.
	if not world.lance.is_empty():
		var x := float(world.lance.x)
		var w := float(world.lance.width)
		var from := float(world.lance.from)
		var flicker := 1.0 if Style.calm() else 0.85 + 0.15 * sin(_time * 60.0)
		var blue: Color = Style.WEAPON[1]
		c.draw_rect(Rect2(x - w * 1.1, 0, w * 2.2, from), Color(blue, 0.28 * flicker))
		c.draw_rect(Rect2(x - w * 0.5, 0, w, from), Color(blue.lightened(0.3), 0.8 * flicker))
		c.draw_rect(Rect2(x - w * 0.18, 0, w * 0.36, from), Color(1, 1, 1, 0.9))
		c.draw_texture_rect(_glow, Rect2(x - w * 1.6, from - w * 1.6, w * 3.2, w * 3.2), false, Color(blue, 0.9))
	# The arc: jagged lightning, redrawn each frame.
	for line: PackedVector2Array in world.arcs:
		var jag := PackedVector2Array()
		for k in line.size() - 1:
			var a: Vector2 = line[k]
			var b: Vector2 = line[k + 1]
			var n := (b - a).orthogonal().normalized()
			for s in 6:
				jag.append(a.lerp(b, s / 6.0) + n * (0.0 if s == 0 else randf_range(-9, 9)))
		jag.append(line[line.size() - 1])
		var green: Color = Style.WEAPON[2]
		c.draw_polyline(jag, Color(green, 0.5), 9.0)
		c.draw_polyline(jag, Color(green.lightened(0.4), 0.9), 3.5)
		c.draw_polyline(jag, Color(1, 1, 1, 0.9), 1.5)
		for p: Vector2 in line:
			c.draw_texture_rect(_glow, Rect2(p - Vector2(16, 16), Vector2(32, 32)), false, Color(green, 0.8))
	# Muzzle glow while firing.
	if world.state in ["play", "warning", "boss"]:
		var colour: Color = Style.WEAPON[World.WEAPONS.find(world.weapon)]
		c.draw_texture_rect(_glow, Rect2(world.player + Vector2(-14, -36), Vector2(28, 28)), false, Color(colour, 0.6))
	for f: Dictionary in _fx:
		if f.age < 0.0:
			continue
		var k: float = f.age / f.life
		match str(f.kind):
			"fire":
				var r: float = f.size * (0.5 + k * 0.9)
				c.draw_texture_rect(_glow, Rect2(f.pos - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.55 - k * 0.3, 0.15, 1.0 - k))
				c.draw_texture_rect(_glow, Rect2(f.pos - Vector2(r, r) * 0.5, Vector2(r, r)), false, Color(1.0, 0.95, 0.7, (1.0 - k) * 0.9))
			"flash":
				var r2: float = f.size
				c.draw_texture_rect(_glow, Rect2(f.pos - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(1, 1, 0.9, 0.8 * (1.0 - k)))
			"spark":
				var at: Vector2 = f.pos + f.vel * f.age * (1.0 - k * 0.4)
				c.draw_texture_rect(_glow, Rect2(at - Vector2(f.size, f.size) * 2.0, Vector2(f.size, f.size) * 4.0), false, Color(1.0, 0.8, 0.4, 1.0 - k))
			"bomb":
				var r3: float = f.size * minf(1.0, k * 2.5)
				var a := (1.0 - k) * (0.35 if Style.calm() else 0.7)
				c.draw_texture_rect(_glow, Rect2(f.pos - Vector2(r3, r3), Vector2(r3, r3) * 2.0), false, Color(1.0, 0.75, 0.4, a))
				c.draw_arc(f.pos, r3 * 0.8, 0.0, TAU, 64, Color(1, 0.9, 0.7, a), 10.0)


func _draw_bullets(c: Node2D) -> void:
	if world == null:
		return
	for b in world.bullets:
		var t := _big_bullet if b.big else _bullet
		var half := t.get_width() / 2.0
		c.draw_texture(t, b.pos - Vector2(half, half))


# --- pieces ------------------------------------------------------------------------------

func _draw_enemy(c: Node2D, e) -> void:
	var tint := Color(2.2, 2.2, 2.2) if e.flash > 0.0 else Color.WHITE
	match e.id:
		"turret":
			_sprite(c, "turret_base", e.pos, 0.0, tint)
			_sprite(c, "turret_gun", e.pos, e.aim - PI / 2.0, tint)
		"crawler":
			_sprite(c, "crawler", e.pos, 0.0, tint)
			_sprite(c, "crawler_gun", e.pos + Vector2(0, -2), e.aim - PI / 2.0, tint)
		"boat":
			var flip := -1.0 if e.vel.x < 0.0 else 1.0
			_sprite(c, "boat", e.pos, 0.0, tint, 1.0, flip)
		_:
			_sprite(c, e.sprite, e.pos, _heading(e), tint)
	for part in e.parts:
		var at: Vector2 = part.pos()
		if part.dead:
			_sprite(c, part.sprite, at, 0.0, Color(0.35, 0.3, 0.28))
			if int(_time * 6.0 + at.x) % 3 == 0 and not Style.calm():
				c.draw_texture_rect(_glow, Rect2(at - Vector2(10, 18), Vector2(20, 20)), false, Color(0.2, 0.2, 0.2, 0.5))
		else:
			var flip := -1.0 if part.offset.x < 0.0 else 1.0
			_sprite(c, part.sprite, at, part.aim - PI / 2.0 if part.sprite == "hulk_cannon" else 0.0, Color(2.2, 2.2, 2.2) if part.flash > 0.0 else Color.WHITE, 1.0, flip)


## Aircraft that swoop and weave point where they're going (their art faces down).
func _heading(e) -> float:
	if e.id in ["gnat", "kite"] and e.vel.length() > 1.0:
		return e.vel.angle() - PI / 2.0
	return 0.0


func _draw_pickup(c: Node2D, p) -> void:
	var bob := sin(p.age * 5.0) * 2.0
	match p.kind:
		"weapon":
			var col: Color = Style.WEAPON[world.pickup_colour(p)]
			c.draw_texture_rect(_glow, Rect2(p.pos - Vector2(26, 26), Vector2(52, 52)), false, Color(col, 0.7))
			_sprite(c, "pickup", p.pos + Vector2(0, bob), 0.0, col.lightened(0.25))
		"darts", "busters":
			_sprite(c, "pickup_" + p.kind, p.pos + Vector2(0, bob), 0.0, Color.WHITE)
		"bomb":
			_sprite(c, "pickup_bomb", p.pos + Vector2(0, bob), 0.0, Color.WHITE)
		"medal":
			var spin := absf(cos(p.age * 4.0))
			_sprite(c, "medal", p.pos, 0.0, Color.WHITE, 1.0, maxf(0.2, spin))


func _bank_frame() -> int:
	var n := Art.frames("player")
	if n <= 1:
		return 0
	var lean := clampf(world.player_vel.x / float(world.tuning.player.speed), -1.0, 1.0)
	return clampi(roundi((lean + 1.0) / 2.0 * (n - 1)), 0, n - 1)


func _sprite(c: Node2D, id: String, at: Vector2, angle: float, tint: Color, scale := 1.0, flip_x := 1.0) -> void:
	_sprite_frame(c, id, 0, at, angle, tint, scale, flip_x)


func _sprite_frame(c: Node2D, id: String, frame: int, at: Vector2, angle: float, tint: Color, scale := 1.0, flip_x := 1.0) -> void:
	var t := Art.tex(id)
	c.draw_set_transform(at, angle, Vector2(scale * flip_x, scale))
	if t == null:
		c.draw_circle(Vector2.ZERO, 16.0, Color(0.6, 0.6, 0.65) * tint)
	else:
		var n := Art.frames(id)
		var fw := t.get_width() / float(n)
		var size := Art.size(id)
		c.draw_texture_rect_region(t, Rect2(-size / 2.0, size), Rect2(fw * frame, 0, fw, t.get_height()), tint)
	c.draw_set_transform(Vector2.ZERO)
