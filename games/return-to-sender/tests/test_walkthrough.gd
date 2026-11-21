extends RefCounted
## QA walkthrough: plays Chapters 1 to 4 in story order, New Game to "To be
## continued: Chapter Five: The Foundry", through the real engine.
##
## How it drives the game:
##  - Game.new_game(), Game.goto_area(), Game.end_battle() and Game.load_game()
##    run for real. Their scene changes land on a holder node that stands in as
##    the current scene, so the test runner survives them.
##  - Every area is the real area scene in its test mode (dialogue advances by
##    itself, exits/battles/saves are recorded in `area.requested`). The walker
##    moves Stamp a step per frame with the player's own clamp and push-out, so
##    triggers, exits, locked exits, blockers and field enemies all fire as they
##    would for a player. Actors are used with area.interact() (Interact button).
##  - Battles run the real battle scene in auto mode (Sync forced "good", retried
##    at "perfect" if lost), which pays its own rewards; then Game.end_battle()
##    returns to the area and the parked rest of the event plays.
##  - Between fights the "player" equips parts and installs chips with the
##    battle rules (what the pause menu does).
##  - Chapter 3 adds what a player does with the new mechanics: switch the
##    leader with the switch_leader action (Tab), let Howie wade deep water
##    while the others ride, let Pick dig mounds and the cave-in, and shop at
##    Customer Service through the real shop screen (rows pressed, Q to change
##    tab, Esc to leave).
##  - Chapter 4 walks the minefields the way a player does: press the ability
##    button (Mercy's Scan) every few metres, then plan a path round the red
##    flags (a grid A* over the area's live blockers, which the marked mines
##    are) and walk it. One unmarked mine is stepped on on purpose; the
##    shelling is stood in, dodged once and taken once; Pick's tunnels are dug
##    and crawled both ways; every delivery is carried and checked against
##    data/deliveries.json (and the Courier's Log reads the same).
## Plus static checks on the story data, a save/load round trip in each
## chapter, a game-over-then-load check, and a replay sweep that re-uses every
## actor to catch events that pay out twice.

const BattleScene := preload("res://scenes/battle/battle.tscn")
const Rules := preload("res://scripts/battle/rules.gd")
const Player := preload("res://scripts/world/player.gd")
const CourierLog := preload("res://scripts/ui/courier_log.gd")
const SLOT := 97          # a save slot no player uses; deleted afterwards
const TICK := 0.06        # seconds of player movement per frame (about 0.25 m)
const CHIP_PRIORITY := ["chip_gnaw", "chip_first_strike", "chip_sandbag", "chip_counter", "chip_thick_plating",
	"chip_edge_trim", "chip_coolant_loop", "chip_magnet"]
const GRID := 0.2         # path-planning cell, metres
const CLEAR := 0.3        # how far the planned path keeps from a blocker's edge
const LEG := 4.0          # metres walked in a minefield between two scans

var t
var area: Node = null
var flag_log: Array = []      # flags in the order they were first set
var battles: Array = []       # one line per fight
var visited: Array = []       # area ids in the order entered
var saves := 0
var notes: Array = []         # warnings that aren't failures
var _holder: Node
var _lose_next := ""          # encounter to lose on purpose (game-over test)
var _sweep := false
var _end_level := 0
var _abilities_at_entry := {} # area id -> abilities the party had on first entry
var _end_level_ch2 := 0
var _left_history: Array = [] # runner history of the area an event goto just left
var _end_level_ch4 := 0
var _blasts: Array = []       # every blast the party took: {"area", "kind", "at", "expected"}
var _expect_blast := ""       # "mine" / "shell" while a test means to get hit
var _results := {}            # encounter -> the battle result Dictionary (last one)
var _turns := {}              # encounter -> turns the last fight took
var _deliveries := {}         # data/deliveries.json, read straight from the file


func run(runner) -> void:
	t = runner
	var saved := _snap_game(true)
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/deliveries.json"))
	_deliveries = raw if raw is Dictionary else {}
	t.check(not _deliveries.is_empty(), "data/deliveries.json loads")
	_static_checks()

	Game.set_meta("world_test", true)
	if Game.has_meta("world_resume"):
		Game.remove_meta("world_resume")
	Game.flag_changed.connect(_on_flag)
	_holder = Node.new()
	_holder.name = "WalkthroughHolder"
	t.get_tree().root.add_child(_holder)
	t.get_tree().current_scene = _holder

	var done: bool = await _chapter_one()
	if done:
		done = await _chapter_two()
	if done:
		done = await _chapter_three()
	if done:
		done = await _chapter_four()
	t.check(done, "walkthrough: Chapters 1-4 completed from New Game to 'To be continued: Chapter Five: The Foundry'")
	if done:
		_story_order_checks()
		await _replay_sweep()
		await _new_game_after_game_over()
	_print_summary()

	# Tear down: give the scene back to the test runner, restore Game.
	Game.flag_changed.disconnect(_on_flag)
	var tree: SceneTree = t.get_tree()
	var cur := tree.current_scene
	tree.current_scene = t
	if cur != null and cur != t and is_instance_valid(cur):
		cur.queue_free()
	if is_instance_valid(_holder):
		_holder.queue_free()
	for meta in ["world_test", "world_resume"]:
		if Game.has_meta(meta):
			Game.remove_meta(meta)
	_restore(saved)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game._slot_path(SLOT)))
	await tree.process_frame
	await tree.process_frame


# =====================================================================================
# Chapter 1
# =====================================================================================

func _chapter_one() -> bool:
	# --- New Game: Depot Seven, inside ---------------------------------------------
	var old := _cur_id()
	Game.new_game()
	area = await _wait_new_area(old)
	if area == null:
		return _fail("New Game never loaded the start area")
	await _settle()
	_enter_log()
	t.check(Game.area_id == "depot_interior" and Game.party == ["stamp"], "new game: Stamp alone in depot_interior")
	t.check(Game.check("opening_done"), "ch1.opening ran on New Game")

	t.check(await _try_locked("depot_yard"), "depot_interior: the mail slot won't let Stamp out without the parcel")
	await _use("sorter")
	await _use("calendar")
	await _use("locker")
	t.check(Game.count("oil_can") == 2, "locker gives 2 oil cans")
	await _use("parcel")
	t.check(Game.check("has_parcel"), "parcel taken")
	await _use("shutter")
	if not await _take_exit("depot_yard"):
		return _fail("can't flat-pack out of the depot with the parcel")

	# --- Depot yard ------------------------------------------------------------------
	t.check(Game.check("seen_halo"), "yard: first sight of the Halo")
	await _use("sign")
	await _use("yard_crate")
	t.check(Game.count("spare_cell") >= 1, "yard crate: spare cell")
	t.check(await _try_locked("ashfall_road"), "yard: road east locked before meeting Howie / the tutorial")
	await _use("howie")
	if not ("howie" in Game.party and Game.check("howie_joined")):
		return _fail("Howie didn't join")
	await _go(12, 0)   # the rat ambush trigger
	t.check(Game.check("tutorial_done") and Game.check("trig.depot_yard.rat_ambush"), "tutorial fight ran and finished")
	await _use("yard_box")
	if not await _take_exit("ashfall_road"):
		return _fail("yard -> ashfall_road")

	# --- Ashfall Road: meet Grader, try the creek first --------------------------------
	await _use("road_box")
	await _go(5, 0)   # walk on down the road through the first-look trigger
	t.check(Game.check("trig.ashfall_road.road_first"), "road: first-look trigger fired")
	await _use("old_car")
	await _clear_enemies(["road_rats"])
	await _use("grader")
	t.check(Game.check("met_grader"), "met Grader")
	await _clear_enemies(["road_drone"])
	await _use("road_crate")
	if not await _take_exit("rust_creek"):
		return _fail("road -> rust_creek")
	t.check(not Game.check("bridge_paved"), "creek: bridge still out before Grader moves")
	t.check(await _try_locked("relay_base"), "creek: bridge exit locked before Grader")
	if not await _take_exit("ashfall_road"):
		return _fail("creek -> road (back)")
	if not await _take_exit("titan_field"):
		return _fail("road -> titan_field")

	# --- Titan Field: smash through to the marker ---------------------------------------
	await _clear_enemies(["field_rustler"])
	await _use("titan")
	t.check(Game.check("titan_core_noted"), "titan: core noted")
	t.check(not area.actors.cache.active, "titan_field: hidden cache stays hidden without Mercy")
	var r := await _go(36, 0)
	t.check(r == "blocked", "BUG CHECK: titan_field rubble (block 3.0 at z=0) must stop Stamp before Howie smashes it; walking at the marker slides round its back edge (got %s)" % r)
	t.check(Game.check("trig.titan_field.rubble_hint"), "rubble hint trigger fired")
	await _clear_enemies(["field_ticks"])
	t.check(area.party_has("smash"), "party can Smash when the rubble needs it")
	await _use("field_rubble")
	t.check(Game.check("cleared.titan_field.field_rubble"), "rubble smashed")
	await _use("marker")
	t.check(Game.check("has_marker") and Game.check("marker_found"), "marker carried")
	await _use("field_crate")
	t.check(Game.count("reinforced_chassis") + _equipped("reinforced_chassis") == 1, "field crate: reinforced chassis")
	if not await _take_exit("ashfall_road"):
		return _fail("titan_field -> road")

	# --- Grader moves on, the bridge gets paved ------------------------------------------
	await _use("grader")
	t.check(Game.check("grader_moving") and not Game.check("has_marker"), "Grader took the marker and rolled on")
	t.check(Game.count("magnet_hand") + _equipped("magnet_hand") >= 1, "Grader left the magnet hand")
	if not await _take_exit("rust_creek"):
		return _fail("road -> rust_creek (2)")
	t.check(Game.check("bridge_paved"), "creek: Grader paved the bridge on entry")
	await _clear_enemies(["creek_rustlers", "creek_drones"])
	await _use("creek_crate")
	await _use("grader_bridge")
	# Mid-chapter save and load at the creek post box.
	await _save_load_roundtrip("creek_box", "mid-Chapter 1 (rust_creek)")
	if not await _take_exit("relay_base"):
		return _fail("creek -> relay_base")

	# --- Relay Nine, base -------------------------------------------------------------------
	t.check(Game.check("met_signal"), "relay base: Signal's broadcast on entry")
	await _use("relay_box")
	await _clear_enemies(["base_drones"])
	await _use("signal_base")
	t.check(await _try_locked("relay_top"), "relay base: lift locked before the generator")
	await _use("generator")
	t.check(Game.check("tower_power"), "generator started (and the turret fight resolved)")
	t.check(_fought("turret_post"), "turret_post fought after the generator")
	await _clear_enemies(["base_rustlers"])
	var gate := await _go(36.7, 0.2)
	t.check(gate == "blocked", "BUG CHECK: relay_base compound gate (flat-pack) must stop Stamp walking round it (got %s)" % gate)
	if gate != "blocked":
		area.player.position = Vector3(28.5, 0, 0)   # undo the probe: back to the near side
	await _use("compound_gate")   # flat-pack through the gate
	t.check(area.player.position.x > 33.0, "flat-packed through the compound gate (x=%.1f)" % area.player.position.x)
	await _use("compound_crate")
	t.check(Game.count("patch_kit") >= 1, "compound crate: patch kit")
	await _use("compound_gate")   # and back
	t.check(area.player.position.x < 33.0, "flat-packed back out of the compound")
	if not await _take_exit("relay_top"):
		return _fail("relay_base -> relay_top")

	# --- Relay top: the Reclaimer ------------------------------------------------------------
	await _use("top_box")         # saves here, before the fight
	# Lose the boss once: game over, then load the save made at top_box.
	_lose_next = "reclaimer_boss"
	var lost := await _walk(Vector2(9, 0))
	t.check(lost == "battle" and _fought("reclaimer_boss"), "relay top: the Reclaimer ambush fires (got %s)" % lost)
	t.check(not Game.check("reclaimer_beaten"),
		"BUG CHECK: after a game over to the Reclaimer, loading a save must not play the boss's aftermath (reclaimer_beaten set without a fight)")
	if Game.check("reclaimer_beaten"):
		notes.append("stale world_resume after game over: loading the top_box save set reclaimer_beaten with no fight")
		# Load again: the stale resume was consumed, so this load is clean.
		var before := _cur_id()
		Game.load_game(SLOT)
		area = await _wait_new_area(before)
		await _settle()
	t.check(not Game.check("reclaimer_beaten") and not Game.check("trig.relay_top.reclaimer"), "a clean load puts the Reclaimer back")
	await _go(9, 0)
	await _settle()
	if not Game.check("reclaimer_beaten"):
		return _fail("Reclaimer fight didn't finish")
	t.check(_fought("reclaimer_boss"), "Reclaimer fought")
	await _use("signal_top")
	t.check(Game.check("halo_ping"), "Signal pinged Halo-3 (Chapter One complete)")
	t.check(area.runner.history.has("title"), "Chapter One complete card shown")
	if not await _take_exit("suburb_gate"):
		return _fail("relay_top -> suburb_gate")
	return true


# =====================================================================================
# Chapter 2
# =====================================================================================

