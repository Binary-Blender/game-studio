extends Node3D
## The battle: a cut-paper stage, up to two robots against a line of enemies.
## Every hit and every guard is a Sync press. Skills spend the shared Charge
## battery and build per-robot Heat; overheat and the robot vents for a turn,
## then hits harder. Enemies telegraph their big moves a turn ahead.
##
## Started by Game.start_battle(); hands back with Game.end_battle(result).
## `-- --battle-demo <encounter>` plays an encounter by itself (for recording).

const Rules := preload("res://scripts/battle/rules.gd")
const Fighter := preload("res://scripts/battle/fighter.gd")
const SyncCue := preload("res://scripts/battle/sync_cue.gd")

const PAPER := Color("ece2cb")
const INK := Color("201a15")
const RUST := Color("9a3f24")
const ACCENT := Color("e0812f")
const GOLD := Color("ffd25e")
const HEAL := Color("9fe07a")
const PARTY_SLOTS := [Vector3(-2.3, 0, 0.7), Vector3(-4.6, 0, -0.5)]
const ENEMY_SLOTS := [Vector3(2.2, 0, 0.7), Vector3(3.9, 0, -0.5), Vector3(5.4, 0, 0.6), Vector3(6.8, 0, -0.4)]
const STATUS_NAMES := {"jammed": "JAMMED", "rusted": "RUSTED", "shorted": "SHORTED", "stunned": "STUNNED",
	"boosted": "BOOSTED", "cover": "COVERING", "taunt": "TAUNTING", "counter": "RETURN"}

signal _picked(value)

## Tests: no waiting; Syncs resolve at once.
var fast := false
## Demo and tests: the party chooses its own actions.
var auto := false
## Tests: receives the result instead of Game.end_battle.
var finish_hook := Callable()
## Tests: every Sync gives this ("perfect", "good", "miss").
var forced_sync := ""
## Tests: false to drive single moves by hand instead of running the fight.
var autostart := true
var encounter_id := ""
var encounter := {}
var party: Array = []      # active Fighters, slot order
var enemies: Array = []    # Fighters
var outcome := ""
var rewards := {}
var result := {}
var turn := 0
var log_lines: Array = []

var camera: Camera3D
var sync: Control
var _hud: CanvasLayer
var _banner: Label
var _banner_tween: Tween
var _menu: PanelContainer
var _menu_title: Label
var _menu_list: VBoxContainer
var _menu_desc: Label
var _menu_open := false
var _party_box: HBoxContainer
var _party_panels := {}    # Fighter -> {"panel", "hp", "hp_text", "heat", "status"}
var _enemy_bars := {}      # Fighter -> {"box", "bar"}
var _charge_bar: ProgressBar
var _charge_text: Label
var _cursor: Label3D
var _active_mark: Label3D
var _results: PanelContainer
var _targeting := false
var _target_list: Array = []
var _target_index := 0
var _confirming := false
var _font := SystemFont.new()
var _font_bold := SystemFont.new()
var _shake := 0.0
var _extracted: Array = []
var _demo := false
var _tutorial := false
var _cam_home := Vector3(0.6, 2.5, 8.6)
var _cam_look := Vector3(0.6, 1.1, 0)


func setup(encounter_name: String) -> void:
	encounter_id = encounter_name


func _ready() -> void:
	_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	_font.font_weight = 600
	_font_bold.font_names = _font.font_names
	_font_bold.font_weight = 800
	var args := OS.get_cmdline_user_args()
	var at := args.find("--battle-demo")
	if at >= 0:
		_demo = true
		auto = true
		if at + 1 < args.size():
			encounter_id = args[at + 1]
	if encounter_id == "":
		encounter_id = str(Game.battle_request.get("encounter", ""))
	encounter = DB.encounters.get(encounter_id, {})
	if encounter.is_empty():
		push_warning("Battle: unknown encounter '%s'" % encounter_id)
		encounter = {"enemies": ["scrap_rat"], "can_flee": true}
	_tutorial = encounter.get("tutorial", false)
	if Game.party.is_empty():
		_demo_party()
	Rules.ensure_full()

	_build_stage()
	_build_hud()
	sync = SyncCue.new()
	sync.auto = auto
	sync.fast = fast
	sync.forced = forced_sync
	sync.window = 1.3 if Rules.has_effect("lucky_sync") else 1.0
	sync.aim_window = 1.8 if Rules.has_effect("lock_on") else 1.0
	_hud.add_child(sync)
	_spawn_fighters()
	_refresh_hud()
	Audio.music(str(encounter.get("music", "battle")))
	if autostart:
		_run.call_deferred()


func _demo_party() -> void:
	for id in ["stamp", "howie", "mercy"]:
		if DB.party.has(id):
			Game.join_party(id)
	var boss := false
	for e in encounter.get("enemies", []):
		boss = boss or DB.enemies.get(e, {}).get("boss", false)
	Game.progress["level"] = 5 if boss else 2
	Game.give("oil_can", 3)
	Game.give("spare_cell", 1)
	Game.give("scrap_bomb", 1)


# --- the battle loop -------------------------------------------------------------

func _run() -> void:
	await _intro()
	while outcome == "":
		await _player_phase()
		if _check_end():
			break
		await _enemy_phase()
		_check_end()
		turn += 1
	await _finish()