func _chapter_two() -> bool:
	# --- Suburb gate: Lollipop ---------------------------------------------------------
	t.check(Game.check("ch2_started"), "Chapter Two card on entering the suburb")
	await _use("welcome")
	await _use("gate_box")
	await _use("gate_crate")
	t.check(await _try_locked("maple_lane"), "suburb gate: Lollipop stops the crossing")
	area.dialogue.auto_choice = 1   # argue first; her follow-up has only the promise
	await _use("lollipop")
	area.dialogue.auto_choice = 0
	t.check(Game.check("lollipop_ok"), "promise to check the school (via the argue branch)")
	if not await _take_exit("maple_lane"):
		return _fail("gate -> maple_lane")

	# --- Maple Lane, then the school ----------------------------------------------------
	await _use("lane_box")
	await _use("mailbox_a")
	await _use("turf")
	t.check(Game.check("met_turf"), "met Turf")
	await _clear_enemies(["lane_mowers"])
	await _use("notice")
	await _clear_enemies(["lane_sprinkler"])
	await _use("mailbox_b")
	t.check(not area.actors.garden_gnome.active, "maple_lane: hidden gnome stays hidden without Mercy")
	if not await _take_exit("hollow_school"):
		return _fail("lane -> hollow_school")
	t.check(Game.check("school_seen"), "school: on_enter ran")
	await _clear_enemies(["school_mowers", "school_watch"])
	await _use("swings")
	await _use("clock")
	var r := await _go(36, -0.4)
	t.check(r == "blocked", "BUG CHECK: hollow_school office rubble must stop Stamp before the smash; walking at the office slides round it (got %s)" % r)
	await _use("office_rubble")
	t.check(Game.check("cleared.hollow_school.office_rubble"), "school rubble smashed")
	await _use("attendance")
	t.check(Game.check("has_attendance"), "attendance sheet found")
	if not await _take_exit("maple_lane"):
		return _fail("school -> lane")
	if not await _take_exit("suburb_gate"):
		return _fail("lane -> gate (to Lollipop)")
	await _use("lollipop")
	t.check(Game.check("lollipop_rest") and Game.count("chip_counter") == 1,
		"Lollipop lowers her sign and gives the Counter chip")
	if not await _take_exit("maple_lane"):
		return _fail("gate -> lane (2)")
	await _clear_enemies(["lane_watch"])
	await _save_load_roundtrip("lane_box", "mid-Chapter 2 (maple_lane)")
	if not await _take_exit("community_center"):
		return _fail("lane -> community_center")

	# --- Community centre: Mercy ------------------------------------------------------------
	await _use("clinic_box")
	await _use("patient")
	t.check(await _try_locked("cul_de_sac"), "community centre: road east locked before Mercy joins")
	await _use("mercy")
	if not ("mercy" in Game.party and Game.check("mercy_joined")):
		return _fail("Mercy didn't join")
	t.check(_fought("watch_squad"), "watch_squad fought for the clinic")
	await _use("clinic_crate")
	if not await _take_exit("cul_de_sac"):
		return _fail("center -> cul_de_sac")

	# --- The close: find the hedge gap ------------------------------------------------------
	t.check(Game.check("close_seen"), "cul-de-sac on_enter ran")
	await _use("close_crate")
	await _clear_enemies(["close_squad", "close_sprinkler"])
	await _use("fountain")
	await _use("close_box")
	t.check(await _try_locked("hoa_clubhouse"), "cul-de-sac: hedge exit locked until the gap is found")
	t.check(Game.check("found.cul_de_sac.hedge_gap"), "Mercy revealed the hedge gap by walking close")
	t.check(area.party_has("scan"), "party has Scan when the hedge needs it")
	await _use("hedge_gap")
	t.check(Game.check("hedge_found"), "hedge gap opened")
	if not await _take_exit("hoa_clubhouse"):
		return _fail("cul_de_sac -> hoa_clubhouse")

	# --- The clubhouse: Chairman Prim ----------------------------------------------------------
	await _use("club_box")
	t.check(not area.actors.mall_road.active and not area.actors.ledger.active, "clubhouse: ledger and road appear only after Prim")
	await _use("prim")
	if not Game.check("prim_beaten"):
		return _fail("Prim wasn't beaten")
	t.check(_fought("prim_boss"), "Prim fought")
	await _use("mall_road")
	t.check(not Game.check("ledger_read"), "the road waits for the ledger")
	var saves_before := saves
	await _use("ledger")
	t.check(Game.check("ledger_read") and saves > saves_before, "ledger read, save prompt offered")
	_left_history = []
	await _use("mall_road")
	t.check(_left_history.has("title"), "'Chapter Two complete' card at the end of Chapter 2")
	_end_level_ch2 = Rules.level()
	if Game.area_id != "mall_lot":
		return _fail("the mall road doesn't lead on to the Drowned Mall car park")
	return true


# =====================================================================================
# Chapter 3
# =====================================================================================

func _chapter_three() -> bool:
	# --- The car park: Pick, and the first deep water ----------------------------------
	t.check(Game.check("ch3_started"), "Chapter Three card on reaching the mall car park")
	t.check(Game.party == ["stamp", "howie", "mercy"], "Chapter 3 starts with Stamp leading Howie and Mercy (%s)" % [Game.party])
	t.check(area.party_has("wade") and not area.leader_has("wade"), "Howie can wade (Ch3), but Stamp leads")
	await _use("lot_dig")
	t.check(not Game.check("cleared.mall_lot.lot_dig") and area.actors.lot_dig.active, "car park mound stays put without a digger")
	await _use_for("lot_glovebox", {"mall_soda": 2})
	area.dialogue.auto_choice = 0   # buy Pick's tip
	var before := {"scrap": Game.scrap, "mall_soda": Game.count("mall_soda")}
	var fights := battles.size()
	await _go(12, 0)   # Pick hails the party, then the wade hint
	_check_gain(before, {"scrap": -20, "mall_soda": 1}, fights, "mall_lot Pick's tip (bought)")
	t.check(Game.check("met_pick") and not area.actors.pick.active, "car park: met Pick, who snips Stamp's flag and scuttles off")
	t.check(Game.check("wade_learned"), "car park: the wade hint trigger fired")
	if not await _wade_over(16.5, 22.5, 0.0, "mall_lot"):
		return false
	await _find_and_use("lot_handbag", {"gift_card": 1})
	await _clear_enemies(["lot_carts", "lot_herd"])
	await _dismount()
	t.check(await _lead("stamp"), "car park: Tab twice puts Stamp back in front on dry ground")
	t.check(Game.party == ["stamp", "howie", "mercy"], "the party order goes back round to Stamp, Howie, Mercy (%s)" % [Game.party])
	await _use_for("cart_wheel", {"cart_wheel": 1})
	await _use("facade_sign")
	if not await _take_exit("mall_atrium"):
		return _fail("mall_lot -> mall_atrium")

	# --- The atrium: Valued Customer, Mop, Coin, Customer Service ------------------------
	t.check(Game.check("met_vc"), "atrium: Valued Customer greets the party on entry")
	await _use_for("planter_gift", {"gift_card": 1})
	await _use("mop")
	t.check(Game.check("met_mop"), "met Mop")
	await _use("valued_customer")
	t.check(Game.check("vc_talked"), "talked to Valued Customer")
	await _use("coin")
	t.check(Game.check("met_coin"), "met Coin")
	t.check(await _try_locked("upper_gallery"), "atrium: the escalator is stopped")
	t.check(await _try_locked("service_tunnels"), "atrium: the staff door wants a key card")
	t.check(not _fought("customer_boss") and not Game.check("customer_beaten"), "no key card, no Customer Service fight")
	# First shop visit: a cheap buy, a pricey one (it asks first), and sell a gift card.
	area.shop_packed = load(area.SHOP_SCENE)
	t.check(Game.scrap >= 12 + 60 and Game.count("gift_card") >= 1, "enough Scrap and a gift card to go shopping (%d Scrap)" % Game.scrap)
	await _use("service_desk", [["buy", "oil_can", 1], ["buy", "patch_kit", 2], ["sell", "gift_card", 1]])
	t.check("customer_service" in area.shops_opened, "Customer Service opens the customer_service shop")
	await _use("pick")
	t.check(Game.check("pick_atrium_done") and not area.actors.pick.active, "the planter with legs (Pick) talked to and gone")
	await _save_load_roundtrip("atrium_box", "mid-Chapter 3 (mall_atrium)")
	if not await _take_exit("food_court"):
		return _fail("atrium -> food_court")

	# --- The food court: Howie in front all the way ---------------------------------------
	t.check(Game.check("food_seen"), "food court: on_enter ran")
	t.check(await _lead("howie"), "food court: Tab puts Howie in front")
	await _find_and_use("soda_stash", {"mall_soda": 3})
	await _clear_enemies(["food_sump"])
	if not await _wade_over(9.0, 14.5, 0.0, "food_court"):
		return false
	await _clear_enemies(["food_ads"])
	await _use_for("till", {"scrap": 45})
	area.dialogue.auto_choice = 1   # ask Pick nicely for Mop's sign
	await _use_for("pick", {"scrap": 0})
	area.dialogue.auto_choice = 0
	t.check(Game.check("got_wet_sign") and not area.actors.pick.active, "food court: Pick hands back Mop's sign when asked nicely")
	await _use("coin_glint")   # under deep water: only a wading leader reaches it
	t.check(Game.check("got_coin"), "food court: Howie fishes Coin's last coin out of the deep water")
	await _clear_enemies(["food_carts"])
	await _use_for("freezer", {"coolant": 2})
	if not await _take_exit("department_store"):
		return _fail("food_court -> department_store (wading)")

	# --- The department store: the Reclaimer Mk2 -------------------------------------------
	t.check(Game.check("store_seen"), "department store: on_enter ran")
	t.check(await _lead("stamp"), "store: Stamp back in front on dry ground")
	t.check(await _try_refused("food_court"), "store: the flooded way back won't let Stamp lead the party in")
	await _clear_enemies(["store_mannequins"])
	await _use("mannequin")
	await _clear_enemies(["store_kiosk"])
	await _use("pick")
	await _find_and_use("fitting_room", {"foam_patch": 2})
	t.check(not area.actors.reclaimer_mk2.active, "store: no Reclaimer yet")
	var parts_before := _part_counts()
	# Probe: hugging the back wall past the trigger (radius 2.6 at z=0, back wall z=-2.6).
	await _go(26.0, -2.6, 0.2)
	await _go(33.5, -2.6, 0.2)
	t.check(Game.check("trig.department_store.reclaimer"), "store: hugging the back wall still trips the Reclaimer trigger")
	var r := await _go(30.0, 0.0)
	t.check(_fought("reclaimer_mk2_boss"), "store: the Reclaimer Mk2 ambush fires and is fought (got %s)" % r)
	if not Game.check("reclaimer2_beaten"):
		return _fail("Reclaimer Mk2 fight didn't finish")
	t.check(not area.actors.reclaimer_mk2.active, "the Reclaimer drags itself off into the water")
	t.check(JSON.stringify(_part_counts()) == JSON.stringify(parts_before), "the part the Mk2 reclaimed comes back when it falls (%s)" % _part_counts())
	await _clear_enemies(["store_mix"])
	await _use("stock_rubble")
	t.check(Game.check("cleared.department_store.stock_rubble"), "store: Howie smashes the stockroom rubble")
	await _use_for("stockroom", {"mannequin_arm": 1})
	if not await _take_exit("upper_gallery"):
		return _fail("department_store -> upper_gallery")

	# --- The upper gallery: the office, Pick's key card, the escalator ----------------------
	t.check(Game.check("gallery_seen"), "gallery: on_enter ran")
	await _find_and_use("lost_box", {"gift_card": 2})
	await _clear_enemies(["gallery_ads", "gallery_kiosk", "gallery_mannequins"])
	await _use("office")
	t.check(Game.check("office_seen"), "gallery: the manager's office (IOU one key card, P.)")
	await _use("pick")
	t.check(Game.check("has_staff_key") and not area.actors.pick.active, "Pick gives up the staff key card")
	await _use_for("projector", {"spare_cell": 2, "scrap": 30})
	t.check(await _try_locked("mall_atrium"), "gallery: the escalator down is jammed")
	await _use("escalator_motor")
	t.check(Game.check("escalator_on"), "Howie hits the escalator motor and it runs")
	if not await _take_exit("mall_atrium"):
		return _fail("upper_gallery -> mall_atrium (escalator)")

	# --- Back in the atrium: Mop's sign, Coin's coin, a discount, the staff door -------------
	await _use_for("mop", {"chip_wade_guard": 1})
	t.check(Game.check("mop_done"), "Mop gets his sign back")
	area.shop_packed = load(area.SHOP_SCENE)
	await _use("mop", [["buy", "grease_tin", 2]])   # now he offers his closet
	t.check("mop_closet" in area.shops_opened, "Mop's closet opens the mop_closet shop")
	await _use_for("coin", {"scrap": 50, "chip_haggle": 1})
	t.check(Game.check("coin_done"), "Coin's count balances")
	# A player fits the haggle chip before shopping again.
	if not Rules.can_install("chip_haggle") and not Game.chips_installed.is_empty():
		Rules.uninstall_chip(str(Game.chips_installed.back()))
	t.check(Rules.install_chip("chip_haggle"), "chip_haggle installs")
	t.check(Rules.buy_price("foam_patch") == roundi(int(DB.items.foam_patch.price) * Rules.HAGGLE_MULT), "chip_haggle knocks a fifth off (foam patch %d)" % Rules.buy_price("foam_patch"))
	area.shop_packed = load(area.SHOP_SCENE)
	await _use("service_desk", [["buy", "foam_patch", 1]])
	Rules.uninstall_chip("chip_haggle")
	await _use("valued_customer")   # the key card line
	var gifts := Game.count("gift_card")
	var door := await _walk(Vector2(38.0, -2.5), 0.05)   # the staff door: its locked event is the boss
	t.check(door == "battle" and _fought("customer_boss"), "atrium: the staff door with the key card brings out Valued Customer (got %s)" % door)
	if not Game.check("customer_beaten"):
		return _fail("Valued Customer fight didn't finish")
	t.check(Game.count("gift_card") == gifts + 2, "Valued Customer gives two gift cards after the fight")
	t.check(Game.area_id == "mall_atrium", "the fight ends back in the atrium")
	if not await _take_exit("service_tunnels"):
		return _fail("atrium -> service_tunnels (staff door)")

	# --- The service tunnels -------------------------------------------------------------------
	t.check(Game.check("tunnels_seen"), "tunnels: on_enter ran")
	await _use_for("tunnel_crate", {"scrap_bomb": 2})
	await _clear_enemies(["tunnel_carts"])
	await _use("lost_property")
	t.check(Game.check("lost_property_seen"), "tunnels: Pick's Lost Property room")
	await _clear_enemies(["tunnel_sump"])
	if not await _wade_over(26.0, 31.5, 0.0, "service_tunnels"):
		return false
	await _use("tunnel_dig")
	t.check(not Game.check("got.ch3.tunnel_dig"), "tunnels: the mound needs a digger (nobody digs yet)")
	await _clear_enemies(["tunnel_mix"])
	await _dismount()
	t.check(await _lead("stamp"), "tunnels: Stamp back in front")
	if not await _take_exit("vault_door"):
		return _fail("service_tunnels -> vault_door")

	# --- Vault Twelve: Pick joins, Pick digs -----------------------------------------------------
	t.check(Game.check("vault_seen"), "vault: on_enter ran")
	await _use("pick")
	await _use("vault_clock")
	t.check(Game.check("vault_clock_seen"), "vault: the clock stopped at four")
	await _use("vault_dig")
	t.check(not Game.check("got.ch3.vault_dig"), "vault: the mound waits for a digger")
	await _clear_enemies(["vault_sump"])
	var cave := await _go(32.0, 0.0)
	t.check(cave == "blocked" and area.player.position.x < 28.0, "vault: the cave-in stops the party (got %s at x=%.1f)" % [cave, area.player.position.x])
	await _use("collapse")
	t.check(not Game.check("tunnel_dug"), "the cave-in needs a digger")
	await _use("vault")
	if not ("pick" in Game.party and Game.check("pick_joined")):
		return _fail("Pick didn't join")
	t.check(Game.party == ["stamp", "howie", "mercy", "pick"], "Pick joins at the back of the line (%s)" % [Game.party])
	t.check(not area.actors.pick.active, "vault: Pick stops standing about once it's in the party")
	t.check(area.party_has("dig") and Game.check("got_wet_sign"), "party can dig; Mop's sign is accounted for")
	t.check(Rules.current_hp("pick") == Rules.max_integrity("pick"), "Pick joins fully repaired")
	await _save_load_roundtrip("vault_box", "late Chapter 3 (vault_door, four robots)")
	await _use_for("vault_dig", {"scrap": 80, "foam_patch": 1})   # Pick digs from the back of the line
	t.check(Game.check("cleared.vault_door.vault_dig") and not area.actors.vault_dig.active, "vault: Pick digs up the strongbox")
	await _use("collapse")
	t.check(Game.check("tunnel_dug") and Game.check("cleared.vault_door.collapse"), "Pick digs through the cave-in")
	t.check(await _go(32.0, 0.0) == "arrived", "the dug-out cave-in lets the party through")

	# --- Backtrack with a digger: the tunnel mound, then the car park's ---------------------------
	if not await _take_exit("service_tunnels"):
		return _fail("vault_door -> service_tunnels (backtrack)")
	t.check(await _lead("pick"), "tunnels: Tab three times puts Pick in front")
	await _use_for("tunnel_dig", {"foam_patch": 1, "gift_card": 1})
	t.check(Game.check("cleared.service_tunnels.tunnel_dig"), "tunnels: Pick digs up somebody's lunch")
	if not await _wade_over(31.5, 26.0, 0.0, "service_tunnels (back, four robots)"):
		return false
	area.shop_packed = load(area.SHOP_SCENE)
	await _use("lost_property", [["buy", "smoke_flare", 1], ["sell", "gift_card", 1]])   # Pick's hoard is a shop now
	t.check("pick_stall" in area.shops_opened, "Pick's Lost Property opens the pick_stall shop")
	if not await _take_exit("mall_atrium"):
		return _fail("service_tunnels -> mall_atrium (backtrack)")
	if not await _take_exit("mall_lot"):
		return _fail("mall_atrium -> mall_lot (backtrack)")
	if not await _wade_over(22.5, 16.5, 0.0, "mall_lot (back)"):
		return false
	await _use_for("lot_dig", {"scrap": 60})
	t.check(Game.check("got.ch3.lot_dig") and Game.check("cleared.mall_lot.lot_dig"), "car park: Pick digs up the full parking meter")
	if not await _wade_over(16.5, 22.5, 0.0, "mall_lot (east again)"):
		return false
	if not await _take_exit("mall_atrium"):
		return _fail("mall_lot -> mall_atrium (return)")
	if not await _take_exit("service_tunnels"):
		return _fail("mall_atrium -> service_tunnels (return)")
	if not await _wade_over(26.0, 31.5, 0.0, "service_tunnels (return)"):
		return false
	if not await _take_exit("vault_door"):
		return _fail("service_tunnels -> vault_door (return)")
	await _dismount()
	t.check(await _lead("stamp"), "vault: Stamp leads up the ladder")

	# --- The ladder: Chapter Three complete, then up into the Orchard ------------------------------------
	_left_history = []
	await _use("ladder")
	t.check(Game.check("ch3_done") and _left_history.has("title"), "'Chapter Three complete' card at the end of Chapter 3")
	t.check(Game.area_id == "orchard_edge", "the ladder leads up to No-Man's Orchard (%s)" % Game.area_id)
	_end_level = Rules.level()
	return Game.area_id == "orchard_edge"