func _intro() -> void:
	var names := []
	for e in enemies:
		names.append(e.display_name)
	_say(str(encounter.get("intro", "%s!" % " & ".join(PackedStringArray(names)))))
	for f in party:
		var target: Vector3 = f.home
		f.position = target + Vector3(-5, 0, 0)
		var tween := create_tween()
		tween.tween_property(f, "position", target, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _wait(1.0)
	# A chip can grant it, or the world does when Stamp hits a field enemy on contact.
	if Rules.has_effect("first_strike") or bool(Game.battle_request.get("first_strike", false)):
		_say("First strike!")
		for e in _alive(enemies):
			await _hit(e, 1, "good", null)
	if _tutorial:
		_say("Press A / Space / E when the ring meets the circle. On attacks AND when you're hit!")
		await _wait(2.4)


func _player_phase() -> void:
	_bring_in_reserves()
	var cool := 3 if Rules.has_effect("cooling") else 2
	for f in _alive(party):
		f.heat = maxi(0, f.heat - cool)
		if Rules.has_effect("regen") and f.hp < f.max_hp:
			f.hp += 1
			_store(f)
	if Rules.has_effect("charge_regen"):
		Game.charge = mini(Rules.max_charge(), Game.charge + 1)
	for f in _alive(party):
		await _tick_statuses(f)
	_refresh_hud()
	if _check_end():
		return
	var order := _alive(party)
	order.sort_custom(func(a, b): return a.speed > b.speed)
	for f in order:
		if outcome != "" or not f.alive():
			continue
		_mark(f)
		if f.overheated:
			await _vent(f, true)
			continue
		if f.statuses.has("stunned"):
			_popup(f, "STUNNED", PAPER)
			await _wait(0.6)
			continue
		var action: Dictionary = await _choose(f)
		await _perform(f, action)
		if f.alive() and f.heat >= f.heat_cap and not f.overheated:
			f.overheated = true
			Audio.sfx("overheat")
			_popup(f, "OVERHEATED!", Color("ff6a3d"))
			_say("%s overheats! It'll have to vent next turn." % f.display_name)
			await _wait(0.8)
		_refresh_hud()
		if _check_end():
			return
	_mark(null)


func _enemy_phase() -> void:
	for e in enemies:
		if outcome != "" or not e.alive():
			continue
		await _tick_statuses(e)
		if not e.alive():
			await _on_down(e, null)
			if _check_end():
				return
			continue
		if e.statuses.has("stunned"):
			_popup(e, "STUNNED", PAPER)
			await _wait(0.5)
			continue
		var move: Dictionary
		if not e.pending_move.is_empty():
			move = e.pending_move
			e.pending_move = {}
		else:
			move = _pick_move(e)
			if move.get("telegraph", false):
				e.pending_move = move
				_say(str(move.get("windup", "%s is winding up something big!" % e.display_name)))
				_popup(e, "!", GOLD)
				e.flutter()
				await _wait(1.1)
				continue
		await _enemy_move(e, move)
		_refresh_hud()
		if _check_end():
			return


func _check_end() -> bool:
	if outcome != "":
		return true
	if _alive(enemies).is_empty():
		outcome = "win"
	elif _alive(party).is_empty() and _reserves_alive().is_empty():
		outcome = "lose"
	return outcome != ""


# --- choosing ---------------------------------------------------------------------

func _choose(f) -> Dictionary:
	if auto:
		await _wait(0.35)
		return _auto_choose(f)
	while true:
		var options := [["Attack", "attack", true], ["Skills", "skills", not f.statuses.has("jammed")],
			["Items", "items", _battle_items().size() > 0], ["Vent", "vent", true],
			["Swap", "swap", _reserves_alive().size() > 0], ["Flee", "flee", encounter.get("can_flee", true)]]
		var pick = await _menu_pick(options, f.display_name, f)
		match str(pick):
			"attack":
				var target = await _pick_target(_alive(enemies))
				if target != null:
					return {"type": "attack", "target": target}
			"skills":
				var skill = await _menu_pick(_skill_options(f), "SKILLS  ·  Charge %d" % Game.charge, f)
				if str(skill) != "back":
					var target = await _target_for(str(DB.skills[skill].get("target", "enemy")), f)
					if target != null:
						return {"type": "skill", "skill": skill, "target": target}
			"items":
				var item = await _menu_pick(_item_options(), "ITEMS", f)
				if str(item) != "back":
					var target = await _target_for(str(DB.items[item].get("target", "ally")), f)
					if target != null:
						return {"type": "item", "item": item, "target": target}
			"vent":
				return {"type": "vent"}
			"swap":
				var options2 := []
				for id in _reserves_alive():
					options2.append([str(DB.party.get(id, {}).get("name", id)), id, true])
				var who = await _menu_pick(options2, "SWAP IN", f)
				if str(who) != "back":
					return {"type": "swap", "to": who}
			"flee":
				return {"type": "flee"}
	return {}


func _auto_choose(f) -> Dictionary:
	var foes := _alive(enemies)
	var weakest = foes[0]
	for e in foes:
		if e.hp < weakest.hp:
			weakest = e
	var usable := []
	for s in _learned(f):
		if _can_use(f, s):
			usable.append(s)
	for s in usable:
		var sk: Dictionary = DB.skills[s]
		match str(sk.get("kind", "")):
			"revive":
				var down := _downed_party()
				if not down.is_empty():
					return {"type": "skill", "skill": s, "target": down[0]}
			"heal":
				var low = _lowest_ally()
				if low != null and low.hp * 2 < low.max_hp:
					return {"type": "skill", "skill": s, "target": "all" if sk.get("target") == "all_allies" else low}
			"extract":
				if weakest.hp * 3 <= weakest.max_hp and str(weakest.data.get("chip", "")) != "" and not weakest.data.get("boss", false):
					return {"type": "skill", "skill": s, "target": weakest}
	if f.heat >= f.heat_cap - 2 and randf() < 0.6:
		return {"type": "vent"}
	var attacks := usable.filter(func(s): return DB.skills[s].get("kind") in ["damage", "stun"])
	if not attacks.is_empty() and randf() < 0.5:
		var s = attacks.pick_random()
		return {"type": "skill", "skill": s, "target": "all" if DB.skills[s].get("target") == "all_enemies" else weakest}
	return {"type": "attack", "target": weakest}


func _learned(f) -> Array:
	var list := []
	for s in f.data.get("skills", []):
		if DB.skills.has(s) and int(DB.skills[s].get("level", 1)) <= Rules.level():
			list.append(s)
	return list


func _can_use(f, skill_id: String) -> bool:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	if sk.is_empty() or f.statuses.has("jammed") or Game.charge < int(sk.get("charge", 0)):
		return false
	if sk.get("kind") == "revive":
		return not _downed_party().is_empty()
	return true


func _skill_options(f) -> Array:
	var options := []
	for s in _learned(f):
		var sk: Dictionary = DB.skills[s]
		var label := "%s   [%d Charge · +%d Heat]" % [sk.get("name", s), int(sk.get("charge", 0)), int(sk.get("heat", 0))]
		options.append([label, s, _can_use(f, s), str(sk.get("desc", ""))])
	return options


func _battle_items() -> Array:
	var list := []
	for id in Game.items:
		if DB.items.has(id) and DB.items[id].get("battle", true) and Game.count(id) > 0:
			list.append(id)
	list.sort()
	return list


func _item_options() -> Array:
	var options := []
	for id in _battle_items():
		var item: Dictionary = DB.items[id]
		options.append(["%s  x%d" % [item.get("name", id), Game.count(id)], id, true, str(item.get("desc", ""))])
	return options


## Resolves a target kind to a Fighter, "all", or null (cancelled / none).
func _target_for(kind: String, f):
	match kind:
		"enemy":
			return await _pick_target(_alive(enemies))
		"ally":
			return await _pick_target(_alive(party))
		"ally_down":
			var down := _downed_party()
			if down.is_empty():
				return null
			return await _pick_target(down)
		"self":
			return f
		"all_enemies", "all_allies", "none":
			return "all"
	return null


# --- doing --------------------------------------------------------------------------

func _perform(f, action: Dictionary) -> void:
	match str(action.get("type", "attack")):
		"attack":
			await _do_attack(f, action.target)
		"skill":
			await _do_skill(f, str(action.skill), action.get("target"))
		"item":
			await _do_item(f, str(action.item), action.get("target"))
		"vent":
			await _vent(f, false)
		"swap":
			await _swap(f, str(action.to))
		"flee":
			await _flee()


func _do_attack(f, target) -> void:
	if target == null or not target.alive():
		target = _alive(enemies)[0]
	await _lunge(f, target)
	var res := await _sync_ring(target)
	var dmg := Rules.damage(f.power(), target.plating(), res, _use_super(f))
	await _hit(target, dmg, res, f)
	await _go_home(f)


func _do_skill(f, skill_id: String, target) -> void:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	Game.charge = maxi(0, Game.charge - int(sk.get("charge", 0)))
	f.heat += int(sk.get("heat", 0))
	_say("%s: %s" % [f.display_name, sk.get("name", skill_id)])
	Audio.sfx("confirm")
	_refresh_hud()
	await _wait(0.35)
	match str(sk.get("kind", "damage")):
		"damage":
			await _skill_damage(f, sk, target)
		"heal":
			await _skill_heal(sk, target)
		"revive":
			if target is Object:
				var res := await _sync_ring(target)
				_revive(target, int(sk.get("power", 50)) + (15 if res == "perfect" else 0))
		"status":
			var res := "good"
			if sk.get("sync", "") == "press":
				res = await _sync_ring(f if target is String else target)
			var turns := int(sk.get("turns", 2)) + (1 if res == "perfect" else 0)
			var who: Array = _alive(party) if target is String else [target]
			for w in who:
				w.statuses[str(sk.status)] = turns
				_popup(w, STATUS_NAMES.get(str(sk.status), str(sk.status)), GOLD)
			await _wait(0.6)
		"cleanse":
			for w in (_alive(party) if target is String else [target]):
				for s in Rules.NEGATIVE_STATUSES:
					w.statuses.erase(s)
				w.heat = maxi(0, w.heat - 4)
				_popup(w, "CLEAN", HEAL)
			Audio.sfx("heal")
			await _wait(0.6)
		"extract":
			await _skill_extract(f, sk, target)
		"stun":
			await _lunge(f, target, 0.6)
			var res := await _sync_ring(target)
			if target.data.get("boss", false):
				_popup(target, "IGNORES IT", PAPER)
			elif res == "miss":
				_popup(target, "REFUSES", PAPER)
			else:
				target.statuses["stunned"] = 2 if res == "perfect" else 1
				_popup(target, "STANDS DOWN", GOLD)
			await _go_home(f)
	_refresh_hud()


func _skill_damage(f, sk: Dictionary, target) -> void:
	var targets: Array = _alive(enemies) if target is String else [target]
	if sk.get("no_flying", false):
		targets = targets.filter(func(e): return not e.data.get("flying", false))
		if targets.is_empty():
			_say("Nothing to hit down here. They're all in the air!")
			await _wait(0.8)
			return
	var ranged: bool = sk.get("ranged", false)
	var hits := int(sk.get("hits", 1))
	var mode := str(sk.get("sync", "press"))
	if not ranged and targets.size() == 1:
		await _lunge(f, targets[0])
	var power: int = f.power() + int(sk.get("power", 0))
	var superhit := _use_super(f)
	if mode == "aim" or mode == "mash":
		var res := "miss"
		if mode == "aim":
			res = await sync.aim()
		else:
			res = await sync.mash()
		if res == "miss" and sk.has("miss_text"):
			_say(str(sk.miss_text))
		for t in targets:
			if t.alive():
				var dmg := Rules.damage(power, t.plating(), res, superhit, sk.get("pierce", false))
				if res == "miss" and mode == "aim":
					dmg = 0
				await _hit(t, dmg, res, f, sk)
	else:
		for i in hits:
			var live := targets.filter(func(e): return e.alive())
			if live.is_empty():
				break
			var res := await _sync_ring(live[0] if live.size() == 1 else null)
			for t in live:
				var dmg := Rules.damage(power, t.plating(), res, superhit and i == 0, sk.get("pierce", false))
				await _hit(t, dmg, res, f, sk)
	await _go_home(f)


func _skill_heal(sk: Dictionary, target) -> void:
	var who: Array = _alive(party) if target is String else [target]
	var res := await _sync_ring(who[0] if who.size() == 1 else null)
	var amount := int(sk.get("power", 5)) + (3 if res == "perfect" else (-2 if res == "miss" else 0))
	if Rules.has_effect("medic"):
		amount += 3
	for w in who:
		_heal(w, amount)
	Audio.sfx("heal")
	await _wait(0.6)


## Stamp's "Sign for It": a weakened enemy signs over its chip and is delivered.
func _skill_extract(f, sk: Dictionary, target) -> void:
	await _lunge(f, target, 0.8)
	var res := await _sync_ring(target)
	var chip := str(target.data.get("chip", ""))
	var limit := 2 if res == "perfect" else 3   # Perfect works at half health, else a third
	if chip != "" and res != "miss" and not target.data.get("boss", false) and target.hp * limit <= target.max_hp:
		_extracted.append(chip)
		Audio.sfx("chip")
		_popup(target, "SIGNED FOR!", GOLD)
		_say("%s signs over its %s." % [target.display_name, DB.chips.get(chip, {}).get("name", "chip")])
		target.hp = 0
		await _wait(0.4)
		await _tween_wait(target.deliver())
		log_lines.append("extract %s" % chip)
	else:
		_say("%s won't sign. Wear it down first." % target.display_name if res != "miss" else "Smudged the signature!")
		await _hit(target, Rules.damage(f.power() + int(sk.get("power", 0)), target.plating(), "miss"), res, f)
	await _go_home(f)


func _do_item(f, item_id: String, target) -> void:
	var item: Dictionary = DB.items.get(item_id, {})
	if not Game.take(item_id):
		return
	_say("%s uses %s." % [f.display_name, item.get("name", item_id)])
	Audio.sfx("item")
	await _wait(0.4)
	var amount := int(item.get("amount", 0))
	match str(item.get("kind", "")):
		"heal":
			_heal(target if target is Object else f, amount)
		"revive":
			if target is Object:
				_revive(target, amount)
		"charge":
			Game.charge = mini(Rules.max_charge(), Game.charge + amount)
			_popup(f, "+%d CHARGE" % amount, GOLD)
		"cool":
			var w = target if target is Object else f
			w.heat = 0
			w.overheated = false
			_popup(w, "COOLED", Color("8fd3ff"))
		"damage_all":
			for e in _alive(enemies):
				await _hit(e, amount, "good", f)
		"flee":
			if encounter.get("can_flee", true):
				outcome = "flee"
	await _wait(0.4)
	_refresh_hud()


func _vent(f, forced: bool) -> void:
	_steam(f)
	Audio.sfx("vent")
	f.heat = 0
	if forced:
		f.overheated = false
		f.supercharged = true
		_say("%s vents a column of steam. Its next hit will be SUPERCHARGED." % f.display_name)
		_popup(f, "VENTING", PAPER)
	else:
		f.statuses.erase("shorted")
		Game.charge = mini(Rules.max_charge(), Game.charge + 1)
		_popup(f, "VENT  +1 CHARGE", Color("8fd3ff"))
	_refresh_hud()
	await _wait(0.9)


func _swap(f, robot_id: String) -> void:
	var slot := party.find(f)
	_store(f)
	var out := create_tween()
	out.tween_property(f, "position:x", f.position.x - 6, 0.3)
	await _tween_wait(out)
	f.queue_free()
	_remove_hud(f)
	var fresh = _make_robot(robot_id, PARTY_SLOTS[slot])
	party[slot] = fresh
	fresh.position.x -= 6
	_add_party_panel(fresh)
	var into := create_tween()
	into.tween_property(fresh, "position:x", fresh.home.x, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_say("%s steps in!" % fresh.display_name)
	await _tween_wait(into)
	_refresh_hud()


func _flee() -> void:
	if not encounter.get("can_flee", true):
		_say("There's no running from this one.")
		await _wait(1.0)
		return
	_say("Run for it!")
	var res: String = await sync.mash()
	var party_speed := 0.0
	var enemy_speed := 0.0
	for f in _alive(party):
		party_speed += f.speed / float(_alive(party).size())
	for e in _alive(enemies):
		enemy_speed += e.speed / float(_alive(enemies).size())
	var chance := Rules.flee_chance(party_speed, enemy_speed) + (1.0 if res == "perfect" else (0.25 if res == "good" else 0.0))
	if randf() < chance:
		outcome = "flee"
		for f in _alive(party):
			f.play("walk")
			create_tween().tween_property(f, "position:x", f.position.x - 8, 0.6)
		await _wait(0.6)
	else:
		_say("Couldn't get away!")
		await _wait(0.8)


# --- enemies ------------------------------------------------------------------------------

func _pick_move(e) -> Dictionary:
	var options := []
	var total := 0.0
	for m in e.moves:
		var need := str(m.get("needs", ""))
		if need == "few_allies" and _alive(enemies).size() >= 3:
			continue
		if need == "ally_hurt" and not _alive(enemies).any(func(o): return o != e and o.hp < o.max_hp):
			continue
		if need == "has_items" and Game.items.is_empty():
			continue
		if e.statuses.has("jammed") and m.get("kind", "hit") != "hit":
			continue
		options.append(m)
		total += float(m.get("weight", 1))
	if options.is_empty():
		return {"name": "Swipe", "kind": "hit", "power": 0}
	var roll := randf() * total
	for m in options:
		roll -= float(m.get("weight", 1))
		if roll <= 0:
			return m
	return options[-1]


func _enemy_move(e, move: Dictionary) -> void:
	var kind := str(move.get("kind", "hit"))
	_say("%s: %s" % [e.display_name, move.get("name", "Attack")])
	await _wait(0.3)
	match kind:
		"hit", "all", "steal_item", "steal_scrap":
			var targets: Array = _alive(party) if kind == "all" else [_enemy_target()]
			if targets.is_empty() or targets[0] == null:
				return
			if not move.get("ranged", false):
				await _lunge(e, targets[0] if targets.size() == 1 else null)
			for i in int(move.get("hits", 1)):
				for t in targets:
					if not t.alive() or not e.alive():
						continue
					await _enemy_hit(e, t, move)
			await _go_home(e)
		"heal_allies":
			for o in _alive(enemies):
				_heal(o, int(move.get("power", 4)))
			Audio.sfx("heal")
			await _wait(0.6)
		"repair":
			_heal(e, int(move.get("power", 4)))
			await _wait(0.6)
		"buff":
			e.statuses["boosted"] = int(move.get("turns", 2))
			_popup(e, "POWERED UP", RUST)
			await _wait(0.6)
		"summon":
			var free := _free_enemy_slot()
			if free < 0:
				_say("...but nobody answers.")
			else:
				var spawn = _make_enemy(str(move.get("summon", "scrap_rat")), ENEMY_SLOTS[free])
				enemies.append(spawn)
				_add_enemy_bar(spawn)
				spawn.position.y = 3.0
				var drop := create_tween()
				drop.tween_property(spawn, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
				_shake = 0.2
				await _tween_wait(drop)
			await _wait(0.4)


func _enemy_target():
	var live := _alive(party)
	if live.is_empty():
		return null
	for f in live:
		if f.statuses.has("taunt"):
			return f
	return live.pick_random()


func _enemy_hit(e, t, move: Dictionary) -> void:
	# Howie's Shield Wall takes the hit for a partner.
	for f in _alive(party):
		if f != t and f.statuses.has("cover"):
			_popup(f, "COVER!", GOLD)
			t = f
			break
	var raw := maxi(1, e.power() + int(move.get("power", 0)) - t.plating())
	var res := await _sync_ring(t, true)
	var kind := str(move.get("kind", "hit"))
	if kind == "steal_item":
		var loot: Array = Game.items.keys().filter(func(id): return DB.items.has(id))
		if res == "miss" and not loot.is_empty():
			var stolen: String = loot.pick_random()
			Game.take(stolen)
			_say("%s magnetizes your %s!" % [e.display_name, DB.items.get(stolen, DB.parts.get(stolen, {})).get("name", stolen)])
			_popup(t, "STOLEN", RUST)
		else:
			_popup(t, "HELD ON!", GOLD)
		await _wait(0.6)
		return
	if kind == "steal_scrap":
		var lost := 0 if res != "miss" else mini(Game.scrap, int(move.get("power", 5)) * 2)
		Game.add_scrap(-lost)
		_popup(t, "-%d SCRAP" % lost if lost > 0 else "NO FINE!", RUST if lost > 0 else GOLD)
		await _wait(0.6)
		return
	var dmg := Rules.guarded(raw, res)
	if res != "miss":
		Audio.sfx("guard")
		_popup_result(t, "SUPERGUARD!" if res == "perfect" else "GUARD", GOLD if res == "perfect" else PAPER)
	await _hit(t, dmg, "", e)
	# Statuses only land if the guard wasn't Perfect.
	var status := str(move.get("status", ""))
	if status != "" and res != "perfect" and t.alive() and randf() < float(move.get("chance", 1.0)):
		t.statuses[status] = int(move.get("turns", 2))
		_popup(t, STATUS_NAMES.get(status, status), Color("c58cff"))
	# Counters: Stamp's Return to Sender, the Counter chip, spiked plating.
	if e.alive():
		var back := 0
		if t.statuses.has("counter") and res != "miss":
			back = raw
			t.statuses.erase("counter")
			_say("RETURN TO SENDER!")
		elif res == "perfect" and Rules.has_effect("counter"):
			back = 2
		elif res == "miss" and Rules.has_effect("spikes"):
			back = 1
		if back > 0:
			await _hit(e, back, "good", t)


# --- hits, healing, downs -------------------------------------------------------------

func _hit(t, dmg: int, res: String, attacker, sk := {}) -> void:
	if res != "":
		_popup_result(t, res.to_upper() + ("!" if res == "perfect" else ""), GOLD if res == "perfect" else (PAPER if res == "good" else Color("9a9a9a")))
	t.hp = maxi(0, t.hp - dmg)
	_popup(t, str(dmg), PAPER if t.is_enemy else Color("ff8a6a"), 1.0 + minf(dmg, 12) * 0.06)
	if dmg > 0:
		Audio.sfx("hit_heavy" if dmg >= 6 or res == "perfect" else "hit")
		_shake = 0.08 + minf(dmg, 12) * 0.018
		t.flutter()
		await _hit_pause(0.09 if res == "perfect" or dmg >= 6 else 0.05)
	else:
		Audio.sfx("miss" if res == "miss" else "guard")
	if not sk.is_empty() and sk.get("status", "") != "" and t.alive() and randf() < float(sk.get("chance", 1.0)):
		if not (t.data.get("boss", false) and sk.status == "stunned"):
			t.statuses[str(sk.status)] = int(sk.get("turns", 2))
			_popup(t, STATUS_NAMES.get(str(sk.status), str(sk.status)), Color("c58cff"))
	if not t.is_enemy:
		_store(t)
	log_lines.append("%s hits %s for %d (%s)" % [attacker.display_name if attacker else "-", t.display_name, dmg, res])
	_check_phase(t)
	_refresh_hud()
	if not t.alive():
		await _on_down(t, attacker)
	else:
		await _wait(0.25)


func _heal(w, amount: int) -> void:
	if not w.alive():
		return
	var before: int = w.hp
	w.hp = mini(w.max_hp, w.hp + amount)
	_popup(w, "+%d" % (w.hp - before), HEAL)
	if not w.is_enemy:
		_store(w)
	_refresh_hud()


func _revive(w, percent: int) -> void:
	if w.alive():
		return
	w.hp = maxi(1, w.max_hp * percent / 100)
	w.statuses.clear()
	w.heat = 0
	w.overheated = false
	w.rise()
	_popup(w, "BACK ONLINE", HEAL)
	Audio.sfx("heal")
	_store(w)


func _on_down(t, attacker) -> void:
	if t.is_enemy:
		var phase2: Dictionary = t.data.get("phase2", {})
		if t.data.get("reassemble", false) and not t.reassembled:
			await _reassemble(t, phase2)
			return
		Audio.sfx("scrap")
		await _tween_wait(t.fall())
		_remove_hud(t)
		if t.data.get("explodes", false) and attacker != null and not attacker.is_enemy and attacker.alive():
			_say("The %s goes off!" % t.display_name)
			_shake = 0.35
			await _hit(attacker, int(t.data.get("blast", 3)), "", t)
	else:
		_say("%s is down!" % t.display_name)
		t.statuses.clear()
		t.heat = 0
		t.overheated = false
		await _tween_wait(t.fall())


## The Reclaimer: knocked apart, it pulls the scrap back together and keeps coming.
func _reassemble(t, phase2: Dictionary) -> void:
	await _tween_wait(t.fall())
	_say(str(phase2.get("banner", "%s pulls itself back together!" % t.display_name)))
	_shake = 0.4
	Audio.sfx("hit_heavy")
	await _wait(1.0)
	t.reassembled = true
	t.phase = 2
	_apply_phase2(t, phase2)
	t.hp = int(phase2.get("integrity", t.max_hp / 2))
	t.max_hp = t.hp
	await _tween_wait(t.rise())
	_refresh_hud()


func _check_phase(t) -> void:
	if not t.is_enemy or t.phase != 1 or t.data.get("reassemble", false):
		return
	var phase2: Dictionary = t.data.get("phase2", {})
	if phase2.is_empty() or not t.alive() or t.hp > t.max_hp * float(phase2.get("at", 0.5)):
		return
	t.phase = 2
	_apply_phase2(t, phase2)
	_say(str(phase2.get("banner", "%s gets serious." % t.display_name)))
	_shake = 0.3


func _apply_phase2(t, phase2: Dictionary) -> void:
	t.base_power += int(phase2.get("power", 0))
	t.base_plating += int(phase2.get("plating", 0))
	if phase2.has("moves"):
		t.moves = phase2.moves
	t.pending_move = {}
	if t.has_anim("phase2"):
		t.play("phase2")


func _tick_statuses(f) -> void:
	for s in f.statuses.keys():
		if s == "shorted" and f.alive():
			_popup(f, "BZZT", Color("c58cff"))
			f.hp = maxi(0, f.hp - 1)
			if not f.is_enemy:
				f.heat += 1
				_store(f)
		f.statuses[s] = int(f.statuses[s]) - 1
		if int(f.statuses[s]) <= 0:
			f.statuses.erase(s)
	if not f.is_enemy and not f.alive():
		await _on_down(f, null)


# --- the end ------------------------------------------------------------------------------

func _finish() -> void:
	_mark(null)
	match outcome:
		"win":
			await _victory()
		"lose":
			Audio.sfx("defeat")
			_say("SIGNAL LOST")
			await _wait(2.2)
		"flee":
			_say("Got away!")
			await _wait(1.0)
	for f in party:
		f.heat = 0
		_store(f)
	for id in Game.robots:
		Game.robots[id]["heat"] = 0
	result = {"outcome": outcome, "rewards": rewards}
	if finish_hook.is_valid():
		finish_hook.call(result)
		return
	if _demo:
		await _wait(1.0)
		get_tree().quit()
		return
	Game.end_battle(result)


func _victory() -> void:
	Audio.music("victory")
	Audio.sfx("victory")
	var xp := 0
	var scrap := 0
	var drops := {}
	for e in enemies:
		xp += int(e.data.get("xp", 0))
		scrap += int(e.data.get("scrap", 0))
		for d in e.data.get("drops", []):
			if randf() < float(d.get("chance", 0)) * (1.5 if Rules.has_effect("scavenger") else 1.0):
				drops[d.id] = int(drops.get(d.id, 0)) + 1
		if e.data.get("chip_on_defeat", false) and str(e.data.get("chip", "")) != "":
			_extracted.append(str(e.data.chip))
	if Rules.has_effect("scavenger"):
		scrap = int(scrap * 1.25)
	Game.add_scrap(scrap)
	for id in drops:
		Game.give(id, drops[id])
	for chip in _extracted:
		Game.give(chip)
	var levels := Rules.add_xp(xp)
	if levels > 0:
		Rules.heal_all()
	# Downed robots limp home with 1 Integrity.
	for id in Game.party:
		if Rules.current_hp(id) <= 0:
			Rules.set_hp(id, 1)
	rewards = {"xp": xp, "scrap": scrap, "items": drops, "chips": _extracted.duplicate(), "levels": levels}

	_say("VICTORY!")
	for f in _alive(party):
		f.hop()
	var lines := ["+%d XP" % xp, "+%d SCRAP" % scrap]
	for id in drops:
		lines.append("%s x%d" % [DB.items.get(id, DB.parts.get(id, {})).get("name", id), drops[id]])
	for chip in _extracted:
		lines.append("CHIP: %s" % DB.chips.get(chip, {}).get("name", chip))
	_show_results("VICTORY", lines)
	await _confirm()
	for i in levels:
		Audio.sfx("levelup")
		var level := Rules.level() - levels + i + 1
		var choice = await _menu_pick([["+%d CHARGE  (a bigger shared battery)" % Rules.CHARGE_PER_FIRMWARE, "charge", true],
			["+1 MEMORY  (room for another chip)", "memory", true]], "LEVEL %d · FIRMWARE UPDATE" % level, null, i % 2)
		Rules.firmware("charge" if str(choice) == "back" else str(choice))
	if _results:
		_results.visible = false


# --- presentation helpers ---------------------------------------------------------------

func _sync_ring(target, guard := false) -> String:
	var at := get_viewport().get_visible_rect().size / 2.0
	if target != null:
		at = camera.unproject_position(target.global_position + Vector3(0, target.height * 0.55, 0))
	if _tutorial and not guard:
		sync.hint = "Press A / Space when the orange ring meets the circle"
	elif _tutorial:
		sync.hint = "GUARD: press as the hit lands. A Perfect blocks it all"
	var res: String = await sync.ring(at, 0.95 if _tutorial else (0.6 if guard else 0.72), guard)
	sync.hint = ""
	Audio.sfx({"perfect": "sync_perfect", "good": "sync_good", "miss": "miss"}[res])
	return res


func _use_super(f) -> bool:
	if f.supercharged:
		f.supercharged = false
		_popup(f, "SUPERCHARGED!", Color("ff6a3d"))
		return true
	return false


func _lunge(f, target, reach := 1.0) -> void:
	if fast:
		return
	if f.has_anim("walk"):
		f.play("walk")
	var to: Vector3 = f.home
	if target != null:
		var side := 1.0 if f.is_enemy else -1.0
		to = target.position + Vector3(side * (0.9 + target.width * 0.35), 0, 0.15)
		to = f.home.lerp(to, reach)
	var tween := create_tween()
	tween.tween_property(f, "position", to, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	if f.has_anim("attack"):
		f.play("attack", false)


func _go_home(f) -> void:
	if fast or not is_instance_valid(f):
		return
	var tween := create_tween()
	tween.tween_property(f, "position", f.home, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	if f.alive():
		f.play("idle")


func _wait(seconds: float) -> void:
	if fast:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(seconds).timeout


func _tween_wait(tween: Tween) -> void:
	if fast or tween == null or not tween.is_valid():
		await get_tree().process_frame
	else:
		await tween.finished


## A hit pause: the world freezes for a beat so blows land.
func _hit_pause(seconds: float) -> void:
	if fast:
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


func _confirm() -> void:
	if auto or fast:
		await _wait(1.6)
		return
	_confirming = true
	await _picked
	_confirming = false


func _store(f) -> void:
	if f.is_enemy:
		return
	Rules.set_hp(f.id, f.hp)
	Game.robots[f.id]["heat"] = f.heat


func _alive(list: Array) -> Array:
	return list.filter(func(f): return is_instance_valid(f) and f.alive())


func _downed_party() -> Array:
	return party.filter(func(f): return not f.alive())


func _reserves_alive() -> Array:
	var active := party.map(func(f): return f.id)
	return Game.party.filter(func(id): return not id in active and Rules.current_hp(id) > 0)


func _lowest_ally():
	var low = null
	for f in _alive(party):
		if low == null or float(f.hp) / f.max_hp < float(low.hp) / low.max_hp:
			low = f
	return low


func _free_enemy_slot() -> int:
	for i in ENEMY_SLOTS.size():
		var taken := false
		for e in _alive(enemies):
			if is_equal_approx(e.home.x, ENEMY_SLOTS[i].x):
				taken = true
		if not taken:
			return i
	return -1


func _bring_in_reserves() -> void:
	for i in party.size():
		var f = party[i]
		if f.alive():
			continue
		var reserves := _reserves_alive()
		if reserves.is_empty():
			return
		f.queue_free()
		_remove_hud(f)
		var fresh = _make_robot(reserves[0], PARTY_SLOTS[i])
		party[i] = fresh
		_add_party_panel(fresh)
		_say("%s steps in!" % fresh.display_name)


func _spawn_fighters() -> void:
	var active := []
	for id in Game.party:
		if Rules.current_hp(id) > 0 and active.size() < 2:
			active.append(id)
	if active.is_empty() and not Game.party.is_empty():
		Rules.set_hp(Game.party[0], 1)
		active.append(Game.party[0])
	for i in active.size():
		var f = _make_robot(active[i], PARTY_SLOTS[i])
		party.append(f)
		_add_party_panel(f)
	var list: Array = encounter.get("enemies", [])
	var seen := {}
	for i in mini(list.size(), ENEMY_SLOTS.size()):
		var e = _make_enemy(str(list[i]), ENEMY_SLOTS[i])
		seen[e.display_name] = int(seen.get(e.display_name, 0)) + 1
		enemies.append(e)
	# Two of a kind get letters, so you know which one you're hitting.
	var counts := {}
	for e in enemies:
		if int(seen[e.display_name]) > 1:
			counts[e.display_name] = int(counts.get(e.display_name, 0)) + 1
			e.display_name += " " + "ABCD"[int(counts[e.display_name]) - 1]
	for e in enemies:
		_add_enemy_bar(e)


func _make_robot(id: String, slot: Vector3):
	var f = Fighter.new()
	f.id = id
	f.data = DB.party.get(id, {})
	f.display_name = str(f.data.get("name", id.to_upper()))
	f.max_hp = Rules.max_integrity(id)
	f.hp = Rules.current_hp(id)
	f.base_power = Rules.stat(id, "power")
	f.base_plating = Rules.stat(id, "plating")
	f.speed = Rules.stat(id, "speed")
	f.heat_cap = Rules.stat(id, "heat_cap")
	f.heat = int(Game.robots.get(id, {}).get("heat", 0))
	f.position = slot
	f.home = slot
	add_child(f)
	f.build(str(f.data.get("art", id)), float(f.data.get("height", 1.5)), false, Color(str(f.data.get("color", "#4a7fa0"))))
	if not f.alive():
		f.fall(true)
	return f


func _make_enemy(id: String, slot: Vector3):
	var data: Dictionary = DB.enemies.get(id, {})
	var f = Fighter.new()
	f.id = id
	f.is_enemy = true
	f.data = data
	f.display_name = str(data.get("name", id.to_upper()))
	f.max_hp = int(data.get("integrity", 5))
	f.hp = f.max_hp
	f.base_power = int(data.get("power", 1))
	f.base_plating = int(data.get("plating", 0))
	f.speed = int(data.get("speed", 3))
	f.moves = data.get("moves", [])
	f.position = slot + (Vector3(0, 0.9, 0) if data.get("flying", false) else Vector3.ZERO)
	f.home = f.position
	add_child(f)
	f.build(str(data.get("art", id)), float(data.get("height", 1.2)), true, Color(str(data.get("color", "#7a5a48"))))
	return f


# --- stage ----------------------------------------------------------------------------------

func _build_stage() -> void:
	var bg_name := str(encounter.get("background", "battle_yard"))
	var night := bg_name.contains("tower")
	var noon := bg_name.contains("suburb")
	var horizon := Color("b98a68")
	var top := Color("27313c")
	if night:
		horizon = Color("6a5a6a")
		top = Color("141a2c")
	elif noon:
		horizon = Color("b9b39a")
		top = Color("6f8296")

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = top
	sky_material.sky_horizon_color = horizon
	sky_material.ground_horizon_color = horizon
	sky_material.ground_bottom_color = Color("2b2420")
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8e8f97") if not night else Color("7a7488")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = horizon.darkened(0.1)
	env.fog_density = 0.014
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe0bd") if not night else Color("ffc9a0")
	sun.light_energy = 1.0 if not night else 0.8
	sun.rotation_degrees = Vector3(-40, 25, 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)

	# Ground: a paper stage floor with a grubby noise texture.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.set_color(0, Color("231f1c"))
	ramp.set_color(1, Color("5e5046") if not noon else Color("6f7552"))
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	texture.generate_mipmaps = true
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_texture = texture
	ground_material.uv1_scale = Vector3(8, 4, 1)
	ground_material.roughness = 1.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 30)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = ground_material
	ground.position = Vector3(0, 0, -8)
	add_child(ground)

	# The stage's front lip: a strip of card, like the edge of a toy theatre.
	var lip := MeshInstance3D.new()
	var lip_mesh := BoxMesh.new()
	lip_mesh.size = Vector3(30, 0.18, 0.25)
	lip.mesh = lip_mesh
	var lip_material := StandardMaterial3D.new()
	lip_material.albedo_color = PAPER.darkened(0.35)
	lip.material_override = lip_material
	lip.position = Vector3(0, 0.0, 2.6)
	add_child(lip)

	var info: Dictionary = DB.art(bg_name)
	if not info.is_empty() and ResourceLoader.exists(str(info.get("file", ""))):
		var backdrop = Fighter.new()
		backdrop.display_name = ""
		backdrop.position = Vector3(0.6, 0, -6.5)
		add_child(backdrop)
		backdrop.build(bg_name, 9.0, false, Color.GRAY)
		backdrop.card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_procedural_backdrop(night, noon)
	_sky_layers()

	camera = Camera3D.new()
	camera.fov = 42.0
	camera.position = _cam_home
	add_child(camera)
	camera.look_at(_cam_look)

	_cursor = _label3d("▼", 90, GOLD)
	_cursor.visible = false
	add_child(_cursor)
	_active_mark = _label3d("●", 40, ACCENT)
	_active_mark.visible = false
	add_child(_active_mark)


## Ruins in silhouette, stood up as card layers, for stages without painted art.
func _procedural_backdrop(night: bool, noon: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(encounter_id)
	for layer in 3:
		var z := -10.0 - layer * 6.0
		var shade := Color("2f2925").lerp(Color("6a5c55") if not night else Color("3a3448"), layer / 3.0)
		if noon:
			shade = Color("55604a").lerp(Color("9aa08c"), layer / 3.0)
		var x := -14.0
		while x < 16.0:
			var w := rng.randf_range(1.2, 3.5)
			var h := rng.randf_range(1.0, 3.0 + layer * 2.0)
			var block := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(w, h)
			quad.center_offset = Vector3(0, h / 2.0, 0)
			block.mesh = quad
			var material := StandardMaterial3D.new()
			material.albedo_color = shade
			material.roughness = 1.0
			block.material_override = material
			block.position = Vector3(x + w / 2.0, 0, z)
			add_child(block)
			x += w + rng.randf_range(-0.3, 0.6)


## The world's far layers (the Halo, the dead city) when the art exists, so a
## battle sits under the same sky as the area around it.
func _sky_layers() -> void:
	for layer in [["skyline_far", 9.0, Vector3(0, 0, -32), true], ["halo", 26.0, Vector3(0, -6, -80), false]]:
		var info: Dictionary = DB.art(layer[0])
		if info.is_empty() or not ResourceLoader.exists(str(info.get("file", ""))):
			continue
		var piece = Fighter.new()
		piece.position = layer[2]
		add_child(piece)
		piece.build(layer[0], layer[1], false, Color.GRAY)
		piece.set_process(false)
		piece.card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not layer[3]:
			piece._material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			piece._material.disable_fog = true


func _steam(f) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.amount = 24
	puff.lifetime = 0.9
	puff.explosiveness = 0.8
	puff.direction = Vector3(0, 1, 0)
	puff.spread = 35.0
	puff.initial_velocity_min = 1.5
	puff.initial_velocity_max = 3.0
	puff.gravity = Vector3(0, 0.5, 0)
	puff.scale_amount_min = 0.15
	puff.scale_amount_max = 0.35
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1, 1)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color(0.95, 0.95, 0.95, 0.7)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = material
	puff.mesh = mesh
	puff.position = f.position + Vector3(0, f.height * 0.8, 0.2)
	add_child(puff)
	puff.emitting = true
	get_tree().create_timer(1.5).timeout.connect(puff.queue_free)


func _process(delta: float) -> void:
	if camera:
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta)
			camera.h_offset = randf_range(-1, 1) * _shake * 0.6
			camera.v_offset = randf_range(-1, 1) * _shake * 0.4
		else:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
	for e in _enemy_bars:
		if not is_instance_valid(e):
			continue
		var box: Control = _enemy_bars[e].box
		box.visible = e.alive() and e.visible
		if box.visible:
			var p := camera.unproject_position(e.global_position + Vector3(0, e.height + 0.15, 0))
			box.position = p - Vector2(box.size.x / 2.0, box.size.y)
	if _targeting and not _target_list.is_empty():
		var t = _target_list[_target_index]
		_cursor.position = t.global_position + Vector3(0, t.height + 0.55 + sin(Time.get_ticks_msec() / 150.0) * 0.08, 0)
	if _active_mark.visible and _active_mark.has_meta("f"):
		var f = _active_mark.get_meta("f")
		if is_instance_valid(f):
			_active_mark.position = f.global_position + Vector3(0, f.height + 0.35 + sin(Time.get_ticks_msec() / 200.0) * 0.05, 0)


# --- HUD -------------------------------------------------------------------------------------

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)

	_banner = _label("", 26, PAPER, true)
	_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 22
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.offset_left = 260
	_banner.offset_right = -260
	_hud.add_child(_banner)

	# Charge: the shared battery, top left.
	var charge_box := VBoxContainer.new()
	charge_box.position = Vector2(26, 20)
	_hud.add_child(charge_box)
	_charge_text = _label("CHARGE", 16, PAPER, true)
	charge_box.add_child(_charge_text)
	_charge_bar = _bar(Color("ffd25e"), Vector2(210, 16))
	charge_box.add_child(_charge_bar)

	_party_box = HBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 14)
	_party_box.anchor_top = 1.0
	_party_box.anchor_bottom = 1.0
	_party_box.offset_left = 24
	_party_box.offset_top = -118
	_hud.add_child(_party_box)

	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _paper_box())
	_menu.anchor_top = 1.0
	_menu.anchor_bottom = 1.0
	_menu.offset_left = 24
	_menu.offset_top = -132
	_menu.offset_bottom = -132
	_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu.custom_minimum_size = Vector2(330, 0)
	_menu.visible = false
	_hud.add_child(_menu)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_menu.add_child(column)
	_menu_title = _label("", 15, RUST, true)
	_menu_title.remove_theme_color_override("font_outline_color")
	_menu_title.add_theme_constant_override("outline_size", 0)
	column.add_child(_menu_title)
	_menu_list = VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation", 2)
	column.add_child(_menu_list)
	_menu_desc = _label("", 13, INK)
	_menu_desc.add_theme_constant_override("outline_size", 0)
	_menu_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_desc.custom_minimum_size = Vector2(300, 0)
	column.add_child(_menu_desc)


func _add_party_panel(f) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_box())
	panel.custom_minimum_size = Vector2(250, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)
	var name_label := _label(f.display_name, 17, INK, true)
	name_label.add_theme_constant_override("outline_size", 0)
	column.add_child(name_label)
	var hp_text := _label("", 13, INK)
	hp_text.add_theme_constant_override("outline_size", 0)
	column.add_child(hp_text)
	var hp := _bar(Color("6fae4f"), Vector2(220, 12))
	column.add_child(hp)
	var heat := _bar(Color("e0812f"), Vector2(220, 8))
	column.add_child(heat)
	var status := _label("", 12, RUST, true)
	status.add_theme_constant_override("outline_size", 0)
	column.add_child(status)
	_party_box.add_child(panel)
	_party_panels[f] = {"panel": panel, "hp": hp, "hp_text": hp_text, "heat": heat, "status": status}


func _add_enemy_bar(e) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.custom_minimum_size = Vector2(120, 0)
	var name_label := _label(e.display_name, 13, PAPER, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var bar := _bar(Color("c0503a"), Vector2(120, 9))
	box.add_child(bar)
	_hud.add_child(box)
	_enemy_bars[e] = {"box": box, "bar": bar}


func _remove_hud(f) -> void:
	if _party_panels.has(f):
		_party_panels[f].panel.queue_free()
		_party_panels.erase(f)
	if _enemy_bars.has(f):
		_enemy_bars[f].box.queue_free()
		_enemy_bars.erase(f)


func _refresh_hud() -> void:
	_charge_text.text = "CHARGE  %d / %d" % [Game.charge, Rules.max_charge()]
	_charge_bar.max_value = Rules.max_charge()
	_charge_bar.value = Game.charge
	for f in _party_panels:
		if not is_instance_valid(f):
			continue
		var p: Dictionary = _party_panels[f]
		p.hp.max_value = f.max_hp
		p.hp.value = f.hp
		p.hp_text.text = "INTEGRITY %d/%d     HEAT %d/%d" % [f.hp, f.max_hp, f.heat, f.heat_cap]
		p.heat.max_value = f.heat_cap
		p.heat.value = mini(f.heat, f.heat_cap)
		var tags := []
		if f.overheated:
			tags.append("OVERHEATED")
		if f.supercharged:
			tags.append("SUPERCHARGED")
		for s in f.statuses:
			tags.append(STATUS_NAMES.get(s, s))
		if not f.alive():
			tags = ["DOWN"]
		p.status.text = "  ".join(PackedStringArray(tags))
	for e in _enemy_bars:
		if is_instance_valid(e):
			_enemy_bars[e].bar.max_value = e.max_hp
			_enemy_bars[e].bar.value = e.hp


func _show_results(title: String, lines: Array) -> void:
	_results = PanelContainer.new()
	_results.add_theme_stylebox_override("panel", _paper_box(26))
	_results.set_anchors_preset(Control.PRESET_CENTER)
	_results.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_results.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_results.add_child(column)
	var head := _label(title, 36, RUST, true)
	head.add_theme_constant_override("outline_size", 0)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	for line in lines:
		var l := _label(str(line), 20, INK, true)
		l.add_theme_constant_override("outline_size", 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(l)
	_hud.add_child(_results)
	_results.modulate.a = 0.0
	create_tween().tween_property(_results, "modulate:a", 1.0, 0.25)


## Shows a menu and waits. options: [[label, value, enabled, description?], ...].
## Returns the chosen value, or "back".
func _menu_pick(options: Array, title: String, f, auto_index := 0):
	if auto or fast:
		await _wait(0.5)
		var enabled := options.filter(func(o): return o[2])
		return enabled[mini(auto_index, enabled.size() - 1)][1] if not enabled.is_empty() else "back"
	_mark(f)
	for child in _menu_list.get_children():
		child.queue_free()
	_menu_title.text = title
	_menu_desc.text = ""
	var first: Button = null
	for o in options:
		var b := Button.new()
		b.text = str(o[0])
		b.disabled = not o[2]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", _font_bold)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_focus_color", RUST)
		b.add_theme_color_override("font_hover_color", RUST)
		b.add_theme_color_override("font_disabled_color", Color(INK, 0.35))
		var empty := StyleBoxEmpty.new()
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color(ACCENT, 0.35)
		focus.set_corner_radius_all(3)
		focus.set_content_margin_all(3)
		for state in ["normal", "disabled", "pressed"]:
			b.add_theme_stylebox_override(state, empty)
		b.add_theme_stylebox_override("hover", focus)
		b.add_theme_stylebox_override("focus", focus)
		var value = o[1]
		var desc := str(o[3]) if o.size() > 3 else ""
		b.pressed.connect(_on_pick.bind(value))
		b.focus_entered.connect(func():
			_menu_desc.text = desc
			Audio.sfx("cursor"))
		_menu_list.add_child(b)
		if first == null and o[2]:
			first = b
	_menu.visible = true
	_menu_open = true
	if first:
		first.grab_focus.call_deferred()
	var pick = await _picked
	_menu_open = false
	_menu.visible = false
	get_viewport().gui_release_focus()
	Audio.sfx("cancel" if str(pick) == "back" else "confirm")
	return pick


func _pick_target(list: Array):
	if list.is_empty():
		return null
	if auto or fast:
		return list[0]
	_target_list = list
	_target_index = 0
	_targeting = true
	_cursor.visible = true
	var pick = await _picked
	_targeting = false
	_cursor.visible = false
	if str(pick) == "back":
		return null
	return _target_list[_target_index]


func _on_pick(value) -> void:
	_picked.emit(value)


func _unhandled_input(event: InputEvent) -> void:
	if _targeting:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
			_target_index = posmod(_target_index - 1, _target_list.size())
			Audio.sfx("cursor")
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
			_target_index = posmod(_target_index + 1, _target_list.size())
			Audio.sfx("cursor")
		elif event.is_action_pressed("ui_accept"):
			_picked.emit("ok")
		elif event.is_action_pressed("ui_cancel"):
			_picked.emit("back")
		else:
			return
		get_viewport().set_input_as_handled()
	elif _menu_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_picked.emit("back")
	elif _confirming and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_picked.emit("ok")


func _mark(f) -> void:
	_active_mark.visible = f != null
	if f != null:
		_active_mark.set_meta("f", f)


func _say(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(2.2)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


func _popup(f, text: String, color: Color, size_scale := 1.0) -> void:
	if not is_instance_valid(f):
		return
	var label := _label3d(text, int(72 * size_scale), color)
	label.position = f.global_position + Vector3(randf_range(-0.2, 0.2), f.height + 0.2, 0.4)
	add_child(label)
	label.scale = Vector3.ONE * 0.4
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "position:y", label.position.y + 0.9, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


func _popup_result(f, text: String, color: Color) -> void:
	if not is_instance_valid(f):
		return
	var label := _label3d(text, 52, color)
	label.position = f.global_position + Vector3(0, f.height + 0.9, 0.5)
	add_child(label)
	var tween := create_tween()
	tween.tween_interval(0.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


func _label3d(text: String, font_size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = _font_bold
	label.font_size = font_size
	label.pixel_size = 0.005
	label.modulate = color
	label.outline_modulate = INK
	label.outline_size = 18
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 10
	label.outline_render_priority = 9
	return label


func _label(text: String, font_size: int, color: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font_bold if bold else _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 8)
	return label


func _bar(color: Color, min_size: Vector2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = min_size
	var back := StyleBoxFlat.new()
	back.bg_color = INK
	back.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _paper_box(pad := 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(3)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_offset = Vector2(5, 6)
	box.set_content_margin_all(pad)
	return box