# =====================================================================================
# Chapter 4
# =====================================================================================

func _chapter_four() -> bool:
	# --- The orchard edge: Bushel, the cart, the field post ------------------------------
	t.check(Game.check("ch4_started"), "Chapter Four card on climbing out into the Orchard")
	t.check(str(area.hud._title.text) == "Chapter Four" and str(area.hud._subtitle.text) == "No-Man's Orchard",
		"the card reads 'Chapter Four: No-Man's Orchard' (%s: %s)" % [area.hud._title.text, area.hud._subtitle.text])
	t.check(Game.party == ["stamp", "howie", "mercy", "pick"], "Chapter 4 starts with all four robots (%s)" % [Game.party])
	t.check(area.party_has("scan") and area.party_has("dig"), "Mercy can scan and Pick can dig in the Orchard")
	_delivery("ivys_parcel", "open", "orchard_edge")
	_delivery("sealed_orders", "none", "orchard_edge")
	# Back down the ladder and up again: the chapter card doesn't play twice.
	if not await _take_exit("vault_door"):
		return _fail("orchard_edge -> vault_door (ladder down)")
	area.dialogue.auto_choice = 1   # "Climb up."
	_left_history = []
	await _use("ladder")
	area.dialogue.auto_choice = 0
	t.check(Game.area_id == "orchard_edge" and not area.runner.history.has("title"), "the ladder goes back up to the Orchard without the chapter card again (%s)" % Game.area_id)
	if Game.area_id != "orchard_edge":
		return _fail("the ladder doesn't climb back up to the Orchard")
	await _use("first_tree")
	await _go(10, 0)   # Bushel hails the party; the rows open
	t.check(Game.check("met_bushel") and Game.check("trig.orchard_edge.bushel_hail"), "edge: met Bushel past x=10")
	t.check(not area.actors.bushel.active, "edge: Bushel walks off into the rows")
	area.shop_packed = load(area.SHOP_SCENE)
	t.check(Game.scrap >= 2 * Rules.buy_price("apple") + Rules.buy_price("cider_cell"), "enough Scrap for Bushel's cart (%d)" % Game.scrap)
	await _use("bushel_cart", [["buy", "apple", 2], ["buy", "cider_cell", 1]])
	t.check("bushel_cart" in area.shops_opened and Game.check("cart_seen"), "Bushel's cart opens the bushel_cart shop")
	await _go(20, 0)
	t.check(Game.check("trig.orchard_edge.howie_edge"), "edge: Howie remembers the place without trees")
	await _use_for("edge_crate", {"apple": 3})
	await _clear_enemies(["edge_crows"])
	await _find_and_use("field_post", {})
	t.check(Game.check("got_field_post") and not area.actors.field_post.active, "edge: Mercy finds the field post in the grass")
	_delivery("field_post", "open", "orchard_edge")
	await _use_for("edge_dig", {"field_dressing": 1, "scrap": 30})
	if not await _take_exit("orchard_rows"):
		return _fail("orchard_edge -> orchard_rows")

	# --- The rows: Bushel's safe line, one mine on purpose, the mine layer ----------------
	t.check(Game.check("rows_seen"), "rows: on_enter ran")
	t.check(area.hazards.mines.size() == 23, "rows: 23 mines laid (%d)" % area.hazards.mines.size())
	t.check(_marked() == 0, "rows: every mine starts hidden")
	await _go(6, 0)
	t.check(Game.check("rows_shown") and Game.check("trig.orchard_rows.mines_stop"), "rows: Bushel stops the party at x=6 and walks the safe line")
	t.check(not area.actors.bushel.active and area.actors.bushel_far.active, "rows: Bushel now waits up the rows")
	t.check(_marked() == 0, "rows: talking about the scan doesn't scan (the player presses the button)")
	await _mine_on_purpose("r1_3")
	if not await _cross(27.0, -1.0, "rows (walls 1-3, the mine layer)"):
		return false
	t.check(Game.check("trig.orchard_rows.layer_comes") and _fought("minelayer_post"), "rows: the mine layer comes past x=21.4 and is fought")
	if not Game.check("minelayer_beaten"):
		return _fail("the mine layer wasn't beaten")
	t.check(_have("pruning_hook") >= 1, "rows: Bushel gives the pruning hook after the mine layer")
	t.check(not area.actors.mine_layer.active, "rows: the mine layer stays stopped")
	await _find_and_use("rows_kit", {"field_dressing": 1, "cider_cell": 1})
	if not await _cross(39.6, -1.4, "rows (walls 4-7)"):
		return false
	await _use_for("low_branch", {"apple": 2})
	await _clear_enemies(["rows_scarecrow"])
	await _use_for("rows_dig", {"cider_cell": 2, "scrap": 40})
	t.check(_blast_count("orchard_rows", "mine") == 1, "rows: the only mine that went off is the one stepped on on purpose (%d)" % _blast_count("orchard_rows", "mine"))
	_check_marks("rows, before the line")
	if not await _take_exit("line_trench"):
		return _fail("orchard_rows -> line_trench")

	# --- The Line: HALT, Corporal Hatch, the quartermaster ---------------------------------
	t.check(Game.check("line_seen"), "line: on_enter ran")
	await _go(6, 0)
	t.check(Game.check("line_fight_done") and _fought("mortar_pair"), "line: HALT at x=6, the dug-in mortar pair is fought")
	if not Game.check("line_fight_done"):
		return _fail("the Line's mortar pair didn't finish")
	await _clear_enemies(["line_crows"])
	t.check(await _try_locked("no_mans_land"), "line: nobody goes over the top before seeing the Corporal")
	await _use("sentry")
	await _use("map_table")
	await _use_for("hatch", {"field_dressing": 2, "sealed_orders": 1})
	t.check(Game.check("met_hatch") and Game.check("got_sealed_orders"), "line: Hatch hands over the sealed orders")
	t.check(Game.check("field_post_line"), "line: the field post's first half goes to the Line at the first meeting")
	_delivery("sealed_orders", "open", "line_trench")
	_delivery("field_post", "open", "line_trench (half delivered)")
	await _use("dot")
	_delivery("dot_letter", "open", "line_trench")
	await _find_and_use("line_tin", {"cider_cell": 2, "scrap_bomb": 1})
	await _use_for("line_dig", {"scrap": 50, "apple": 1})
	area.shop_packed = load(area.SHOP_SCENE)
	area.dialogue.auto_choice = 0   # "Browse the stores."
	await _use("quartermaster", [["buy", "scrap_bomb", 1], ["nosell", "sealed_orders", 0], ["sell", "apple", 1]])
	t.check("quartermaster" in area.shops_opened, "the quartermaster opens the quartermaster shop")
	t.check(Game.check("got_bolts") and Game.check("met_qm"), "line: Pick takes the sack of bolts")
	_delivery("bolts", "open", "line_trench")
	var rows_seen := _flags_with("mine_seen.orchard_rows.")
	await _save_load_roundtrip("line_box", "mid-Chapter 4 (line_trench, rows mines marked, one spent)")
	t.check(_flags_with("mine_seen.orchard_rows.") == rows_seen and Game.check("mine.orchard_rows.r1_3"),
		"mid-Chapter 4: the mine marks (%d) and the spent mine come back with the save" % rows_seen.size())

	# --- Back down the rows after the load: the flags are still in the ground -------------
	if not await _take_exit("orchard_rows"):
		return _fail("line_trench -> orchard_rows (back for apples)")
	var spent: Dictionary = area.hazards.mine("r1_3")
	t.check(area.hazards.mine_state(spent) == "spent" and not spent.blocker.active, "rows after the load: the mine set off before the save stays spent")
	var still := 0
	for m in area.hazards.mines:
		if Game.check("mine_seen.orchard_rows.%s" % m.id) and m.id != "r1_3":
			if area.hazards.mine_state(m) == "marked" and m.blocker.active and m.node != null and m.node.visible:
				still += 1
	t.check(still == rows_seen.size() and still > 0, "rows after the load: all %d marked mines still show their flags and block (%d)" % [rows_seen.size(), still])
	if not await _cross(22.0, 0.5, "rows (back west, flags only)"):
		return false
	t.check(_marked() == rows_seen.size(), "rows: walking back needed no new marks (%d)" % _marked())
	area.shop_packed = load(area.SHOP_SCENE)
	area.dialogue.auto_choice = 0   # "Buy apples."
	await _use("bushel_far", [["buy", "apple", 3]])
	t.check("bushel_cart" in area.shops_opened, "Bushel sells apples in the rows after the mine layer")
	if not await _cross(47.5, 0.0, "rows (east again)"):
		return false
	if not await _take_exit("line_trench"):
		return _fail("orchard_rows -> line_trench (2)")
	if not await _take_exit("no_mans_land"):
		return _fail("line_trench -> no_mans_land (over the top)")

	# --- No-man's-land, east: tunnel A, the shells, the bunker door, tunnel B --------------
	t.check(Game.check("nml_seen"), "no-man's-land: the first whistle and Pick's tunnel hint")
	t.check(area.hazards.mines.size() == 32 and area.hazards.zones.size() == 2, "no-man's-land: 32 mines and two shelling zones")
	t.check(area.hazards.zone_live(area.hazards.zones[0]) and area.hazards.zone_live(area.hazards.zones[1]), "no-man's-land: both zones are shelled before Fire Control")
	if not await _tunnel("tunnel_a", Vector2(18.4, -0.6), "Pick digs tunnel A"):
		return false
	t.check(area.actors.tunnel_a_w.active and area.actors.tunnel_a_e.active and not area.actors.tunnel_a.active,
		"tunnel A: the mound is gone and both ends are Crawl holes")
	await _clear_enemies(["nml_crows"])
	await _find_and_use("nml_satchel", {"field_dressing": 2, "scrap_bomb": 1})
	await _shell_tests()
	if not await _cross(25.0, 0.5, "no-man's-land (walls B, to Tree One)"):
		return false
	t.check(Game.check("tree_one_seen"), "no-man's-land: Howie stops at Tree One")
	await _use("tree_one")
	await _use("old_crates")
	await _clear_enemies(["nml_wire"])
	await _use_for("nml_dig", {"cider_cell": 1, "scrap_bomb": 1, "scrap": 40})
	t.check(await _try_locked("fire_control"), "no-man's-land: the bunker door wants a code")
	t.check(not Game.check("bunker_open"), "no code, no door")
	if not await _tunnel("tunnel_b", Vector2(47.7, -0.8), "Pick digs tunnel B"):
		return false
	if not await _cross(56.0, 0.0, "no-man's-land (walls D, under the shells)"):
		return false
	await _clear_enemies(["nml_mortars"])
	await _use_for("shell_casing", {"scrap": 40})
	if not await _take_exit("other_trench"):
		return _fail("no_mans_land -> other_trench")

	# --- The Other Line: Dash, the clerk, Lieutenant Vane -----------------------------------
	t.check(Game.check("other_seen"), "other trench: on_enter ran")
	await _use("line_sign")
	await _use("dash")
	_delivery("dot_letter", "done", "other_trench")
	_delivery("dash_reply", "open", "other_trench")
	await _use_for("clerk", {"field_dressing": 1})
	_delivery("bolts", "done", "other_trench")
	_delivery("nuts", "open", "other_trench")
	await _use_for("vane", {"sealed_orders": 0, "white_flag": 1, "chip_steady_hands": 1, "cider_cell": 2})
	t.check(Game.check("met_vane") and Game.check("orders_delivered") and Game.check("got_white_flag"), "other trench: Vane reads the orders and sends them back with a white flag")
	_delivery("sealed_orders", "done", "other_trench")
	_delivery("return_to_sender", "open", "other_trench")
	_delivery("white_flag", "open", "other_trench")
	_delivery("field_post", "done", "other_trench")
	await _use("tea_table")
	# Along the front of the trench, well clear of the box of letters (found later).
	await _go(27.0, 2.2)
	await _clear_enemies(["other_wire"])
	await _go(43.5, 2.2)
	t.check(await _try_locked("orchard_gate"), "other trench: the road east is in plain sight of the guns")
	await _go(27.0, 2.2)
	var late_letters := not Game.check("found.other_trench.vane_letters")
	if not late_letters:
		notes.append("other_trench: Vane's letters were found on the first visit; the late delivery at the gate is skipped")
	if not await _take_exit("no_mans_land"):
		return _fail("other_trench -> no_mans_land")

	# --- No-man's-land, west: the marked D walls, crawl tunnel B back, walk A and B ---------
	_check_marks("no-man's-land, coming back")
	if not await _cross(48.6, -1.0, "no-man's-land (walls D, west)"):
		return false
	if not await _crawl("tunnel_b_e", Vector2(36.4, -0.6), "tunnel B, east to west"):
		return false
	if not await _cross(3.5, 0.0, "no-man's-land (walls B and A on foot, under the shells)"):
		return false
	if not await _take_exit("line_trench"):
		return _fail("no_mans_land -> line_trench")

	# --- The Line again: the reply, Dot's answer, the nuts -----------------------------------
	await _use_for("hatch", {"sealed_orders": -1, "chip_sandbag": 1})
	t.check(Game.check("reply_delivered"), "line: Hatch reads the reply and signs the white flag (codes APPLE and PIE)")
	_delivery("return_to_sender", "done", "line_trench")
	_delivery("white_flag", "open", "line_trench")
	await _use_for("dot", {"trench_plate": 1})
	_delivery("dash_reply", "done", "line_trench")
	area.dialogue.auto_choice = 1   # "Leave." after the nuts
	await _use_for("quartermaster", {"scrap": 80})
	area.dialogue.auto_choice = 0
	_delivery("nuts", "done", "line_trench")
	area.shop_packed = load(area.SHOP_SCENE)
	await _use("quartermaster", [["nosell", "white_flag", 0]])
	if not await _take_exit("no_mans_land"):
		return _fail("line_trench -> no_mans_land (2)")

	# --- No-man's-land, east again: crawl tunnel A both ways, then the bunker door -----------
	if not await _crawl("tunnel_a_w", Vector2(18.4, -0.6), "tunnel A, west to east"):
		return false
	if not await _crawl("tunnel_a_e", Vector2(5.6, -0.7), "tunnel A, east to west"):
		return false
	if not await _crawl("tunnel_a_w", Vector2(18.4, -0.6), "tunnel A, west to east (again)"):
		return false
	if not await _cross(30.0, 0.0, "no-man's-land (walls B to the bunker)"):
		return false
	_door_code_check()
	if not await _take_exit("fire_control"):
		return _fail("the bunker door didn't open with APPLE and PIE")
	t.check(Game.check("bunker_open"), "the bunker door opens to APPLE, then PIE")

	# --- Fire Control -------------------------------------------------------------------------
	t.check(Game.check("bunker_seen"), "bunker: on_enter ran")
	await _use("back_note")
	await _use("bunks")
	await _use("barrage_log")
	await _find_and_use("bunker_kit", {"field_dressing": 1, "cider_cell": 1, "scrap_bomb": 2})
	await _clear_enemies(["bunker_mortars"])
	await _use("bunker_box")
	await _go(24.5, 0)
	t.check(Game.check("trig.fire_control.plotting_room") and _fought("fire_control_boss"), "bunker: the plotting room trigger brings out Fire Control")
	if not Game.check("fire_control_beaten"):
		return _fail("Fire Control wasn't beaten")
	t.check(Game.count("white_flag") == 0, "Fire Control signs for the white flag")
	_delivery("white_flag", "done", "fire_control")
	await _use("fire_control")
	if not await _take_exit("no_mans_land"):
		return _fail("fire_control -> no_mans_land")

	# --- The ceasefire ----------------------------------------------------------------------------
	t.check(Game.check("ceasefire_met") and Game.check("carrying_bushel"), "no-man's-land: the ceasefire, and Bushel hands over the bushel")
	_delivery("bushel", "open", "no_mans_land")
	t.check(not area.hazards.zone_live(area.hazards.zones[0]) and not area.hazards.zone_live(area.hazards.zones[1]), "no shelling zone is live after Fire Control")
	t.check(not area.actors.old_crates.active, "the old crates are gone after the ceasefire")
	var unreachable := []
	for id in ["bushel_nml", "hatch_nml", "vane_nml"]:
		if not area.actors[id].active:
			unreachable.append(id)
	if not unreachable.is_empty():
		notes.append("no_mans_land: %s show only during the ceasefire scene (if fire_control_beaten, unless ceasefire_met, which the same on_enter sets), so their Talk events can never be used" % [unreachable])
	if not await _crawl("tunnel_b_w", Vector2(47.7, -0.8), "tunnel B, west to east"):
		return false
	var whistles: int = area.hazards.shells_landed + area.hazards.shells.size()
	await _wait_for(func(): return not area.hazards.shells.is_empty(), 4.5)
	t.check(area.hazards.shells.is_empty() and area.hazards.shells_landed + area.hazards.shells.size() == whistles,
		"after the ceasefire, standing in the old shelling zone brings no shell")
	if not await _crawl("tunnel_b_e", Vector2(36.4, -0.6), "tunnel B, east to west (after the ceasefire)"):
		return false
	if not await _cross(57.5, 0.0, "no-man's-land (walls C and D, after the ceasefire)"):
		return false
	t.check(_blast_count("no_mans_land", "mine") == 0, "no-man's-land: no mine went off in four crossings (%d)" % _blast_count("no_mans_land", "mine"))
	if not await _take_exit("other_trench"):
		return _fail("no_mans_land -> other_trench (with the bushel)")

	# --- The Other Line, with the bushel: Vane's letters, the crate --------------------------
	t.check(not area.actors.vane.active and not area.actors.dash.active, "other trench: Vane and Dash have gone to the gate")
	if late_letters:
		await _find_and_use("vane_letters", {})
		t.check(not Game.check("got_vane_letters"), "Stamp won't take Vane's letters without asking the sender")
	await _clear_enemies(["other_wire"])
	await _use_for("other_dig", {"scrap": 50, "apple": 2})
	await _use_for("other_crate", {"apple": 3, "cider_cell": 1})
	if not await _take_exit("orchard_gate"):
		return _fail("other_trench -> orchard_gate")

	# --- The orchard gate: the picnic, late post, Widow, the road east -------------------------
	t.check(Game.check("gate_seen"), "gate: on_enter ran")
	var apples := Game.count("apple")
	var fights := battles.size()
	await _go(9, 0)
	t.check(Game.check("picnic_done") and Game.check("trig.orchard_gate.picnic"), "gate: the picnic at x=9")
	_check_gain({"apple": apples}, {"apple": 5}, fights, "gate picnic")
	_delivery("bushel", "done", "orchard_gate")
	if late_letters:
		await _use("vane_gate")
		t.check(Game.check("got_vane_letters"), "gate: Vane hands over her letters after the war")
		_delivery("vane_letters", "open", "orchard_gate")
		await _use_for("hatch_gate", {"scrap_bomb": 2})
		_delivery("vane_letters", "done", "orchard_gate (late delivery)")
	else:
		await _use("vane_gate")
		await _use("hatch_gate")
	await _use("dot_gate")
	await _use("dash_gate")
	area.shop_packed = load(area.SHOP_SCENE)
	area.dialogue.auto_choice = 0   # "Buy apples."
	await _use("bushel_gate", [["buy", "cider_cell", 1]])
	await _use_for("gate_dig", {"scrap": 60})
	await _use("gate_box")
	await _go(27, 0)
	t.check(_fought("widow_skirmish") and Game.check("widow_met"), "gate: Widow drops in past x=27 and is fought")
	if not Game.check("widow_met"):
		return _fail("the Widow skirmish didn't finish")
	var widow: Dictionary = _results.get("widow_skirmish", {})
	t.check(str(widow.get("outcome", "")) == "win" and str(widow.get("retreat", "")) == "widow",
		"Widow withdraws: the fight is a win by retreat (outcome %s, retreat %s)" % [widow.get("outcome", "?"), widow.get("retreat", "-")])
	t.check(int(widow.get("rewards", {}).get("xp", 0)) >= int(DB.enemies.widow.xp), "Widow's retreat pays full XP (%s)" % widow.get("rewards", {}))
	t.check(not area.actors.widow.active, "gate: Widow is gone up the east road")
	await _clear_enemies(["gate_scarecrow"])
	await _use_for("gate_crate", {"apple": 2, "cider_cell": 1})
	_end_level_ch4 = Rules.level()
	await _use("road_east")
	t.check(Game.check("ch4_done"), "gate: the road east ends Chapter 4")
	t.check(str(area.hud._title.text) == "To be continued" and str(area.hud._subtitle.text) == "Chapter Five: The Foundry",
		"the ending card reads 'To be continued / Chapter Five: The Foundry' (%s / %s)" % [area.hud._title.text, area.hud._subtitle.text])
	# Every delivery in the Log is done by now, except the parcel itself.
	for id in _deliveries:
		_delivery(id, "open" if id == "ivys_parcel" else "done", "end of Chapter 4")
	t.check(_unexpected_blasts().is_empty(), "no blast the walk didn't mean to take: %s" % [_unexpected_blasts()])
	return Game.check("ch4_done")


# =====================================================================================
# Chapter 4 helpers: mines, shells, tunnels, deliveries
# =====================================================================================

func _on_blasted(at: Vector3, kind: String) -> void:
	_blasts.append({"area": Game.area_id, "kind": kind, "at": Vector2(at.x, at.z), "expected": _expect_blast == kind})


func _blast_count(area_id: String, kind: String) -> int:
	var n := 0
	for b in _blasts:
		if b.area == area_id and b.kind == kind:
			n += 1
	return n


func _unexpected_blasts() -> Array:
	return _blasts.filter(func(b): return not b.expected)


## Mines marked in this area right now.
func _marked() -> int:
	var n := 0
	for m in area.hazards.mines:
		if area.hazards.mine_state(m) == "marked":
			n += 1
	return n


func _flags_with(prefix: String) -> Array:
	var out := []
	for f in Game.flags:
		if str(f).begins_with(prefix):
			out.append(str(f))
	out.sort()
	return out


## Every marked mine is a live blocker with its flag showing; nothing else blocks.
func _check_marks(label: String) -> void:
	var bad := []
	for m in area.hazards.mines:
		var state: String = area.hazards.mine_state(m)
		var ok: bool = m.blocker.active == (state == "marked")
		if state == "marked":
			ok = ok and m.node != null and m.node.visible
		if not ok:
			bad.append("%s:%s" % [m.id, state])
	t.check(bad.is_empty(), "%s: marked mines block and show a flag, others don't (%s)" % [label, bad])


func _hp_all() -> Dictionary:
	var out := {}
	for id in Game.party:
		out[str(id)] = Rules.current_hp(str(id))
	return out


## What a blast should leave: 10% of max (rounded up) off each robot, never below 1.
func _after_blast(before: Dictionary) -> Dictionary:
	var out := {}
	for id in before:
		var hp := int(before[id])
		out[id] = hp if hp <= 1 else maxi(1, hp - ceili(Rules.max_integrity(id) * 0.1))
	return out


## Apples from the bag for whoever is dented (the pause menu's ITEMS tab).
func _eat_apples() -> void:
	for id in Game.party:
		var rid := str(id)
		while Rules.current_hp(rid) < Rules.max_integrity(rid) and Game.count("apple") > 0:
			var hp := Rules.current_hp(rid)
			if not Rules.use_item_field("apple", rid):
				break
			t.check(Rules.current_hp(rid) == mini(Rules.max_integrity(rid), hp + int(DB.items.apple.amount)), "an apple repairs %s by %d" % [rid, int(DB.items.apple.amount)])


func _wait_for(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if area == null or not is_instance_valid(area):
			return false
		if cond.call():
			return true
		await t.get_tree().process_frame
	return cond.call()


## The ability button, as a player presses it to scan (Mercy). Next to a dig
## mound the button would dig instead, so then it's Scan from the same code.
func _scan() -> int:
	var before := _marked()
	var req := "" if area._target.is_empty() else str(area._target.data.get("requires", ""))
	if req == "" or req == "scan":
		await _press("ability")
	else:
		area.scan()
	await t.get_tree().process_frame
	return _marked() - before


## Steps onto an unmarked mine on purpose and checks the blast: 10% off every
## robot (never below 1), thrown back along the trail, the mine spent, no battle.
func _mine_on_purpose(id: String) -> void:
	var m: Dictionary = area.hazards.mine(id)
	if m.is_empty():
		t.check(false, "%s: mine %s exists" % [Game.area_id, id])
		return
	t.check(area.hazards.mine_state(m) == "hidden", "%s: mine %s is still unmarked" % [Game.area_id, id])
	var real := _hp_all()
	# Stage dented robots to see the floor: Howie on 2 Integrity, Mercy on 1,
	# and Pick knocked out (0 stays 0).
	Rules.set_hp("howie", 2)
	Rules.set_hp("mercy", 1)
	Rules.set_hp("pick", 0)
	var staged := _hp_all()
	var fights := battles.size()
	var blasts := _blasts.size()
	_expect_blast = "mine"
	var r := await _walk(Vector2(m.pos.x, m.pos.z), 0.1)
	_expect_blast = ""
	var p: Vector3 = area.player.position
	t.check(_blasts.size() == blasts + 1 and _blasts.back().kind == "mine", "%s: stepping on unmarked mine %s sets it off (walk: %s)" % [Game.area_id, id, r])
	t.check(Game.check("mine.%s.%s" % [Game.area_id, id]) and area.hazards.mine_state(m) == "spent", "the mine is spent (flag mine.%s.%s)" % [Game.area_id, id])
	var want := _after_blast(staged)
	t.check(_hp_all() == want, "a mine takes 10%% of max Integrity off every robot, never below 1 (%s -> %s, want %s)" % [staged, _hp_all(), want])
	var gap := Vector2(p.x - m.pos.x, p.z - m.pos.z).length()
	t.check(gap >= 1.2 and p.x < m.pos.x, "the leader is thrown back along the trail, clear of the blast (%.2f m, at x=%.2f)" % [gap, p.x])
	t.check(battles.size() == fights and Game.area_id == "orchard_rows" and area.requested.is_empty(), "a mine starts no battle")
	t.check(Game.check("mine_hint.%s" % Game.area_id) and Game.check("mine_hint_seen"), "the mine hint plays after the first mine in the area")
	t.check(_idle() and not area.player.scripted, "the party walks again after the blast (no softlock)")
	# Undo the staging, keep the knock, and eat apples like a player.
	var knocked := _after_blast(real)
	for rid in knocked:
		Rules.set_hp(rid, int(knocked[rid]))
	_eat_apples()


## Stands in shelling zone A: one shell dodged by stepping away, one taken.
func _shell_tests() -> void:
	var spot := Vector2(17.0, 0.0)
	var dodge := Vector2(17.0, -2.1)
	var there: bool = await _cross(spot.x, spot.y, "no-man's-land (to the shell test spot)")
	if not there:
		return
	await _scan()
	var hz = area.hazards
	var zone: Dictionary = hz.zones[0]
	t.check(hz.zone_live(zone) and (zone.rect as Rect2).has_point(spot), "shells: the leader stands in live zone A")
	var hp := _hp_all()
	var blasts := _blasts.size()
	var landed: int = hz.shells_landed
	var came := await _wait_for(func(): return not area.hazards.shells.is_empty(), 12.0)
	t.check(came, "shells: standing in the zone brings a whistle within a period")
	if not came:
		return
	var shell: Dictionary = hz.shells[0]
	var at: Vector3 = shell.pos
	var p: Vector3 = area.player.position
	t.check(Vector2(at.x - p.x, at.z - p.z).length() < 0.3 and (shell.rig as Node3D).visible, "shells: a shadow target grows where the leader stands")
	var r := await _walk(dodge, 0.1)
	await _wait_for(func(): return area.hazards.shells_landed > landed, 4.0)
	t.check(hz.shells_landed == landed + 1 and _blasts.size() == blasts and _hp_all() == hp,
		"shells: stepping 2 m away in time dodges the shell (walk %s, landed %d, blasts %d)" % [r, hz.shells_landed - landed, _blasts.size() - blasts])
	# Back onto the spot and wait for the next one to land on us.
	await _walk(spot, 0.1)
	var fights := battles.size()
	_expect_blast = "shell"
	var hit := await _wait_for(func(): return _blasts.size() > blasts, 12.0)
	await _settle()
	_expect_blast = ""
	t.check(hit and _blasts.back().kind == "shell", "shells: standing still, the next shell lands on the leader")
	if not hit:
		return
	var at2: Vector2 = _blasts.back().at
	p = area.player.position
	var want := _after_blast(hp)
	t.check(_hp_all() == want, "shells: a hit takes 10%% off every robot like a mine (%s -> %s)" % [hp, _hp_all()])
	t.check(Vector2(p.x, p.z).distance_to(at2) >= 2.0, "shells: the leader is thrown 2 m clear (%.2f m)" % Vector2(p.x, p.z).distance_to(at2))
	t.check(battles.size() == fights and area.requested.is_empty() and _idle(), "shells: no battle, no softlock")
	_eat_apples()


## Uses a dig mound that tunnels: Pick digs, the party comes up at `exit`.
func _tunnel(id: String, exit: Vector2, label: String) -> bool:
	var before := area.get_instance_id()
	await _use(id)
	var p: Vector3 = area.player.position
	var ok: bool = Game.check("cleared.%s.%s" % [Game.area_id, id]) and area.get_instance_id() != before
	t.check(ok and Vector2(p.x, p.z).distance_to(exit) < 0.5, "%s: and the party comes up at (%.1f, %.1f) (at %.1f, %.1f)" % [label, exit.x, exit.y, p.x, p.z])
	if not ok:
		return _fail("%s failed" % label)
	return true


## Crawls through a dug tunnel hole.
func _crawl(id: String, exit: Vector2, label: String) -> bool:
	var before := area.get_instance_id()
	await _use(id)
	var p: Vector3 = area.player.position
	var ok: bool = area.get_instance_id() != before and Game.area_id == "no_mans_land"
	t.check(ok and Vector2(p.x, p.z).distance_to(exit) < 0.5, "%s: crawled out at (%.1f, %.1f) (at %.1f, %.1f)" % [label, exit.x, exit.y, p.x, p.z])
	if not ok:
		return _fail("%s failed" % label)
	return true


## Crosses ground that may hide mines, the way a player does: scan, look at the
## flags, walk a few metres round them, scan again. Fights and events on the
## way play out. False (and a failure) if the marked mines leave no way through.
func _cross(x: float, z: float, label: String) -> bool:
	var goal := Vector2(x, z)
	var from := Game.area_id
	var stuck := 0
	for leg in 80:
		if Game.area_id != from:
			return _fail("%s: left the area mid-crossing" % label)
		var here := Vector2(area.player.position.x, area.player.position.z)
		if here.distance_to(goal) <= 0.3:
			return true
		var minefield: bool = not area.hazards.mines.is_empty()
		if minefield and area.party_has("scan"):
			await _scan()
		var path := _plan(goal)
		if path.is_empty():
			return _fail("%s: no way past the marked mines from (%.1f, %.1f) to (%.1f, %.1f)" % [label, here.x, here.y, x, z])
		var budget := LEG if minefield else INF
		var cur := here
		var r := "arrived"
		for wp in path:
			var target: Vector2 = wp
			var seg := cur.distance_to(wp)
			if seg > budget:
				target = cur + (wp - cur).normalized() * budget
			r = await _walk(target, 0.15)
			budget -= seg
			cur = target
			if r != "arrived" or budget <= 0.0:
				break
		if r == "left":
			return _fail("%s: left the area mid-crossing" % label)
		if r == "blocked" or r == "timeout":
			stuck += 1
			if stuck > 4:
				return _fail("%s: stuck at (%.1f, %.1f)" % [label, area.player.position.x, area.player.position.z])
	return _fail("%s: never got there" % label)


## A path from the leader to `goal` round every live blocker (marked mines,
## actors, pieces): grid A*, then pulled tight into straight legs.
func _plan(goal: Vector2) -> Array:
	var b: Array = area._bounds
	var x0 := float(b[0])
	var z0 := float(b[1])
	var nx := int(ceil((float(b[2]) - x0) / GRID)) + 1
	var nz := int(ceil((float(b[3]) - z0) / GRID)) + 1
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, nx, nz)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for bl in area.blockers:
		if not bl.get("active", true):
			continue
		var r: float = float(bl.radius) + CLEAR
		var c: Vector3 = bl.pos
		for i in range(maxi(0, int(floor((c.x - r - x0) / GRID))), mini(nx - 1, int(ceil((c.x + r - x0) / GRID))) + 1):
			for j in range(maxi(0, int(floor((c.z - r - z0) / GRID))), mini(nz - 1, int(ceil((c.z + r - z0) / GRID))) + 1):
				if Vector2(x0 + i * GRID - c.x, z0 + j * GRID - c.z).length() < r:
					grid.set_point_solid(Vector2i(i, j))
	var here := Vector2(area.player.position.x, area.player.position.z)
	var start := _cell(here, x0, z0, nx, nz)
	var end := _cell(goal, x0, z0, nx, nz)
	for di in range(-2, 3):
		for dj in range(-2, 3):
			for c in [start, end]:
				var n: Vector2i = c + Vector2i(di, dj)
				if grid.is_in_boundsv(n):
					grid.set_point_solid(n, false)
	var cells: Array[Vector2i] = grid.get_id_path(start, end)
	if cells.is_empty():
		return []
	var pts: Array = []
	for c in cells:
		pts.append(Vector2(x0 + c.x * GRID, z0 + c.y * GRID))
	pts[pts.size() - 1] = goal
	var out: Array = []
	var cur := here
	var k := 0
	while k < pts.size():
		var far := k
		for m in range(pts.size() - 1, k, -1):
			if _clear_line(cur, pts[m]):
				far = m
				break
		out.append(pts[far])
		cur = pts[far]
		k = far + 1
	return out


func _cell(p: Vector2, x0: float, z0: float, nx: int, nz: int) -> Vector2i:
	return Vector2i(clampi(roundi((p.x - x0) / GRID), 0, nx - 1), clampi(roundi((p.y - z0) / GRID), 0, nz - 1))


## A straight leg that keeps clear of every live blocker.
func _clear_line(a: Vector2, b: Vector2) -> bool:
	for bl in area.blockers:
		if not bl.get("active", true):
			continue
		var c := Vector2(bl.pos.x, bl.pos.z)
		var need: float = float(bl.radius) + CLEAR * 0.8
		var near := Geometry2D.get_closest_point_to_segment(c, a, b)
		if c.distance_to(near) < need:
			# Standing in a blocker's margin already: a leg straight away from it is fine.
			if near.distance_to(a) < 0.001:
				continue
			return false
	return true


## The Courier's Log state of a delivery, from data/deliveries.json's flags:
## "none" (not started), "open" (start_flag set), "done" (done_flag set too).
func _delivery(id: String, want: String, where: String) -> void:
	var d: Dictionary = _deliveries.get(id, {})
	if d.is_empty():
		t.check(false, "deliveries.json has '%s'" % id)
		return
	var started := Game.check(str(d.get("start_flag", "")))
	var done := Game.check(str(d.get("done_flag", "")))
	var state := "done" if done and started else ("open" if started else ("done?" if done else "none"))
	t.check(state == want, "%s: delivery '%s' is %s (start %s=%s, done %s=%s)" % [where, id, want, d.get("start_flag", ""), started, d.get("done_flag", ""), done])
	var entry: Dictionary = CourierLog.data().get(id, {})
	t.check(not entry.is_empty() and CourierLog.is_started(entry) == started and CourierLog.is_done(entry) == done,
		"%s: the Courier's Log tab shows '%s' the same way" % [where, id])


## The bunker door's code is the two halves the Lines hand out: Hatch's APPLE
## and Vane's PIE, said in that order before the door opens.
func _door_code_check() -> void:
	var said := []
	for c in DB.event("ch4.hatch"):
		_collect_says(c, said)
	t.check(said.any(func(s): return "Ours is APPLE" in s), "Hatch gives the Line's half of the code: APPLE")
	said = []
	for c in DB.event("ch4.vane"):
		_collect_says(c, said)
	t.check(said.any(func(s): return "Ours is PIE" in s), "Vane gives the Other Line's half of the code: PIE")
	var door: Array = DB.event("ch4.bunker_door")
	var steps := []
	if not door.is_empty() and door[0] is Dictionary and str(door[0].get("if", "")) == "reply_delivered":
		for c in door[0].get("then", []):
			if c.has("say") and str(c.say) == "STAMP":
				steps.append(str(c.text))
			elif c.has("flag"):
				steps.append("flag:" + str(c.flag))
			elif c.has("goto"):
				steps.append("goto:" + str(c.goto))
	t.check(steps == ["Apple.", "Pie.", "flag:bunker_open", "goto:fire_control"], "the door: Stamp says Apple, then Pie, then it opens (%s)" % [steps])


func _collect_says(c, out: Array) -> void:
	if not c is Dictionary:
		return
	if c.has("say"):
		out.append(str(c.get("text", "")))
	for key in ["then", "else"]:
		for sub in c.get(key, []):
			_collect_says(sub, out)


# =====================================================================================
# Chapter 3 helpers: leader, wading, hidden things, rewards, the shop
# =====================================================================================

## Presses an input action the way a player does: through the viewport.
func _press(action: String) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	t.get_viewport().push_input(down)
	await t.get_tree().process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	t.get_viewport().push_input(up)
	await t.get_tree().process_frame


## Presses switch_leader (Tab) until `id` leads. False if a press is refused.
func _lead(id: String) -> bool:
	for k in Game.party.size():
		if str(Game.party[0]) == id:
			break
		var before := str(Game.party[0])
		await _press("switch_leader")
		if str(Game.party[0]) == before:
			return false
	var ok: bool = str(Game.party[0]) == id and area.leader_id() == id
	if ok:
		var art := str(DB.party.get(id, {}).get("art", id))
		t.check(str(area.player.card.art_name) == art, "%s's card walks in front after the switch (%s)" % [id, area.player.card.art_name])
	return ok


func _riders() -> int:
	var n := 0
	for f in area.followers:
		if f.riding:
			n += 1
	return n


## Waits for anyone on Howie's back to hop down.
func _dismount() -> void:
	for i in 120:
		if _riders() == 0:
			return
		await t.get_tree().process_frame


## Crosses a band of deep water from its `near` edge to its `far` edge the way a
## player does: walk in (a non-wader is stopped at the edge), Tab until Howie
## leads, wade; everyone else rides on Howie's back, and nobody can swap the
## lead mid-water.
func _wade_over(near: float, far: float, z: float, label: String) -> bool:
	var dir := signf(far - near)
	var mid := (near + far) / 2.0
	if not area.leader_has("wade"):
		var r := await _go(mid, z)
		var p: Vector3 = area.player.position
		t.check(r == "blocked" and area.water_depth(p) != "deep" and (p.x - near) * dir <= 0.05,
			"%s: deep water stops %s at its edge (got %s at x=%.2f)" % [label, area.leader_id(), r, p.x])
		await _dismount()
		if not await _lead("howie"):
			return _fail("%s: couldn't put Howie in front to wade" % label)
	if await _go(mid, z) != "arrived":
		return _fail("%s: Howie couldn't wade into the deep water" % label)
	for i in 30:
		await t.get_tree().process_frame
	t.check(area.water_depth(area.player.position) == "deep", "%s: Howie stands in deep water mid-crossing" % label)
	t.check(_riders() == Game.party.size() - 1, "%s: the others ride on Howie's back (%d of %d riding)" % [label, _riders(), Game.party.size() - 1])
	await _press("switch_leader")
	t.check(area.leader_id() == "howie", "%s: Tab can't swap the leader in the middle of deep water" % label)
	# Out far enough that the whole line's trail is on dry ground again.
	var tail := 0.0
	for f in area.followers:
		tail = maxf(tail, float(f.distance))
	if await _go(far + dir * (tail + 1.0), z) != "arrived":
		return _fail("%s: Howie couldn't wade out the far side" % label)
	await _dismount()
	t.check(_riders() == 0, "%s: riders hop down on the far bank" % label)
	return true


## Walks past a hidden thing with Mercy along (she spots it), then uses it.
func _find_and_use(id: String, gain: Dictionary) -> void:
	var actor: Dictionary = area.actors.get(id, {})
	if actor.is_empty():
		t.check(false, "%s: hidden actor %s exists" % [Game.area_id, id])
		return
	if not Game.check("found.%s.%s" % [Game.area_id, id]):
		t.check(not actor.active, "%s: %s stays hidden until Mercy is close" % [Game.area_id, id])
	var pos: Vector3 = actor.node.position
	await _go(pos.x, clampf(pos.z + 2.0, area._bounds[1], area._bounds[3]))
	await t.get_tree().process_frame
	t.check(Game.check("found.%s.%s" % [Game.area_id, id]) and area.actors[id].active, "%s: Mercy finds the hidden %s walking by" % [Game.area_id, id])
	await _use_for(id, gain)


## Owned (in the bag or fitted), or Scrap for "scrap".
func _have(id: String) -> int:
	if id == "scrap":
		return Game.scrap
	return Game.count(id) + _equipped(id)


## Uses an actor and checks what it paid out.
func _use_for(id: String, gain: Dictionary) -> void:
	var before := {}
	for k in gain:
		before[k] = _have(k)
	var fights := battles.size()
	await _use(id)
	_check_gain(before, gain, fights, "%s %s" % [Game.area_id, id])


## Exact gains when no fight happened in between (fights pay and use items).
func _check_gain(before: Dictionary, gain: Dictionary, fights: int, label: String) -> void:
	if battles.size() != fights:
		notes.append("%s: a fight came in between, reward check skipped (%s)" % [label, gain])
		return
	for k in gain:
		var got: int = _have(k) - int(before[k])
		t.check(got == int(gain[k]), "%s: %s %+d (got %+d)" % [label, k, int(gain[k]), got])


## Walks into an exit that a wading leader needs while someone else leads;
## true if the party stays put.
func _try_refused(to: String) -> bool:
	var from := Game.area_id
	var exit := _exit_to(to)
	if exit.is_empty():
		return false
	await _walk(Vector2(float(exit.pos[0]), float(exit.pos[1])), 0.05)
	var stayed: bool = Game.area_id == from
	var p: Vector3 = area.player.position
	var away := signf((area._bounds[0] + area._bounds[2]) / 2.0 - p.x)
	await _walk(Vector2(p.x + away * 2.0, 0.0), 0.2)
	return stayed


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var b := _find_button(child, text)
		if b != null:
			return b
	return null


## Plays a visit on the real shop screen. Plan steps: [mode ("buy" | "sell"),
## id, how many]. Q/E switches tab, a row is focused and pressed, a big buy is
## confirmed with "Ring it up", Esc leaves. ["nosell", id, 0] checks a key
## item the party carries isn't on the Sell tab and can't be sold.
func _drive_shop(plan: Array) -> void:
	var tree: SceneTree = t.get_tree()
	var shop: Node = null
	for i in 600:
		await tree.process_frame
		if shop == null:
			for c in area.get_children():
				if c.has_meta("shop_id"):
					shop = c
		if shop != null and bool(shop.get("_armed")):
			break
	if shop == null:
		t.check(false, "%s: the shop screen opens" % Game.area_id)
		return
	t.check(tree.paused, "the game pauses under the shop")
	t.check(str(shop.shop_id) == str(area.shops_opened.back()), "the shop screen got its shop_id (%s)" % shop.shop_id)
	for step in plan:
		var mode := str(step[0])
		var id := str(step[1])
		var n := int(step[2])
		var nosell := mode == "nosell"
		if nosell:
			mode = "sell"
		if str(shop.mode) != mode:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_E
			key.keycode = KEY_E
			key.pressed = true
			t.get_viewport().push_input(key)
			await tree.process_frame
			t.check(str(shop.mode) == mode, "shop: E switches to the %s tab" % mode)
		if nosell:
			var have := Game.count(id)
			var scrap_was := Game.scrap
			t.check(have > 0, "shop %s: the party carries key item %s" % [shop.shop_id, id])
			t.check(shop._button_for(id) == null and not id in shop.listed(), "shop %s: key item %s isn't on the Sell tab" % [shop.shop_id, id])
			t.check(int(shop.sell(id, 1)) == 0 and Game.count(id) == have and Game.scrap == scrap_was,
				"shop %s: key item %s can't be sold even when asked directly" % [shop.shop_id, id])
			t.check(Rules.sell_price(id) == 0 and Rules.buy_price(id) == 0 and Rules.is_key(id), "rules: %s is a key item with no price" % id)
			continue
		var row: Button = shop._button_for(id)
		if row == null:
			t.check(false, "shop %s lists %s on the %s tab" % [shop.shop_id, id, mode])
			continue
		row.grab_focus()
		await tree.process_frame
		for k in n - 1:
			shop.change_qty(1)
		t.check(str(shop.selected) == id and int(shop.qty) == n, "shop: %s × %d picked (%s × %d)" % [id, n, shop.selected, shop.qty])
		var price: int = Rules.buy_price(id) if mode == "buy" else Rules.sell_price(id)
		var asks: int = int(shop.buy_price(id)) if mode == "buy" else int(shop.sell_price(id))
		t.check(asks == price and price > 0, "shop: %s %s at the rules' price (%d vs %d)" % [mode, id, asks, price])
		var scrap_before := Game.scrap
		var have_before := Game.count(id)
		row.pressed.emit()
		await tree.process_frame
		if bool(shop.get("_confirming")):
			await tree.create_timer(0.3, true, false, true).timeout   # past the double-tap guard
			var yes := _find_button(shop, "Ring it up")
			t.check(yes != null, "shop: a big buy asks first, with 'Ring it up'")
			if yes != null:
				yes.pressed.emit()
			await tree.process_frame
		var way := -1 if mode == "buy" else 1
		t.check(Game.scrap == scrap_before + way * price * n and Game.count(id) == have_before - way * n,
			"shop: %s %d × %s at %d (Scrap %d -> %d, owned %d -> %d)" % [mode, n, id, price, scrap_before, Game.scrap, have_before, Game.count(id)])
	await _press("ui_cancel")
	for i in 30:
		if not is_instance_valid(shop) or not shop.is_inside_tree():
			break
		await tree.process_frame
	var left: bool = not is_instance_valid(shop) or not shop.is_inside_tree()
	t.check(left, "Esc leaves the shop")
	if not left:
		shop.close()
	await tree.process_frame
	t.check(not tree.paused, "the game runs again after the shop")


# =====================================================================================
# Driving the area
# =====================================================================================

func _cur_id() -> int:
	var cur: Node = t.get_tree().current_scene
	return cur.get_instance_id() if cur != null else 0


## Waits for a new area scene (not `old`) to be current and loaded.
func _wait_new_area(old: int) -> Node:
	for i in 900:
		await t.get_tree().process_frame
		var cur: Node = t.get_tree().current_scene
		if cur != null and cur.get_instance_id() != old and "is_loaded" in cur and cur.is_loaded:
			if cur.has_signal("blasted") and not cur.is_connected("blasted", _on_blasted):
				cur.connect("blasted", _on_blasted)
			return cur
	t.check(false, "softlock: no area loaded after a scene change (area_id=%s)" % Game.area_id)
	return null


func _idle() -> bool:
	return area.is_loaded and not area.busy and not area.runner.is_running() and area.requested.is_empty()


## Runs the world until the player has control again, playing out every battle,
## save prompt and area change the events ask for. Returns what happened.
func _settle() -> Dictionary:
	var happened := {"battles": 0, "goto": false}
	for i in 6000:
		if area == null or not is_instance_valid(area):
			return happened
		var req: Dictionary = area.requested
		if req.has("save"):
			area.requested = {}
			saves += 1
			t.check(Game.save_game(SLOT), "save prompt in %s writes a save" % Game.area_id)
		elif req.has("battle"):
			area.requested = {}
			happened.battles += 1
			await _fight(str(req.battle), req.get("opts", {}))
			continue
		elif req.has("goto"):
			area.requested = {}
			happened.goto = true
			var to := str(req.goto)
			var entry := str(req.get("entry", ""))
			t.check(not DB.area(to).is_empty(), "goto target %s exists" % to)
			t.check(entry == "" or DB.area(to).get("entries", {}).has(entry), "entry %s exists in %s" % [entry, to])
			var old := area.get_instance_id()
			_left_history = area.runner.history.duplicate()
			Game.goto_area(to, entry)
			area = await _wait_new_area(old)
			_enter_log()
			continue
		elif _idle():
			return happened
		await t.get_tree().process_frame
	t.check(false, "softlock: %s stayed busy with nothing to do (busy=%s running=%s)" % [Game.area_id, area.busy, area.runner.is_running()])
	return happened


func _enter_log() -> void:
	if area == null:
		return
	visited.append(Game.area_id)
	if not _abilities_at_entry.has(Game.area_id):
		var have := []
		for ab in ["flatpack", "smash", "scan", "wade", "dig"]:
			if area.party_has(ab):
				have.append(ab)
		_abilities_at_entry[Game.area_id] = have


## Steps Stamp toward [x, z]. "arrived", "blocked", "left" (another area),
## "event" (something ran and finished), "battle".
func _walk(to: Vector2, tol := 0.3) -> String:
	var start_area := Game.area_id
	var best := INF
	var stall := 0
	for i in 2500:
		if area == null:
			return "left"
		if not _idle():
			var what := await _settle()
			if Game.area_id != start_area:
				return "left"
			return "battle" if what.battles > 0 else "event"
		var p: Vector3 = area.player.position
		var d := Vector2(to.x - p.x, to.y - p.z)
		if d.length() <= tol:
			return "arrived"
		# One tick of the player's own movement (clamp to bounds, push out of blockers).
		var stick := d / (Player.SPEED * TICK)
		if stick.length() > 1.0:
			stick = stick.normalized()
		if stick.length() < 0.12:
			stick = stick.normalized() * 0.12
		area.player.auto_input = stick
		area.player._physics_process(TICK)
		area.player.auto_input = Vector2.ZERO
		await t.get_tree().process_frame
		if area == null or not is_instance_valid(area):
			return "left"
		var nd := Vector2(to.x - area.player.position.x, to.y - area.player.position.z).length()
		if nd < best - 0.01:
			best = nd
			stall = 0
		else:
			stall += 1
			if stall > 40:
				return "blocked"
	return "timeout"


## Walks to a spot, carrying on through triggers and fights on the way.
func _go(x: float, z: float, tol := 0.3) -> String:
	var r := ""
	for k in 8:
		r = await _walk(Vector2(x, z), tol)
		if r != "event" and r != "battle":
			return r
	return r


func _exit_to(to: String) -> Dictionary:
	for exit in area.data.get("exits", []):
		if str(exit.get("to", "")) == to and area._shown(exit):
			return exit
	return {}


## Walks into the exit to `to`; true if the party ended up there.
func _take_exit(to: String) -> bool:
	var from := Game.area_id
	var exit := _exit_to(to)
	if exit.is_empty():
		t.check(false, "%s has a visible exit to %s" % [from, to])
		return false
	var need := str(exit.get("requires", ""))
	if need == "wade":
		t.check(area.leader_has(need), "%s -> %s needs a wading leader and %s leads" % [from, to, area.leader_id()])
	elif need != "":
		t.check(area.party_has(need), "%s -> %s needs %s and the party has it" % [from, to, need])
	var stepped_out := false
	for k in 5:
		var r := await _walk(Vector2(float(exit.pos[0]), float(exit.pos[1])), 0.05)
		if Game.area_id == to:
			t.check(DB.area(to).get("entries", {}).has(str(exit.get("entry", ""))), "exit %s -> %s lands on a real entry" % [from, to])
			return true
		if r == "arrived" and not stepped_out:
			# Already standing in the exit (put back there after a fight): exits
			# arm only once you leave their circle, so step out and walk in again.
			stepped_out = true
			var p: Vector3 = area.player.position
			var away := signf((area._bounds[0] + area._bounds[2]) / 2.0 - p.x)
			await _walk(Vector2(p.x + away * (float(exit.get("radius", 1.2)) + 1.0), 0.0), 0.2)
			continue
		if r == "arrived" or r == "blocked" or r == "timeout":
			break
	t.check(false, "couldn't walk from %s through the exit to %s" % [from, to])
	return false


## Walks into an exit that should still be shut; true if it pushed back with its locked event.
func _try_locked(to: String) -> bool:
	var from := Game.area_id
	var exit := _exit_to(to)
	if exit.is_empty():
		return false
	var said: int = area.runner.history.size()
	var r := ""
	for k in 4:
		r = await _walk(Vector2(float(exit.pos[0]), float(exit.pos[1])), 0.05)
		if r != "battle":
			break
	var ok: bool = Game.area_id == from and r == "event" and area.runner.history.size() > said
	if ok:
		# Step back off the exit so the next walk doesn't bump it again.
		var p: Vector3 = area.player.position
		var away := signf((area._bounds[0] + area._bounds[2]) / 2.0 - p.x)
		await _walk(Vector2(p.x + away * 1.0, 0.0), 0.2)
	return ok


## Walks up to an actor and presses Interact on it. With a shop_plan, the
## actor opens a shop: the plan is played on the shop screen (see _drive_shop).
func _use(id: String, shop_plan: Array = []) -> bool:
	for attempt in 4:
		var actor: Dictionary = area.actors.get(id, {})
		if actor.is_empty() or not actor.active:
			t.check(false, "%s: actor '%s' is there to use (active=%s)" % [Game.area_id, id, actor.get("active", "missing")])
			return false
		var d: Dictionary = actor.data
		var reach := float(d.get("radius", maxf(1.8, float(d.get("block", 0.0)) + 0.9)))
		var stand := maxf(float(d.get("block", 0.0)) + 0.2, reach * 0.75)
		var pos: Vector3 = actor.node.position
		var spot := Vector2(pos.x, pos.z + stand)
		if spot.y > float(area._bounds[3]):
			var side := signf(area.player.position.x - pos.x)
			spot = Vector2(pos.x + stand * (side if side != 0.0 else -1.0), pos.z)
		var r := await _go(spot.x, spot.y, 0.15)
		if r == "left":
			return false
		await t.get_tree().process_frame
		# A field enemy this close would take the Interact press: fight it first.
		var foe: Node3D = null
		for e in area.enemies:
			if is_instance_valid(e) and e.visible and Vector2(e.position.x - area.player.position.x, e.position.z - area.player.position.z).length() < 1.7:
				foe = e
		if foe != null:
			await _walk(Vector2(foe.position.x, foe.position.z), 0.1)
			continue
		if area._target.is_empty() or str(area._target.data.get("id", "")) != id:
			continue
		if shop_plan.is_empty():
			await area.interact()
		else:
			area.interact()   # parks on the shop's `closed`; drive the screen meanwhile
			await _drive_shop(shop_plan)
		await _settle()
		await t.get_tree().process_frame   # the area re-checks conditions next frame
		return true
	t.check(false, "%s: couldn't reach and use '%s'" % [Game.area_id, id])
	return false


## Fights the named field enemies of this area by walking into them.
func _clear_enemies(ids: Array) -> void:
	for id in ids:
		var flag := "defeated.%s.%s" % [Game.area_id, id]
		for attempt in 6:
			if Game.check(flag):
				break
			var enemy: Node3D = null
			for e in area.enemies:
				if is_instance_valid(e) and str(e.data.get("id", "")) == id:
					enemy = e
			if enemy == null:
				break
			var r := await _walk(Vector2(enemy.position.x, enemy.position.z), 0.1)
			if r == "arrived" and area._invulnerable > 0.0:
				# Standing on it while still shaken from a blast (1.5 s of real
				# time): wait it out and the touch starts the fight.
				await _wait_for(func(): return area._invulnerable <= 0.0 or not _idle(), 3.0)
		t.check(Game.check(flag), "field enemy %s beaten and stays gone" % flag)


# =====================================================================================
# Battles
# =====================================================================================

func _fight(encounter: String, opts: Dictionary) -> void:
	var enc: Dictionary = DB.encounters.get(encounter, {})
	t.check(not enc.is_empty(), "encounter %s exists" % encounter)
	for e in enc.get("enemies", []):
		t.check(DB.enemies.has(e), "%s: enemy %s exists" % [encounter, e])
	if _sweep:
		t.check(false, "replay: %s in %s starts a battle (%s) again" % [_sweep_actor, Game.area_id, encounter])
	_kit_up()
	Game.battle_request = opts.duplicate()
	Game.battle_request["encounter"] = encounter
	Game.last_battle = {}

	if encounter == _lose_next:
		_lose_next = ""
		await _game_over_and_load(encounter)
		return

	var kit_before := _part_counts()
	var level_in := Rules.level()
	var odds := _odds(encounter)
	t.check(odds.win_rounds <= odds.lose_rounds,
		"%s at level %d looks winnable on paper (party kills in ~%d rounds, enemies in ~%.1f)" % [encounter, Rules.level(), odds.win_rounds, odds.lose_rounds])
	var snap := _snap_game(false)
	seed(hash(encounter) + battles.size())
	var how := "good"
	var result: Dictionary = await _run_battle("good")
	var first_turns := int(result.get("_turns", 0))
	if str(result.get("outcome", "")) != "win":
		_restore(snap)
		how = "perfect"
		result = await _run_battle("perfect")
		notes.append("%s (lv %d) lost by the auto party at Good timing; won only with Perfect" % [encounter, Rules.level()])
	if str(result.get("outcome", "")) != "win":
		t.check(false, "%s can't be won by the party at level %d even with perfect timing (outcome %s)" % [encounter, Rules.level(), result.get("outcome", "?")])
		_restore(snap)
		var xp := 0
		var scrap := 0
		for e in enc.get("enemies", []):
			xp += int(DB.enemies.get(e, {}).get("xp", 0))
			scrap += int(DB.enemies.get(e, {}).get("scrap", 0))
		Game.add_scrap(scrap)
		Rules.add_xp(xp)
		Rules.heal_all()
		result = {"outcome": "win", "rewards": {"xp": xp, "scrap": scrap}}
		how = "forced"
	var turns := int(result.get("_turns", 0))
	if how == "perfect":
		turns = first_turns + turns   # both tries count: the player had to fight it twice
	result.erase("_turns")
	_results[encounter] = result
	_turns[encounter] = turns
	var kit_after := _part_counts()
	var kept := true
	for part in kit_before:
		kept = kept and int(kit_after.get(part, 0)) >= int(kit_before[part])
	t.check(kept, "%s: every part the party had is still theirs after the fight (%s -> %s)" % [encounter, kit_before, kit_after])
	var hp := []
	for id in Game.party:
		hp.append("%s %d/%d" % [id, Rules.current_hp(id), Rules.max_integrity(id)])
	var lv := "lv%d" % level_in if Rules.level() == level_in else "lv%d>%d" % [level_in, Rules.level()]
	battles.append("%-18s %-16s %-7s %-7s t%-2d xp+%s%s  %s" % [encounter, Game.area_id, lv, how, turns,
		str(result.get("rewards", {}).get("xp", 0)), " (%s withdrew)" % result.retreat if result.has("retreat") else "",
		", ".join(PackedStringArray(hp))])
	var old := area.get_instance_id()
	Game.end_battle(result)
	area = await _wait_new_area(old)


func _run_battle(sync: String) -> Dictionary:
	var battle = BattleScene.instantiate()
	battle.fast = true
	battle.auto = true
	battle.forced_sync = sync
	var box := {"result": {}}
	battle.finish_hook = func(r): box.result = r
	t.add_child(battle)
	for i in 12000:
		await t.get_tree().process_frame
		if not box.result.is_empty():
			break
	if not box.result.is_empty():
		box.result["_turns"] = int(battle.get("turn")) + 1
	battle.queue_free()
	await t.get_tree().process_frame
	return box.result


## Rough odds from rules stats: rounds for the two front robots to deal the
## enemies' total Integrity (Good hits), against rounds for the enemies to wear
## down the whole party (Good guards, every enemy alive the whole fight).
func _odds(encounter: String) -> Dictionary:
	var front := []
	for id in Game.party:
		if front.size() < 2:
			front.append(id)
	var foes: Array = DB.encounters.get(encounter, {}).get("enemies", [])
	var retreat := float(DB.encounters.get(encounter, {}).get("retreat_at", 0.0))
	var foe_hp := 0.0
	var foe_plating := 0.0
	for e in foes:
		var d: Dictionary = DB.enemies.get(e, {})
		var hp := float(d.get("integrity", 5)) + float(d.get("phase2", {}).get("integrity", 0))
		if retreat > 0.0 and d.get("boss", false):
			hp *= 1.0 - retreat   # it withdraws at retreat_at: only the top part has to go
		foe_hp += hp
		foe_plating += float(d.get("plating", 0))
	foe_plating /= maxf(1.0, foes.size())
	var our_plating := 0.0
	for id in front:
		our_plating += Rules.stat(id, "plating")
	our_plating /= maxf(1.0, front.size())
	var dealt := 0.0
	for id in front:
		dealt += Rules.damage(Rules.stat(id, "power"), roundi(foe_plating), "good")
	var taken := 0.0
	for e in foes:
		taken += Rules.guarded(Rules.damage(int(DB.enemies.get(e, {}).get("power", 1)), roundi(our_plating), "good"), "good")
	var our_hp := 0.0
	for id in Game.party:
		our_hp += Rules.max_integrity(id)
	return {"win_rounds": int(ceil(foe_hp / maxf(dealt, 0.1))), "lose_rounds": our_hp / maxf(taken, 0.5)}


## What a player does in the pause menu between fights: fit parts, install chips.
func _kit_up() -> void:
	Rules.ensure_full()
	var fits := {"reinforced_chassis": ["stamp", "chassis"], "magnet_hand": ["stamp", "tool"],
		"cart_wheel": ["mercy", "chassis"], "mannequin_arm": ["howie", "tool"],
		"pruning_hook": ["pick", "tool"], "trench_plate": ["howie", "chassis"]}
	for part in fits:
		var who: String = fits[part][0]
		if Game.count(part) > 0 and who in Game.party and not Game.robots[who].get("parts", {}).has(fits[part][1]):
			t.check(Rules.equip(who, fits[part][1], part), "equip %s on %s" % [part, who])
	for chip in CHIP_PRIORITY:
		if Rules.can_install(chip):
			Rules.install_chip(chip)


## Every part the party owns, in the bag or fitted: id -> count.
func _part_counts() -> Dictionary:
	var out := {}
	for id in DB.parts:
		var n: int = Game.count(id) + _equipped(id)
		if n > 0:
			out[id] = n
	return out


func _equipped(part: String) -> int:
	var n := 0
	for id in Game.robots:
		if part in Game.robots[id].get("parts", {}).values():
			n += 1
	return n


func _fought(encounter: String) -> bool:
	for line in battles:
		if str(line).begins_with(encounter + " "):
			return true
	return false


## Loses `encounter` (an event battle with lose "gameover"), lands on the
## title, then loads the last save like Continue does.
func _game_over_and_load(encounter: String) -> void:
	var old := area.get_instance_id()
	Game.end_battle({"outcome": "lose", "rewards": {}})
	var title_up := false
	for i in 300:
		await t.get_tree().process_frame
		var cur: Node = t.get_tree().current_scene
		if cur != null and cur.get_instance_id() != old and cur.scene_file_path == Game.TITLE_SCENE:
			title_up = true
			break
	t.check(title_up, "losing %s goes to the title (game over)" % encounter)
	t.check(not Game.has_meta("world_resume"),
		"BUG CHECK: game over to %s should drop the parked rest of the event (Game meta world_resume still set)" % encounter)
	battles.append("%-18s %-15s lv%d %-7s (deliberate game over)" % [encounter, Game.area_id, Rules.level(), "lose"])
	var before := _cur_id()
	t.check(Game.load_game(SLOT), "load the save after the game over")
	area = await _wait_new_area(before)


# =====================================================================================
# Save and load
# =====================================================================================

## Files a route report at `box` (heal + save), scrambles memory, loads the
## slot for real and checks everything came back.
func _save_load_roundtrip(box: String, label: String) -> void:
	var saves_before := saves
	await _use(box)
	t.check(saves == saves_before + 1, "%s: the post box saved" % label)
	var want := _snap_game(true)
	Game.flags = {}
	Game.items = {}
	Game.scrap = 0
	Game.party = ["stamp"]
	Game.progress = {"level": 1, "xp": 0}
	var before := _cur_id()
	t.check(Game.load_game(SLOT), "%s: load_game succeeds" % label)
	area = await _wait_new_area(before)
	await _settle()
	t.check(Game.area_id == want.area_id, "%s: load returns to %s" % [label, want.area_id])
	t.check(JSON.stringify(Game.party) == JSON.stringify(want.party), "%s: party restored" % label)
	t.check(Game.flags.keys().size() == want.flags.keys().size() and Game.flags.keys().all(func(k): return want.flags.has(k)), "%s: every story flag restored" % label)
	var items_ok := true
	for id in want.items:
		items_ok = items_ok and Game.count(id) == int(want.items[id])
	t.check(items_ok and Game.items.size() == want.items.size(), "%s: inventory restored" % label)
	t.check(Game.scrap == int(want.scrap) and Rules.level() == int(want.progress.level), "%s: scrap and level restored" % label)
	t.check(JSON.stringify(Game.chips_installed) == JSON.stringify(want.chips_installed), "%s: installed chips restored" % label)
	var pos := Vector2(area.player.position.x, area.player.position.z)
	t.check(pos.distance_to(want.player_pos) < 0.3, "%s: player back where they saved (%s vs %s)" % [label, pos, want.player_pos])
	for id in Game.party:
		t.check(Rules.current_hp(id) == Rules.max_integrity(id), "%s: %s saved at full repair" % [label, id])


func _snap_game(full: bool) -> Dictionary:
	var s := {"party": Game.party.duplicate(true), "robots": Game.robots.duplicate(true),
		"progress": Game.progress.duplicate(true), "charge": Game.charge, "items": Game.items.duplicate(true),
		"chips_installed": Game.chips_installed.duplicate(true), "scrap": Game.scrap}
	if full:
		s.merge({"flags": Game.flags.duplicate(true), "area_id": Game.area_id, "player_pos": Game.player_pos,
			"playtime": Game.playtime, "pending_entry": Game.pending_entry, "pending_event": Game.pending_event,
			"battle_request": Game.battle_request.duplicate(true), "last_battle": Game.last_battle.duplicate(true)})
	return s


func _restore(s: Dictionary) -> void:
	for key in s:
		Game.set(key, s[key])


# =====================================================================================
# After the story: order checks, replay sweep, new game after a game over
# =====================================================================================

func _on_flag(flag: String) -> void:
	if Game.flags.has(flag) and not flag in flag_log:
		flag_log.append(flag)


## Every flag a story exit or actor waits on was set during the walkthrough;
## every ability an area asks for was in the party by the time it mattered.
func _story_order_checks() -> void:
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		for exit in a.get("exits", []):
			var need := str(exit.get("requires_flag", ""))
			if need != "" and not need.begins_with("!") and not need.begins_with("item:"):
				t.check(need in flag_log, "%s exit to %s: flag '%s' gets set in story order" % [id, exit.get("to", ""), need])
		for actor in a.get("actors", []) + a.get("pieces", []):
			var need := str(actor.get("if_flag", ""))
			if need != "" and not need.begins_with("!") and not need.begins_with("item:"):
				t.check(need in flag_log, "%s actor %s: if_flag '%s' gets set in story order" % [id, actor.get("id", "?"), need])
		for thing in a.get("exits", []) + a.get("actors", []) + a.get("pieces", []):
			var req := str(thing.get("requires", ""))
			if req != "" and _abilities_at_entry.has(id) and not req in _abilities_at_entry[id]:
				notes.append("%s: '%s' needs %s, which the party lacks on first visit (optional/backtrack)" % [id, thing.get("id", thing.get("to", "?")), req])
		for actor in a.get("actors", []):
			if actor.get("hidden", false) and _abilities_at_entry.has(id) and not "scan" in _abilities_at_entry[id]:
				notes.append("%s: hidden '%s' needs Mercy, who joins later (backtrack)" % [id, actor.get("id", "?")])
	t.check(flag_log.find("howie_joined") < flag_log.find("cleared.titan_field.field_rubble"), "Howie joins before the first smash")
	t.check(flag_log.find("mercy_joined") < flag_log.find("found.cul_de_sac.hedge_gap"), "Mercy joins before the hedge needs a scan")
	t.check(flag_log.find("halo_ping") < flag_log.find("ch2_started"), "Chapter 1 ends before Chapter 2 starts")
	var ch3 := [["ledger_read", "ch3_started", "Chapter 2 ends before Chapter 3 starts"],
		["wade_learned", "food_seen", "the wade hint comes before the food court's deep water"],
		["reclaimer2_beaten", "gallery_seen", "the Reclaimer Mk2 guards the stairs to the gallery"],
		["has_staff_key", "customer_beaten", "the key card from Pick comes before the staff door fight"],
		["customer_beaten", "tunnels_seen", "Valued Customer is beaten before the tunnels open"],
		["pick_joined", "tunnel_dug", "Pick joins before the cave-in needs digging"],
		["tunnel_dug", "ch3_done", "the cave-in is dug before the ladder"]]
	for pair in ch3:
		var a: int = flag_log.find(pair[0])
		var b: int = flag_log.find(pair[1])
		t.check(a >= 0 and b >= 0 and a < b, "Ch3 order: %s (%s before %s)" % [pair[2], pair[0], pair[1]])
	var ch4 := [["ch3_done", "ch4_started", "Chapter 3 ends before Chapter 4 starts"],
		["met_bushel", "rows_shown", "Bushel is met before he walks the safe line"],
		["rows_shown", "mine.orchard_rows.r1_3", "the scan is explained before the first mine"],
		["minelayer_beaten", "line_fight_done", "the mine layer before the Line"],
		["got_sealed_orders", "nml_seen", "the orders before going over the top"],
		["cleared.no_mans_land.tunnel_a", "orders_delivered", "Pick's tunnel on the way to the Other Line"],
		["orders_delivered", "reply_delivered", "the orders go out before the reply comes back"],
		["reply_delivered", "bunker_open", "both halves of the code before the bunker door"],
		["bunker_open", "fire_control_beaten", "the door before Fire Control"],
		["fire_control_beaten", "ceasefire_met", "Fire Control before the ceasefire"],
		["carrying_bushel", "picnic_done", "the bushel is carried before the picnic"],
		["picnic_done", "widow_met", "the picnic before Widow"],
		["widow_met", "ch4_done", "Widow before the road east"]]
	for pair in ch4:
		var a: int = flag_log.find(pair[0])
		var b: int = flag_log.find(pair[1])
		t.check(a >= 0 and b >= 0 and a < b, "Ch4 order: %s (%s before %s)" % [pair[2], pair[0], pair[1]])
	for id in _deliveries:
		var d: Dictionary = _deliveries[id]
		var a: int = flag_log.find(str(d.get("start_flag", "")))
		var b: int = flag_log.find(str(d.get("done_flag", "")))
		if id != "ivys_parcel":
			t.check(a >= 0 and b > a, "delivery %s: picked up (%s) before delivered (%s)" % [id, d.get("start_flag", ""), d.get("done_flag", "")])


var _sweep_actor := ""

## Goes back through every story area with the full end-of-Chapter-2 party and
## uses every actor twice: the second use must not pay out or fight again.
func _replay_sweep() -> void:
	_sweep = true
	for id in _story_areas():
		var old := _cur_id()
		var entries: Dictionary = DB.area(id).get("entries", {})
		Game.goto_area(id, str(entries.keys()[0]))
		area = await _wait_new_area(old)
		if area == null:
			continue
		var before := _wealth()
		await _settle()
		t.check(_wealth() == before, "replay: re-entering %s pays nothing (on_enter/triggers)" % id)
		for e in area.enemies:
			t.check(not Game.check("defeated.%s.%s" % [id, e.data.get("id", "")]), "replay: beaten enemy %s stays gone" % e.data.get("id", ""))
		if not area.hazards.mines.is_empty():
			_minefield_open(id)
		# Hidden things: stand by each and scan.
		for aid in area.actors:
			if area.actors[aid].hidden:
				area.player.position = area.actors[aid].node.position + Vector3(0, 0, 1.0)
				area.scan()
				t.check(area.actors[aid].active, "replay: Mercy's scan finds %s in %s" % [aid, id])
		for aid in area.actors.keys():
			var actor: Dictionary = area.actors[aid]
			if not actor.active or not actor.data.has("event"):
				continue
			if _runs_goto(actor.data):
				continue   # a crawl hole or door: it leaves the area, nothing to pay twice
			_sweep_actor = aid
			await _sweep_use(actor)
			var first := _wealth()
			if not actor.active:
				continue
			await _sweep_use(actor)
			t.check(_wealth() == first, "replay: using %s in %s again pays out again (%s -> %s)" % [aid, id, first, _wealth()])
	_sweep = false
	_sweep_actor = ""


## With every mine in the area marked (each one a blocker), every entry can
## still reach every exit: no mine wall is closed for good.
func _minefield_open(id: String) -> void:
	for m in area.hazards.mines:
		Game.set_flag(area.hazards.seen_flag(m.id))
	area.hazards.refresh()
	var was: Vector3 = area.player.position
	var entries: Dictionary = area.data.get("entries", {})
	for e in entries:
		for exit in area.data.get("exits", []):
			area.player.position = area._v(entries[e])
			var path := _plan(Vector2(float(exit.pos[0]), float(exit.pos[1])))
			t.check(not path.is_empty(), "%s: with every mine marked, entry %s still reaches the exit to %s" % [id, e, exit.get("to", "?")])
	area.player.position = was


func _runs_goto(d: Dictionary) -> bool:
	var cmds := []
	_flatten(d.get("event", ""), cmds, {}, [])
	_flatten(d.get("on_use", ""), cmds, {}, [])
	return cmds.any(func(c): return c.has("goto"))


func _sweep_use(actor: Dictionary) -> void:
	area.player.position = actor.node.position + Vector3(0, 0, 0.5)
	await area.use_actor(actor)
	await _settle()


func _wealth() -> String:
	var keys := Game.items.keys()
	keys.sort()
	var parts := []
	for k in keys:
		parts.append("%s=%d" % [k, int(Game.items[k])])
	return "scrap=%d party=%s %s" % [Game.scrap, ",".join(PackedStringArray(Game.party)), " ".join(PackedStringArray(parts))]


## Lose to Prim (game over), then start a New Game from the title: the new game
## must not play Prim's aftermath.
func _new_game_after_game_over() -> void:
	var old := _cur_id()
	Game.goto_area("hoa_clubhouse", "from_close")
	area = await _wait_new_area(old)
	await _settle()
	Game.clear_flag("prim_beaten")   # stage the fight again
	Game.clear_flag("ledger_read")
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	area.player.position = area.actors.prim.node.position + Vector3(0, 0, 1.5)
	await t.get_tree().process_frame
	area.runner.run(area.actors.prim.data.event)
	for i in 600:
		await t.get_tree().process_frame
		if area.requested.has("battle"):
			break
	if not area.requested.has("battle"):
		t.check(false, "prim event asks for its battle")
		return
	Game.battle_request = {"encounter": "prim_boss", "lose": "gameover"}
	var before := area.get_instance_id()
	Game.end_battle({"outcome": "lose", "rewards": {}})
	for i in 300:
		await t.get_tree().process_frame
		var cur: Node = t.get_tree().current_scene
		if cur != null and cur.get_instance_id() != before and cur.scene_file_path == Game.TITLE_SCENE:
			break
	var title := _cur_id()
	Game.new_game()
	area = await _wait_new_area(title)
	if area == null:
		return
	await _settle()
	t.check(Game.area_id == "depot_interior" and not Game.check("prim_beaten"),
		"BUG CHECK: New Game after a game over to Prim must not play Prim's aftermath (prim_beaten=%s in a fresh game)" % Game.check("prim_beaten"))
	if Game.check("prim_beaten"):
		notes.append("stale world_resume: New Game after losing to Prim sets prim_beaten in the fresh save")


# =====================================================================================
# Static checks on the story data
# =====================================================================================

func _story_areas() -> Array:
	var ids := []
	for id in DB.area_ids():
		var chapter := int(DB.area(id).get("chapter", 0))
		if not str(id).begins_with("dev_") and chapter >= 1 and chapter <= 4:
			ids.append(id)
	ids.sort()
	return ids


## Flattens an event (id or inline) into every command it can run.
func _flatten(event, out: Array, seen: Dictionary, refs: Array) -> void:
	var cmds: Array = []
	if event is String:
		if event == "" or seen.has(event):
			return
		seen[event] = true
		refs.append(event)
		cmds = DB.event(event)
	elif event is Array:
		cmds = event
	for c in cmds:
		if not c is Dictionary:
			continue
		out.append(c)
		if c.has("if"):
			_flatten(c.get("then", []), out, seen, refs)
			_flatten(c.get("else", []), out, seen, refs)
		if c.has("choice"):
			for option in c.choice:
				if option is Array and option.size() > 1:
					_flatten(option[1], out, seen, refs)


func _static_checks() -> void:
	var set_flags := {}
	var used_flags := {}   # flag -> where
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		for e in a.get("enemies", []):
			set_flags["defeated.%s.%s" % [id, e.get("id", "")]] = true
			var enc: Dictionary = DB.encounters.get(str(e.get("encounter", "")), {})
			t.check(not enc.is_empty(), "%s enemy %s: encounter %s exists" % [id, e.get("id", ""), e.get("encounter", "")])
		for trig in a.get("triggers", []):
			set_flags["trig.%s.%s" % [id, trig.get("id", "")]] = true
		for thing in a.get("actors", []) + a.get("pieces", []):
			if str(thing.get("requires", "")) in ["smash", "dig"]:
				set_flags["cleared.%s.%s" % [id, thing.get("id", "")]] = true
			if thing.get("hidden", false):
				set_flags["found.%s.%s" % [id, thing.get("id", "")]] = true
			if thing.has("sets_flag"):
				set_flags[str(thing.sets_flag)] = true
		for thing in a.get("actors", []) + a.get("pieces", []) + a.get("exits", []) + a.get("enemies", []) + a.get("triggers", []):
			for key in ["if_flag", "unless_flag", "requires_flag"]:
				if thing.has(key):
					used_flags[str(thing[key]).trim_prefix("!")] = "%s %s" % [id, key]
		for exit in a.get("exits", []):
			var to: Dictionary = DB.area(str(exit.get("to", "")))
			t.check(not to.is_empty() and to.get("entries", {}).has(str(exit.get("entry", ""))),
				"%s exit -> %s:%s exists" % [id, exit.get("to", ""), exit.get("entry", "")])

	# Every event the story areas can run, with the actor ids of its area.
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		var actor_ids := {"player": true, "stamp": true, "howie": true, "mercy": true, "pick": true}
		for thing in a.get("actors", []) + a.get("pieces", []):
			if thing.has("id"):
				actor_ids[str(thing.id)] = true
		var roots := []
		for thing in a.get("actors", []) + a.get("pieces", []):
			roots.append(thing.get("event", ""))
			roots.append(thing.get("on_use", ""))
			if str(thing.get("requires", "")) == "dig":
				var gives = thing.get("gives", null)
				if gives != null:
					var gid := str(gives[0]) if gives is Array else str(gives)
					t.check(DB.kind_of(gid) != "", "%s dig spot %s gives a real thing %s" % [id, thing.get("id", "?"), gid])
		for thing in a.get("triggers", []):
			roots.append(thing.get("event", ""))
		for exit in a.get("exits", []):
			roots.append(exit.get("locked_event", ""))
		roots.append(a.get("on_enter", ""))
		roots.append(a.get("mine_hint", ""))
		roots.append(a.get("shell_hint", ""))
		for root in roots:
			if root is String and root != "":
				t.check(not DB.event(root).is_empty(), "%s: event %s exists" % [id, root])
			var cmds := []
			var refs := []
			_flatten(root, cmds, {}, refs)
			for ref in refs:
				t.check(not DB.event(ref).is_empty(), "%s: event %s (from a choice) exists" % [id, ref])
			for c in cmds:
				_check_command(c, id, actor_ids, set_flags, used_flags)

	# Events nobody can run are fine, but their flags still count as "set somewhere".
	for ev in DB.events:
		var cmds := []
		_flatten(ev, cmds, {}, [])
		for c in cmds:
			if c.has("flag"):
				set_flags[str(c.flag)] = true
	for flag in used_flags:
		t.check(set_flags.has(flag), "flag '%s' (%s) is set by some event or the engine" % [flag, used_flags[flag]])

	# The Courier's Log: every delivery's flags are ones the story can set.
	for id in _deliveries:
		var d: Dictionary = _deliveries[id]
		t.check(str(d.get("title", "")) != "" and str(d.get("from", "")) != "" and str(d.get("to", "")) != "", "delivery %s has a title, a sender and an addressee" % id)
		for key in ["start_flag", "done_flag"]:
			var f := str(d.get(key, ""))
			if f == "" or (id == "ivys_parcel" and key == "done_flag"):
				continue   # the parcel is delivered at the very end of the game
			t.check(set_flags.has(f), "delivery %s: %s '%s' is set by some event" % [id, key, f])
	for id in ["sealed_orders", "return_to_sender", "white_flag", "bushel", "field_post", "dot_letter", "dash_reply", "bolts", "nuts", "vane_letters"]:
		t.check(_deliveries.has(id) and int(_deliveries[id].get("chapter", 0)) == 4, "the Log has Chapter 4 delivery %s" % id)

	# Mines and shelling (Chapter 4).
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		var seen := {}
		var b: Array = a.get("bounds", [-10, -2.5, 10, 2.5])
		for m in a.get("mines", []):
			var mid := str(m.get("id", ""))
			t.check(mid != "" and not seen.has(mid), "%s: mine id '%s' is unique" % [id, mid])
			seen[mid] = true
			var pos: Array = m.get("pos", [0, 0])
			t.check(float(pos[0]) >= float(b[0]) and float(pos[0]) <= float(b[2]) and float(pos[1]) >= float(b[1]) and float(pos[1]) <= float(b[3]),
				"%s: mine %s lies inside the walkable strip" % [id, mid])
		for z in a.get("shelling", []):
			t.check(float(z.get("period", 7.0)) >= 2.0 and str(z.get("until_flag", "")) == "fire_control_beaten", "%s: shelling zone %s/%s stops when Fire Control is beaten" % [id, z.get("x", "?"), z.get("z", "?")])
	t.check(DB.area("orchard_rows").get("mines", []).size() == 23 and DB.area("no_mans_land").get("mines", []).size() == 32, "the rows lay 23 mines and no-man's-land 32 (bible)")
	t.check(DB.area("no_mans_land").get("shelling", []).size() == 2, "no-man's-land has two shelling zones (bible)")
	for key in ["sealed_orders", "white_flag"]:
		t.check(Rules.is_key(key) and Rules.sell_price(key) == 0 and Rules.buy_price(key) == 0, "%s is a key item: never bought or sold" % key)

	# Items, parts, chips the data hands out.
	for e in DB.enemies:
		for d in DB.enemies[e].get("drops", []):
			t.check(DB.kind_of(str(d.get("id", ""))) != "", "enemy %s drops real thing %s" % [e, d.get("id", "")])
	for p in ["stamp", "howie", "mercy", "pick"]:
		t.check(DB.party.has(p) and str(DB.party[p].get("field", "")) != "", "%s has a field ability" % p)


func _check_command(c: Dictionary, area_id: String, actor_ids: Dictionary, set_flags: Dictionary, used_flags: Dictionary) -> void:
	if c.has("flag"):
		set_flags[str(c.flag)] = true
	if c.has("if"):
		var cond := str(c["if"]).trim_prefix("!")
		if cond.begins_with("scrap:"):
			t.check(cond.substr(6).is_valid_int(), "%s: condition %s names a whole Scrap amount" % [area_id, cond])
		elif not cond.begins_with("item:"):
			used_flags[cond] = "%s if" % area_id
		else:
			t.check(DB.kind_of(cond.substr(5)) != "", "%s: condition item %s exists" % [area_id, cond])
	for key in ["give", "take"]:
		if c.has(key):
			t.check(DB.kind_of(str(c[key])) != "", "%s: %s '%s' is a real item/part/chip" % [area_id, key, c[key]])
	if c.has("battle"):
		t.check(DB.encounters.has(str(c.battle)), "%s: battle %s exists" % [area_id, c.battle])
	if c.has("goto"):
		var to: Dictionary = DB.area(str(c.goto))
		t.check(not to.is_empty() and to.get("entries", {}).has(str(c.get("entry", "start"))),
			"%s: goto %s:%s exists" % [area_id, c.goto, c.get("entry", "")])
	if c.has("shop"):
		var shop: Dictionary = DB.shops.get(str(c.shop), {})
		t.check(not shop.is_empty(), "%s: shop %s is in shops.json" % [area_id, c.shop])
		for id in shop.get("stock", []):
			t.check(DB.kind_of(str(id)) != "" and Rules.buy_price(str(id)) > 0, "shop %s sells real, priced %s" % [c.shop, id])
	for key in ["join", "leave"]:
		if c.has(key):
			t.check(DB.party.has(str(c[key])), "%s: %s %s is a party robot" % [area_id, key, c[key]])
	for key in ["show", "hide", "move", "face"]:
		if c.has(key):
			t.check(actor_ids.has(str(c[key])), "%s: %s target '%s' is an actor in this area" % [area_id, key, c[key]])


func _fail(what: String) -> bool:
	t.check(false, "walkthrough stopped: %s (in %s)" % [what, Game.area_id])
	return false


func _print_summary() -> void:
	print("--- walkthrough: areas in order ---")
	print("  " + " > ".join(PackedStringArray(visited)))
	print("--- walkthrough: battles (%d) ---" % battles.size())
	for line in battles:
		print("  " + str(line))
	print("--- walkthrough: level %d at the end of Chapter 2, %d at the end of Chapter 3, %d at the end of Chapter 4, %d saves written ---" % [_end_level_ch2, _end_level, _end_level_ch4, saves])
	print("--- walkthrough: blasts taken: %s ---" % [_blasts.map(func(b): return "%s %s at (%.1f, %.1f)%s" % [b.area, b.kind, b.at.x, b.at.y, "" if b.expected else " UNEXPECTED"])])
	for note in notes:
		print("  NOTE: " + str(note))
